#requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$SourceRoot,
    [ValidatePattern('^\d+\.\d+\.\d+(?:-rc\d+)?$')][string]$Version = '0.2.0-rc1',
    [string]$InnoCompiler
)

$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$deployment = Join-Path $repo 'src\deployment-scripts'
$dist = Join-Path $repo 'dist'
$source = (Resolve-Path -LiteralPath $SourceRoot).ProviderPath.TrimEnd('\')
$name = "Flow-PCManager-Lite-$Version-full-local"
$destination = Join-Path $dist $name
$stage = Join-Path $dist ('.stage-full-' + [Guid]::NewGuid().ToString('N'))
if (Test-Path -LiteralPath $destination) { throw "Build output already exists $destination" }
if ($InnoCompiler) {
    $InnoCompiler = (Resolve-Path -LiteralPath $InnoCompiler).ProviderPath
    $setup = Join-Path $dist "Flow-PCManager-Lite-$Version-Setup-local.exe"
    if (Test-Path -LiteralPath $setup) { throw "Build output already exists $setup" }
}
if ($destination.StartsWith($source + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Package source cannot contain the destination.'
}
for ($parent = $source; $parent; $parent = [IO.Path]::GetDirectoryName($parent)) {
    if ((Get-Item -LiteralPath $parent -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "Linked package path $parent"
    }
}

$manifestPath = Join-Path $source 'payload-integrity.txt'
$payload = [ordered]@{}
foreach ($line in [IO.File]::ReadLines($manifestPath)) {
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    if ($line -notmatch '^([0-9a-fA-F]{64})  (.+)$') { throw 'Invalid original payload manifest.' }
    $hash = $Matches[1]
    $relative = $Matches[2].Replace('/', '\')
    if ($relative -match '(^\\|[:*?]|(^|\\)\.{1,2}(\\|$))' -or $payload.Contains($relative)) {
        throw "Invalid or duplicate path $relative"
    }
    $path = $source
    foreach ($part in $relative.Split('\')) {
        if (!$part -or $part.TrimEnd('.', ' ') -cne $part) { throw "Invalid path $relative" }
        $path = Join-Path $path $part
        $item = Get-Item -LiteralPath $path -Force
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked input $relative" }
    }
    if ($item.PSIsContainer -or (Get-FileHash -LiteralPath $path).Hash -ne $hash) {
        throw "Original payload file failed verification $relative"
    }
    $payload[$relative] = $hash
}
if (!$payload.Count) { throw 'Original payload manifest is empty.' }

$vendorRelative = 'pcmanager\PCManager_Setup_14.0.7.310_x64.exe'
$vendorHash = '7FA12CFA84E6AC0E055C5D1A7E3FDD3F7081C1BD100F862E53FC0AC8657A3852'
$vendor = Join-Path $source $vendorRelative
if ($payload[$vendorRelative] -ne $vendorHash -or (Get-AuthenticodeSignature -LiteralPath $vendor).Status -ne 'Valid') {
    throw 'Expected the signed Huawei 14.0.7.310 C233 installer.'
}
& (Join-Path $repo 'tests\Test-LitePayload.ps1') -PackageRoot $source

$excluded = '^(mods\\(?:popupguard|display-mgmt)|extras\\pcoptimization)(\\|$)'
$omitted = @($payload.Keys | Where-Object { $_ -match $excluded })
$utf8 = [Text.UTF8Encoding]::new($true)
try {
    [void][IO.Directory]::CreateDirectory($stage)
    foreach ($relative in $payload.Keys) {
        if ($relative -in $omitted) { continue }
        $target = Join-Path $stage $relative
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
        [IO.File]::Copy((Join-Path $source $relative), $target, $false)
        if ((Get-FileHash -LiteralPath $target).Hash -ne $payload[$relative]) {
            throw "Source changed during copy $relative"
        }
    }

    foreach ($file in 'Install-V2.ps1','Run-Install-V2.ps1','Uninstall-V2.ps1') {
        [IO.File]::WriteAllText((Join-Path $stage $file), [IO.File]::ReadAllText((Join-Path $deployment "installer\$file")), $utf8)
    }
    $mods = Join-Path $deployment 'mods-orchestration'
    foreach ($file in 'Install.ps1','Uninstall.ps1','installer-manifest.json','post-install-expectations.json') {
        [IO.File]::WriteAllText((Join-Path $stage "mods\$file"), [IO.File]::ReadAllText((Join-Path $mods $file)), $utf8)
    }
    [void][IO.Directory]::CreateDirectory((Join-Path $stage 'mods\lite'))
    foreach ($file in 'Lite.ps1','LiteHome.ps1','LiteSettings.ps1','RetiredOptionalFiles.psd1') {
        [IO.File]::WriteAllText((Join-Path $stage "mods\lite\$file"), [IO.File]::ReadAllText((Join-Path $mods "lite\$file")), $utf8)
    }
    $v2path = Join-Path $stage 'installer-manifest-v2.json'
    $v2 = [IO.File]::ReadAllText($v2path) | ConvertFrom-Json
    $v2.variant = 'lite'
    $v2.PSObject.Properties.Remove('pcOptimizationFallback')
    $v2.PSObject.Properties.Remove('popUpBlocking')
    [IO.File]::WriteAllText($v2path, ($v2 | ConvertTo-Json -Depth 30), $utf8)

    $lines = Get-ChildItem -LiteralPath $stage -File -Recurse -Force | Sort-Object FullName | ForEach-Object {
        $relative = $_.FullName.Substring($stage.Length + 1)
        '{0}  {1}' -f (Get-FileHash -LiteralPath $_.FullName).Hash, $relative
    }
    [IO.File]::WriteAllLines((Join-Path $stage 'payload-integrity.txt'), [string[]]$lines, $utf8)
    & (Join-Path $repo 'tests\Test-LitePayload.ps1') -PackageRoot $stage
    [IO.Directory]::Move($stage, $destination)
    [pscustomobject]@{ Payload = $destination; Files = $lines.Count; OmittedFiles = $omitted.Count }
    if ($InnoCompiler) {
        & $InnoCompiler '/Q' "/DProjectPath=$repo" "/DPayloadPath=$destination" "/DOutputPath=$dist" "/DReleaseVersion=$Version" (Join-Path $PSScriptRoot 'FullLite.iss')
        if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $setup -PathType Leaf)) { throw 'Inno Setup compilation failed.' }
        Get-Item -LiteralPath $setup | Select-Object FullName,Length
    }
} finally {
    if (Test-Path -LiteralPath $stage -PathType Container) {
        $resolved = (Resolve-Path -LiteralPath $stage).ProviderPath
        if ($resolved -ceq $stage -and [IO.Path]::GetDirectoryName($resolved) -ceq $dist) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
