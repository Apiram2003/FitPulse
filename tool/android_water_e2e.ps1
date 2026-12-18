<#
.SYNOPSIS
  Automated Android E2E verification for FitPulse M07.5 Water Intake Tracking
  against local Firebase Auth + Firestore emulators (demo-fitpulse).
  Enforces an exclusive execution lock and run-specific evidence staging.
#>
param(
  [string]$DeviceId = 'emulator-5554',
  [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
  [string]$EvidenceDir = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.5",
  [string]$ResultsFile = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.5\android-automation-results.txt"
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
  & $adb -s $DeviceId shell screencap -p /sdcard/m075.png
  & $adb -s $DeviceId pull /sdcard/m075.png (Join-Path $RunDir $Name) | Out-Null
  & $adb -s $DeviceId shell rm /sdcard/m075.png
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

  # 1. Guest Water Dashboard & Restrictions
  for ($i=0; $i -lt 3; $i++) {
    $g = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Continue as Guest' and @enabled='true']" 20
    Tap-Bounds $g.GetAttribute('bounds')
    try { Wait-ForNode "//node[@content-desc='Guest']" 5 | Out-Null; break } catch { if ($i -eq 2) { throw } }
  }
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Health')]"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Water Intake']" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Sample Guest Data')]" 10 | Out-Null
  Wait-AndTap "//node[@content-desc='Try +250 ml (Demo)']" 8
  Cap '01-guest-water-dashboard.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Custom Amount']" 8 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Account required']" 5 | Out-Null
  Cap '02-guest-restricted-action.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Continue as Guest']"
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Log-Result 'Guest Water Dashboard, Demo & Restrictions' $true

  # 2. Register & onboard authenticated user via Auth Emulator
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Exit Guest Mode']" 10 -ScrollOnMiss
  $createBtn = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Create Account' and @enabled='true']" 15
  Tap-Bounds $createBtn.GetAttribute('bounds')

  $email = "water.e2e.$runId@example.com"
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
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Water Intake']" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Daily Hydration Summary')]" 10 | Out-Null
  Cap '03-auth-water-dashboard.png'
  Wait-ForNode "//node[contains(@content-desc,'No water records for this date')]" 10 -ScrollOnMiss | Out-Null
  Cap '04-water-empty-state.png'
  Log-Result 'Authenticated Water Dashboard & Empty State' $true "uid=$uid"

  # 3. Daily Goal + Quick Add + Custom Amount + Validation
  & $adb -s $DeviceId shell input swipe 540 600 540 1600
  Start-Sleep -Milliseconds 300
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Set Water Goal']" 8
  Type-IntoHint 'Daily target (ml)' '2000'
  Cap '12-daily-water-goal.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Goal: 2000 ml')]" 10 | Out-Null

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='+250 ml']" 8
  Start-Sleep -Seconds 1
  Cap '05-quick-add-water.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Custom Amount']" 8
  Type-IntoHint 'Quantity (ml)' '0'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Enter a valid whole number')]" 5 | Out-Null
  Cap '17-invalid-amount-validation.png'

  Type-IntoHint 'Quantity (ml)' '1000' -Replace
  Type-IntoHint 'Notes (optional)' 'Post-run hydration'
  Cap '06-custom-water-amount.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Completion: 62.5%')]" 10 | Out-Null
  Cap '13-water-goal-progress.png'

  $watDocs = Get-FirestoreDocs $uid 'water_records'
  if ($watDocs.Length -ne 2) { throw "Expected 2 water_records, got $($watDocs.Length)" }
  $goalDocs = Get-FirestoreDocs $uid 'fitness_goals'
  if ($goalDocs.Length -ne 1 -or (Get-IntField $goalDocs[0].fields.targetValue) -ne 2000) {
    throw "Expected 1 fitness_goals doc with targetValue=2000"
  }
  Log-Result 'Daily Goal, Quick Add, Custom Amount & Validation (Firestore verified)' $true

  # 4. Custom Bottle Config & Logging
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Set Bottle']" 8 -ScrollOnMiss
  Type-IntoHint 'Bottle capacity (ml)' '600'
  Cap '10-custom-bottle-configuration.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Log Bottle (600 ml)']" 8
  Wait-ForNode "//node[contains(@content-desc,'1850 ml')]" 10 | Out-Null
  Cap '11-custom-bottle-logging.png'
  Wait-ForNode "//node[contains(@content-desc,'Hydration Progress')]" 10 -ScrollOnMiss | Out-Null
  Cap '16-weekly-water-chart.png'
  Log-Result 'Custom Bottle Config, Logging & Weekly Chart' $true

  # 5. Water History, Details, Edit, Filter & Delete Confirmation
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Water History']" 8 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'1000 ml')]" 10 | Out-Null
  Cap '14-water-history.png'
  Wait-AndTap "//node[@content-desc='Today']" 5
  Cap '15-water-date-filtering.png'

  Wait-AndTap "//node[contains(@content-desc,'1000 ml')]" 8
  Wait-ForNode "//node[contains(@content-desc,'Post-run hydration')]" 8 | Out-Null
  Cap '07-water-record-details.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Edit']" 8
  Type-IntoHint 'Quantity (ml)' '900' -Replace
  Cap '08-water-record-editing.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'900 ml')]" 10 | Out-Null

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete water record']" 8
  Wait-ForNode "//node[@content-desc='Delete water record?']" 5 | Out-Null
  Cap '09-water-deletion-confirmation.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete']" 5
  Start-Sleep -Seconds 2
  $watAfterDel = Get-FirestoreDocs $uid 'water_records'
  if ($watAfterDel.Length -ne 2) { throw "Expected 2 water_records after delete, got $($watAfterDel.Length)" }
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Log-Result 'Water History, Details, Edit & Delete Confirmation (Firestore verified)' $true

  # 6. Offline Water Create, Edit, Delete + Pending Writes + Dark Theme -> Reconnection
  & $adb -s $DeviceId shell svc wifi disable
  & $adb -s $DeviceId shell svc data disable
  Start-Sleep -Seconds 2
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Custom Amount']" 8
  Type-IntoHint 'Quantity (ml)' '333'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 10
  Wait-ForNode "//node[@content-desc='Pending changes']" 10 | Out-Null
  & $adb -s $DeviceId shell settings put secure ui_night_mode 2
  Start-Sleep -Seconds 1
  Cap '18-offline-pending-writes.png'
  Cap '20-dark-theme.png'

  # Offline edit
  Wait-AndTap "//node[contains(@content-desc,'333 ml')]" 10 -ScrollOnMiss
  Type-IntoHint 'Quantity (ml)' '444' -Replace
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 10
  Wait-ForNode "//node[contains(@content-desc,'444 ml')]" 10 -ScrollOnMiss | Out-Null

  # Offline delete
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete water record']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete']" 5
  Start-Sleep -Seconds 2

  & $adb -s $DeviceId shell svc wifi enable
  & $adb -s $DeviceId shell svc data enable
  Start-Sleep -Seconds 5
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1
  Start-Sleep -Seconds 1
  Cap '19-reconnection-confirmation.png'
  $watFinal = Get-FirestoreDocs $uid 'water_records'
  if ($watFinal.Length -ne 2) { throw "Expected 2 water_records after offline create+edit+delete+reconnect, got $($watFinal.Length)" }
  Log-Result 'Offline Water Create, Edit, Delete, Pending Writes, Reconnection & Dark Mode (Firestore verified)' $true

  # 7. Compact 320x640dp & 2.0x Enlarged Text Screenshots
  & $adb -s $DeviceId shell wm size 840x1680 | Out-Null
  Start-Sleep -Seconds 1
  Cap '21-compact-screen-layout.png'
  & $adb -s $DeviceId shell wm size reset | Out-Null
  & $adb -s $DeviceId shell settings put system font_scale 2.0
  Start-Sleep -Seconds 1
  Cap '22-enlarged-text-layout.png'
  & $adb -s $DeviceId shell settings put system font_scale 1.0
  Log-Result 'Compact-screen & 2.0x Enlarged-text screenshots' $true

  $script:AllPassed = $true
}
finally {
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1 | Out-Null
  & $adb -s $DeviceId shell settings put system font_scale 1.0 | Out-Null
  & $adb -s $DeviceId shell wm size reset | Out-Null
  & $adb -s $DeviceId shell svc wifi enable | Out-Null
  & $adb -s $DeviceId shell svc data enable | Out-Null
  $results | Set-Content -Path (Join-Path $RunDir 'android-automation-results.txt') -Encoding UTF8
  if ($script:AllPassed) {
    Get-ChildItem -Path $RunDir -File | Copy-Item -Destination $EvidenceDir -Force
    $results | Set-Content -Path $ResultsFile -Encoding UTF8
  }
  if ($null -ne $lockStream) { $lockStream.Dispose() }
  if (Test-Path $lockPath) { Remove-Item $lockPath -Force -ErrorAction SilentlyContinue }
  $results
}
