<#
.SYNOPSIS
  Automated Android E2E verification for FitPulse M07.3 Nutrition Management
  against local Firebase Auth + Firestore emulators (demo-fitpulse).
#>
param(
  [string]$DeviceId = 'emulator-5554',
  [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
  [string]$EvidenceDir = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.3",
  [string]$ResultsFile = "$env:USERPROFILE\Documents\FitPulse-evidence\M07.3\android-automation-results.txt"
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
  & $adb -s $DeviceId shell screencap -p /sdcard/m073.png
  & $adb -s $DeviceId pull /sdcard/m073.png (Join-Path $EvidenceDir $Name) | Out-Null
  & $adb -s $DeviceId shell rm /sdcard/m073.png
}

function Get-FirestoreDocs([string]$Uid, [string]$Collection) {
  $uri = "http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users/$Uid/$Collection`?pageSize=50"
  $res = Invoke-RestMethod -Uri $uri -Headers @{ Authorization = 'Bearer owner' }
  return ,([object[]]@($res.documents | Where-Object { $_ -ne $null }))
}

function Get-FirestoreCount([string]$Uid, [string]$Collection) {
  return (Get-FirestoreDocs $Uid $Collection).Length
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

  # 1. Guest Nutrition Dashboard, Food Library, Calculator & Guest Restriction
  for ($i=0; $i -lt 3; $i++) {
    $g = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Continue as Guest' and @enabled='true']" 20
    Tap-Bounds $g.GetAttribute('bounds')
    try { Wait-ForNode "//node[@content-desc='Guest']" 5 | Out-Null; break } catch { if ($i -eq 2) { throw } }
  }
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Nutrition')]"
  Wait-ForNode "//node[contains(@content-desc,'Sample Guest Data')]" 10 | Out-Null
  Cap '01-guest-nutrition-dashboard.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Meal']"
  Wait-ForNode "//node[@content-desc='Account required']" 5 | Out-Null
  Cap '04-guest-account-required.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Continue as Guest']"

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Food Library']"
  Wait-ForNode "//node[contains(@content-desc,'Steamed White Rice')]" 10 | Out-Null
  Cap '02-guest-food-library.png'
  Wait-AndTap "//node[contains(@content-desc,'Steamed White Rice')]"
  Wait-ForNode "//node[contains(@content-desc,'Nutrition for')]" 8 | Out-Null
  Cap '03-guest-food-details-calculator.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Close']"
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 500
  Log-Result 'Guest nutrition dashboard, food library, calculator & restrictions' $true

  # 2. Exit Guest Mode & register authenticated user via Auth Emulator
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Exit Guest Mode']" 10 -ScrollOnMiss
  $createBtn = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Create Account' and @enabled='true']" 15
  Tap-Bounds $createBtn.GetAttribute('bounds')

  $runId = Get-Date -Format 'yyyyMMddHHmmss'
  $email = "nutrition.e2e.$runId@example.com"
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

  # Find newly created UID in Firestore emulator
  $usersRes = Invoke-RestMethod -Uri 'http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users?pageSize=100' -Headers @{ Authorization = 'Bearer owner' }
  $uid = (($usersRes.documents | Where-Object { $_.fields.email.stringValue -eq $email } | Select-Object -First 1).name -split '/')[-1]
  if ([string]::IsNullOrWhiteSpace($uid)) { throw "Could not locate Firestore user for $email" }

  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Nutrition')]"
  Wait-ForNode "//node[contains(@content-desc,'Daily Nutrition Summary')]" 10 | Out-Null
  Cap '05-auth-nutrition-dashboard.png'
  Log-Result 'Authenticated Nutrition Dashboard' $true "uid=$uid"

  # 3. Custom Food Create & Edit + Favourite
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Food Library']"
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Custom Food']" 10
  Type-IntoHint 'Food name' 'Jackfruit Seed Curry'
  Type-IntoHint 'Calories per 100 g (kcal)' '140'
  Type-IntoHint 'Protein per 100 g' '4'
  Type-IntoHint 'Carbohydrates per 100 g' '22'
  Type-IntoHint 'Fat per 100 g' '3'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 10
  Wait-ForNode "//node[contains(@content-desc,'Jackfruit Seed Curry')]" 10 | Out-Null
  Cap '06-custom-food-created.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Edit custom food']" 8
  Type-IntoHint 'Food name' 'Jackfruit Seed Curry Updated' -Replace
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save']" 10
  Wait-ForNode "//node[contains(@content-desc,'Jackfruit Seed Curry Updated')]" 10 | Out-Null
  Cap '07-custom-food-edited.png'
  $cfDocs = Get-FirestoreDocs $uid 'custom_foods'
  if ($cfDocs.Length -ne 1) { throw "Expected 1 custom_foods doc, got $($cfDocs.Length)" }
  if ($cfDocs[0].fields.foodName.stringValue -ne 'Jackfruit Seed Curry Updated') {
    throw "Unexpected custom food name: $($cfDocs[0].fields.foodName.stringValue)"
  }
  Log-Result 'Custom Food Create & Edit (Firestore fields verified)' $true "name=$($cfDocs[0].fields.foodName.stringValue)"

  # Toggle favourite on custom food
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add favourite']" 8
  Start-Sleep -Seconds 1
  $favCount = Get-FirestoreCount $uid 'favourite_foods'
  if ($favCount -lt 1) { throw "Expected >=1 favourite_foods doc, got $favCount" }
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Favourite Foods']" 8
  Wait-ForNode "//node[contains(@content-desc,'Jackfruit Seed Curry Updated')]" 10 | Out-Null
  Cap '08-favourite-foods.png'
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Log-Result 'Favourite Foods Add & Browse (Firestore verified)' $true "count=$favCount"

  # 4. Add Meal (2 food items) & Edit Meal
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Meal']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Food Item']" 8
  Wait-AndTap "//node[contains(@content-desc,'Jackfruit Seed Curry Updated')]" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Food Item']" 8
  Wait-AndTap "//node[contains(@content-desc,'Steamed White Rice')]" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add']" 8
  Cap '09-add-meal-multi-items.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save Meal']" 12 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Daily Nutrition Summary')]" 10 | Out-Null
  $mealCount = Get-FirestoreCount $uid 'meal_records'
  if ($mealCount -ne 1) { throw "Expected 1 meal_records doc, got $mealCount" }
  Log-Result 'Meal Record Create with Multiple Foods (Firestore verified)' $true

  # 5. Meal Planner -> Create & Mark Consumed Atomically
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Meal Planner']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Create Meal Plan']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Food Item']" 8
  Wait-AndTap "//node[contains(@content-desc,'Steamed White Rice')]" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save Meal Plan']" 12 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Mark Consumed']" 10 | Out-Null
  Cap '12-meal-planner.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Mark Consumed']" 8
  Wait-ForNode "//node[@content-desc='Consumed']" 10 | Out-Null
  Cap '13-meal-plan-consumed.png'
  $planDocs = Get-FirestoreDocs $uid 'meal_plans'
  $mealDocsAfterPlan = Get-FirestoreDocs $uid 'meal_records'
  if ($planDocs.Length -ne 1 -or $mealDocsAfterPlan.Length -ne 2) {
    throw "Expected 1 meal_plan and 2 meal_records, got $($planDocs.Length) / $($mealDocsAfterPlan.Length)"
  }
  if ($planDocs[0].fields.status.stringValue -ne 'consumed') {
    throw "Expected meal_plan status=consumed, got $($planDocs[0].fields.status.stringValue)"
  }
  $detId = $planDocs[0].fields.consumedMealId.stringValue
  $detMeal = $mealDocsAfterPlan | Where-Object { ($_.name -split '/')[-1] -eq $detId }
  if ($null -eq $detMeal) { throw "Deterministic meal record $detId not found" }
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Log-Result 'Meal Planner Create & Atomic Consumption (Firestore verified)' $true

  # 6. Nutrition History, Meal Details, Edit & Delete Confirmation
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Nutrition History']" 8
  Wait-ForNode "//node[contains(@content-desc,'Daily Summary')]" 10 | Out-Null
  Cap '14-nutrition-history-summary.png'
  Wait-AndTap "//node[contains(@content-desc,'Jackfruit Seed Curry Updated')]" 8
  Wait-ForNode "//node[@content-desc='Food Items']" 8 | Out-Null
  Cap '10-meal-details.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Edit']" 8
  Type-IntoHint 'Notes (optional)' 'Post-workout lunch'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save Changes']" 12 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Daily Summary')]" 10 | Out-Null
  Cap '11-meal-edited.png'

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete meal']" 8
  Wait-ForNode "//node[@content-desc='Delete meal record?']" 5 | Out-Null
  Cap '15-meal-delete-confirmation.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete']" 5
  Start-Sleep -Seconds 2
  $mealCountAfterDelete = Get-FirestoreCount $uid 'meal_records'
  if ($mealCountAfterDelete -ne 1) { throw "Expected 1 meal_records doc after delete, got $mealCountAfterDelete" }
  & $adb -s $DeviceId shell input keyevent 4
  Start-Sleep -Milliseconds 400
  Log-Result 'Nutrition History, Meal Edit & Delete Confirmation (Firestore verified)' $true

  # 7. Offline Meal Create, Edit & Delete + Pending Writes + Dark Theme -> Reconnection
  & $adb -s $DeviceId shell svc wifi disable
  & $adb -s $DeviceId shell svc data disable
  Start-Sleep -Seconds 2
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Meal']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add Food Item']" 8
  Wait-AndTap "//node[contains(@content-desc,'Steamed White Rice')]" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Add']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save Meal']" 12 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Pending changes']" 10 | Out-Null
  & $adb -s $DeviceId shell settings put secure ui_night_mode 2
  Start-Sleep -Seconds 1
  Cap '16-offline-pending-writes-dark.png'

  # Offline meal edit
  Wait-AndTap "//node[contains(@content-desc,'Steamed White Rice')]" 8
  Type-IntoHint 'Notes (optional)' 'Offline edited note'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Save Changes']" 12 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Pending changes']" 10 | Out-Null
  Cap '18-offline-meal-edited-dark.png'

  # Offline meal delete
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete meal']" 8
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Delete']" 5
  Start-Sleep -Seconds 2
  Cap '19-offline-meal-deleted-dark.png'

  & $adb -s $DeviceId shell svc wifi enable
  & $adb -s $DeviceId shell svc data enable
  Start-Sleep -Seconds 5
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1
  Start-Sleep -Seconds 1
  Cap '17-reconnected-synced.png'
  $mealCountFinal = Get-FirestoreCount $uid 'meal_records'
  if ($mealCountFinal -ne 1) { throw "Expected 1 meal_record after offline create+edit+delete+reconnect, got $mealCountFinal" }
  Log-Result 'Offline Meal Create, Edit, Delete, Pending Writes, Reconnection & Dark Mode (Firestore verified)' $true
}
finally {
  & $adb -s $DeviceId shell settings put secure ui_night_mode 1 | Out-Null
  & $adb -s $DeviceId shell svc wifi enable | Out-Null
  & $adb -s $DeviceId shell svc data enable | Out-Null
  $results | Set-Content -Path $ResultsFile -Encoding UTF8
  $results
}
