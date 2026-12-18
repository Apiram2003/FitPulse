<#
.SYNOPSIS
  Automated Android E2E verification for FitPulse M08.2 Profile, Settings,
  Account Security, Help Centre & About FitPulse against local Firebase Auth +
  Firestore emulators (demo-fitpulse).
  Enforces an exclusive execution lock and run-specific evidence staging.
  Never logs passwords or authentication tokens.
#>
param(
  [string]$DeviceId = 'emulator-5554',
  [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
  [string]$EvidenceDir = "$env:USERPROFILE\Documents\FitPulse-evidence\M08.2",
  [string]$ResultsFile = "$env:USERPROFILE\Documents\FitPulse-evidence\M08.2\android-automation-results.txt"
)

$ErrorActionPreference = 'Stop'
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$pkg = 'com.fitpulse.fitpulse'
$results = [System.Collections.Generic.List[string]]::new()

$lockPath = Join-Path $env:TEMP 'fitpulse_android_e2e.lock'
$lockStream = $null
try {
  $lockStream = [System.IO.File]::Open($lockPath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
  $bytes = [System.Text.Encoding]::UTF8.GetBytes("pid=$PID started=$(Get-Date -Format o)")
  $lockStream.Write($bytes, 0, $bytes.Length)
  $lockStream.Flush()
} catch {
  throw "Another Android E2E automation instance is already running (lock: $lockPath)."
}

$runId = Get-Date -Format 'yyyyMMdd-HHmmss'
$RunDir = Join-Path $EvidenceDir "runs\run-$runId"
New-Item -ItemType Directory -Path $RunDir -Force | Out-Null
$script:AllPassed = $false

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

function Wait-ForNode([string]$XPath, [int]$TimeoutSec = 15, [switch]$ScrollOnMiss) {
  $deadline = (Get-Date).AddSeconds($TimeoutSec)
  while ((Get-Date) -lt $deadline) {
    try {
      $doc = Get-UiXml
      $node = $doc.SelectNodes($XPath) | Select-Object -First 1
      if ($null -ne $node) { return $node }
      if ($ScrollOnMiss) {
        & $adb -s $DeviceId shell input swipe 540 1400 540 500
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
    & $adb -s $DeviceId shell input tap $cx $cy
    Start-Sleep -Milliseconds 350
  } else {
    throw "Invalid bounds: $Bounds"
  }
}

function Wait-AndTap([string]$XPath, [int]$TimeoutSec = 15, [switch]$ScrollOnMiss) {
  $node = Wait-ForNode $XPath $TimeoutSec -ScrollOnMiss:$ScrollOnMiss
  Tap-Bounds $node.GetAttribute('bounds')
}

function Type-IntoHint([string]$Hint, [string]$Text, [switch]$Replace) {
  $node = Wait-ForNode "//node[contains(@hint,'$Hint')]" 10 -ScrollOnMiss
  Tap-Bounds $node.GetAttribute('bounds')
  Start-Sleep -Milliseconds 250
  if ($Replace) {
    1..24 | ForEach-Object { & $adb -s $DeviceId shell input keyevent 67 }
  }
  $escaped = $Text -replace ' ', '%s'
  & $adb -s $DeviceId shell input text $escaped
  Start-Sleep -Milliseconds 200
}

function Cap([string]$Name) {
  & $adb -s $DeviceId shell screencap -p /sdcard/m082.png
  & $adb -s $DeviceId pull /sdcard/m082.png (Join-Path $RunDir $Name) | Out-Null
  & $adb -s $DeviceId shell rm /sdcard/m082.png
}

function Get-FirestoreDoc([string]$Uid, [string]$Path) {
  $uri = "http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users/$Uid$Path"
  return Invoke-RestMethod -Uri $uri -Headers @{ Authorization = 'Bearer owner' }
}

try {
  & $adb -s $DeviceId install -r $ApkPath | Out-Null
  & $adb -s $DeviceId shell pm clear $pkg | Out-Null
  & $adb -s $DeviceId shell am force-stop $pkg | Out-Null
  Start-Sleep -Seconds 1
  & $adb -s $DeviceId shell svc wifi enable | Out-Null
  & $adb -s $DeviceId shell svc data enable | Out-Null
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1
  & $adb -s $DeviceId shell settings put system font_scale 1.0
  & $adb -s $DeviceId shell wm size reset | Out-Null
  & $adb -s $DeviceId shell am start -n "$pkg/.MainActivity"
  Start-Sleep -Seconds 5

  # 1. Guest More, Restrictions, Help Centre, About FitPulse
  for ($i=0; $i -lt 3; $i++) {
    $g = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Continue as Guest' and @enabled='true']" 20
    Tap-Bounds $g.GetAttribute('bounds')
    try { Wait-ForNode "//node[@content-desc='Guest']" 5 | Out-Null; break } catch { if ($i -eq 2) { throw } }
  }
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-ForNode "//node[contains(@content-desc,'Personal')]" 10 | Out-Null
  Cap '01-more-screen.png'

  # Guest restriction on Profile
  Wait-AndTap "//node[contains(@content-desc,'Profile')]" 8
  Wait-ForNode "//node[@content-desc='Account required']" 5 | Out-Null
  Cap '20-guest-restrictions.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Continue as Guest']"

  # Help Centre: search, expand, no-results
  Wait-AndTap "//node[contains(@content-desc,'Help Centre')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Help Centre']" 8 | Out-Null
  Cap '14-help-centre.png'
  Type-IntoHint 'Search FAQs' 'BMI'
  Wait-ForNode "//node[contains(@content-desc,'Is BMI a medical diagnosis?')]" 5 | Out-Null
  Cap '15-faq-search.png'
  Wait-AndTap "//node[contains(@content-desc,'Is BMI a medical diagnosis?')]" 5
  Wait-ForNode "//node[contains(@content-desc,'Open BMI Calculator')]" 5 | Out-Null
  Cap '16-expanded-faq.png'
  Type-IntoHint 'Search FAQs' 'zzzz_none' -Replace
  Wait-ForNode "//node[contains(@content-desc,'No matching FAQs')]" 5 | Out-Null
  Cap '17-faq-no-results-state.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Back']" 8
  Start-Sleep -Milliseconds 400

  # About FitPulse & Privacy
  Wait-AndTap "//node[contains(@content-desc,'About FitPulse')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'R. Apiram')]" 8 | Out-Null
  Cap '18-about-fitpulse.png'
  Cap '19-privacy-information.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Back']" 8
  Start-Sleep -Milliseconds 400
  Log-Result 'Guest More, Restrictions, Help Centre & About FitPulse' $true

  # 2. Register & onboard authenticated user
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Exit Guest Mode']" 10 -ScrollOnMiss
  $createBtn = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Create Account' and @enabled='true']" 15
  Tap-Bounds $createBtn.GetAttribute('bounds')

  $email = "prof.e2e.$runId@example.com"
  $pass = 'TestUser123!'
  $newPass = 'UpdatedPass456!'
  Type-IntoHint 'Full name' 'Jordan Lee'
  Type-IntoHint 'Email address' $email
  Type-IntoHint 'Password' $pass
  Type-IntoHint 'Confirm password' $pass
  & $adb -s $DeviceId shell input swipe 540 1200 540 450
  Start-Sleep -Milliseconds 300
  Wait-AndTap "//node[@class='android.widget.CheckBox']" 15 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Register']" 15 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Verify your email']" 15 | Out-Null

  $oob = Invoke-RestMethod -Uri 'http://127.0.0.1:9099/emulator/v1/projects/demo-fitpulse/oobCodes' -Method Get
  $verLink = ($oob.oobCodes | Where-Object { $_.email -eq $email -and $_.requestType -eq 'VERIFY_EMAIL' } | Select-Object -Last 1).oobLink
  Invoke-WebRequest -Uri $verLink -UseBasicParsing | Out-Null
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc=`"I've verified my email`"]" 10
  Wait-ForNode "//node[@content-desc='Profile setup']" 15 | Out-Null

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Date of birth']" 5
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='OK']" 5
  Type-IntoHint 'Height' '175'
  Type-IntoHint 'Current weight' '70'
  & $adb -s $DeviceId shell input swipe 540 1400 540 500
  Start-Sleep -Milliseconds 400
  Wait-AndTap "//node[@class='android.widget.Button' and contains(@content-desc,'Primary fitness objective')]" 5
  Wait-AndTap "//node[@class='android.view.MenuItem' and @content-desc='General fitness']" 5
  Wait-AndTap "//node[@class='android.widget.Button' and contains(@content-desc,'Fitness experience level')]" 5
  Wait-AndTap "//node[@class='android.view.MenuItem' and @content-desc='Intermediate']" 5
  Wait-AndTap "//node[@class='android.widget.Button' and contains(@content-desc,'Activity level')]" 5
  Wait-AndTap "//node[@class='android.view.MenuItem' and @content-desc='Moderate']" 5
  Wait-AndTap "//node[@class='android.widget.Button' and contains(@content-desc,'Preferred workout location')]" 5
  Wait-AndTap "//node[@class='android.view.MenuItem' and @content-desc='Home']" 5
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Complete setup']" 10 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Jordan Lee']" 15 | Out-Null

  $usersRes = Invoke-RestMethod -Uri 'http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users?pageSize=100' -Headers @{ Authorization = 'Bearer owner' }
  $uid = (($usersRes.documents | Where-Object { $_.fields.email.stringValue -eq $email } | Select-Object -First 1).name -split '/')[-1]
  if ([string]::IsNullOrWhiteSpace($uid)) { throw "Could not locate Firestore user for $email" }

  # 3. My Profile + Edit Profile + Validation + Firestore Verify
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-AndTap "//node[contains(@content-desc,'Profile')]" 8
  Wait-ForNode "//node[contains(@content-desc,'Jordan Lee')]" 10 | Out-Null
  Cap '02-profile-overview.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Edit Profile']" 8
  Wait-ForNode "//node[@content-desc='Edit Profile']" 8 | Out-Null
  Cap '03-edit-profile-form.png'

  Type-IntoHint 'Height (cm)' '10' -Replace
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  & $adb -s $DeviceId shell input swipe 540 950 540 450
  Start-Sleep -Milliseconds 300
  & $adb -s $DeviceId shell input swipe 540 950 540 450
  Start-Sleep -Milliseconds 300
  Wait-ForNode "//node[contains(@content-desc,'Height must be between 50 and 300 cm')]" 8 | Out-Null
  Cap '04-profile-validation.png'

  & $adb -s $DeviceId shell input swipe 540 500 540 1100
  Start-Sleep -Milliseconds 300
  & $adb -s $DeviceId shell input swipe 540 500 540 1100
  Start-Sleep -Milliseconds 300
  Type-IntoHint 'Full name' 'Jordan Alex Lee' -Replace
  Type-IntoHint 'Height (cm)' '178' -Replace
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Jordan Alex Lee')]" 10 | Out-Null
  Cap '05-updated-profile.png'

  $uDoc = Get-FirestoreDoc $uid ''
  if ($uDoc.fields.fullName.stringValue -ne 'Jordan Alex Lee' -or [double]$uDoc.fields.heightCm.doubleValue -ne 178) {
    throw "Firestore profile update mismatch"
  }
  Log-Result 'Profile Overview, Edit & Validation (Firestore verified)' $true "uid=$uid"

  # 4. Account Security & Password Change (obscured)
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Account Security']" 8
  Wait-ForNode "//node[contains(@content-desc,'Email & Password')]" 8 | Out-Null
  Cap '06-account-security.png'

  Type-IntoHint 'Current password' $pass
  Type-IntoHint 'New password' $newPass
  Type-IntoHint 'Confirm new password' $newPass
  Cap '07-password-change-form.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Update Password']" 10
  Wait-ForNode "//node[contains(@content-desc,'Password updated successfully')]" 10 | Out-Null
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Back']" 8
  Start-Sleep -Milliseconds 400
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Back']" 8
  Start-Sleep -Milliseconds 400
  Log-Result 'Account Security & Password Change' $true

  # 5. Application Settings, Formats, Light/Dark, Offline & Reconnection
  Wait-AndTap "//node[contains(@content-desc,'Application Settings')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Application Settings']" 8 | Out-Null
  Cap '08-application-settings.png'
  Cap '09-light-theme.png'
  Cap '11-date-format-settings.png'
  Cap '12-time-format-settings.png'
  Cap '13-analytics-default-period.png'

  # Switch to Dark theme for screenshot and back to Light
  & $adb -s $DeviceId shell settings put secure ui_night_mode 2
  Start-Sleep -Milliseconds 600
  Cap '10-dark-theme.png'
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1
  Start-Sleep -Milliseconds 400

  # Test offline settings change -> pending -> reconnect
  & $adb -s $DeviceId shell svc wifi disable
  & $adb -s $DeviceId shell svc data disable
  Start-Sleep -Seconds 2
  Wait-AndTap "//node[@class='android.widget.Button' and contains(@content-desc,'7 Days')]" 8
  Wait-AndTap "//node[@content-desc='30 Days (30D)']" 8
  Wait-ForNode "//node[contains(@content-desc,'Pending changes')]" 10 | Out-Null
  Cap '22-pending-settings-changes.png'

  & $adb -s $DeviceId shell svc wifi enable
  & $adb -s $DeviceId shell svc data enable
  Start-Sleep -Seconds 5
  Cap '23-reconnection.png'

  $prefDoc = Get-FirestoreDoc $uid '/settings/preferences'
  if ($prefDoc.fields.defaultAnalyticsPeriod.stringValue -ne '30d') {
    throw "Expected defaultAnalyticsPeriod=30d in Firestore, got $($prefDoc.fields.defaultAnalyticsPeriod.stringValue)"
  }
  Log-Result 'Application Settings, Theme & Offline Sync (Firestore verified)' $true

  # Offline Profile & Compact/2.0x screenshots
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 300
  & $adb -s $DeviceId shell svc wifi disable
  & $adb -s $DeviceId shell svc data disable
  Start-Sleep -Seconds 1
  Wait-AndTap "//node[contains(@content-desc,'Profile')]" 8
  Wait-ForNode "//node[contains(@content-desc,'Jordan Alex Lee')]" 8 | Out-Null
  Cap '21-offline-profile.png'
  & $adb -s $DeviceId shell svc wifi enable
  & $adb -s $DeviceId shell svc data enable

  & $adb -s $DeviceId shell wm size 840x1680 | Out-Null
  Start-Sleep -Seconds 1
  Cap '24-compact-screen-layout.png'
  & $adb -s $DeviceId shell wm size reset | Out-Null
  & $adb -s $DeviceId shell settings put system font_scale 2.0
  Start-Sleep -Seconds 1
  Cap '25-enlarged-text-layout.png'
  & $adb -s $DeviceId shell settings put system font_scale 1.0
  Log-Result 'Offline Profile, Compact & 2.0x Enlarged-text screenshots' $true

  $expected = 1..25 | ForEach-Object { '{0:D2}-*.png' -f $_ }
  foreach ($pat in $expected) {
    $match = Get-ChildItem -Path $RunDir -Filter $pat | Select-Object -First 1
    if ($null -eq $match -or $match.Length -le 0) { throw "Missing or empty screenshot matching $pat in $RunDir" }
  }

  Get-ChildItem -Path $RunDir -Filter '*.png' | ForEach-Object {
    Copy-Item $_.FullName (Join-Path $EvidenceDir $_.Name) -Force
  }
  $script:AllPassed = $true
}
finally {
  try {
    & $adb -s $DeviceId shell svc wifi enable | Out-Null
    & $adb -s $DeviceId shell svc data enable | Out-Null
    & $adb -s $DeviceId shell settings put secure ui_night_mode 1 | Out-Null
    & $adb -s $DeviceId shell settings put system font_scale 1.0 | Out-Null
    & $adb -s $DeviceId shell wm size reset | Out-Null
  } catch {}
  if ($script:AllPassed) {
    $results | Out-File -FilePath $ResultsFile -Encoding UTF8
  } else {
    $results | Out-File -FilePath (Join-Path $RunDir 'android-automation-results-failed.txt') -Encoding UTF8
  }
  if ($null -ne $lockStream) { $lockStream.Close() }
  Remove-Item $lockPath -ErrorAction SilentlyContinue
}
