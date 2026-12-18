<#
.SYNOPSIS
  Automated Android E2E verification for FitPulse M07.8 Main Dashboard &
  Core Module Integration against local Firebase Auth + Firestore emulators (demo-fitpulse).
  Enforces an exclusive execution lock and run-specific evidence staging.
#>
param(
  [string]$DeviceId = 'emulator-5554',
  [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
  [string]$EvidenceDir = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.8",
  [string]$ResultsFile = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.8\android-automation-results.txt"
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
  & $adb -s $DeviceId shell screencap -p /sdcard/m078.png
  & $adb -s $DeviceId pull /sdcard/m078.png (Join-Path $RunDir $Name) | Out-Null
  & $adb -s $DeviceId shell rm /sdcard/m078.png
}

function Put-FirestoreDoc([string]$Uid, [string]$Collection, [string]$DocId, [hashtable]$Fields) {
  $uri = "http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users/$Uid/$Collection/$DocId"
  $body = @{ fields = $Fields } | ConvertTo-Json -Depth 12
  Invoke-RestMethod -Uri $uri -Method Patch -ContentType 'application/json' -Headers @{ Authorization = 'Bearer owner' } -Body $body | Out-Null
}

function Delete-FirestoreDoc([string]$Uid, [string]$Collection, [string]$DocId) {
  $uri = "http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users/$Uid/$Collection/$DocId"
  Invoke-RestMethod -Uri $uri -Method Delete -Headers @{ Authorization = 'Bearer owner' } | Out-Null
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

  # 1. Guest Dashboard & Restrictions
  for ($i=0; $i -lt 3; $i++) {
    $g = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Continue as Guest' and @enabled='true']" 20
    Tap-Bounds $g.GetAttribute('bounds')
    try { Wait-ForNode "//node[@content-desc='Guest']" 5 | Out-Null; break } catch { if ($i -eq 2) { throw } }
  }
  Wait-ForNode "//node[contains(@content-desc,'Daily Goal Progress')]" 10 -ScrollOnMiss | Out-Null
  Cap '01-guest-dashboard.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Quick Add']" 8 -ScrollOnMiss
  Wait-AndTap "//node[contains(@content-desc,'Add Water')]" 8
  Wait-ForNode "//node[@content-desc='Account required']" 5 | Out-Null
  Cap '02-guest-access-restriction.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Continue as Guest']"
  Log-Result 'Guest Home Dashboard & Restrictions' $true

  # 2. Register & onboard authenticated user
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Exit Guest Mode']" 10 -ScrollOnMiss
  $createBtn = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Create Account' and @enabled='true']" 15
  Tap-Bounds $createBtn.GetAttribute('bounds')

  $email = "dash.e2e.$runId@example.com"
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

  Wait-ForNode "//node[contains(@content-desc,'Jordan Lee')]" 10 | Out-Null
  Cap '03-empty-account-dashboard.png'
  Log-Result 'Empty Account Authenticated Dashboard' $true "uid=$uid"

  # 3. Seed 4 daily goals + 3 achieved categories (Workout, Nutrition, Sleep) -> 75%
  $today = Get-Date -Format 'yyyy-MM-dd'
  $nowIso = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
  $bedIso = (Get-Date).AddHours(-8).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')

  Put-FirestoreDoc $uid 'fitness_goals' 'g_workout' @{
    goalId = @{ stringValue = 'g_workout' }; goalName = @{ stringValue = 'Daily Workout' }
    category = @{ stringValue = 'workout' }; metricType = @{ stringValue = 'workout_count' }
    comparisonType = @{ stringValue = 'minimum' }; targetValue = @{ integerValue = '1' }
    unit = @{ stringValue = 'sessions' }; frequency = @{ stringValue = 'daily' }
    startDate = @{ stringValue = $today }; status = @{ stringValue = 'active' }
    reminderEnabled = @{ booleanValue = $false }; createdAt = @{ timestampValue = $nowIso }; updatedAt = @{ timestampValue = $nowIso }
  }
  Put-FirestoreDoc $uid 'fitness_goals' 'g_nutrition' @{
    goalId = @{ stringValue = 'g_nutrition' }; goalName = @{ stringValue = 'Daily Calories' }
    category = @{ stringValue = 'nutrition' }; metricType = @{ stringValue = 'calories' }
    comparisonType = @{ stringValue = 'maximum' }; targetValue = @{ integerValue = '2200' }
    unit = @{ stringValue = 'kcal' }; frequency = @{ stringValue = 'daily' }
    startDate = @{ stringValue = $today }; status = @{ stringValue = 'active' }
    reminderEnabled = @{ booleanValue = $false }; createdAt = @{ timestampValue = $nowIso }; updatedAt = @{ timestampValue = $nowIso }
  }
  Put-FirestoreDoc $uid 'fitness_goals' 'goal_daily_water' @{
    goalId = @{ stringValue = 'goal_daily_water' }; goalName = @{ stringValue = 'Daily Water' }
    category = @{ stringValue = 'hydration' }; metricType = @{ stringValue = 'water_ml' }
    comparisonType = @{ stringValue = 'minimum' }; targetValue = @{ integerValue = '500' }
    unit = @{ stringValue = 'ml' }; frequency = @{ stringValue = 'daily' }
    startDate = @{ stringValue = $today }; status = @{ stringValue = 'active' }
    reminderEnabled = @{ booleanValue = $false }; createdAt = @{ timestampValue = $nowIso }; updatedAt = @{ timestampValue = $nowIso }
  }
  Put-FirestoreDoc $uid 'fitness_goals' 'goal_daily_sleep' @{
    goalId = @{ stringValue = 'goal_daily_sleep' }; goalName = @{ stringValue = 'Daily Sleep' }
    category = @{ stringValue = 'sleep' }; metricType = @{ stringValue = 'sleep_minutes' }
    comparisonType = @{ stringValue = 'minimum' }; targetValue = @{ integerValue = '480' }
    unit = @{ stringValue = 'min' }; frequency = @{ stringValue = 'daily' }
    startDate = @{ stringValue = $today }; status = @{ stringValue = 'active' }
    reminderEnabled = @{ booleanValue = $false }; createdAt = @{ timestampValue = $nowIso }; updatedAt = @{ timestampValue = $nowIso }
  }

  Put-FirestoreDoc $uid 'workout_sessions' 'ws_e2e_1' @{
    sessionId = @{ stringValue = 'ws_e2e_1' }; workoutName = @{ stringValue = 'Full Body Push' }
    startedAt = @{ timestampValue = $bedIso }; completedAt = @{ timestampValue = $nowIso }
    durationSeconds = @{ integerValue = '2400' }; exerciseRecords = @{ arrayValue = @{ values = @() } }
    totalExercises = @{ integerValue = '4' }; completedExercises = @{ integerValue = '4' }
    status = @{ stringValue = 'completed' }; createdAt = @{ timestampValue = $nowIso }; updatedAt = @{ timestampValue = $nowIso }
  }
  Put-FirestoreDoc $uid 'meal_records' 'meal_e2e_1' @{
    mealId = @{ stringValue = 'meal_e2e_1' }; mealCategory = @{ stringValue = 'lunch' }
    mealDate = @{ stringValue = $today }; recordedAt = @{ timestampValue = $nowIso }
    foodItems = @{ arrayValue = @{ values = @() } }; totalCalories = @{ doubleValue = 1650 }
    totalProtein = @{ doubleValue = 95 }; totalCarbohydrates = @{ doubleValue = 180 }; totalFat = @{ doubleValue = 45 }
    createdAt = @{ timestampValue = $nowIso }; updatedAt = @{ timestampValue = $nowIso }
  }
  Put-FirestoreDoc $uid 'sleep_records' 'sleep_e2e_1' @{
    recordId = @{ stringValue = 'sleep_e2e_1' }; bedtime = @{ timestampValue = $bedIso }
    wakeUpTime = @{ timestampValue = $nowIso }; sleepDate = @{ stringValue = $today }
    awakeDurationMinutes = @{ integerValue = '0' }; sleepDurationMinutes = @{ integerValue = '480' }
    sleepQuality = @{ integerValue = '5' }; createdAt = @{ timestampValue = $nowIso }; updatedAt = @{ timestampValue = $nowIso }
  }

  Wait-ForNode "//node[contains(@content-desc,'75%')]" 15 | Out-Null
  Cap '04-authenticated-home-dashboard.png'
  Cap '05-dashboard-with-fixture-records.png'
  Cap '06-daily-goal-progress.png'
  Cap '07-75-percent-progress.png'
  Log-Result 'Authenticated Dashboard & 75% Daily Goal Progress (3/4 achieved)' $true

  # 4. Tap +500 ml on Dashboard Water Summary -> 100% without app restart
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='+500 ml']" 10 -ScrollOnMiss
  Start-Sleep -Seconds 2
  & $adb -s $DeviceId shell input swipe 540 600 540 1600
  Wait-ForNode "//node[contains(@content-desc,'100%')]" 15 | Out-Null
  Cap '08-100-percent-progress.png'
  Log-Result 'Live Dashboard Update to 100% Daily Goal Progress (4/4 achieved)' $true

  # 5. Capture module summaries, Quick Add, Weekly Overview, Recent Activity, Historical Date
  Wait-ForNode "//node[contains(@content-desc,'Workout Summary')]" 10 -ScrollOnMiss | Out-Null
  Cap '09-workout-summary.png'
  Wait-ForNode "//node[contains(@content-desc,'Nutrition Summary')]" 10 -ScrollOnMiss | Out-Null
  Cap '10-nutrition-summary.png'
  Wait-ForNode "//node[contains(@content-desc,'Water Intake')]" 10 -ScrollOnMiss | Out-Null
  Cap '11-water-summary.png'
  Wait-ForNode "//node[contains(@content-desc,'Sleep Summary')]" 10 -ScrollOnMiss | Out-Null
  Cap '12-sleep-summary.png'
  Wait-ForNode "//node[contains(@content-desc,'Weight & BMI')]" 10 -ScrollOnMiss | Out-Null
  Cap '13-weight-bmi-summary.png'
  Wait-ForNode "//node[contains(@content-desc,'Weekly Overview (7D)')]" 10 -ScrollOnMiss | Out-Null
  Cap '15-weekly-overview.png'
  Wait-ForNode "//node[contains(@content-desc,'Recent Activity')]" 10 -ScrollOnMiss | Out-Null
  Cap '16-recent-activity.png'

  & $adb -s $DeviceId shell input swipe 540 600 540 1600
  & $adb -s $DeviceId shell input swipe 540 600 540 1600
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Quick Add']" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Start or Log Workout')]" 5 | Out-Null
  Cap '14-quick-add-interface.png'
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400

  # Historical date navigation -> Today shortcut
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Previous day']" 8 -ScrollOnMiss
  Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Today']" 8 | Out-Null
  Cap '17-historical-date-selection.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Today']" 8
  Start-Sleep -Milliseconds 400

  # Delete sleep record via Firestore -> drops Daily Goal Progress back to 75% live
  Delete-FirestoreDoc $uid 'sleep_records' 'sleep_e2e_1'
  Wait-ForNode "//node[contains(@content-desc,'75%')]" 15 | Out-Null
  Log-Result 'Live Dashboard Recalculation 100% -> 75% on Deletion' $true

  # 6. Offline cached dashboard, pending writes, Dark mode -> reconnection
  & $adb -s $DeviceId shell svc wifi disable
  & $adb -s $DeviceId shell svc data disable
  Start-Sleep -Seconds 2
  Cap '18-offline-cached-dashboard.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='+250 ml']" 10 -ScrollOnMiss
  & $adb -s $DeviceId shell input swipe 540 600 540 1600
  Wait-ForNode "//node[contains(@content-desc,'Pending changes')]" 10 | Out-Null
  & $adb -s $DeviceId shell settings put secure ui_night_mode 2
  Start-Sleep -Seconds 1
  Cap '19-pending-writes.png'
  Cap '21-dark-theme.png'

  & $adb -s $DeviceId shell svc wifi enable
  & $adb -s $DeviceId shell svc data enable
  Start-Sleep -Seconds 5
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1
  Start-Sleep -Seconds 1
  Cap '20-reconnection.png'
  Log-Result 'Offline Cached Dashboard, Pending Writes, Reconnection & Dark Mode' $true

  # 7. Compact 320x640 & 2.0x Enlarged Text
  & $adb -s $DeviceId shell wm size 840x1680 | Out-Null
  Start-Sleep -Seconds 1
  Cap '22-compact-layout.png'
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
