#requires -Version 5.1
[CmdletBinding()]
param([Parameter(Mandatory)][string]$SourceRoot)

$ErrorActionPreference = 'Stop'
$mods = Join-Path $PSScriptRoot '..\src\deployment-scripts\mods-orchestration'
. (Join-Path $mods 'lite\Lite.ps1')
$dist = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\dist'))
$testRoot = Join-Path $dist ('FlowLite-layouts-' + [Guid]::NewGuid().ToString('N'))
$copy = Join-Path $testRoot 'pcmanager'
$manifest = Join-Path $testRoot 'fixture-manifest.json'
$shell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$layouts = @(Get-LiteRetiredLayoutPaths)
$popupLayouts = @(Get-LiteRetiredLayoutPaths 'PopUpBlockingPlugin')
$kept = @('plugins\SimpleSharePlugin.dll','plugins\SynergyService.dll','plugins\HwExScreenServicePlugin.dll') + $popupLayouts
$originals = @{}
try {
    foreach ($relative in (@('PCManager.exe','config\CheckFileIntergrity.xml') + $kept + $layouts + @(Get-LiteXmlPaths) | Select-Object -Unique)) {
        $source = Join-Path $SourceRoot $relative
        if (!(Test-Path -LiteralPath $source -PathType Leaf)) { continue }
        $target = Join-Path $copy $relative
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
        [IO.File]::Copy($source, $target, $false)
        $originals[$relative] = (Get-FileHash -LiteralPath $target).Hash
    }
    $present = @($layouts | Where-Object { $_ -notin $popupLayouts -and $originals.ContainsKey($_) })
    if ($present.Count -lt 2) { throw 'Fixture lacks retired layouts.' }
    foreach ($relative in $kept) { if (!$originals.ContainsKey($relative)) { throw "Fixture lacks $relative" } }

    # A protected file must stay even when its plug-in is disabled.
    $protected = $present[0]
    $integrityPath = Join-Path $copy 'config\CheckFileIntergrity.xml'
    $integrity = Read-LiteLayoutIndex $integrityPath
    $sample = $integrity.SelectSingleNode('//*[@Path and @Sha256]').CloneNode($true)
    $sample.SetAttribute('Path', $protected)
    $sample.SetAttribute('Sha256', $originals[$protected])
    [void]$integrity.DocumentElement.AppendChild($sample)
    $integrity.Save($integrityPath)
    $originals['config\CheckFileIntergrity.xml'] = (Get-FileHash -LiteralPath $integrityPath).Hash
    $expectedRemoved = @($present | Where-Object { $_ -ne $protected })

    $fixtureManifest = @{
        kind = 'pcmanager-mod-install-manifest'; installOrder = @('lite')
        components = @(@{ id = 'lite'; default = $true; steps = @(@{type = 'lite-xml'}) })
    }
    $fixtureManifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifest -Encoding UTF8
    $args = @('-TestMode','-TestRoot',$testRoot,'-PcmDir',$copy,'-NoElevate','-Yes')
    for ($attempt = 1; $attempt -le 2; $attempt++) {
        & $shell -NoProfile -ExecutionPolicy RemoteSigned -File (Join-Path $mods 'Install.ps1') -Manifest $manifest @args
        if ($LASTEXITCODE) { throw "Fixture install failed at attempt $attempt" }
        foreach ($relative in $expectedRemoved) {
            if (Test-Path -LiteralPath (Join-Path $copy $relative)) { throw "Retired file still installed $relative" }
        }
        foreach ($relative in $kept + $protected + 'config\CheckFileIntergrity.xml') {
            if ((Get-FileHash -LiteralPath (Join-Path $copy $relative)).Hash -ne $originals[$relative]) { throw "Protected file was changed $relative" }
        }
    }
    & $shell -NoProfile -ExecutionPolicy RemoteSigned -File (Join-Path $mods 'Uninstall.ps1') @args
    if ($LASTEXITCODE) { throw 'Fixture uninstall failed' }
    foreach ($relative in $originals.Keys) {
        if ((Get-FileHash -LiteralPath (Join-Path $copy $relative)).Hash -ne $originals[$relative]) { throw "Original not restored $relative" }
    }
    "Removed and restored $($expectedRemoved.Count) dedicated layout files. Reinstall preserved the rollback and protected collaboration/share fixtures."
} finally {
    if (Test-Path -LiteralPath $testRoot -PathType Container) {
        $resolved = (Resolve-Path -LiteralPath $testRoot).ProviderPath
        if ($resolved -ceq $testRoot -and [IO.Path]::GetDirectoryName($resolved) -ceq $dist) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
