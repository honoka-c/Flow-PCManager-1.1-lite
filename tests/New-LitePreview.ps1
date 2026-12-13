#requires -Version 5.1
<#
  Build a local, offline comparison page from a PC Manager resource tree.
  No installed executable, account data or registry value is accessed.
  The generated HTML includes local artwork and stays under ignored preview/.
#>
param([Parameter(Mandatory)][string]$SourceRoot)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $SourceRoot).Path
. (Join-Path $PSScriptRoot '..\src\deployment-scripts\mods-orchestration\lite\Lite.ps1')
. (Join-Path $PSScriptRoot 'Get-LitePreviewData.ps1')
$model = Get-LitePreviewData -SourceRoot $root
$assets = @{}
$images = @{
    logo = 'mainpage\ic_manager_logo@2x.png'
    home = 'mainpage\ic_matebook_filled.png'
    ai = 'AiZone\ic_ai_zone.png'
    devices = 'mainpage\ic_synergy.png'
    share = 'mainpage\ic_tab_hwshare_gray_24@1.5x.png'
    engine = 'MobileAppEngine\ic_homepage_engine@2x.png'
    store = 'AppGalleryPlugin\ic_appgallery_normal@2x.png'
    service = 'mainpage\ic_service.png'
    tips = 'mainpage\ic_wanjijiqiao.png'
    optimization = 'mainpage\ic_computer_optimization_unselected.png'
    harmony = 'doctor\HarmonyEcology\banner_harmonyos_main@2x.png'
}
foreach ($i in 1..4) { $images["ai$i"] = "OperationHomePage\AIEntryPoint$i.png" }
$drawables = [IO.Path]::GetFullPath((Join-Path $root 'res\drawable')).TrimEnd('\') + '\'
function Read-PreviewPng([string]$Name) {
    $full = [IO.Path]::GetFullPath((Join-Path $drawables $Name))
    if (!$full.StartsWith($drawables,[StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetExtension($full) -ne '.png') { throw "Invalid resource: $Name" }
    $png = Get-Item -LiteralPath $full
    if ($png.Length -gt 4MB -or ($png.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Unexpected image: $Name"
    }
    return 'data:image/png;base64,' + [Convert]::ToBase64String([IO.File]::ReadAllBytes($full))
}
foreach ($id in $images.Keys) { $assets[$id] = Read-PreviewPng $images[$id] }
foreach ($version in $model.Before,$model.After) {
    foreach ($card in @($version.Hero) + @($version.Cards)) {
        $key = $card.Image
        if ($key -notmatch '^drawable[\\/]OperationHomePage[\\/][^:\\/]+\.png$') { throw "Unknown artwork: $key" }
        if (!$assets.ContainsKey($key)) { $assets[$key] = Read-PreviewPng $key.Substring(9) }
    }
}
$data = @{Before=$model.Before;After=$model.After;Labels=$model.Labels;Images=$assets} | ConvertTo-Json -Depth 8 -Compress
$template = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'lite-preview.html'))
$output = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\preview'))
$null = [IO.Directory]::CreateDirectory($output)
$page = Join-Path $output 'Flow-Lite.html'
[IO.File]::WriteAllText($page,$template.Replace('/*PREVIEW_DATA*/null',$data.Replace('<','\u003c')),[Text.UTF8Encoding]::new($false))
"Built $page using $($assets.Count) local PNGs."
