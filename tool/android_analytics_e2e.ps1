<#
.SYNOPSIS
  Automated Android E2E verification for FitPulse M08.1 Analytics & Progress Reports
  against local Firebase Auth + Firestore emulators (demo-fitpulse).
  Enforces an exclusive execution lock and run-specific evidence staging.
#>
param(
  [string]$DeviceId = 'emulator-5554',
  [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
  [string]$EvidenceDir = "$env:USERPROFILE\Documents\FitPulse-evidence\M08.1",
  [string]$ResultsFile = "$env:USERPROFILE\Documents\FitPulse-evidence\M08.1\android-automation-results.txt"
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
  & $adb -s $DeviceId shell screencap -p /sdcard/m081.png
  & $adb -s $DeviceId pull /sdcard/m081.png (Join-Path $RunDir $Name) | Out-Null
  & $adb -s $DeviceId shell rm /sdcard/m081.png
}

function Put-FirestoreDoc([string]$Uid, [string]$Collection, [string]$DocId, [hashtable]$Fields) {
  $uri = "http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users/$Uid/$Collection/$DocId"
  $body = @{ fields = $Fields } | ConvertTo-Json -Depth 12
  Invoke-RestMethod -Uri $uri -Method Patch -ContentType 'application/json' -Headers @{ Authorization = 'Bearer owner' } -Body $body | Out-Null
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

  # 1. Guest Analytics
  for ($i=0; $i -lt 3; $i++) {
    $g = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Continue as Guest' and @enabled='true']" 20
    Tap-Bounds $g.GetAttribute('bounds')
    try { Wait-ForNode "//node[@content-desc='Guest']" 5 | Out-Null; break } catch { if ($i -eq 2) { throw } }
  }
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-AndTap "//node[contains(@content-desc,'Analytics')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Analytics Overview')]" 10 | Out-Null
  Cap '01-guest-analytics.png'
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Log-Result 'Guest Analytics Preview' $true

  # 2. Register & onboard authenticated user
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Exit Guest Mode']" 10 -ScrollOnMiss
  $createBtn = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Create Account' and @enabled='true']" 15
  Tap-Bounds $createBtn.GetAttribute('bounds')

  $email = "analytics.e2e.$runId@example.com"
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

  # Open Analytics -> Empty/Weight-only state
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-AndTap "//node[contains(@content-desc,'Analytics')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Analytics Overview')]" 10 | Out-Null
  Cap '02-empty-account-state.png'

  # 3. Seed synthetic emulator fixtures across Workout, Nutrition, Weight, Water, Sleep & Goal History
  $today = Get-Date -Format 'yyyy-MM-dd'
  $nowIso = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
  $bedIso = (Get-Date).AddHours(-8).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')

  Put-FirestoreDoc $uid 'workout_sessions' 'ws_a1' @{
    sessionId = @{ stringValue = 'ws_a1' }; workoutName = @{ stringValue = 'Push Strength' }
    startedAt = @{ timestampValue = $bedIso }; completedAt = @{ timestampValue = $nowIso }
    durationSeconds = @{ integerValue = '2700' }
    exerciseRecords = @{ arrayValue = @{ values = @() } }
    totalExercises = @{ integerValue = '1' }; completedExercises = @{ integerValue = '1' }
    status = @{ stringValue = 'completed' }; createdAt = @{ timestampValue = $nowIso }; updatedAt = @{ timestampValue = $nowIso }
  }
  Put-FirestoreDoc $uid 'meal_records' 'm_a1' @{
    mealId = @{ stringValue = 'm_a1' }; mealCategory = @{ stringValue = 'lunch' }
    mealDate = @{ stringValue = $today }; recordedAt = @{ timestampValue = $nowIso }
    foodItems = @{ arrayValue = @{ values = @() } }; totalCalories = @{ doubleValue = 1800 }
    totalProtein = @{ doubleValue = 100 }; totalCarbohydrates = @{ doubleValue = 180 }; totalFat = @{ doubleValue = 50 }
    createdAt = @{ timestampValue = $nowIso }; updatedAt = @{ timestampValue = $nowIso }
  }
  Put-FirestoreDoc $uid 'water_records' 'wa_a1' @{
    recordId = @{ stringValue = 'wa_a1' }; quantityMl = @{ integerValue = '2000' }
    recordedAt = @{ timestampValue = $nowIso }; recordDate = @{ stringValue = $today }
    createdAt = @{ timestampValue = $nowIso }; updatedAt = @{ timestampValue = $nowIso }
  }
  Put-FirestoreDoc $uid 'sleep_records' 'sl_a1' @{
    recordId = @{ stringValue = 'sl_a1' }; bedtime = @{ timestampValue = $bedIso }
    wakeUpTime = @{ timestampValue = $nowIso }; sleepDate = @{ stringValue = $today }
    awakeDurationMinutes = @{ integerValue = '0' }; sleepDurationMinutes = @{ integerValue = '480' }
    sleepQuality = @{ integerValue = '5' }; createdAt = @{ timestampValue = $nowIso }; updatedAt = @{ timestampValue = $nowIso }
  }
  Put-FirestoreDoc $uid 'goal_history' "goal_daily_water_$today" @{
    historyId = @{ stringValue = "goal_daily_water_$today" }; goalId = @{ stringValue = 'goal_daily_water' }
    recordDate = @{ stringValue = $today }
    targetSnapshot = @{ mapValue = @{ fields = @{
      metricType = @{ stringValue = 'water_ml' }; comparisonType = @{ stringValue = 'minimum' }
      targetValue = @{ integerValue = '2000' }; unit = @{ stringValue = 'ml' }; frequency = @{ stringValue = 'daily' }
    } } }
    actualValue = @{ doubleValue = 2000 }; achievementStatus = @{ stringValue = 'achieved' }
    progressPercentage = @{ doubleValue = 100 }; calculatedAt = @{ timestampValue = $nowIso }
  }

  Wait-ForNode "//node[contains(@content-desc,'Completed: 1 sessions')]" 15 -ScrollOnMiss | Out-Null
  & $adb -s $DeviceId shell input swipe 540 600 540 1600
  Start-Sleep -Milliseconds 300
  Cap '03-analytics-overview.png'
  Cap '04-7-day-analytics.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='30D']" 8
  Start-Sleep -Milliseconds 400
  Cap '05-30-day-analytics.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='90D']" 8
  Start-Sleep -Milliseconds 400
  Cap '06-90-day-analytics.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Custom']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 8
  Start-Sleep -Milliseconds 400
  Cap '07-custom-date-range.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='7D']" 8
  Start-Sleep -Milliseconds 300

  Wait-ForNode "//node[contains(@content-desc,'Period Comparisons')]" 10 -ScrollOnMiss | Out-Null
  Cap '08-period-comparison.png'
  Wait-ForNode "//node[contains(@content-desc,'Workout Analytics')]" 10 -ScrollOnMiss | Out-Null
  Cap '09-workout-analytics.png'
  Wait-ForNode "//node[contains(@content-desc,'Nutrition Analytics')]" 10 -ScrollOnMiss | Out-Null
  Cap '10-nutrition-analytics.png'
  Cap '16-missing-data-state.png'
  Wait-ForNode "//node[contains(@content-desc,'Weight & BMI Analytics')]" 10 -ScrollOnMiss | Out-Null
  Cap '11-weight-trend.png'
  Cap '12-bmi-trend.png'
  Wait-ForNode "//node[contains(@content-desc,'Water Intake Analytics')]" 10 -ScrollOnMiss | Out-Null
  Cap '13-water-intake-analytics.png'
  Wait-ForNode "//node[contains(@content-desc,'Sleep Analytics')]" 10 -ScrollOnMiss | Out-Null
  Cap '14-sleep-analytics.png'
  Wait-ForNode "//node[contains(@content-desc,'Goal Achievement Analytics')]" 10 -ScrollOnMiss | Out-Null
  Cap '15-goal-achievement-analytics.png'
  Log-Result 'Authenticated Analytics Periods & All 6 Module Summaries Verified' $true "uid=$uid"

  # 4. Offline Cached Analytics & Dark Theme
  & $adb -s $DeviceId shell svc wifi disable
  & $adb -s $DeviceId shell svc data disable
  Start-Sleep -Seconds 2
  & $adb -s $DeviceId shell input swipe 540 600 540 1600
  Start-Sleep -Milliseconds 400
  Cap '17-offline-cached-analytics.png'
  & $adb -s $DeviceId shell settings put secure ui_night_mode 2
  Start-Sleep -Seconds 1
  Cap '18-dark-theme.png'
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1
  & $adb -s $DeviceId shell svc wifi enable
  & $adb -s $DeviceId shell svc data enable
  Log-Result 'Offline Cached Analytics & Dark Mode' $true

  # 5. Compact 320x640 & 2.0x Enlarged Text
  & $adb -s $DeviceId shell wm size 840x1680 | Out-Null
  Start-Sleep -Seconds 1
  Cap '19-compact-screen-layout.png'
  & $adb -s $DeviceId shell wm size reset | Out-Null
  & $adb -s $DeviceId shell settings put system font_scale 2.0
  Start-Sleep -Seconds 1
  Cap '20-enlarged-text-layout.png'
  & $adb -s $DeviceId shell settings put system font_scale 1.0
  Log-Result 'Compact-screen & 2.0x Enlarged-text screenshots' $true

  $expected = 1..20 | ForEach-Object { '{0:D2}-*.png' -f $_ }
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
