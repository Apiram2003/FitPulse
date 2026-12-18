<#
.SYNOPSIS
  Automated Android E2E verification for FitPulse M09 Offline Functionality,
  Synchronisation, Sync Centre, Logout Pending-Write Protection, and User A /
  User B Persistent Cache Isolation against local demo-fitpulse emulators.
  Includes a fail-closed Firebase emulator safety preflight.
#>
param(
  [string]$DeviceId = 'emulator-5554',
  [string]$ApkPath = 'build\app\outputs\flutter-apk\app-debug.apk',
  [string]$EvidenceDir = "$env:USERPROFILE\Documents\FitPulse-evidence\M09",
  [string]$ResultsFile = "$env:USERPROFILE\Documents\FitPulse-evidence\M09\android-automation-results.txt"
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
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Back']" 10
}

function Register-And-Onboard([string]$FullName, [string]$Email, [string]$Pass) {
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Create Account' and @enabled='true']" 15
  Type-IntoHint 'Full name' $FullName
  Type-IntoHint 'Email address' $Email
  Type-IntoHint 'Password' $Pass
  Type-IntoHint 'Confirm password' $Pass
  & $adb -s $DeviceId shell input swipe 540 1200 540 450
  Start-Sleep -Milliseconds 300
  Wait-AndTap "//node[@class='android.widget.CheckBox']" 15 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Register']" 15 -ScrollOnMiss

  Wait-ForNode "//node[@content-desc='Verify your email']" 15 | Out-Null
  Start-Sleep -Seconds 1
  $oob = Invoke-RestMethod -Method Get -Uri "http://127.0.0.1:9099/emulator/v1/projects/demo-fitpulse/oobCodes"
  $codeItem = $oob.oobCodes | Where-Object { $_.email -eq $Email -and $_.requestType -eq 'VERIFY_EMAIL' } | Select-Object -Last 1
  if ($null -eq $codeItem) { throw "No verification oobCode found for $Email" }
  Invoke-WebRequest -Uri $codeItem.oobLink -UseBasicParsing | Out-Null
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
  Wait-ForNode "//node[@content-desc='$FullName']" 15 | Out-Null
}

