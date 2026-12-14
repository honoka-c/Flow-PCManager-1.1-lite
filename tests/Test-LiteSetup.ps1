#requires -Version 5.1
[CmdletBinding()]
param([Parameter(Mandatory)][string]$SourceRoot)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\src\deployment-scripts\mods-orchestration\lite\Lite.ps1')
. (Join-Path $PSScriptRoot '..\packaging\lite\LiteSetupCore.ps1')
$testParent = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\dist'))
$testRoot = Join-Path $testParent ('FlowLite-qa-' + [Guid]::NewGuid().ToString('N'))
$copy = Join-Path $testRoot 'pcmanager'
$stateRoot = Join-Path $testRoot 'state'
$originals = @{}
try {
    foreach ($path in Get-LiteXmlPaths) {
        $source = Join-Path $SourceRoot $path
        if (!(Test-Path -LiteralPath $source -PathType Leaf)) { continue }
        $destination = Join-Path $copy $path
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
        [IO.File]::Copy($source, $destination, $false)
        $originals[$path] = Get-LiteFileHash $destination
    }
    $expected = @(Get-LiteChanges $copy)
    if (!$expected.Count) { throw 'Test source has no unmodified Lite target files' }
    Invoke-LiteSetupOperation $copy $stateRoot Check | Out-Null
    if (Test-Path -LiteralPath $stateRoot) { throw 'Preview wrote installation state' }
    Invoke-LiteSetupOperation $copy $stateRoot Install | Out-Null
    $statePath = Join-Path $stateRoot 'active.json'
    $firstState = Get-LiteFileHash $statePath
    Invoke-LiteSetupOperation $copy $stateRoot Install | Out-Null
    if ((Get-LiteFileHash $statePath) -ne $firstState) { throw 'Repeat install changed original backup state' }
    foreach ($change in $expected) {
        if ((Get-LiteFileHash (Join-Path $copy $change.RelativePath)) -ne $change.OutputHash) { throw 'Unexpected installed payload' }
    }
    $tested = $expected[-1]
    $changed = Join-Path $copy $tested.RelativePath
    $prior = [IO.File]::ReadAllBytes($changed)
    [IO.File]::AppendAllText($changed, [Environment]::NewLine)
    $stop = $false
    try { Invoke-LiteSetupOperation $copy $stateRoot Restore | Out-Null } catch { $stop = $true }
    if (!$stop) { throw 'Restore replaced a subsequently changed configuration' }
    [IO.File]::WriteAllBytes($changed, $prior)
    Invoke-LiteSetupOperation $copy $stateRoot Restore | Out-Null
    foreach ($path in $originals.Keys) {
        if ((Get-LiteFileHash (Join-Path $copy $path)) -ne $originals[$path]) { throw "Restore did not reproduce $path" }
    }
    if (Test-Path -LiteralPath $statePath) { throw 'Restore did not complete' }
    if ($expected.Count -gt 1) {
        $badHash = '0' * 64
        $batch = @(
            foreach ($change in $expected[0..1]) {
                $path = Join-Path $copy $change.RelativePath
                [pscustomobject]@{ Path=$path; Before=$change.OriginalHash; After=$change.OutputHash
                    BeforeBytes=[IO.File]::ReadAllBytes($path); AfterBytes=$change.Bytes }
            }
        )
        $batch[1].Before = $badHash
        $stop = $false
        try { Invoke-LiteConfigBatch $batch } catch { $stop = $true }
        if (!$stop -or (Get-LiteFileHash $batch[0].Path) -ne $batch[0].Before) { throw 'Partial write was not rolled back' }
    }
    "Checked $($originals.Count) source XMLs. Applied and restored $($expected.Count) changes in a disposable directory."
    'Preview, repeat install, changed-file protection, and partial-write rollback passed.'
} finally {
    if (Test-Path -LiteralPath $testRoot) {
        $resolved = (Get-Item -LiteralPath $testRoot -Force).FullName
        if ($resolved -eq $testRoot -and [IO.Path]::GetDirectoryName($resolved) -eq $testParent) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
