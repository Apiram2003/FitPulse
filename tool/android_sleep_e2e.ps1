<#
.SYNOPSIS
  Automated Android E2E verification for FitPulse M07.6 Sleep Tracking
  against local Firebase Auth + Firestore emulators (demo-fitpulse).
  Enforces an exclusive execution lock and run-specific evidence staging.
#>
param(
  [string]$DeviceId = 'emulator-5554',
  [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
  [string]$EvidenceDir = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.6",
  [string]$ResultsFile = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.6\android-automation-results.txt"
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
  & $adb -s $DeviceId shell screencap -p /sdcard/m076.png
  & $adb -s $DeviceId pull /sdcard/m076.png (Join-Path $RunDir $Name) | Out-Null
  & $adb -s $DeviceId shell rm /sdcard/m076.png
}

function Get-FirestoreDocs([string]$Uid, [string]$Collection) {
  $uri = "http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users/$Uid/$Collection`?pageSize=50"
  $res = Invoke-RestMethod -Uri $uri -Headers @{ Authorization = 'Bearer owner' }
  return ,([object[]]@($res.documents | Where-Object { $_ -ne $null }))
}

function Get-IntField($Field) {
  if ($null -ne $Field.integerValue) { return [int]$Field.integerValue }
  return [int][double]$Field.doubleValue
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

  # 1. Guest Sleep Dashboard, Demo & Restrictions
  for ($i=0; $i -lt 3; $i++) {
    $g = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Continue as Guest' and @enabled='true']" 20
    Tap-Bounds $g.GetAttribute('bounds')
    try { Wait-ForNode "//node[@content-desc='Guest']" 5 | Out-Null; break } catch { if ($i -eq 2) { throw } }
  }
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Health')]"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Sleep Tracking']" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Fictional Sample Data')]" 10 | Out-Null
  Cap '01-guest-sleep-dashboard.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Sleep Record']" 8 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Account required']" 5 | Out-Null
  Cap '02-guest-restricted-action.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Continue as Guest']"
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Log-Result 'Guest Sleep Dashboard, Demo & Restrictions' $true

  # 2. Register & onboard authenticated user via Auth Emulator
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Exit Guest Mode']" 10 -ScrollOnMiss
  $createBtn = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Create Account' and @enabled='true']" 15
  Tap-Bounds $createBtn.GetAttribute('bounds')

  $email = "sleep.e2e.$runId@example.com"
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

  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Health')]"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Sleep Tracking']" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Sleep Summary')]" 10 | Out-Null
  Cap '03-auth-sleep-dashboard.png'
  Wait-ForNode "//node[contains(@content-desc,'No sleep records yet')]" 10 -ScrollOnMiss | Out-Null
  Cap '04-sleep-empty-state.png'
  Log-Result 'Authenticated Sleep Dashboard & Empty State' $true "uid=$uid"

  # 3. Daily Sleep Goal + Add Sleep Record + Bedtime/Wake-up + Quality + Validation
  & $adb -s $DeviceId shell input swipe 540 600 540 1600
  Start-Sleep -Milliseconds 300
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Sleep Goal']" 8
  Type-IntoHint 'Daily sleep target (minutes)' '480' -Replace
  Cap '14-daily-sleep-goal.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Target: 8h 0m')]" 10 | Out-Null

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Sleep Record']" 8
  Wait-ForNode "//node[contains(@content-desc,'Add Sleep Record')]" 8 | Out-Null
  Cap '05-add-sleep-record.png'

  # Adjust bedtime (-1h -> +1h) and capture bedtime/wake-up/overnight calculation
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Bed -1h']" 8
  Cap '06-bedtime-selection.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Wake -1h']" 8
  Cap '07-wake-up-time-selection.png'
  Wait-ForNode "//node[contains(@content-desc,'Calculated duration: 8h 0m')]" 8 | Out-Null
  Cap '08-overnight-duration-calculation.png'

  # Quality selection
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='5 Excellent']" 8
  Cap '09-sleep-quality-selection.png'

  # Invalid duration validation (awake minutes > time in bed)
  Type-IntoHint 'Awake minutes' '999' -Replace
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Awake duration cannot exceed time in bed')]" 5 | Out-Null
  Cap '13-invalid-duration-validation.png'

  # Restore valid awake minutes = 30 -> 7h 30m (450 min) -> 93.8% of 480 min
  Type-IntoHint 'Awake minutes' '30' -Replace
  & $adb -s $DeviceId shell input swipe 540 950 540 450
  Start-Sleep -Milliseconds 300
  Type-IntoHint 'Notes (optional)' 'Overnight sleep test'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'7h 30m')]" 10 | Out-Null
  Cap '15-sleep-goal-progress.png'
  Wait-ForNode "//node[contains(@content-desc,'Sleep duration chart:')]" 10 -ScrollOnMiss | Out-Null
  Cap '18-weekly-sleep-chart.png'

  $sleepDocs = Get-FirestoreDocs $uid 'sleep_records'
  if ($sleepDocs.Length -ne 1 -or (Get-IntField $sleepDocs[0].fields.sleepDurationMinutes) -ne 450 -or (Get-IntField $sleepDocs[0].fields.sleepQuality) -ne 5) {
    throw "Expected 1 sleep_records doc with sleepDurationMinutes=450, sleepQuality=5"
  }
  $goalDocs = Get-FirestoreDocs $uid 'fitness_goals'
  if ($goalDocs.Length -ne 1 -or (Get-IntField $goalDocs[0].fields.targetValue) -ne 480 -or $goalDocs[0].fields.metricType.stringValue -ne 'sleep_minutes') {
    throw "Expected 1 fitness_goals doc with targetValue=480, metricType=sleep_minutes"
  }
  Log-Result 'Daily Sleep Goal, Record Creation, Overnight Calc, Quality & Validation (Firestore verified)' $true

  # 4. Sleep History, Date Filtering, Details, Edit & Delete Confirmation
  & $adb -s $DeviceId shell input swipe 540 600 540 1600
  Start-Sleep -Milliseconds 300
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Sleep History']" 8
  Wait-ForNode "//node[contains(@content-desc,'Sleep History')]" 8 | Out-Null
  Cap '16-sleep-history.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='7D']" 8
  Start-Sleep -Milliseconds 300
  Cap '17-sleep-date-filtering.png'

  Wait-AndTap "//node[contains(@content-desc,'Bedtime ')]" 10
  Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Edit']" 8 | Out-Null
  Cap '10-sleep-record-details.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Edit']" 8
  Type-IntoHint 'Awake minutes' '0' -Replace
  Cap '11-sleep-record-editing.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'8h 0m') and contains(@content-desc,'Bedtime ')]" 10 | Out-Null

  # Delete confirmation
  Wait-AndTap "//node[contains(@content-desc,'8h 0m') and contains(@content-desc,'Bedtime ')]" 10
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete sleep record']" 8
  Wait-ForNode "//node[contains(@content-desc,'Delete sleep record?')]" 5 | Out-Null
  Cap '12-sleep-deletion-confirmation.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete']" 5
  Wait-ForNode "//node[contains(@content-desc,'No sleep records')]" 10 | Out-Null

  $sleepAfterDel = Get-FirestoreDocs $uid 'sleep_records'
  if ($sleepAfterDel.Length -ne 0) { throw "Expected 0 sleep_records after delete, got $($sleepAfterDel.Length)" }
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Log-Result 'Sleep History, Date Filtering, Details, Edit & Delete Confirmation (Firestore verified)' $true

  # 5. Offline Sleep Create, Edit, Delete + Pending Writes + Dark Theme -> Reconnection
  & $adb -s $DeviceId shell svc wifi disable
  & $adb -s $DeviceId shell svc data disable
  Start-Sleep -Seconds 2
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Sleep Record']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 10
  Wait-ForNode "//node[@content-desc='Pending changes']" 10 | Out-Null
  & $adb -s $DeviceId shell settings put secure ui_night_mode 2
  Start-Sleep -Seconds 1
  Cap '19-offline-pending-writes.png'
  Cap '21-dark-theme.png'

  # Offline edit
  Wait-AndTap "//node[contains(@content-desc,'8h 0m') and contains(@content-desc,'->')]" 10 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Edit']" 8
  Type-IntoHint 'Awake minutes' '15' -Replace
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 10
  Wait-ForNode "//node[contains(@content-desc,'7h 45m') and contains(@content-desc,'->')]" 10 -ScrollOnMiss | Out-Null

  # Offline delete
  Wait-AndTap "//node[contains(@content-desc,'7h 45m') and contains(@content-desc,'->')]" 10 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete sleep record']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete']" 5
  Start-Sleep -Seconds 2

  & $adb -s $DeviceId shell svc wifi enable
  & $adb -s $DeviceId shell svc data enable
  Start-Sleep -Seconds 5
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1
  Start-Sleep -Seconds 1
  Cap '20-reconnection-confirmation.png'
  $sleepFinal = Get-FirestoreDocs $uid 'sleep_records'
  if ($sleepFinal.Length -ne 0) { throw "Expected 0 sleep_records after offline create+edit+delete+reconnect, got $($sleepFinal.Length)" }
  Log-Result 'Offline Sleep Create, Edit, Delete, Pending Writes, Reconnection & Dark Mode (Firestore verified)' $true

  # 6. Compact 320x640dp & 2.0x Enlarged Text Screenshots
  & $adb -s $DeviceId shell wm size 840x1680 | Out-Null
  Start-Sleep -Seconds 1
  Cap '22-compact-screen-layout.png'
  & $adb -s $DeviceId shell wm size reset | Out-Null
  & $adb -s $DeviceId shell settings put system font_scale 2.0
  Start-Sleep -Seconds 1
  Cap '23-enlarged-text-layout.png'
  & $adb -s $DeviceId shell settings put system font_scale 1.0
  Log-Result 'Compact-screen & 2.0x Enlarged-text screenshots' $true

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
