#requires -Version 5.1
[CmdletBinding()]
param([ValidatePattern('^\d+\.\d+\.\d+(?:-rc\d+)?$')][string]$Version = '0.1.0-rc1')
$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$dist = Join-Path $repo 'dist'
$name = "Flow-PCManager-Lite-$Version-win-x64"
$archive = Join-Path $dist ($name + '.zip')
$hashFile = Join-Path $dist ($name + '.sha256')
if ((Test-Path -LiteralPath $archive) -or (Test-Path -LiteralPath $hashFile)) { throw "Build output already exists $archive" }
[void][IO.Directory]::CreateDirectory($dist)
$staging = Join-Path $dist ('.stage-' + [Guid]::NewGuid().ToString('N'))
$content = Join-Path $staging $name
$lite = Join-Path $repo 'src\deployment-scripts\mods-orchestration\lite'
try {
    [void][IO.Directory]::CreateDirectory((Join-Path $content 'lite'))
    foreach ($file in 'Install.cmd','Restore.cmd') {
        $commands = [IO.File]::ReadAllText((Join-Path $PSScriptRoot $file)) -replace '\r?\n', "`r`n"
        [IO.File]::WriteAllText((Join-Path $content $file), $commands, [Text.Encoding]::ASCII)
    }
    [IO.File]::Copy((Join-Path $PSScriptRoot 'README.md'), (Join-Path $content 'README.md'))
    foreach ($file in 'LICENSE','THIRD_PARTY_NOTICES.md','DISCLAIMER.md') {
        [IO.File]::Copy((Join-Path $repo $file), (Join-Path $content $file))
    }
    $utf8 = [Text.UTF8Encoding]::new($true)
    foreach ($file in 'Setup-Lite.ps1','LiteSetupCore.ps1') {
        [IO.File]::WriteAllText((Join-Path $content $file), [IO.File]::ReadAllText((Join-Path $PSScriptRoot $file)), $utf8)
    }
    foreach ($file in 'Lite.ps1','LiteHome.ps1','LiteSettings.ps1') {
        [IO.File]::WriteAllText((Join-Path $content "lite\$file"), [IO.File]::ReadAllText((Join-Path $lite $file)), $utf8)
    }
    $stagedZip = Join-Path $staging 'package.zip'
    Compress-Archive -LiteralPath $content -DestinationPath $stagedZip -CompressionLevel Optimal
    $hash = (Get-FileHash -LiteralPath $stagedZip -Algorithm SHA256).Hash.ToLowerInvariant()
    [IO.File]::Move($stagedZip, $archive)
    [IO.File]::WriteAllText($hashFile, ($hash + '  ' + [IO.Path]::GetFileName($archive) + [Environment]::NewLine))
    Get-Item -LiteralPath $archive,$hashFile | Select-Object FullName,Length
} finally {
    if (Test-Path -LiteralPath $staging) {
        $resolved = (Get-Item -LiteralPath $staging -Force).FullName
        if ($resolved -eq $staging -and [IO.Path]::GetDirectoryName($resolved) -eq $dist) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
