#requires -Version 5.1
# Pure XML transforms are shared by the offline preview and the install transaction.
. (Join-Path $PSScriptRoot 'LiteHome.ps1')
. (Join-Path $PSScriptRoot 'LiteSettings.ps1')

function Get-LiteXmlPaths {
    'config\plugincfg.xml'
    'config\ComponentInstallConfig.xml'
    'config\PCOptimize\features.xml'
    'components\PCOptimization\config\frame\plugincfg.xml'
    'config\product_adapter\TipsUnifiedControlList.xml'
    'config\product_adapter\PlatformPackage.xml'
    'config\product_adapter\ProductFeature.xml'
    'config\OperationHomePage\OperationHomePageLocalNoteBookCfg.xml'
    'config\OperationHomePage\OperationHomePageLocalAllInOneCfg.xml'
    'config\OperationHomePage\OperationHomePageLocalStationCfg.xml'
    'res\layout\OperationHomePage\OperationHomePageUIWithAiZone.xml'
    'res\layout\mainpage.xml'
    'res\layout\mainpage_whitelogo.xml'
    'res\layout\setting2.xml'
    'res\layout\setting2@ar_SA.xml'
    'res\layout\setting2@en_US.xml'
}

function Update-LitePluginList([System.Xml.XmlDocument]$Document, [string[]]$Retired) {
    $plugins = $Document.SelectNodes('/plugin-list/plugin')
    if (!$plugins.Count) { throw 'Unsupported PC Manager plug-in list' }

    # Remove every registration of the dedicated modules, including duplicates.
    foreach ($plugin in @($plugins)) {
        $name = $plugin.SelectSingleNode('name').InnerText.Trim()
        if ($retired -contains $name) {
            [void]$plugin.ParentNode.RemoveChild($plugin)
        }
    }
}

