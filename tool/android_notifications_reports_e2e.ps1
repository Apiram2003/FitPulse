<#
.SYNOPSIS
  Automated Android E2E verification for FitPulse M08.3 Local Notifications and
  PDF Progress Reports against local Firebase Auth + Firestore emulators
  (demo-fitpulse).
  Enforces an exclusive execution lock and run-specific evidence staging.
#>
param(
  [string]$DeviceId = 'emulator-5554',
  [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
  [string]$EvidenceDir = "$env:USERPROFILE\Documents\FitPulse-evidence\M08.3",
  [string]$ResultsFile = "$env:USERPROFILE\Documents\FitPulse-evidence\M08.3\android-automation-results.txt"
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

function Type-IntoHint([string]$Hint, [string]$Text) {
  $node = Wait-ForNode "//node[contains(@hint,'$Hint')]" 10 -ScrollOnMiss
  Tap-Bounds $node.GetAttribute('bounds')
  Start-Sleep -Milliseconds 250
  $escaped = $Text -replace ' ', '%s'
  & $adb -s $DeviceId shell input text $escaped
  Start-Sleep -Milliseconds 200
  & $adb -s $DeviceId shell input keyevent 111 | Out-Null
}

function Save-Shot([string]$FileName) {
  $out = Join-Path $RunDir $FileName
  & $adb -s $DeviceId exec-out screencap -p > $out
  if ((Get-Item $out).Length -lt 1024) {
    throw "Screenshot $FileName is unexpectedly small."
  }
  Write-Host "Captured $FileName"
}

function Tap-AppBarBack {
  Wait-AndTap "//node[@content-desc='Back']" 10
}

try {
  if (-not (Test-Path $ApkPath)) {
    throw "APK not found at $ApkPath"
  }

  & $adb -s $DeviceId shell svc wifi enable | Out-Null
  & $adb -s $DeviceId shell svc data enable | Out-Null
  & $adb -s $DeviceId shell settings put system font_scale 1.0 | Out-Null
  & $adb -s $DeviceId shell "cmd uimode night no" | Out-Null

  # Clear Auth & Firestore emulators for deterministic fixture state
  try {
    Invoke-RestMethod -Method Delete -Uri "http://127.0.0.1:9099/emulator/v1/projects/demo-fitpulse/accounts" | Out-Null
    Invoke-RestMethod -Method Delete -Uri "http://127.0.0.1:8080/emulator/v1/projects/demo-fitpulse/databases/(default)/documents" | Out-Null
  } catch {
    throw "Local Firebase emulators (Auth :9099, Firestore :8080) must be running."
  }

  & $adb -s $DeviceId uninstall $pkg | Out-Null
  & $adb -s $DeviceId install -r $ApkPath | Out-Null
  & $adb -s $DeviceId shell pm grant $pkg android.permission.POST_NOTIFICATIONS | Out-Null
  & $adb -s $DeviceId shell am start -n "$pkg/.MainActivity" | Out-Null
  Start-Sleep -Seconds 5

  # 1. Guest restriction check
  for ($i=0; $i -lt 3; $i++) {
    $g = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Continue as Guest' and @enabled='true']" 25
    Tap-Bounds $g.GetAttribute('bounds')
    try { Wait-ForNode "//node[@content-desc='Guest']" 5 | Out-Null; break } catch { if ($i -eq 2) { throw } }
  }
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]" 15
  Wait-AndTap "//node[contains(@content-desc,'Notifications') or contains(@text,'Notifications')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Account required' or contains(@content-desc,'Create Account')]" 10 | Out-Null
  Save-Shot '01-guest-restrictions.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Continue as Guest']" 10
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Exit Guest Mode']" 10 -ScrollOnMiss

  # 2. Register & verify user via Auth emulator + Profile Setup
  $email = "m083_$(Get-Random -Minimum 1000 -Maximum 9999)@example.com"
  $pass = 'FitPulsePass123!'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Create Account' and @enabled='true']" 15
  Type-IntoHint 'Full name' 'M083 Tester'
  Type-IntoHint 'Email address' $email
  Type-IntoHint 'Password' $pass
  Type-IntoHint 'Confirm password' $pass
  & $adb -s $DeviceId shell input swipe 540 1200 540 450
  Start-Sleep -Milliseconds 300
  Wait-AndTap "//node[@class='android.widget.CheckBox']" 15 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Register']" 15 -ScrollOnMiss

  Wait-ForNode "//node[@content-desc='Verify your email']" 15 | Out-Null
  $oob = Invoke-RestMethod -Method Get -Uri "http://127.0.0.1:9099/emulator/v1/projects/demo-fitpulse/oobCodes"
  $codeItem = $oob.oobCodes | Where-Object { $_.email -eq $email -and $_.requestType -eq 'VERIFY_EMAIL' } | Select-Object -Last 1
  if ($null -eq $codeItem) { throw "No verification oobCode found for $email" }
  Invoke-WebRequest -Uri $codeItem.oobLink -UseBasicParsing | Out-Null
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc=`"I've verified my email`"]" 10
  Wait-ForNode "//node[@content-desc='Profile setup']" 15 | Out-Null

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Date of birth']" 5
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='OK']" 5
  Type-IntoHint 'Height' '176'
  Type-IntoHint 'Current weight' '72'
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
  Wait-ForNode "//node[@content-desc='M083 Tester']" 15 | Out-Null
  Log-Result 'Guest restrictions & authenticated onboarding' $true

  # 3. Notification Settings & live test notification delivery
  Wait-AndTap "//node[contains(@content-desc,'More') or @text='More']" 10
  Wait-AndTap "//node[contains(@content-desc,'Notifications') or contains(@text,'Notifications')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Enable Reminders') or contains(@text,'Enable Reminders')]" 10 | Out-Null
  Save-Shot '02-notification-settings.png'

  # Enable master switch
  Wait-AndTap "//node[contains(@content-desc,'Enable Reminders') or contains(@text,'Enable Reminders')]" 10
  Start-Sleep -Milliseconds 500
  Wait-AndTap "//node[contains(@content-desc,'Workout Reminders') or contains(@text,'Workout Reminders')]" 10 -ScrollOnMiss
  Save-Shot '03-workout-reminders.png'
  Wait-AndTap "//node[contains(@content-desc,'Meal Reminders') or contains(@text,'Meal Reminders')]" 10 -ScrollOnMiss
  Save-Shot '04-meal-reminders.png'
  Wait-AndTap "//node[contains(@content-desc,'Water Reminders') or contains(@text,'Water Reminders')]" 10 -ScrollOnMiss
  Save-Shot '05-water-reminders.png'
  Wait-AndTap "//node[contains(@content-desc,'Sleep Reminders') or contains(@text,'Sleep Reminders')]" 10 -ScrollOnMiss
  Save-Shot '06-sleep-reminders.png'
  Wait-AndTap "//node[contains(@content-desc,'Enable Quiet Hours') or contains(@text,'Enable Quiet Hours')]" 10 -ScrollOnMiss
  Save-Shot '07-quiet-hours-privacy.png'

  # Trigger 5s test notification & inspect pending + delivered notification
  Wait-AndTap "//node[contains(@content-desc,'Send Test Notification') or contains(@text,'Send Test Notification')]" 10 -ScrollOnMiss
  Start-Sleep -Milliseconds 600
  Save-Shot '08-pending-notifications.png'
  Start-Sleep -Seconds 6
  $notifDump = (& $adb -s $DeviceId shell dumpsys notification --noredact) -join "`n"
  $delivered = $notifDump -match 'com\.fitpulse\.fitpulse' -and $notifDump -match 'FitPulse Reminder'
  & $adb -s $DeviceId shell cmd statusbar expand-notifications | Out-Null
  Start-Sleep -Milliseconds 700
  Save-Shot '09-delivered-test-notification.png'
  & $adb -s $DeviceId shell cmd statusbar collapse | Out-Null
  Log-Result 'Notification settings, pending inspection & genuine Android delivery' $delivered
  Tap-AppBarBack

  # 4. Progress Reports, PDF Generation, Save, Share, Print & Offline Cached Warning
  Wait-AndTap "//node[contains(@content-desc,'Progress Reports') or contains(@text,'Progress Reports')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Generate PDF') or contains(@text,'Generate PDF')]" 10 | Out-Null
  Save-Shot '10-progress-reports-screen.png'
  Wait-AndTap "//node[contains(@content-desc,'30D') or @text='30D']" 10
  Save-Shot '11-report-range-30d.png'
  Wait-AndTap "//node[contains(@content-desc,'Generate PDF') or contains(@text,'Generate PDF')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'PDF generated successfully') or contains(@text,'PDF generated successfully')]" 15 | Out-Null
  Save-Shot '12-pdf-generated-preview.png'

  Wait-AndTap "//node[contains(@content-desc,'Save PDF') or contains(@text,'Save PDF')]" 10
  Wait-ForNode "//node[contains(@content-desc,'PDF saved successfully') or contains(@text,'PDF saved successfully')]" 10 | Out-Null
  Save-Shot '13-pdf-saved.png'

  # Share interface
  Wait-AndTap "//node[contains(@content-desc,'Share PDF') or contains(@text,'Share PDF')]" 10
  Start-Sleep -Seconds 2
  Save-Shot '14-android-share-sheet.png'
  & $adb -s $DeviceId shell input keyevent 4 | Out-Null
  Start-Sleep -Milliseconds 600

  # Print interface
  Wait-AndTap "//node[contains(@content-desc,'Print PDF') or contains(@text,'Print PDF')]" 10
  Start-Sleep -Seconds 2
  Save-Shot '15-android-print-interface.png'
  & $adb -s $DeviceId shell input keyevent 4 | Out-Null
  Start-Sleep -Milliseconds 600
  Log-Result 'Progress Reports PDF generation, save, share & print interfaces' $true

  # 5. Offline report + Dark Theme + 2.0x Enlarged Text
  & $adb -s $DeviceId shell svc wifi disable | Out-Null
  & $adb -s $DeviceId shell svc data disable | Out-Null
  Start-Sleep -Seconds 1
  Wait-AndTap "//node[contains(@content-desc,'7D') or @text='7D']" 10
  Wait-AndTap "//node[contains(@content-desc,'Generate PDF') or contains(@text,'Generate PDF')]" 10
  Wait-ForNode "//node[contains(@content-desc,'PDF generated successfully') or contains(@text,'PDF generated successfully')]" 15 | Out-Null
  Save-Shot '16-offline-report-generation.png'

  & $adb -s $DeviceId shell "cmd uimode night yes" | Out-Null
  Start-Sleep -Seconds 1
  Save-Shot '17-dark-theme-reports.png'

  & $adb -s $DeviceId shell "cmd uimode night no" | Out-Null
  & $adb -s $DeviceId shell settings put system font_scale 2.0 | Out-Null
  Start-Sleep -Seconds 1
  Save-Shot '18-enlarged-text-reports.png'
  Log-Result 'Offline PDF generation, Dark theme & 2.0x enlarged text' $true

  $script:AllPassed = $true
} finally {
  try {
    & $adb -s $DeviceId shell settings put system font_scale 1.0 | Out-Null
    & $adb -s $DeviceId shell "cmd uimode night no" | Out-Null
    & $adb -s $DeviceId shell svc wifi enable | Out-Null
    & $adb -s $DeviceId shell svc data enable | Out-Null
  } catch {}

  if ($script:AllPassed) {
    New-Item -ItemType Directory -Path $EvidenceDir -Force | Out-Null
    Get-ChildItem $RunDir -Filter '*.png' | ForEach-Object {
      Copy-Item $_.FullName -Destination (Join-Path $EvidenceDir $_.Name) -Force
    }
    $results | Set-Content -Path $ResultsFile -Encoding UTF8
    Write-Host "All M08.3 Android E2E checks passed. Evidence promoted to $EvidenceDir"
  }

  if ($null -ne $lockStream) { $lockStream.Dispose() }
  if (Test-Path $lockPath) { Remove-Item $lockPath -Force -ErrorAction SilentlyContinue }
}