try {
  if (-not (Test-Path $ApkPath)) { throw "APK not found at $ApkPath" }

  # Fail-closed Firebase Emulator Safety Preflight
  try {
    Invoke-RestMethod -Method Delete -Uri "http://127.0.0.1:9099/emulator/v1/projects/demo-fitpulse/accounts" | Out-Null
    Invoke-RestMethod -Method Delete -Uri "http://127.0.0.1:8080/emulator/v1/projects/demo-fitpulse/databases/(default)/documents" | Out-Null
  } catch {
    throw "PREFLIGHT ABORT: Local Auth (:9099) and Firestore (:8080) emulators for demo-fitpulse are unreachable."
  }

  & $adb -s $DeviceId shell svc wifi enable | Out-Null
  & $adb -s $DeviceId shell svc data enable | Out-Null
  & $adb -s $DeviceId shell settings put system font_scale 1.0 | Out-Null
  & $adb -s $DeviceId shell "cmd uimode night no" | Out-Null

  & $adb -s $DeviceId uninstall $pkg | Out-Null
  & $adb -s $DeviceId install -r $ApkPath | Out-Null
  & $adb -s $DeviceId shell pm grant $pkg android.permission.POST_NOTIFICATIONS | Out-Null
  & $adb -s $DeviceId shell wm dismiss-keyguard | Out-Null
  & $adb -s $DeviceId logcat -c
  & $adb -s $DeviceId shell am start -W -n "$pkg/.MainActivity" | Out-Null
  $sdkLog = ''
  $emuOk = $false
  for ($p = 0; $p -lt 30; $p++) {
    Start-Sleep -Seconds 1
    $sdkLog = (& $adb -s $DeviceId logcat -d -s flutter) -join "`n"
    if ($sdkLog -match 'FitPulse SDK ready: fitpulse-apiram') {
      throw "PREFLIGHT ABORT: APK is connected to hosted fitpulse-apiram! Log: $sdkLog"
    }
    if ($sdkLog -match 'FitPulse EMULATOR mode active') {
      $emuOk = $true
      break
    }
  }
  if (-not $emuOk) {
    throw "PREFLIGHT ABORT: APK did not confirm local emulator mode within 30s! Log: $sdkLog"
  }
  Log-Result 'Fail-closed emulator safety preflight' $true

  # 1. Guest Mode offline verification & Sync Centre restriction
  & $adb -s $DeviceId shell svc wifi disable | Out-Null
  & $adb -s $DeviceId shell svc data disable | Out-Null
  Start-Sleep -Seconds 1
  for ($i=0; $i -lt 3; $i++) {
    $g = Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Continue as Guest' and @enabled='true']" 20
    Tap-Bounds $g.GetAttribute('bounds')
    try { Wait-ForNode "//node[@content-desc='Guest']" 5 | Out-Null; break } catch { if ($i -eq 2) { throw } }
  }
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]" 10
  Wait-AndTap "//node[contains(@content-desc,'Sync Centre')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='Account required']" 10 | Out-Null
  Save-Shot '01-guest-mode-isolation.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Continue as Guest']" 10
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Exit Guest Mode']" 10 -ScrollOnMiss
  & $adb -s $DeviceId shell svc wifi enable | Out-Null
  & $adb -s $DeviceId shell svc data enable | Out-Null
  Start-Sleep -Seconds 2
  Log-Result 'Guest Mode offline & Sync Centre restriction' $true

  # 2. User A onboarding & Online Sync Centre
  $emailA = "usera_$runId@example.com"
  $passA = 'UserAPass123!'
  Register-And-Onboard 'User Alpha' $emailA $passA

  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]" 10
  Wait-AndTap "//node[contains(@content-desc,'Sync Centre')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Synchronisation Overview')]" 10 | Out-Null
  Save-Shot '02-online-sync-centre.png'
  Tap-AppBarBack

  # 3. User A offline Water record + Offline Sync Centre + Logout pending warning + Offline restart
  & $adb -s $DeviceId shell svc wifi disable | Out-Null
  & $adb -s $DeviceId shell svc data disable | Out-Null
  Start-Sleep -Seconds 2

  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Health')]" 10
  Wait-AndTap "//node[contains(@content-desc,'Water Intake')]" 10 -ScrollOnMiss
  Wait-AndTap "//node[contains(@content-desc,'+500 ml') or contains(@content-desc,'500 ml')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'500 ml')]" 10 | Out-Null
  Save-Shot '03-offline-water-record.png'
  Tap-AppBarBack

  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]" 10
  Wait-AndTap "//node[contains(@content-desc,'Sync Centre')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Offline') or contains(@content-desc,'Pending')]" 10 | Out-Null
  Save-Shot '04-offline-sync-centre.png'
  Tap-AppBarBack

  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Logout']" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'Unsynchronised Changes')]" 10 | Out-Null
  Save-Shot '05-logout-pending-warning.png'
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Stay Signed In']" 10

  # Restart app process while STILL offline
  & $adb -s $DeviceId shell am force-stop $pkg
  Start-Sleep -Seconds 1
  & $adb -s $DeviceId shell am start -n "$pkg/.MainActivity" | Out-Null
  Start-Sleep -Seconds 6
  Wait-ForNode "//node[@content-desc='User Alpha']" 15 | Out-Null
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Health')]" 10
  Wait-AndTap "//node[contains(@content-desc,'Water Intake')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'500 ml')]" 10 | Out-Null
  Save-Shot '06-offline-restart-restored.png'
  Tap-AppBarBack
  Log-Result 'User A offline CRUD, pending logout protection & offline restart persistence' $true

  # 4. Reconnect, automatic/manual sync & local Firestore emulator document verification
  & $adb -s $DeviceId shell svc wifi enable | Out-Null
  & $adb -s $DeviceId shell svc data enable | Out-Null
  Start-Sleep -Seconds 3

  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]" 10
  Wait-AndTap "//node[contains(@content-desc,'Sync Centre')]" 10 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and (@content-desc='Sync Now' or @content-desc='Retry Sync')]" 10
  Wait-ForNode "//node[contains(@content-desc,'acknowledged') or contains(@content-desc,'Synchronised')]" 15 | Out-Null
  Save-Shot '07-reconnected-confirmed-sync.png'

  # Dark theme & 2.0x enlarged text on Sync Centre
  & $adb -s $DeviceId shell "cmd uimode night yes" | Out-Null
  Start-Sleep -Seconds 1
  Save-Shot '08-dark-theme-sync-centre.png'
  & $adb -s $DeviceId shell "cmd uimode night no" | Out-Null
  & $adb -s $DeviceId shell settings put system font_scale 2.0 | Out-Null
  Start-Sleep -Seconds 1
  Save-Shot '09-enlarged-text-sync-centre.png'
  & $adb -s $DeviceId shell settings put system font_scale 1.0 | Out-Null
  Start-Sleep -Seconds 1
  Tap-AppBarBack

  # Verify User A Firestore water_records doc in local emulator
  $emuHeaders = @{ Authorization = 'Bearer owner' }
  $signInBody = @{ email = $emailA; password = $passA; returnSecureToken = $true } | ConvertTo-Json
  $signInResp = Invoke-RestMethod -Method Post -Uri "http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake-api-key" -ContentType 'application/json' -Body $signInBody
  $uidA = $signInResp.localId
  $has500 = $false
  for ($r = 0; $r -lt 5; $r++) {
    $waterDocs = Invoke-RestMethod -Method Get -Uri "http://127.0.0.1:8080/v1/projects/fitpulse-apiram/databases/(default)/documents/users/$uidA/water_records" -Headers $emuHeaders
    $matches500 = @($waterDocs.documents | Where-Object { "$($_.fields.quantityMl.integerValue)" -eq '500' })
    if ($matches500.Count -ge 1) {
      $has500 = $true
      $docSample = $matches500 | Select-Object -First 1
      @(
        "collection=water_records",
        "quantityMl=$($docSample.fields.quantityMl.integerValue)",
        "recordDate=$($docSample.fields.recordDate.stringValue)",
        "recordedAt=$($docSample.fields.recordedAt.timestampValue)",
        "serverCreatedAt=$($docSample.fields.createdAt.timestampValue)"
      ) | Set-Content -Path (Join-Path $EvidenceDir 'emulator-water-doc.txt') -Encoding UTF8
      break
    }
    Start-Sleep -Seconds 1
  }
  Log-Result 'Reconnection, server acknowledgement & Firestore emulator document verification' $has500

  # 5. User A logout -> User B onboarding -> User B offline restart cache isolation -> User A re-login
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Logout']" 10 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Logout']" 10
  Wait-ForNode "//node[@class='android.widget.Button' and @content-desc='Create Account']" 15 | Out-Null

  $emailB = "userb_$runId@example.com"
  $passB = 'UserBPass123!'
  Register-And-Onboard 'User Beta' $emailB $passB
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Health')]" 10
  Wait-AndTap "//node[contains(@content-desc,'Water Intake')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'0 ml')]" 10 | Out-Null
  Save-Shot '10-user-b-isolation.png'
  Tap-AppBarBack

  # User B offline restart cannot see User A cached data
  & $adb -s $DeviceId shell svc wifi disable | Out-Null
  & $adb -s $DeviceId shell svc data disable | Out-Null
  Start-Sleep -Seconds 1
  & $adb -s $DeviceId shell am force-stop $pkg
  Start-Sleep -Seconds 1
  & $adb -s $DeviceId shell am start -n "$pkg/.MainActivity" | Out-Null
  Start-Sleep -Seconds 6
  Wait-ForNode "//node[@content-desc='User Beta']" 15 | Out-Null
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Health')]" 10
  Wait-AndTap "//node[contains(@content-desc,'Water Intake')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'0 ml')]" 10 | Out-Null
  Save-Shot '11-user-b-offline-restart-isolation.png'
  Tap-AppBarBack
  Log-Result 'User A / User B persistent cache isolation across logout & offline restart' $true

  # Reconnect, User B logout, User A re-login
  & $adb -s $DeviceId shell svc wifi enable | Out-Null
  & $adb -s $DeviceId shell svc data enable | Out-Null
  Start-Sleep -Seconds 2
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'More')]" 10
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Logout']" 10 -ScrollOnMiss
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Logout']" 10
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Sign In']" 15
  Type-IntoHint 'Email address' $emailA
  Type-IntoHint 'Password' $passA
  Wait-AndTap "//node[@class='android.widget.Button' and @content-desc='Sign In']" 10 -ScrollOnMiss
  Wait-ForNode "//node[@content-desc='User Alpha']" 15 | Out-Null
  Wait-AndTap "//node[@class='android.widget.Button' and starts-with(@content-desc,'Health')]" 10
  Wait-AndTap "//node[contains(@content-desc,'Water Intake')]" 10 -ScrollOnMiss
  Wait-ForNode "//node[contains(@content-desc,'500 ml')]" 10 | Out-Null
  Save-Shot '12-user-a-relogin-restored.png'
  Log-Result 'User A re-login restores only User A records' $true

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
    Write-Host "All M09 Android E2E checks passed. Evidence promoted to $EvidenceDir"
  }

  if ($null -ne $lockStream) { $lockStream.Dispose() }
  if (Test-Path $lockPath) { Remove-Item $lockPath -Force -ErrorAction SilentlyContinue }
}