function ConvertTo-LiteXml {
    param(
        [Parameter(Mandatory)][string]$RelativePath,
        [Parameter(Mandatory)][byte[]]$Bytes
    )

    $path = $RelativePath.Replace('/', '\')
    $bom = $Bytes.Length -ge 3 -and $Bytes[0] -eq 239 -and $Bytes[1] -eq 187 -and $Bytes[2] -eq 191
    $encoding = [Text.UTF8Encoding]::new($bom, $true)
    if ($path -like '*\plugincfg.xml' -and
        [Text.Encoding]::ASCII.GetString($Bytes, 0, [Math]::Min(128, $Bytes.Length)) -match 'encoding="gb(?:2312|k)"') {
        $encoding = [Text.Encoding]::GetEncoding(936, [Text.EncoderFallback]::ExceptionFallback, [Text.DecoderFallback]::ExceptionFallback)
    }
    $text = $encoding.GetString($Bytes).TrimStart([char]0xFEFF)
    if ($path -like 'config\OperationHomePage\OperationHomePageLocal*Cfg.xml') {
        # The vendor uses unescaped query separators in local AI card URLs.
        $text = $text -replace '&(?!amp;|lt;|gt;|quot;|apos;|#\d+;|#x[\da-f]+;)', '&amp;'
    }
    if ($text -match '<!DOCTYPE') { throw "Unexpected DOCTYPE in $path" }
    $doc = [Xml.XmlDocument]::new()
    $doc.PreserveWhitespace = $true
    $doc.XmlResolver = $null
    $doc.LoadXml($text)
    $before = $doc.OuterXml
    switch -Wildcard ($path) {
        'config\plugincfg.xml' {
            # PCOptimizePlugin also hosts driver, startup and performance management.
            Update-LitePluginList $doc @(
                'AIAssistantPlugin', 'AppGalleryPlugin', 'HwMobileAppEngine',
                'StartMobileAppEnginePlugin', 'UseMachineSkills', 'SelfServicePlugin',
                'SmartChargePlugin', 'FeaturePromotion'
            )
        }
        'components\PCOptimization\config\frame\plugincfg.xml' {
            Update-LitePluginList $doc @('GarbageCleanupPlugin', 'PopUpBlockingPlugin')
        }
        'config\PCOptimize\features.xml' {
            if (!$doc.SelectSingleNode('/config/feature')) { throw "Unknown optimization list in $path" }
            foreach ($node in @($doc.SelectNodes('/config/feature'))) {
                if ($node.InnerText.Trim() -in @('GarbageCleanup','PopUpBlocking')) {
                    [void]$node.ParentNode.RemoveChild($node)
                }
            }
        }
        'config\product_adapter\TipsUnifiedControlList.xml' {
            if (!$doc.SelectSingleNode('/TipsUnifiedControlList/tiplist')) { throw "Unknown tips list in $path" }
            # Match the ID and the feature to avoid suppressing unrelated notifications.
            $tips = @{
                '500028' = 'UseMachineSkills-UseTipsMessageCenterTips'
                '500056' = 'MBAMessageCenter-PCCloneTipUI'
                '500061' = 'PcOptimizationCenter-AutoScan'
                '500071' = 'PushFunctionSwitchNotificationOverseas'
            }
            foreach ($tip in $doc.SelectNodes('/TipsUnifiedControlList/tiplist')) {
                $id = $tip.GetAttribute('PopupId')
                if ($tips.ContainsKey($id) -and $tip.GetAttribute('Description').StartsWith($tips[$id] + '(')) {
                    $tip.SetAttribute('Enabled', 'false')
                }
            }
        }
        'config\product_adapter\PlatformPackage.xml' {
            if (!$doc.SelectSingleNode('/packagelist')) { throw "Unknown platform packages in $path" }
            # Retain the document and any unrelated packages in other builds.
            $packages = @{ '200' = 'AndroidEmulator'; '201' = 'AndroidEmulatorPatch' }
            foreach ($node in @($doc.SelectNodes('/packagelist/package'))) {
                $name = $packages[$node.GetAttribute('id')]
                if ($name -and $node.GetAttribute('appname') -eq $name -and $node.GetAttribute('packagename') -eq $name) {
                    [void]$node.ParentNode.RemoveChild($node)
                }
            }
        }
        'config\ComponentInstallConfig.xml' {
            if (!$doc.SelectSingleNode('/Modules')) { throw "Unknown component list in $path" }
            foreach ($node in @($doc.SelectNodes('/Modules/Module[@Name="PCOptimization_Setup.exe"]'))) {
                [void]$node.ParentNode.RemoveChild($node)
            }
        }
        'config\product_adapter\ProductFeature.xml' {
            if (!$doc.SelectSingleNode('/productfeature')) { throw "Unknown product feature list in $path" }
            foreach ($name in 'aiminutes','aizone','aizoneOTA','aizoneOTAWnd','mobileAppEngine') {
                foreach ($support in $doc.SelectNodes("/productfeature/$name/support")) {
                    $support.InnerText = ''
                }
            }
        }
        'res\layout\setting2*.xml' { Update-LiteSettingsLayout $doc $path }
        default { Update-LiteHomeLayout $doc $path }
    }
    $after = $doc.OuterXml
    if ($before -ceq $after) { return ,$Bytes }
    return ,([byte[]]($encoding.GetPreamble() + $encoding.GetBytes($after)))
}

function Get-LiteDigest([byte[]]$Bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash($Bytes)).Replace('-', '') }
    finally { $sha.Dispose() }
}

