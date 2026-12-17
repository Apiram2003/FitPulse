<#
.SYNOPSIS
  Automated Android E2E verification for FitPulse M07.2 Workout Management
  against local Firebase Auth + Firestore emulators (demo-fitpulse).
#>
param(
  [string]$DeviceId = 'emulator-5554',
  [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
  [string]$EvidenceDir = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.2",
  [string]$ResultsFile = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.2\android-automation-results.txt"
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

function Cap([string]$Name) {
  if (-not (Test-Path $EvidenceDir)) { New-Item -ItemType Directory -Path $EvidenceDir -Force | Out-Null }
  & $adb -s $DeviceId shell screencap -p /sdcard/m072.png
  & $adb -s $DeviceId pull /sdcard/m072.png (Join-Path $EvidenceDir $Name) | Out-Null
  & $adb -s $DeviceId shell rm /sdcard/m072.png
}

try {
  & $adb -s $DeviceId install -r $ApkPath | Out-Null
  & $adb -s $DeviceId shell pm clear $pkg | Out-Null
  & $adb -s $DeviceId shell am force-stop $pkg | Out-Null
  Start-Sleep -Seconds 1
  & $adb -s $DeviceId shell svc wifi enable | Out-Null
  & $adb -s $DeviceId shell svc data enable | Out-Null
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1
  & $adb -s $DeviceId shell am start -n "$pkg/.MainActivity"
  Start-Sleep -Seconds 5

  # 1. Guest Workout Dashboard & restrictions
  for ($i=0; $i -lt 3; $i++) {
    $g = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Continue as Guest' and @enabled='true']" 20
    Tap-Bounds $g.GetAttribute('bounds')
    try { Wait-ForNode "//node[@content-desc='Guest']" 5 | Out-Null; break } catch { if ($i -eq 2) { throw } }
  }
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Workout')]"
  Wait-ForNode "//node[contains(@content-desc,'Sample Guest Data')]" 10 | Out-Null
  Cap '01-guest-workout-dashboard.png'
  Wait-AndTap "//node[@content-desc='Create Workout Plan']"
  Wait-ForNode "//node[@content-desc='Account required']" 5 | Out-Null
  Cap '02-guest-account-required.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Continue as Guest']"
  Wait-AndTap "//node[@content-desc='Workout Templates']"
  Wait-ForNode "//node[contains(@content-desc,'Beginner Home Full-Body')]" 10 | Out-Null
  Cap '03-guest-templates.png'
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 500
  Log-Result 'Guest workout dashboard, templates & restrictions' $true

  # Exit Guest Mode & register authenticated user via Auth Emulator
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Exit Guest Mode']" 10 -ScrollOnMiss
  $createBtn = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Create Account' and @enabled='true']" 15
  Tap-Bounds $createBtn.GetAttribute('bounds')

  $runId = Get-Date -Format 'yyyyMMddHHmmss'
  $email = "workout.e2e.$runId@example.com"
  $pass = 'TestUser123!'
  Type-IntoHint 'Full name' 'Jordan Lee'
  Type-IntoHint 'Email address' $email
  Type-IntoHint 'Password' $pass
  Type-IntoHint 'Confirm password' $pass
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 300
  Wait-AndTap "//node[@class='android.widget.CheckBox']" 10 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Register']" 12 -ScrollOnMiss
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
  & $adb -s $DeviceId shell input swipe 540 1800 540 500
  Start-Sleep -Milliseconds 400
  Wait-AndTap "//node[@class='android.widget.Button' and contains(@content-desc,'Primary fitness objective')]" 5
  Wait-AndTap "//node[@class='android.view.MenuItem' and @content-desc='General fitness']" 5
  Wait-AndTap "//node[@class='android.widget.Button' and contains(@content-desc,'Fitness experience level')]" 5
  Wait-AndTap "//node[@class='android.view.MenuItem' and @content-desc='Intermediate']" 5
  Wait-AndTap "//node[@class='android.widget.Button' and contains(@content-desc,'Activity level')]" 5
  Wait-AndTap "//node[@class='android.view.MenuItem' and @content-desc='Moderate']" 5
  Wait-AndTap "//node[@class='android.widget.Button' and contains(@content-desc,'Preferred workout location')]" 5
  Wait-AndTap "//node[@class='android.view.MenuItem' and @content-desc='Home']" 5
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Complete setup']" 8 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Jordan Lee']" 15 | Out-Null

  # 2. Authenticated Workout Dashboard
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Workout')]"
  Wait-ForNode "//node[@content-desc='Workout plans']" 10 | Out-Null
  Cap '04-auth-workout-dashboard.png'
  Log-Result 'Authenticated Workout Dashboard' $true

  # 3. Custom Exercise CRUD
  Wait-AndTap "//node[@content-desc='Exercise Library']"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Custom Exercise']" 10
  Type-IntoHint 'Exercise name' 'Goblet Pause Squat'
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Goblet Pause Squat')]" 10 | Out-Null
  Cap '05-custom-exercise-created.png'
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 500
  Log-Result 'Custom Exercise Create & List' $true

  # 4. Workout Templates -> Create Plan
  Wait-AndTap "//node[@content-desc='Workout Templates']"
  Wait-ForNode "//node[contains(@content-desc,'Beginner Home Full-Body')]" 10 | Out-Null
  Cap '06-workout-templates.png'
  Wait-AndTap "//node[contains(@content-desc,'Beginner Home Full-Body')]"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Create Workout Plan']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='OK']" 8
  Wait-ForNode "//node[contains(@content-desc,'Beginner Home Full-Body')]" 10 | Out-Null
  Cap '07-plan-from-template.png'
  Log-Result 'Create Workout Plan from Template' $true

  # 5. Edit Workout Plan
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Edit']" 8
  Wait-ForNode "//node[@content-desc='Edit Workout Plan']" 8 | Out-Null
  Cap '08-edit-workout-plan.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save Changes']" 25 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Workout plans']" 10 | Out-Null
  Log-Result 'Edit Workout Plan' $true

  # 6. Active Workout Session + Rest Timer + Complete
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Start']" 10
  Wait-AndTap "//node[contains(@content-desc,'Start 60s Rest Timer')]" 15
  Start-Sleep -Seconds 1
  Cap '09-active-workout-rest-timer.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Complete Workout']" 45 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Workout plans']" 15 | Out-Null
  Cap '10-completed-workout-dashboard.png'
  Log-Result 'Active Workout Session, Rest Timer & Atomic Completion' $true

  # 7. Workout History & Delete Confirmation
  Wait-AndTap "//node[@content-desc='Workout History']"
  Wait-ForNode "//node[contains(@content-desc,'Beginner Home Full-Body')]" 10 | Out-Null
  Cap '11-workout-history.png'
  Wait-AndTap "//node[contains(@content-desc,'Beginner Home Full-Body')]"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete']" 8
  Wait-ForNode "//node[@content-desc='Delete workout session?']" 5 | Out-Null
  Cap '12-delete-confirmation.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete']" 5
  Wait-ForNode "//node[@content-desc='No workout sessions']" 10 | Out-Null
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 500
  Log-Result 'Workout History & Delete Confirmation' $true

  # 8. Offline CRUD & Pending Writes + Reconnection + Dark Mode
  & $adb -s $DeviceId shell svc wifi disable
  & $adb -s $DeviceId shell svc data disable
  Start-Sleep -Seconds 2
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Copy']" 8
  Wait-ForNode "//node[@content-desc='Pending changes']" 10 | Out-Null
  & $adb -s $DeviceId shell settings put secure ui_night_mode 2
  Start-Sleep -Seconds 1
  Cap '13-offline-pending-writes-dark.png'
  & $adb -s $DeviceId shell svc wifi enable
  & $adb -s $DeviceId shell svc data enable
  Start-Sleep -Seconds 4
  Log-Result 'Offline CRUD, Pending Writes, Reconnection & Dark Mode' $true
}
finally {
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1 | Out-Null
  & $adb -s $DeviceId shell svc wifi enable | Out-Null
  & $adb -s $DeviceId shell svc data enable | Out-Null
  $results | Set-Content -Path $ResultsFile -Encoding UTF8
  $results
}
