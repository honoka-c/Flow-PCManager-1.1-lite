#requires -Version 5.1
<#
    Read-only material check for FLOW Lite. Only the repository's XML transforms
    run here. Files in PackageRoot are data, including any bundled scripts.
#>
param([Parameter(Mandatory)][string]$PackageRoot)

$ErrorActionPreference = 'Stop'
$mods = Join-Path $PSScriptRoot '..\src\deployment-scripts\mods-orchestration'
. (Join-Path $mods 'lite\Lite.ps1')
$manifest = Get-Content -LiteralPath (Join-Path $mods 'installer-manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$root = (Resolve-Path -LiteralPath $PackageRoot).ProviderPath

function Get-PayloadFile([string]$RelativePath) {
    $path = $root
    foreach ($part in $RelativePath -split '[/\\]') {
        if (!$part -or $part -in '.', '..' -or $part.Contains(':')) { throw "Invalid relative path: $RelativePath" }
        $path = Join-Path $path $part
        if (!(Test-Path -LiteralPath $path)) { return $null }
        $item = Get-Item -LiteralPath $path -Force
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked path: $RelativePath" }
    }
    if (!$item.PSIsContainer) { return $item }
}

function Test-PayloadFile([string]$RelativePath, $Entry) {
    $file = Get-PayloadFile $RelativePath
    if (!$file) { return 'missing' }
    if ($null -eq $Entry.bytes -or $Entry.sha256 -notmatch '^[0-9a-f]{64}$') { return 'invalid manifest entry' }
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $file.FullName).Hash
    if ($file.Length -ne [long]$Entry.bytes) { return 'size mismatch' }
    if ($hash -ne $Entry.sha256) { return 'SHA256 mismatch' }
    return 'OK'
}

$packageManifest = Get-PayloadFile 'installer-manifest-v2.json'
if (!$packageManifest) { throw 'Missing installer-manifest-v2.json' }
$package = Get-Content -LiteralPath $packageManifest.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
$setup = $package.bundledPcManager
# Path in the v2 manifest is the original build machine's source location.
$setupName = 'PCManager_Setup_14.0.7.310_x64.exe'
if ($package.kind -ne 'pcmanager-mod-install-manifest-v2' -or $setup.FileName -ne $setupName) {
    throw 'Expected the PC Manager 14.0.7.310 x64 package manifest'
}
$setupStatus = Test-PayloadFile "pcmanager\$setupName" $setup
"$setupName size and SHA256: $setupStatus"

$checked = 0
$failed = 0
$baseline = $null
$xmlChecks = @{
    'mainpage.xml' = '//*[@name="AIAssistantLayout" and @visible="false"]'
    'setting2.official.xml' = '//*[@name="seting_display_option_layout" and @visible="false"]'
    'ProductFeature.xml' = '/productfeature/aizone/support[not(normalize-space())]'
    'OperationHomePageUIWithAiZone.xml' = '//*[@name="HomePageMiddleLayout" and @visible="false" and @float="true" and @maxheight="1"]'
}
$verifiedXml = @{}
foreach ($id in $manifest.defaults) {
    $component = @($manifest.components | Where-Object { $_.id -eq $id })
    if ($component.Count -ne 1) { throw "Invalid default component: $id" }
    if ($id -eq 'native-baseline') { $baseline = $component[0] }
    # The Lite transform is sourced from this repository and declares no bundled files.
    foreach ($entry in $component[0].files) {
        $checked++
        $status = Test-PayloadFile "mods\$($entry.path)" $entry
        if ($status -ne 'OK') {
            $failed++
            "$($entry.path): $status"
        } elseif ($id -eq 'native-baseline') {
            $verifiedXml[$entry.path] = $entry.sha256
        }
    }
}
"Default mods: $($checked - $failed)/$checked declared files match the repository manifest."

foreach ($name in $xmlChecks.Keys) {
    if (!$verifiedXml["native-baseline/$name"]) { throw "Missing or mismatched native-baseline input: $name" }
}
$baselineDir = Join-Path $root 'mods\native-baseline'
$expected = Get-LiteBaselineHashes $baselineDir
foreach ($name in $xmlChecks.Keys) {
    $step = @($baseline.steps | Where-Object { $_.type -eq 'copy' -and $_.src -eq $name })
    if ($step.Count -ne 1) { throw "Missing or ambiguous baseline mapping for $name" }
    $target = $step[0].dst -replace '^\{PCM\}\\', ''
    $inputBytes = [IO.File]::ReadAllBytes((Join-Path $baselineDir $name))
    $originalHash = Get-LiteDigest $inputBytes
    if ($originalHash -ne $verifiedXml["native-baseline/$name"]) { throw "Input changed during check: $name" }
    $output = ConvertTo-LiteXml $target $inputBytes
    $digest = Get-LiteDigest $output
    if ($originalHash -eq $digest -or $expected[$originalHash] -ne $digest) {
        throw "Unexpected Lite output for $name"
    }
    if ($digest -ne (Get-LiteDigest (ConvertTo-LiteXml $target $output))) { throw "Unstable output for $name" }
    $xml = [Xml.XmlDocument]::new()
    $xml.XmlResolver = $null
    $stream = [IO.MemoryStream]::new($output)
    try { $xml.Load($stream) } finally { $stream.Dispose() }
    if (!$xml.SelectSingleNode($xmlChecks[$name])) { throw "Expected Lite XML change not found in $name" }
}
"Lite XML: $($xmlChecks.Count) expected transformations verified in memory, all idempotent."
if ($failed -or $setupStatus -ne 'OK') { throw 'Payload material check failed' }
'Material check only. Installation and runtime behavior are untested.'
