param(
    [string]$DeviceId = 'emulator-5554'
)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$sdk = $env:ANDROID_HOME
if (-not $sdk) { $sdk = $env:ANDROID_SDK_ROOT }
if (-not $sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android/Sdk' }
$adb = Join-Path $sdk 'platform-tools/adb.exe'
$aapt = Get-ChildItem -LiteralPath (Join-Path $sdk 'build-tools') -Directory |
    Where-Object { $_.Name -match '^\d+\.\d+\.\d+$' } |
    Sort-Object { [version]$_.Name } -Descending |
    ForEach-Object { Join-Path $_.FullName 'aapt.exe' } |
    Where-Object { Test-Path -LiteralPath $_ } |
    Select-Object -First 1
if (-not $aapt) { throw 'Android SDK Build-Tools bulunamadı.' }

$oldTestApp = $env:GUNLUK_TEST_APP
$removeTestApp = $false
$testPackage = 'com.example.gunluk.test'
Push-Location -LiteralPath $project
try {
    $env:GUNLUK_TEST_APP = '1'
    $target = 'integration_test/agenda_flow_test.dart'
    flutter build apk --debug --target $target
    if ($LASTEXITCODE -ne 0) { throw 'Android test paketi derlenemedi.' }

    $apk = (Resolve-Path -LiteralPath 'build/app/outputs/flutter-apk/app-debug.apk').Path
    $package = & $aapt dump badging $apk | Select-String '^package:'
    if ($LASTEXITCODE -ne 0 -or $package.Line -notmatch "^package: name='com\.example\.gunluk\.test'") {
        throw 'APK ayrı test kimliğine sahip değil. Kurulum durdu.'
    }
    $installedPath = & $adb -s $DeviceId shell pm path $testPackage
    & $adb -s $DeviceId install -r -g $apk
    if ($LASTEXITCODE -ne 0) { throw 'Android test paketi yüklenemedi.' }
    $removeTestApp = ($installedPath -join '') -notmatch '^package:'

    flutter test $target -d $DeviceId
    if ($LASTEXITCODE -ne 0) { throw 'Android cihaz testleri başarısız.' }
} finally {
    if ($removeTestApp) { & $adb -s $DeviceId uninstall $testPackage | Out-Null }
    Pop-Location
    if ($null -eq $oldTestApp) {
        Remove-Item Env:GUNLUK_TEST_APP -ErrorAction SilentlyContinue
    } else {
        $env:GUNLUK_TEST_APP = $oldTestApp
    }
}
