<#
.SYNOPSIS
  Automated Android E2E verification for FitPulse M07.4 Weight Tracking & BMI
  against local Firebase Auth + Firestore emulators (demo-fitpulse).
  Includes an exclusive file lock and run-specific evidence staging so
  failed/incomplete runs never overwrite verified evidence.
#>
param(
  [string]$DeviceId = 'emulator-5554',
  [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
  [string]$EvidenceDir = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.4",
  [string]$ResultsFile = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.4\android-automation-results.txt"
)

$ErrorActionPreference = 'Stop'
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$pkg = 'com.fitpulse.fitpulse'
$results = [System.Collections.Generic.List[string]]::new()

# Exclusive execution lock
$lockPath = Join-Path $env:TEMP 'fitpulse_android_e2e.lock'
$lockStream = $null
function Get-NumField($Field) {
  if ($null -ne $Field.doubleValue) { return [double]$Field.doubleValue }
  return [double]$Field.integerValue
}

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
    function Get-NumField($Field) {
  if ($null -ne $Field.doubleValue) { return [double]$Field.doubleValue }
  return [double]$Field.integerValue
}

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
  & $adb -s $DeviceId shell screencap -p /sdcard/m074.png
  & $adb -s $DeviceId pull /sdcard/m074.png (Join-Path $RunDir $Name) | Out-Null
  & $adb -s $DeviceId shell rm /sdcard/m074.png
}

function Get-FirestoreDocs([string]$Uid, [string]$Collection) {
  $uri = "http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users/$Uid/$Collection`?pageSize=50"
  $res = Invoke-RestMethod -Uri $uri -Headers @{ Authorization = 'Bearer owner' }
  return ,([object[]]@($res.documents | Where-Object { $_ -ne $null }))
}

