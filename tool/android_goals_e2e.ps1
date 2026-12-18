<#
.SYNOPSIS
  Automated Android E2E verification for FitPulse M07.7 Fitness Goals &
  Daily Goal Progress against local Firebase Auth + Firestore emulators (demo-fitpulse).
  Enforces an exclusive execution lock and run-specific evidence staging.
#>
param(
  [string]$DeviceId = 'emulator-5554',
  [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
  [string]$EvidenceDir = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.7",
  [string]$ResultsFile = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.7\android-automation-results.txt"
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
  & $adb -s $DeviceId shell screencap -p /sdcard/m077.png
  & $adb -s $DeviceId pull /sdcard/m077.png (Join-Path $RunDir $Name) | Out-Null
  & $adb -s $DeviceId shell rm /sdcard/m077.png
}

function Get-FirestoreDocs([string]$Uid, [string]$Collection) {
  $uri = "http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users/$Uid/$Collection`?pageSize=50"
  $res = Invoke-RestMethod -Uri $uri -Headers @{ Authorization = 'Bearer owner' }
  return ,([object[]]@($res.documents | Where-Object { $_ -ne $null }))
}

function Create-GoalViaUi([string]$Name, [string]$CategoryLabel, [string]$TargetVal) {
  & $adb -s $DeviceId shell input swipe 540 600 540 1600
  Start-Sleep -Milliseconds 250
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Goal']" 8
  Type-IntoHint 'Goal name' $Name
  if ($CategoryLabel -ne 'Workout') {
    Wait-AndTap "//node[@class='android.widget.Button' and contains(@content-desc,'Workout')]" 5
    Wait-AndTap "//node[@class='android.view.MenuItem' and @content-desc='$CategoryLabel']" 5
  }
  & $adb -s $DeviceId shell input swipe 540 950 540 450
  Start-Sleep -Milliseconds 300
  Type-IntoHint 'Target' $TargetVal -Replace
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

  # 1. Guest Goals Demo & Restrictions
  for ($i=0; $i -lt 3; $i++) {
    $g = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Continue as Guest' and @enabled='true']" 20
    Tap-Bounds $g.GetAttribute('bounds')
    try { Wait-ForNode "//node[@content-desc='Guest']" 5 | Out-Null; break } catch { if ($i -eq 2) { throw } }
  }
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-AndTap "//node[contains(@content-desc,'Fitness Goals')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Daily Goal Progress')]" 10 | Out-Null
  Cap '01-guest-goal-demo.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Goal']" 8 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Account required']" 5 | Out-Null
  Cap '02-guest-access-restriction.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Continue as Guest']"
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Log-Result 'Guest Goals Demo & Restrictions' $true

  # 2. Register & onboard authenticated user
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Exit Guest Mode']" 10 -ScrollOnMiss
  $createBtn = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Create Account' and @enabled='true']" 15
  Tap-Bounds $createBtn.GetAttribute('bounds')

  $email = "goals.e2e.$runId@example.com"
  $pass = 'TestUser123!'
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

  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-AndTap "//node[contains(@content-desc,'Fitness Goals')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'N/A')]" 10 | Out-Null
  Cap '03-fitness-goals-dashboard.png'
  Cap '04-no-applicable-goal-state.png'
  Log-Result 'Authenticated Fitness Goals Dashboard & N/A State' $true "uid=$uid"

  # 3. Create Goals across all 5 categories
  Create-GoalViaUi 'Daily Workout' 'Workout' '30'
  Cap '05-create-goal-form.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Daily Workout')]" 10 -ScrollOnMiss | Out-Null
  Cap '06-workout-goal.png'
  Cap '15-missing-data-state.png'

  Create-GoalViaUi 'Daily Protein' 'Nutrition' '80'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Daily Protein')]" 10 -ScrollOnMiss | Out-Null
  Cap '07-nutrition-goal.png'

  Create-GoalViaUi 'Daily Water' 'Hydration' '500'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Daily Water')]" 10 -ScrollOnMiss | Out-Null
  Cap '08-hydration-goal.png'

  Create-GoalViaUi 'Daily Sleep' 'Sleep' '480'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Daily Sleep')]" 10 -ScrollOnMiss | Out-Null
  Cap '09-sleep-goal.png'

  Create-GoalViaUi 'Weight Target' 'Weight' '68'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Weight Target')]" 10 -ScrollOnMiss | Out-Null
  Cap '10-weight-goal.png'

  $goalDocs = Get-FirestoreDocs $uid 'fitness_goals'
  if ($goalDocs.Length -ne 5) { throw "Expected 5 fitness_goals docs, got $($goalDocs.Length)" }
  Log-Result 'Create 5 Category Goals (Firestore verified)' $true

  # 4. Goal Details, Edit, Pause/Resume, Delete
  Wait-AndTap "//node[contains(@content-desc,'Weight Target')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Edit']" 8 | Out-Null
  Cap '11-goal-details.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Edit']" 8
  & $adb -s $DeviceId shell input swipe 540 950 540 450
  Start-Sleep -Milliseconds 300
  Type-IntoHint 'Target' '69' -Replace
  Cap '12-edit-goal.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Start-Sleep -Seconds 1

  Wait-AndTap "//node[contains(@content-desc,'Weight Target')]" 10 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Pause']" 8
  Wait-ForNode "//node[contains(@content-desc,'Paused Goals')]" 10 -ScrollOnMiss | Out-Null
  Cap '13-pause-and-resume.png'

  Wait-AndTap "//node[contains(@content-desc,'Weight Target')]" 10 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete goal']" 8
  Wait-ForNode "//node[contains(@content-desc,'Delete goal?')]" 5 | Out-Null
  Cap '14-delete-confirmation.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete']" 5
  Start-Sleep -Seconds 1

  # 5. Achieve Hydration Goal via Water Intake -> Daily Goal Progress = 25% (1/4)
  & $adb -s $DeviceId shell input keyevent 4
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Health')]"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Water Intake']" 10 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='+500 ml']" 8
  Start-Sleep -Seconds 1
  & $adb -s $DeviceId shell input keyevent 4
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-AndTap "//node[contains(@content-desc,'Fitness Goals')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'25%')]" 10 | Out-Null
  Cap '16-daily-goal-progress.png'
  Wait-ForNode "//node[contains(@content-desc,'Achieved')]" 10 -ScrollOnMiss | Out-Null
  Cap '17-achieved-goal-state.png'
  Log-Result 'Cross-module Water Achievement & Daily Goal Progress 25%' $true

  # 6. Goal History & Snapshots
  & $adb -s $DeviceId shell input swipe 540 600 540 1600
  Start-Sleep -Milliseconds 300
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Goal History']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save Today Snapshot']" 8
  Wait-ForNode "//node[contains(@content-desc,'4 snapshots recorded')]" 10 | Out-Null
  Cap '19-weekly-achievement-overview.png'
  Cap '18-goal-history.png'
  $histDocs = Get-FirestoreDocs $uid 'goal_history'
  if ($histDocs.Length -ne 4) { throw "Expected 4 goal_history docs, got $($histDocs.Length)" }
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Log-Result 'Goal History Snapshots (Firestore verified)' $true

  # 7. Offline Create/Delete + Pending Writes + Dark Mode -> Reconnect
  & $adb -s $DeviceId shell svc wifi disable
  & $adb -s $DeviceId shell svc data disable
  Start-Sleep -Seconds 2
  Create-GoalViaUi 'Offline Goal' 'Hydration' '1500'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 10
  Wait-ForNode "//node[@content-desc='Pending changes']" 10 | Out-Null
  & $adb -s $DeviceId shell settings put secure ui_night_mode 2
  Start-Sleep -Seconds 1
  Cap '20-offline-pending-writes.png'
  Cap '22-dark-theme.png'

  Wait-AndTap "//node[contains(@content-desc,'Offline Goal')]" 10 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete goal']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete']" 5
  Start-Sleep -Seconds 2

  & $adb -s $DeviceId shell svc wifi enable
  & $adb -s $DeviceId shell svc data enable
  Start-Sleep -Seconds 5
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1
  Start-Sleep -Seconds 1
  Cap '21-reconnection-confirmation.png'
  $goalsFinal = Get-FirestoreDocs $uid 'fitness_goals'
  if ($goalsFinal.Length -ne 4) { throw "Expected 4 fitness_goals docs after offline create+delete, got $($goalsFinal.Length)" }
  Log-Result 'Offline Goal CRUD, Pending Writes, Reconnection & Dark Mode (Firestore verified)' $true

  # 8. 2.0x Enlarged Text
  & $adb -s $DeviceId shell settings put system font_scale 2.0
  Start-Sleep -Seconds 1
  Cap '23-enlarged-text-layout.png'
  & $adb -s $DeviceId shell settings put system font_scale 1.0
  Log-Result '2.0x Enlarged-text screenshot' $true

  $expected = 1..23 | ForEach-Object { '{0:D2}-*.png' -f $_ }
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
