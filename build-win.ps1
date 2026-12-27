#requires -Version 5.1
# Build a local x64 portable archive. No upload, installer, or machine-wide changes.
# Requires Git for Windows, Visual Studio with Desktop development with C++,
# Windows SDK, permission to create symlinks, and network access for dependencies.
$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT' -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64') {
    throw 'Use x64 PowerShell on Windows x64.'
}
if (-not (Get-Command git.exe -ErrorAction SilentlyContinue)) {
    throw 'Install Git for Windows and make git.exe available on PATH.'
}

$manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'pubspec.yaml') -Raw -Encoding UTF8
if ($manifest -notmatch '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)') {
    throw 'Missing version in pubspec.yaml.'
}
$name = $Matches[1]
$code = [int]$Matches[2]
if ($manifest -notmatch '(?m)^  flutter: *([0-9]+\.[0-9]+\.[0-9]+)\s*$') {
    throw 'Missing exact Flutter SDK version in pubspec.yaml.'
}
$version = $Matches[1]

# build.ps1 requires a full Git history and GITHUB_ENV. A source zip has neither.
# Keep its pubspec build number and the upstream base revision in that case.
$revision = '661ebe469622f7719872b1a0b9b21155d0b3ac4c'
if (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.git')) {
    $revision = git -C $PSScriptRoot rev-parse HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Cannot read the project commit.' }
    if ((git -C $PSScriptRoot rev-parse --is-shallow-repository) -eq 'false') {
        $code = [int](git -C $PSScriptRoot rev-list --count HEAD)
    }
}

$original = @{}
foreach ($key in @('PATH','FLUTTER_ROOT','PUB_CACHE','LOCALAPPDATA','GITHUB_WORKSPACE',
    'PUB_HOSTED_URL','CI','FLUTTER_SUPPRESS_ANALYTICS','GIT_AUTHOR_NAME','GIT_AUTHOR_EMAIL','GIT_COMMITTER_NAME','GIT_COMMITTER_EMAIL')) {
    $original[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
}
$work = Join-Path ([IO.Path]::GetTempPath()) ('pn-' + [Guid]::NewGuid().ToString('N').Substring(0, 12))
$project = Join-Path $work 'app'
$sdk = Join-Path $work 'sdk'
$local = Join-Path $work 'local'
$utf8 = [Text.UTF8Encoding]::new($false)
New-Item -ItemType Directory -Path $work | Out-Null
Push-Location -LiteralPath $work
try {
    Write-Host "Working in an isolated directory: $work"
    New-Item -ItemType Directory -Path $project | Out-Null
    # Check the same directory-symlink capability Flutter's plugin loader uses,
    # before downloading the SDK. Never change the system Developer Mode setting.
    & "$env:SystemRoot\System32\cmd.exe" /d /c mklink /D plugin-link app | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw 'Cannot create a directory symlink. Check Windows Developer Mode and your TEMP drive permissions.'
    }
    & "$env:SystemRoot\System32\cmd.exe" /d /c rmdir plugin-link
    if ($LASTEXITCODE -ne 0) { throw 'Cannot remove the temporary symlink.' }
    foreach ($item in @('assets','lib','pubspec.yaml','pubspec.lock','LICENSE')) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $item) -Destination $project -Recurse
    }
    # Do not copy any old Flutter plugin symlinks or CMake caches.
    robocopy.exe (Join-Path $PSScriptRoot 'windows') (Join-Path $project 'windows') /E /XD ephemeral /XJ /NFL /NDL /NJH /NJS /R:1 /W:1
    if ($LASTEXITCODE -ge 8) { throw 'Cannot stage the Windows runner.' }

    # Upstream patch.ps1 modifies Flutter itself. Never patch an installed SDK.
    Write-Host "Downloading Flutter $version..."
    git clone --depth 1 --branch $version --single-branch https://github.com/flutter/flutter.git $sdk
    if ($LASTEXITCODE -ne 0) { throw "Unable to clone Flutter $version." }
    $env:CI = 'true'
    $env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
    $env:FLUTTER_ROOT = $sdk
    $env:PATH = "$sdk\bin;$env:PATH"
    $env:GITHUB_WORKSPACE = $project
    # patch.ps1 hardcodes LOCALAPPDATA/Pub/Cache/hosted/pub.dev and removes
    # material_ui there, so PUB_CACHE alone does not isolate the patch.
    $env:LOCALAPPDATA = $local
    $env:PUB_CACHE = Join-Path $local 'Pub\Cache'
    $env:PUB_HOSTED_URL = 'https://pub.dev'
    New-Item -ItemType Directory -Path "$env:PUB_CACHE\hosted\pub.dev" -Force | Out-Null
    Set-Location -LiteralPath $project
    & "$sdk\bin\flutter.bat" --version
    if ($LASTEXITCODE -ne 0) { throw 'Flutter SDK setup failed.' }
    & "$project\lib\scripts\patch.ps1" windows
    # patch.ps1 ends in the Cupertino package directory.
    Set-Location -LiteralPath $project
    if (-not (Test-Path -LiteralPath '.dart_tool\package_config.json')) {
        throw 'Dependency resolution failed during patch.ps1.'
    }
    $env:LOCALAPPDATA = $original['LOCALAPPDATA']

    $metadata = @{
        'pili.name' = $name
        'pili.code' = $code
        'pili.hash' = $revision
        'pili.time' = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    }
    [IO.File]::WriteAllText("$project\pili_release.json", ($metadata | ConvertTo-Json -Compress), $utf8)
    & "$sdk\bin\flutter.bat" build windows --release --no-pub "--build-number=$code" --dart-define-from-file=pili_release.json
    if ($LASTEXITCODE -ne 0) { throw 'Flutter Windows release build failed.' }

    $release = Join-Path $project 'build\windows\x64\runner\Release'
    foreach ($file in @('pilinara.exe','flutter_windows.dll','data\app.so','data\flutter_assets')) {
        if (-not (Test-Path -LiteralPath (Join-Path $release $file))) {
            throw "Missing release output: $file"
        }
    }
    $bundle = Join-Path $work 'PiliNara-Win'
    Move-Item -LiteralPath $release -Destination $bundle
    Copy-Item -LiteralPath "$project\LICENSE" -Destination $bundle
    $out = Join-Path $PSScriptRoot 'dist'
    New-Item -ItemType Directory -Path $out -Force | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $zip = Join-Path $out "PiliNara_windows_${name}+${code}_x64_${stamp}_portable.zip"
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::CreateFromDirectory($bundle, $zip, [IO.Compression.CompressionLevel]::Optimal, $true)
    Write-Host "Extract this archive and run PiliNara-Win\pilinara.exe: $zip" -ForegroundColor Green
} finally {
    Pop-Location
    foreach ($key in $original.Keys) {
        [Environment]::SetEnvironmentVariable($key, $original[$key], 'Process')
    }
    # Only this invocation's newly created temporary directory. Windows rmdir
    # removes plugin junctions without traversing their targets on PowerShell 5.
    $previousTemp = $env:PILINARA_BUILD_TEMP
    try {
        $env:PILINARA_BUILD_TEMP = $work
        & "$env:SystemRoot\System32\cmd.exe" /d /v:off /c 'rmdir /s /q "%PILINARA_BUILD_TEMP%"'
        if (Test-Path -LiteralPath $work) { Write-Warning "Temporary files remain in $work" }
    } finally {
        $env:PILINARA_BUILD_TEMP = $previousTemp
    }
}
