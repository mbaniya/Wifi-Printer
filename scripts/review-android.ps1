# Use an already running, clean Android Studio virtual device only.
param([string]$Folder = ".", [string]$Serial = "", [ValidateSet("Home","Office","Preview","Printers","Settings","Crop","History","Setup","Scanner")][string]$Screen = "Home")
$ErrorActionPreference = "Stop"
$Sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } elseif ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } else { Join-Path $env:LOCALAPPDATA "Android\Sdk" }
$Adb = Join-Path $Sdk "platform-tools\adb.exe"
if (!(Test-Path $Adb)) { throw "Install Android Studio SDK Platform Tools first." }
$Available = @(& $Adb devices | ForEach-Object { if ($_ -match '^(emulator-[0-9]+)\s+device$') { $Matches[1] } })
if (!$Serial -and $Available.Count -eq 1) { $Serial = $Available[0] }
if (!$Serial -or $Serial -notin $Available) { throw "Start one emulator or select it with -Serial emulator-5554." }
$Virtual = (& $Adb -s $Serial shell getprop ro.kernel.qemu)
if ("$Virtual".Trim() -ne "1") { throw "This script accepts Android emulators only." }
$Apks = @(Get-ChildItem -Path $Folder -File -Recurse -Filter app-debug.apk)
if ($Apks.Count -ne 1) { throw "Select the extracted Android-preview folder with one app-debug.apk." }
$Package = "org.wifiprinter.mobile"
$Installed = & $Adb -s $Serial shell pm path $Package
if (!$Installed) {
    & $Adb -s $Serial install $Apks[0].FullName
    if ($LASTEXITCODE) { throw "Install failed. Check the emulator." }
} else {
    Write-Host "Using the existing app. Choose a fresh emulator to test a different build."
}
& $Adb -s $Serial shell am start -S -W -n "$Package/.MainActivity" --es review $Screen
if ($LASTEXITCODE) { throw "Could not open the preview." }
