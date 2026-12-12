#requires -Version 5.1
[CmdletBinding()]
param([ValidateSet('x64', 'arm64')][string]$Arch = 'x64')

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Windows packaging requires a Windows host.' }
$projectDir = Split-Path -Parent $PSScriptRoot
$releaseDir = Join-Path $projectDir "build/windows/$Arch/runner/Release"
$outputDir = Join-Path $projectDir 'build/dist'
if (!(Test-Path (Join-Path $releaseDir 'transientmobile.exe'))) {
    throw "Build the Windows release first: $releaseDir"
}
if (!(Test-Path (Join-Path $releaseDir 'just_audio_windows_plugin.dll'))) {
    throw 'The just_audio Windows playback backend is missing. Run flutter pub get and rebuild the Windows release before packaging.'
}

# Inno Setup is preinstalled on GitHub's Windows runners. Locally it only needs
# to be installed once; no PATH changes are necessary.
$compiler = Get-Command ISCC.exe -ErrorAction SilentlyContinue
$iscc = if ($compiler) { $compiler.Source } else { $null }
foreach ($base in @(${env:ProgramFiles(x86)}, $env:ProgramFiles, $env:LOCALAPPDATA)) {
    if ($base -and !$iscc) {
        $candidate = Join-Path $base 'Inno Setup 6/ISCC.exe'
        if (Test-Path $candidate) { $iscc = $candidate }
    }
}
if (!$iscc -and $env:LOCALAPPDATA) {
    $candidate = Join-Path $env:LOCALAPPDATA 'Programs/Inno Setup 6/ISCC.exe'
    if (Test-Path $candidate) { $iscc = $candidate }
}
if (!$iscc) {
    throw 'Install Inno Setup 6.3 or newer (winget install --id JRSoftware.InnoSetup -e), then run tool/package_windows.ps1 again.'
}

$versionMatch = [regex]::Match((Get-Content (Join-Path $projectDir 'pubspec.yaml') -Raw),
    '(?m)^version:\s*["'']?(\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.+-]+)?)')
if (!$versionMatch.Success) { throw 'Cannot read version from pubspec.yaml.' }
$version = $versionMatch.Groups[1].Value
$fileVersion = ($version -split '[-+]')[0]
New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
$staging = Join-Path $projectDir "build/packaging/windows-$Arch"
if (Test-Path $staging) { Remove-Item -Recurse -Force $staging }
$appDir = Join-Path $staging 'Transient Music'
New-Item -ItemType Directory -Force -Path $appDir | Out-Null
Copy-Item (Join-Path $releaseDir '*') $appDir -Recurse -Force

# Ship the app-local Visual C++ runtime with both formats, so a clean Windows
# machine does not need a separate administrator-only runtime installation.
$runtimeNames = @('msvcp140.dll', 'vcruntime140.dll')
if ($Arch -eq 'x64') { $runtimeNames += 'vcruntime140_1.dll' }
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
if (Test-Path $vswhere) {
    $visualStudio = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if ($LASTEXITCODE -ne 0) { throw 'Cannot locate Visual C++ redistributables.' }
    if ($visualStudio) {
        $redistRoot = Join-Path $visualStudio 'VC/Redist/MSVC'
        $versions = Get-ChildItem $redistRoot -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^\d+\.\d+\.\d+$' } |
            Sort-Object { [version]$_.Name } -Descending
        foreach ($redist in $versions) {
            $crtDir = Get-ChildItem (Join-Path $redist.FullName $Arch) -Directory -Filter 'Microsoft.VC*.CRT' -ErrorAction SilentlyContinue |
                Select-Object -First 1
            if ($crtDir) {
                Copy-Item (Join-Path $crtDir.FullName '*.dll') $appDir -Force
                break
            }
        }
    }
}
foreach ($dll in $runtimeNames) {
    if (!(Test-Path (Join-Path $appDir $dll))) {
        throw "Missing Visual C++ runtime $dll. Install the Visual Studio C++ redistributable component, or copy the matching runtime DLLs into $releaseDir."
    }
}

$symbolsDir = Join-Path $projectDir 'build/symbols/windows/native'
Get-ChildItem $appDir -Filter '*.pdb' -Recurse | ForEach-Object {
    $relative = $_.FullName.Substring($appDir.Length + 1)
    $destination = Join-Path $symbolsDir $relative
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destination) | Out-Null
    Copy-Item $_.FullName $destination -Force
    Remove-Item $_.FullName
}
$zipPath = Join-Path $outputDir "Transient-Music-windows-$Arch.zip"
Compress-Archive -Path $appDir -DestinationPath $zipPath -CompressionLevel Optimal -Force
& $iscc '/Qp' "/DAppVersion=$version" "/DFileVersion=$fileVersion" "/DTargetArch=$Arch" "/DProjectDir=$projectDir" "/DBundleDir=$appDir" "/DPackageDir=$outputDir" (Join-Path $PSScriptRoot 'packaging/windows.iss')
if ($LASTEXITCODE -ne 0) { throw "Inno Setup failed with exit code $LASTEXITCODE." }
$installerPath = Join-Path $outputDir "Transient-Music-windows-$Arch-Setup.exe"
if (!(Test-Path $installerPath)) { throw "Installer was not produced: $installerPath" }
Write-Host "ZIP: $zipPath"
Write-Host "Installer: $installerPath"