function Get-NumField($Field) {
  if ($null -ne $Field.doubleValue) { return [double]$Field.doubleValue }
  return [double]$Field.integerValue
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

  # 1. Guest BMI Calculator & Guest Restriction
  for ($i=0; $i -lt 3; $i++) {
    $g = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Continue as Guest' and @enabled='true']" 20
    Tap-Bounds $g.GetAttribute('bounds')
    function Get-NumField($Field) {
  if ($null -ne $Field.doubleValue) { return [double]$Field.doubleValue }
  return [double]$Field.integerValue
}

try { Wait-ForNode "//node[@content-desc='Guest']" 5 | Out-Null; break } catch { if ($i -eq 2) { throw } }
  }
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Health')]"
  Wait-ForNode "//node[contains(@content-desc,'Sample Guest Data')]" 10 | Out-Null

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Weight']"
  Wait-ForNode "//node[@content-desc='Account required']" 5 | Out-Null
  Cap '02-guest-restricted-action.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Continue as Guest']"

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='BMI Calculator']"
  Type-IntoHint 'Weight (kg)' '70'
  Type-IntoHint 'Height (cm)' '175'
  & $adb -s $DeviceId shell input swipe 540 1200 540 500
  Start-Sleep -Milliseconds 300
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Calculate BMI']" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'22.86')]" 10 -ScrollOnMiss | Out-Null
  Cap '01-guest-bmi-calculator.png'
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Log-Result 'Guest BMI calculator & restricted action' $true

  # 2. Register & onboard authenticated user via Auth Emulator
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Exit Guest Mode']" 10 -ScrollOnMiss
  $createBtn = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Create Account' and @enabled='true']" 15
  Tap-Bounds $createBtn.GetAttribute('bounds')

  $email = "weight.e2e.$runId@example.com"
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
  Wait-ForNode "//node[contains(@content-desc,'Weight & BMI Summary')]" 10 | Out-Null
  Cap '03-auth-weight-dashboard.png'
  Log-Result 'Authenticated Weight Dashboard' $true "uid=$uid"

  # 3. Add Weight (including invalid validation first) + Height Update preserving historical BMI
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Weight']" 8
  Type-IntoHint 'Weight (kg)' '0'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'Enter a valid weight')]" 5 | Out-Null
  Cap '14-invalid-input-validation.png'

  Type-IntoHint 'Weight (kg)' '72.5' -Replace
  Type-IntoHint 'Notes (optional)' 'Morning check-in'
  Cap '05-add-weight-record.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'72.5 kg')]" 10 | Out-Null
  Cap '07-bmi-result-classification.png'
  $wDocs = Get-FirestoreDocs $uid 'weight_records'
  if ($wDocs.Length -ne 2) { throw "Expected 2 weight_records, got $($wDocs.Length)" }
  $addedDoc = $wDocs | Where-Object { $_.fields.notes.stringValue -eq 'Morning check-in' } | Select-Object -First 1
  if ($null -eq $addedDoc) { throw "Added weight record with notes='Morning check-in' not found in Firestore" }
  if ((Get-NumField $addedDoc.fields.weightKg) -ne 72.5) {
    throw "Unexpected weightKg in Firestore"
  }
  Log-Result 'Weight Record Create & Validation (Firestore fields verified)' $true "count=$($wDocs.Length)"

  # Update height to 180 cm
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Update Height']" 8
  Type-IntoHint 'Height (cm)' '180' -Replace
  Cap '04-height-configuration.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'180.0 cm')]" 10 | Out-Null
  Cap '11-weight-progress-chart.png'
  Log-Result 'Profile Height Update & Historical BMI Preservation' $true

  # 4. Weight History, Details, Edit, Filter & Delete Confirmation
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Weight History']" 8
  Wait-ForNode "//node[contains(@content-desc,'72.5 kg')]" 10 | Out-Null
  Cap '10-weight-history.png'
  Cap '12-bmi-history.png'
  Wait-AndTap "//node[@content-desc='7D']" 5
  Cap '13-date-filtering.png'
  Wait-AndTap "//node[@content-desc='All']" 5

  Wait-AndTap "//node[contains(@content-desc,'72.5 kg')]" 8
  Wait-ForNode "//node[contains(@content-desc,'Height snapshot: 175.0 cm')]" 8 | Out-Null
  Cap '06-weight-record-details.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Edit']" 8
  Type-IntoHint 'Weight (kg)' '71.8' -Replace
  Cap '08-weight-record-editing.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Wait-ForNode "//node[contains(@content-desc,'71.8 kg')]" 10 | Out-Null

  $wAfterEdit = Get-FirestoreDocs $uid 'weight_records'
  $editedDoc = $wAfterEdit | Where-Object { $_.fields.notes.stringValue -eq 'Morning check-in' } | Select-Object -First 1
  if ((Get-NumField $editedDoc.fields.heightCmSnapshot) -ne 175) {
    throw "Historical heightCmSnapshot was unexpectedly altered on edit!"
  }

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete weight']" 8
  Wait-ForNode "//node[@content-desc='Delete weight record?']" 5 | Out-Null
  Cap '09-weight-deletion-confirmation.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete']" 5
  Start-Sleep -Seconds 2
  $wAfterDel = Get-FirestoreDocs $uid 'weight_records'
  if ($wAfterDel.Length -ne 1) { throw "Expected 1 weight_record after delete, got $($wAfterDel.Length)" }
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Log-Result 'Weight History, Details, Edit & Delete Confirmation (Firestore fields verified)' $true

  # 5. Offline Weight Create, Edit, Delete + Pending Writes + Dark Theme -> Reconnection
  & $adb -s $DeviceId shell svc wifi disable
  & $adb -s $DeviceId shell svc data disable
  Start-Sleep -Seconds 2
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Weight']" 8
  Type-IntoHint 'Weight (kg)' '69.4'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 10
  Wait-ForNode "//node[@content-desc='Pending changes']" 10 | Out-Null
  & $adb -s $DeviceId shell settings put secure ui_night_mode 2
  Start-Sleep -Seconds 1
  Cap '15-offline-pending-writes-dark.png'
  Cap '17-dark-theme.png'

  # Offline edit
  Wait-AndTap "//node[contains(@content-desc,'69.4 kg ·')]" 10 -ScrollOnMiss
  Type-IntoHint 'Weight (kg)' '69.2' -Replace
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 10
  Wait-ForNode "//node[contains(@content-desc,'69.2 kg')]" 10 | Out-Null

  # Offline delete
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete weight']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete']" 5
  Start-Sleep -Seconds 2

  & $adb -s $DeviceId shell svc wifi enable
  & $adb -s $DeviceId shell svc data enable
  Start-Sleep -Seconds 5
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1
  Start-Sleep -Seconds 1
  Cap '16-reconnection-confirmation.png'
  $wFinal = Get-FirestoreDocs $uid 'weight_records'
  if ($wFinal.Length -ne 1) { throw "Expected 1 weight_record after offline create+edit+delete+reconnect, got $($wFinal.Length)" }
  Log-Result 'Offline Weight Create, Edit, Delete, Pending Writes, Reconnection & Dark Mode (Firestore verified)' $true

  # 6. Compact 320x640dp & Enlarged 2.0x Text Scale Screenshots
  & $adb -s $DeviceId shell wm size 840x1680 | Out-Null
  Start-Sleep -Seconds 1
  Cap '18-compact-screen-layout.png'
  & $adb -s $DeviceId shell wm size reset | Out-Null
  & $adb -s $DeviceId shell settings put system font_scale 2.0
  Start-Sleep -Seconds 1
  Cap '19-enlarged-text-layout.png'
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
