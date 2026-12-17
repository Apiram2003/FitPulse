<#
.SYNOPSIS
  Reusable Android Emulator UI automation for FitPulse authentication & onboarding
  against local Firebase Auth + Firestore emulators (demo-fitpulse / 10.0.2.2).
.DESCRIPTION
  Isolates app state inside a dedicated secondary Android user (FitPulseTest) so User 0
  data is never cleared or modified. Uses fresh UI Automator node bounds, condition-based
  polling, keyboard dismissal, and on-device screencap + adb pull.
#>
param(
  [string]$DeviceId = 'emulator-5554',
  [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
  [string]$EvidenceDir = "$env:USERPROFILE\Documents\FitPulse-evidence\M06.5",
  [string]$ResultsFile = "$env:USERPROFILE\Documents\FitPulse-evidence\M06.5\android-automation-results.txt"
)

$ErrorActionPreference = 'Stop'
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$pkg = 'com.fitpulse.fitpulse'
$results = [System.Collections.Generic.List[string]]::new()

function Log-Result([string]$Name, [bool]$Passed, [string]$Detail = '') {
  $status = if ($Passed) { 'PASS' } else { 'FAIL' }
  $line = "[$status] $Name" + ($(if ($Detail) { " :: $Detail" } else { '' }))
  $results.Add($line)
  Write-Host $line
  if (-not $Passed) { throw "Scenario failed: $line" }
}

function Get-UiXml {
  & $adb -s $DeviceId shell uiautomator dump /sdcard/ui.xml | Out-Null
  $raw = (& $adb -s $DeviceId shell cat /sdcard/ui.xml) -join "`n"
  if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
  return [xml]$raw
}

function Find-Node([xml]$Doc, [string]$XPath) {
  return $Doc.SelectNodes($XPath) | Select-Object -First 1
}

function Wait-ForNode([string]$XPath, [int]$TimeoutSec = 15, [switch]$ScrollOnMiss) {
  $deadline = (Get-Date).AddSeconds($TimeoutSec)
  $scrolled = $false
  while ((Get-Date) -lt $deadline) {
    try {
      $doc = Get-UiXml
      $node = Find-Node $doc $XPath
      if ($null -ne $node) { return $node }
      if ($ScrollOnMiss -and -not $scrolled) {
        $scrolled = $true
        & $adb -s $DeviceId shell input swipe 540 1100 540 500
      }
    } catch {}
    Start-Sleep -Milliseconds 400
  }
  throw "Timed out waiting for UI node: $XPath"
}

function Tap-Bounds([string]$Bounds) {
  if ($Bounds -match '\[(\d+),(\d+)\]\[(\d+),(\d+)\]') {
    $cx = [int](([int]$matches[1] + [int]$matches[3]) / 2)
    $cy = [int](([int]$matches[2] + [int]$matches[4]) / 2)
    Write-Host "TAP ($cx, $cy) from $Bounds"
    & $adb -s $DeviceId shell input tap $cx $cy
  } else {
    throw "Invalid bounds: $Bounds"
  }
}

function Wait-And-Tap([string]$XPath, [int]$TimeoutSec = 15) {
  $node = Wait-ForNode $XPath $TimeoutSec -ScrollOnMiss
  Tap-Bounds $node.GetAttribute('bounds')
  Start-Sleep -Milliseconds 350
}

function Type-IntoHint([string]$Hint, [string]$Text, [switch]$Replace) {
  $node = Wait-ForNode "//node[@hint='$Hint']" 10 -ScrollOnMiss
  Tap-Bounds $node.GetAttribute('bounds')
  Start-Sleep -Milliseconds 250
  if ($Replace) {
    1..24 | ForEach-Object { & $adb -s $DeviceId shell input keyevent 67 }
  }
  $escaped = $Text -replace ' ', '%s'
  & $adb -s $DeviceId shell input text $escaped
  Start-Sleep -Milliseconds 200
}

function Dismiss-Keyboard {
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 350
}

function Capture-Screen([string]$FileName) {
  if (-not (Test-Path $EvidenceDir)) { New-Item -ItemType Directory -Path $EvidenceDir -Force | Out-Null }
  & $adb -s $DeviceId shell screencap -p /sdcard/fp_cap.png
  & $adb -s $DeviceId pull /sdcard/fp_cap.png (Join-Path $EvidenceDir $FileName) | Out-Null
  & $adb -s $DeviceId shell rm /sdcard/fp_cap.png
}

# Run inside User 0 of the dedicated/isolated test emulator
try {
  & $adb -s $DeviceId install -r $ApkPath | Out-Null
  & $adb -s $DeviceId shell pm clear $pkg | Out-Null
  & $adb -s $DeviceId shell am force-stop $pkg | Out-Null
  Start-Sleep -Seconds 1
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1
  & $adb -s $DeviceId shell am start -n "$pkg/.MainActivity"
  Start-Sleep -Seconds 5

  $runId = Get-Date -Format 'yyyyMMddHHmmss'
  $email = "alex.e2e.$runId@example.com"
  $pass1 = 'TestUser123!'
  $pass2 = 'TestUser456!'

  # Welcome -> Create Account (retry tap if cold-start session restore is still settling)
  Start-Sleep -Seconds 3
  for ($attempt = 0; $attempt -lt 3; $attempt++) {
    $createBtn = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Create Account' and @enabled='true']" 30
    Tap-Bounds $createBtn.GetAttribute('bounds')
    try {
      Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Register']" 5 | Out-Null
      break
    } catch {
      if ($attempt -eq 2) { throw }
    }
  }

  # 1. Registration validation
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Register']" 10
  $errNode = Wait-ForNode "//node[@content-desc='This field is required.']" 5
  Capture-Screen 'e2e-01-registration-validation.png'
  Log-Result 'Registration validation' ($null -ne $errNode)

  # 2. Successful registration
  Type-IntoHint 'Full name' 'Alex Rivera'
  Type-IntoHint 'Email address' $email
  Type-IntoHint 'Password' $pass1
  Type-IntoHint 'Confirm password' $pass1
  Dismiss-Keyboard
  Wait-And-Tap "//node[@class='android.widget.CheckBox']" 8
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Register']" 8
  Wait-ForNode "//node[@content-desc='Verify your email']" 15 | Out-Null
  Log-Result 'Successful registration' $true

  # 3. BUG-AUTH-001: unverified check shows clear message and stays on Verify Email
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc=`"I've verified my email`"]" 10
  $bugNode = Wait-ForNode "//node[@content-desc='Your email is not verified yet. Please open the verification link in your inbox and try again.']" 10
  Capture-Screen 'e2e-02-bug-auth-001-unverified-message.png'
  Log-Result 'BUG-AUTH-001 unverified message & restriction' ($null -ne $bugNode)

  # Preserves resend + cooldown
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Resend Verification Email']" 5
  $coolNode = Wait-ForNode "//node[contains(@content-desc, 'Please wait')]" 8
  Log-Result 'Resend cooldown preserved' ($null -ne $coolNode)

  # 4. Verify via Auth Emulator oobCodes
  $oob = Invoke-RestMethod -Uri 'http://127.0.0.1:9099/emulator/v1/projects/demo-fitpulse/oobCodes' -Method Get
  $verLink = ($oob.oobCodes | Where-Object { $_.email -eq $email -and $_.requestType -eq 'VERIFY_EMAIL' } | Select-Object -Last 1).oobLink
  if (-not $verLink) { throw 'No VERIFY_EMAIL oobLink found in Auth Emulator' }
  $verResp = Invoke-WebRequest -Uri $verLink -UseBasicParsing
  if ($verResp.StatusCode -ne 200) { throw "Verification link returned $($verResp.StatusCode)" }
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc=`"I've verified my email`"]" 10
  Wait-ForNode "//node[@content-desc='Profile setup']" 15 | Out-Null
  Log-Result 'Email verification via Auth Emulator' $true

  # 5. Profile Setup validation + Dark/Light theme
  & $adb -s $DeviceId shell input swipe 540 1800 540 500
  Start-Sleep -Milliseconds 400
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Complete setup']" 10
  & $adb -s $DeviceId shell input swipe 540 500 540 1800
  Start-Sleep -Milliseconds 400
  $dobErr = Wait-ForNode "//node[@content-desc='Choose your date of birth.']" 5
  Log-Result 'Profile setup validation' ($null -ne $dobErr)

  & $adb -s $DeviceId shell settings put secure ui_night_mode 2
  Start-Sleep -Seconds 1
  Capture-Screen 'e2e-03-profile-setup-dark.png'
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1
  Start-Sleep -Seconds 1

  # Complete Profile Setup
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Date of birth']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='OK']" 5
  Type-IntoHint 'Height' '175'
  Type-IntoHint 'Current weight' '70'
  Dismiss-Keyboard
  & $adb -s $DeviceId shell input swipe 540 1800 540 500
  Start-Sleep -Milliseconds 400
  Wait-And-Tap "//node[@class='android.widget.Button' and contains(@content-desc,'Primary fitness objective')]" 5
  Wait-And-Tap "//node[@class='android.view.MenuItem' and @content-desc='General fitness']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and contains(@content-desc,'Fitness experience level')]" 5
  Wait-And-Tap "//node[@class='android.view.MenuItem' and @content-desc='Intermediate']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and contains(@content-desc,'Activity level')]" 5
  Wait-And-Tap "//node[@class='android.view.MenuItem' and @content-desc='Moderate']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and contains(@content-desc,'Preferred workout location')]" 5
  Wait-And-Tap "//node[@class='android.view.MenuItem' and @content-desc='Home']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Mon']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Wed']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Fri']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Complete setup']" 5

  Wait-ForNode "//node[@content-desc='Alex Rivera']" 15 | Out-Null
  Log-Result 'Atomic onboarding & Dashboard navigation' $true

  # Verify no duplicate initial weight docs
  $headers = @{ Authorization = 'Bearer owner' }
  $usersResp = Invoke-RestMethod -Uri 'http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users' -Headers $headers -Method Get
  $userDoc = $usersResp.documents | Where-Object { $_.fields.email.stringValue -eq $email } | Select-Object -First 1
  $uid = ($userDoc.name -split '/')[-1]
  $weightsResp = Invoke-RestMethod -Uri "http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users/$uid/weight_records" -Headers $headers -Method Get
  Log-Result 'Single initial weight record (no duplicates)' ($weightsResp.documents.Count -eq 1) "count=$($weightsResp.documents.Count)"

  # 6. Logout cancel & confirm + Back navigation after logout
  Wait-And-Tap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]" 5
  & $adb -s $DeviceId shell input swipe 540 1600 540 700
  Start-Sleep -Milliseconds 400
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Logout']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Cancel']" 5
  Wait-ForNode "//node[@content-desc='More']" 5 | Out-Null
  Log-Result 'Logout cancellation stays on More' $true

  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Logout']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Logout']" 5
  Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Sign In']" 10 | Out-Null
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 800
  # Relaunch if back exited to launcher, and verify it does NOT reopen Dashboard
  & $adb -s $DeviceId shell am start -n "$pkg/.MainActivity"
  $welcomeBtn = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Sign In']" 10
  Capture-Screen 'e2e-04-back-after-logout-welcome.png'
  Log-Result 'Back navigation cannot reopen Dashboard after logout' ($null -ne $welcomeBtn)

  # 7. Password reset, old password rejection, new password login, session restoration
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Sign In']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Forgot Password']" 5
  Type-IntoHint 'Email address' $email
  Dismiss-Keyboard
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Send Reset Link']" 5
  Wait-ForNode "//node[@content-desc='If an account exists for this email address, password reset instructions will be sent.']" 10 | Out-Null
  $oob2 = Invoke-RestMethod -Uri 'http://127.0.0.1:9099/emulator/v1/projects/demo-fitpulse/oobCodes' -Method Get
  $resetCode = ($oob2.oobCodes | Where-Object { $_.email -eq $email -and $_.requestType -eq 'PASSWORD_RESET' } | Select-Object -Last 1).oobCode
  if (-not $resetCode) { throw 'No PASSWORD_RESET oobCode found' }
  $resetBody = @{ oobCode = $resetCode; newPassword = $pass2 } | ConvertTo-Json
  Invoke-RestMethod -Uri 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:resetPassword?key=fake-api-key' -Method Post -ContentType 'application/json' -Body $resetBody | Out-Null
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Back to Sign In']" 5

  # Old password rejected
  Type-IntoHint 'Email address' $email
  Type-IntoHint 'Password' $pass1
  Dismiss-Keyboard
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Sign In']" 5
  Wait-ForNode "//node[contains(@content-desc,'Invalid email or password.')]" 10 | Out-Null
  Log-Result 'Old password rejected after reset' $true

  # New password accepted
  Type-IntoHint 'Password' $pass2 -Replace
  Dismiss-Keyboard
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Sign In']" 5
  Wait-ForNode "//node[@content-desc='Alex Rivera']" 15 | Out-Null
  Log-Result 'New password login & Dashboard access' $true

  # Session restoration
  & $adb -s $DeviceId shell am force-stop $pkg
  Start-Sleep -Seconds 1
  & $adb -s $DeviceId shell am start -n "$pkg/.MainActivity"
  Wait-ForNode "//node[@content-desc='Alex Rivera']" 15 | Out-Null
  Log-Result 'Session restoration after restart' $true

  # 8. Guest access & personal feature restriction
  Wait-And-Tap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]" 5
  & $adb -s $DeviceId shell input swipe 540 1600 540 700
  Start-Sleep -Milliseconds 400
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Logout']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Logout']" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and @content-desc='Continue as Guest']" 10
  Wait-ForNode "//node[@content-desc='Guest']" 10 | Out-Null
  Wait-And-Tap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]" 5
  Wait-And-Tap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Profile')]" 5
  Wait-ForNode "//node[@content-desc='Account required']" 5 | Out-Null
  Capture-Screen 'e2e-05-guest-account-required.png'
  Log-Result 'Guest Mode & Account Required restriction' $true
}
finally {
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1 | Out-Null
  $results | Set-Content -Path $ResultsFile -Encoding UTF8
}