function Get-LiteUninstallActions([string]$Root, [string]$BackupRoot, [string]$NewBackup, [object[]]$Current) {
    # An already transformed file produces no write on reinstall. Keep the original
    # in this installation's own backup, without replaying any older run actions.
    $pointer = Join-Path $BackupRoot 'last-install.txt'
    if (![IO.File]::Exists($pointer)) { return $Current }
    $dir = [IO.File]::ReadAllText($pointer).Trim()
    if (!$dir -or [IO.Path]::GetDirectoryName($dir) -ne $BackupRoot -or
        [IO.Path]::GetFileName($dir) -notmatch '^\d{8}-\d{6}(-\d{3})?$') { return $Current }
    $statePath = Join-Path $dir 'state.json'
    if (![IO.File]::Exists($statePath)) { return $Current }
    $prior = [IO.File]::ReadAllText($statePath) | ConvertFrom-Json
    if ($prior.Kind -ne 'mod-installer-state' -or $prior.PcManagerDir -ne $Root -or
        $prior.SelectedComponents -notcontains 'lite') { return $Current }

    $index = 0
    foreach ($relative in Get-LiteXmlPaths) {
        $dest = Join-Path $Root $relative
        $old = @($prior.Actions | Where-Object { $_.Destination -eq $dest })
        if (!$old.Count -or $old[-1].Component -ne 'lite' -or $old[-1].Type -ne 'config' -or
            !$old[0].Existed -or $old[0].Type -notin @('copy','config')) { continue }
        $first = $Current | Where-Object { $_.Destination -eq $dest } | Select-Object -First 1
        $before = if ($first) { $first.Sha256 } else { Get-Sha256 $dest }
        # Do not replace a user's subsequent edit with an older backup.
        if (!$before -or $before -ne $old[-1].InstalledSha256) { continue }

        $src = [string]$old[0].Backup
        if (!$src -or [IO.Path]::GetDirectoryName($src) -ne (Join-Path $dir 'backup') -or
            [IO.Path]::GetFileName($src) -notmatch '^(\d+_[\w.@-]+|lite\d+)\.xml$' -or
            !$old[0].Sha256 -or (Get-Sha256 $src) -ne $old[0].Sha256) {
            throw "Invalid original Lite backup: $relative"
        }
        $index++
        $copy = Join-Path $NewBackup "lite$index.xml"
        [IO.File]::Copy($src, $copy, $false)
        if ((Get-Sha256 $copy) -ne $old[0].Sha256) { throw "Bad backup copy: $relative" }
        if ($first) {
            # A baseline copy can precede Lite in the same transaction.
            $pos = [array]::IndexOf($Current, $first)
            $Current[$pos] = $first.PSObject.Copy()
            $Current[$pos].Backup = $copy
            $Current[$pos].Sha256 = $old[0].Sha256
        } else {
            [pscustomobject]@{
                Type = 'config'; Component = 'lite'; Destination = $dest; Existed = $true
                Backup = $copy; Sha256 = $old[0].Sha256; InstalledSha256 = $before
            }
        }
    }
    return $Current
}

function Get-LiteBaselineHashes([string]$SourceDir) {
    # Derive the expected SHA from the packaged original, never from the installed target.
    # Only approved input hashes in the installer can match these keys.
    $paths = @{
        'mainpage.xml' = 'res\layout\mainpage.xml'
        'setting2.official.xml' = 'res\layout\setting2.xml'
        'ProductFeature.xml' = 'config\product_adapter\ProductFeature.xml'
        'OperationHomePageUIWithAiZone.xml' = 'res\layout\OperationHomePage\OperationHomePageUIWithAiZone.xml'
    }
    # The remote-access component can supply this second supported ProductFeature
    # baseline before the Lite step. Its output retains the remote power settings.
    $hashes = @{
        '54EA02AE65620D2459659378F6D29A718FF9CD3877A81FFD545FB7975BCBFFFE' = 'D83A866F3D3ACEC74F40A1B1947CF372D60475C880798BE068744693493502DC'
    }
    foreach ($name in $paths.Keys) {
        $bytes = [IO.File]::ReadAllBytes((Join-Path $SourceDir $name))
        $transformed = ConvertTo-LiteXml $paths[$name] $bytes
        $hashes[(Get-LiteDigest $bytes)] = Get-LiteDigest $transformed
    }
    return $hashes
}

function Get-LiteChanges([string]$Root) {
    # Only named vendor XML assets may be transformed. Localized variants are optional.
    foreach ($relative in Get-LiteXmlPaths) {
        $file = Join-Path $Root $relative
        if (!(Test-Path -LiteralPath $file -PathType Leaf)) {
            if ($relative -match '@|_whitelogo|Local(AllInOne|Station)Cfg|^components\\PCOptimization\\|^config\\PCOptimize\\|TipsUnifiedControlList|PlatformPackage') { continue }
            throw "Missing PC Manager layout or configuration: $relative"
        }
        $item = Get-Item -LiteralPath $file -Force
        while ($null -ne $item) {
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked path: $file" }
            if ($item -is [IO.FileInfo]) { $item = $item.Directory } else { $item = $item.Parent }
        }
        $original = [IO.File]::ReadAllBytes($file)
        $output = ConvertTo-LiteXml $relative $original
        $oldHash = Get-LiteDigest $original
        $newHash = Get-LiteDigest $output
        if ($oldHash -ne $newHash) {
            [pscustomobject]@{
                RelativePath = $relative
                Path = $file
                OriginalHash = $oldHash
                OutputHash = $newHash
                Bytes = $output
            }
        }
    }
}
