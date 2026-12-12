#requires -Version 5.1
[CmdletBinding()]
param([switch]$SetupOnly)

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Run this script on Windows.' }
$projectDir = Split-Path -Parent $PSScriptRoot
$config = Get-Content (Join-Path $PSScriptRoot 'ci/desktop_build.json') -Raw | ConvertFrom-Json
$sdkDir = Join-Path $projectDir '.toolchains/flutter'
$git = (Get-Command git -ErrorAction Stop).Source
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
if (!(Test-Path $vswhere)) {
    throw 'Install Visual Studio 2022 with the Desktop development with C++ workload, then run again.'
}
$visualStudio = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (!$visualStudio) { throw 'Visual Studio Desktop development with C++ is missing.' }

function Invoke-Checked {
    param([string]$Command, [string[]]$ToolArguments)
    & $Command @ToolArguments
    if ($LASTEXITCODE -ne 0) { throw "Command failed ($LASTEXITCODE): $Command $ToolArguments" }
}

# Keep PATH, mirrors, cache and Git transport settings local to this invocation.
$environmentNames = @('PATH', 'PUB_CACHE', 'PUB_HOSTED_URL', 'FLUTTER_STORAGE_BASE_URL',
    'GIT_LFS_SKIP_SMUDGE', 'GIT_CONFIG_COUNT', 'GIT_CONFIG_KEY_0', 'GIT_CONFIG_VALUE_0',
    'GIT_CONFIG_KEY_1', 'GIT_CONFIG_VALUE_1', 'GIT_CONFIG_KEY_2', 'GIT_CONFIG_VALUE_2')
$previousEnvironment = @{}
foreach ($name in $environmentNames) {
    $previousEnvironment[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
}
Push-Location $projectDir
try {
    $env:GIT_LFS_SKIP_SMUDGE = '1'
    $env:GIT_CONFIG_COUNT = '3'
    $env:GIT_CONFIG_KEY_0 = 'http.sslBackend'
    $env:GIT_CONFIG_VALUE_0 = 'openssl'
    $env:GIT_CONFIG_KEY_1 = 'http.version'
    $env:GIT_CONFIG_VALUE_1 = 'HTTP/1.1'
    $env:GIT_CONFIG_KEY_2 = 'core.longpaths'
    $env:GIT_CONFIG_VALUE_2 = 'true'
    $env:PUB_HOSTED_URL = 'https://pub.flutter-io.cn'
    $env:FLUTTER_STORAGE_BASE_URL = 'https://storage.flutter-io.cn'
    $env:PUB_CACHE = Join-Path $projectDir '.toolchains/pub-cache'

    if (!(Test-Path (Join-Path $sdkDir '.git'))) {
        New-Item -ItemType Directory -Path $sdkDir -Force | Out-Null
        Invoke-Checked $git @('init', $sdkDir)
        Invoke-Checked $git @('-C', $sdkDir, 'remote', 'add', 'origin', $config.flutter_repository)
    }
    $remote = & $git -C $sdkDir remote get-url origin
    if ($LASTEXITCODE -ne 0 -or $remote -ne $config.flutter_repository) {
        throw 'Managed Flutter SDK has an unexpected Git remote.'
    }
    $current = ''
    if (Test-Path (Join-Path $sdkDir 'bin/flutter.bat')) {
        $current = & $git -C $sdkDir rev-parse HEAD
        if ($LASTEXITCODE -ne 0) { throw 'Cannot read managed SDK revision.' }
    }
    if ($current -ne $config.flutter_revision) {
        $tagRef = 'refs/tags/{0}:refs/tags/{0}' -f $config.flutter_version_tag
        Invoke-Checked $git @('-C', $sdkDir, 'fetch', '--depth=64', 'origin', $config.flutter_revision, $tagRef)
        Invoke-Checked $git @('-C', $sdkDir, 'checkout', '--detach', $config.flutter_revision)
    }
    $env:PATH = (Join-Path $sdkDir 'bin') + ';' + $env:PATH
    $flutter = Join-Path $sdkDir 'bin/flutter.bat'
    $dart = Join-Path $sdkDir 'bin/dart.bat'
    Invoke-Checked $flutter @('config', '--no-enable-ohos', '--enable-windows-desktop')
    Invoke-Checked $flutter @('precache', '--windows')
    if ($SetupOnly) {
        Invoke-Checked $flutter @('doctor', '-v')
        Write-Host 'SDK ready. Run tool/build_windows.ps1 to build.'
    } else {
        for ($attempt = 1; $attempt -le 3; $attempt++) {
            & $flutter pub get
            if ($LASTEXITCODE -eq 0) { break }
            if ($attempt -eq 3) { throw 'Dependency download failed after 3 attempts.' }
            Start-Sleep -Seconds ($attempt * 15)
        }
        Invoke-Checked $dart @('run', 'build_runner', 'build', '--delete-conflicting-outputs', '--build-filter=lib/models/**')
        Invoke-Checked $flutter @('build', 'windows', '--release', '--no-pub', '--tree-shake-icons',
            '--split-debug-info=build/symbols/windows', '--dart-define=USE_LOCAL_API=false')
        $releaseDir = Join-Path $projectDir 'build/windows/x64/runner/Release'
        $zipPath = Join-Path $projectDir 'build/windows/Transient-Music-windows-x64.zip'
        Compress-Archive -Path (Join-Path $releaseDir '*') -DestinationPath $zipPath -Force
        Write-Host "Release: $releaseDir"
        Write-Host "ZIP: $zipPath"
    }
} finally {
    Pop-Location
    foreach ($name in $environmentNames) {
        [Environment]::SetEnvironmentVariable($name, $previousEnvironment[$name], 'Process')
    }
}
