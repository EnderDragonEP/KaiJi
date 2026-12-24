<#
Build KaiJi:
  .\build.ps1                 both of these ("all" says the same)
  .\build.ps1 windows [args]  dist\Kaiji\Kaiji.exe; args go to PyInstaller (needs: pip install pyinstaller)
  .\build.ps1 android [args]  dist\Kaiji-release.apk, the Android app; args go to flutter build apk,
                              e.g. --split-per-abi (needs Flutter and the Android SDK, see Kaiji.Mobile\README.md)
#>
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$target = if ($args) { $args[0] } else { 'all' }
$extra = @($args | Select-Object -Skip 1)
if ($target -notin 'all', 'windows', 'android') {
    throw "Can't build '$target'. Use .\build.ps1 for both apps, or .\build.ps1 windows or .\build.ps1 android for one."
}
if ($target -eq 'all' -and $extra) {
    throw "'$extra' is for one app's build: use .\build.ps1 windows $extra or .\build.ps1 android $extra."
}

function Build-Exe([string[]]$extra) {
    python Kaiji.Windows\tools\make_ico.py build\Kaiji.ico
    if ($LASTEXITCODE) { throw "Couldn't make the icon" }
    # kaiji_app lives in Kaiji.Windows; psycopg loads its libpq from psycopg_binary, which
    # PyInstaller only finds when told
    $env:PYTHONPATH = "$here\Kaiji.Windows;$env:PYTHONPATH"
    # The widget library's optional blur imports SciPy, Pillow and NumPy (Kaiji doesn't use it),
    # and SciPy in turn reaches an installed PyTorch: left in, they'd make the exe gigabytes.
    $unused = 'numpy', 'scipy', 'PIL', 'colorthief', 'torch', 'tkinter'
    pyinstaller --noconfirm --windowed --name Kaiji --icon "$here\build\Kaiji.ico" `
        --collect-submodules kaiji_app --collect-all psycopg_binary `
        --add-data "$here\Kaiji.Windows\kaiji_app\translations;kaiji_app\translations" `
        --exclude-module PySide6.QtWebEngineCore --exclude-module PySide6.QtQuick `
        @($unused | ForEach-Object { '--exclude-module', $_ }) `
        @extra Kaiji.Windows\Kaiji.pyw
    if ($LASTEXITCODE) { throw "PyInstaller failed" }
    # without them the exe starts all the same, but only in English
    if (-not (Test-Path dist\Kaiji\_internal\kaiji_app\translations\*.json)) { throw "The translations aren't in the exe" }
    # the licenses go with the exe
    Copy-Item LICENSE, THIRD_PARTY_NOTICES.md dist\Kaiji -Force
}

function Find-Flutter {
    # from PATH, or from %USERPROFILE%\flutter (where it was installed for Kaiji)
    if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
        $env:PATH = "$env:USERPROFILE\flutter\bin;$env:PATH"
    }
    if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
        throw "Flutter isn't on PATH: see Kaiji.Mobile\README.md. The PC app alone builds without it: .\build.ps1 windows"
    }
}

function Build-Apk([string[]]$extra) {
    $out = "$here\Kaiji.Mobile\build\app\outputs\flutter-apk"
    # clear out earlier APKs, so only what this build makes goes to dist
    Remove-Item "$out\app-*.apk" -ErrorAction SilentlyContinue
    Push-Location "$here\Kaiji.Mobile"
    try {
        flutter build apk @extra
        if ($LASTEXITCODE) { throw "flutter build apk failed" }
    } finally {
        Pop-Location
    }
    New-Item -ItemType Directory -Force dist | Out-Null
    # app-release.apk -> dist\Kaiji-release.apk, app-arm64-v8a-release.apk -> dist\Kaiji-arm64-v8a-release.apk
    foreach ($apk in Get-ChildItem "$out\app-*.apk") {
        $name = "Kaiji-" + $apk.Name.Substring(4)
        Copy-Item $apk.FullName "dist\$name" -Force
        Write-Host "Copied to dist\$name"
    }
}

# the environment changes above stay in this build, not in your session
$saved = @{ PATH = $env:PATH; PYTHONPATH = $env:PYTHONPATH }
Push-Location $here
try {
    if ($target -ne 'windows') { Find-Flutter }   # before the exe, which takes a while
    if ($target -ne 'android') { Build-Exe $extra }
    if ($target -ne 'windows') { Build-Apk $extra }
} finally {
    Pop-Location
    $env:PATH = $saved.PATH
    $env:PYTHONPATH = $saved.PYTHONPATH
}
