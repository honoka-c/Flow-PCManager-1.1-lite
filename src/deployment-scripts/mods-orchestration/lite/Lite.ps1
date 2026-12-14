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

function Get-LiteRetiredLayoutGroups {
    @{
        'UseMachineSkills' = @('res\layout\UseMachineSkills\',
            'use_machine_skills','UseTipsBannerPage','UseTipsCardItem','UseTipsCardItemOverSea',
            'UseTipsCardMenu','UseTipsCardPage','UseTipsManager')
        'GarbageCleanupPlugin' = @('components\PCOptimization\res\layout\GarbageCleanup\',
            'ChildGapLayout','DetailChildGapLayout','DetailTreeLayout','GarbageCleanupPageBase',
            'GarbageCleanupPlugin','GarbageCleanupRootPage','GarbageDetailDlg','GarbageDetailFileItem',
            'GarbageDetailLoadView','GarbageGroupView','GarbageGroupViewCheck','GarbageItemView',
            'GarbageRiskConfirmDlg','GarbageRiskItemView','GarbageTypeView','GarbageTypeViewCheck',
            'LargeFileCleanerDlg','TreeLayout','UserDataConfirmDlg')
        'PopUpBlockingPlugin' = @('components\PCOptimization\res\layout\PopUpBlocking\',
            'BlockingPopup','CaptureWindowDialog','PopUpBlockingCustomPage','PopUpBlockingHistoryPage',
            'PopUpBlockingListCustomPage','PopUpBlockingListHistoryPage','PopUpBlockingListMainPage',
            'PopUpBlockingMainPage','PopUpBlockingPlugin','PopUpBlockingRootPage','PopUpBlockingTipsPage')
    }
}

function Get-LiteRetiredLayoutPaths([string]$Plugin) {
    $groups = Get-LiteRetiredLayoutGroups
    $names = if ($Plugin) { @($Plugin) } else { @($groups.Keys) }
    foreach ($name in $names) {
        $group = $groups[$name]
        foreach ($file in $group | Select-Object -Skip 1) { $group[0] + $file + '.xml' }
    }
}

function Assert-LiteUnlinkedFile([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    while ($null -ne $item) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked path: $Path" }
        if ($item -is [IO.FileInfo]) { $item = $item.Directory } else { $item = $item.Parent }
    }
}

function Read-LiteLayoutIndex([string]$Path) {
    Assert-LiteUnlinkedFile $Path
    $settings = [Xml.XmlReaderSettings]::new()
    $settings.DtdProcessing = [Xml.DtdProcessing]::Prohibit
    $reader = [Xml.XmlReader]::Create($Path, $settings)
    try {
        $doc = [Xml.XmlDocument]::new()
        $doc.PreserveWhitespace = $true
        $doc.XmlResolver = $null
        $doc.Load($reader)
        return $doc
    } finally { $reader.Dispose() }
}

function Get-LiteOptionalFilePaths {
    $groups = Import-PowerShellDataFile -LiteralPath (Join-Path $PSScriptRoot 'RetiredOptionalFiles.psd1')
    foreach ($group in $groups.Values) { $group.Files.Keys }
}

function Get-LiteOptionalRemoval([string]$Root) {
    $groups = Import-PowerShellDataFile -LiteralPath (Join-Path $PSScriptRoot 'RetiredOptionalFiles.psd1')
    $pluginList = Read-LiteLayoutIndex (Join-Path $Root 'config\plugincfg.xml')
    $pluginNodes = $pluginList.SelectNodes('/plugin-list/plugin/name')
    if (!$pluginNodes.Count) { throw 'Unrecognized main plug-in registrations.' }
    $activePlugins = @($pluginNodes | ForEach-Object { $_.InnerText.Trim() })

    $relativeIndex = 'config\CheckFileIntergrity.xml'
    $indexPath = Join-Path $Root $relativeIndex
    Assert-LiteUnlinkedFile $indexPath
    $original = [IO.File]::ReadAllBytes($indexPath)
    $index = Read-LiteLayoutIndex $indexPath
    $entries = $index.SelectNodes('/CheckFile/FileAttributes[@Path and @Sha256]')
    if (!$entries.Count) { throw 'Unrecognized PC Manager integrity manifest.' }
    $records = @{}
    foreach ($entry in $entries) {
        $relative = $entry.GetAttribute('Path').Replace('/', '\')
        if (!$records.ContainsKey($relative)) { $records[$relative] = [Collections.Generic.List[Xml.XmlElement]]::new() }
        $records[$relative].Add($entry)
    }

    $retiring = [Collections.Generic.List[object]]::new()
    $removedRecords = 0
    foreach ($name in $groups.Keys | Sort-Object) {
        $group = $groups[$name]
        if ($group.Plugins | Where-Object { $_ -in $activePlugins }) {
            throw "Plug-in registration remains active for $name."
        }
        $candidates = [Collections.Generic.List[object]]::new()
        $changed = $null
        foreach ($relative in $group.Files.Keys | Sort-Object) {
            $expected = $group.Files[$relative]
            $file = Join-Path $Root $relative
            if ($records.ContainsKey($relative) -and ($records[$relative] | Where-Object { $_.GetAttribute('Sha256') -ne $expected })) {
                $changed = $relative
                break
            }
            if (!(Test-Path -LiteralPath $file)) { continue }
            Assert-LiteUnlinkedFile $file
            if (!(Test-Path -LiteralPath $file -PathType Leaf) -or (Get-FileHash -LiteralPath $file).Hash -ne $expected) {
                $changed = $relative
                break
            }
            $candidates.Add([pscustomobject]@{ RelativePath = $relative; Path = $file; OriginalHash = $expected })
        }
        if ($changed) {
            Write-Warning "Optional component retained because the installed version differs: $changed"
            continue
        }
        $retiring.AddRange($candidates)
        foreach ($candidate in $candidates) {
            foreach ($record in $records[$candidate.RelativePath]) {
                [void]$record.ParentNode.RemoveChild($record)
                $removedRecords++
            }
        }
    }
    $change = $null
    if ($removedRecords) {
        $hasBom = $original.Length -ge 3 -and $original[0] -eq 239 -and $original[1] -eq 187 -and $original[2] -eq 191
        $encoding = [Text.UTF8Encoding]::new($hasBom)
        $bytes = $encoding.GetPreamble() + $encoding.GetBytes($index.OuterXml)
        $change = [pscustomobject]@{
            RelativePath = $relativeIndex; Path = $indexPath; OriginalHash = Get-LiteDigest $original
            OutputHash = Get-LiteDigest $bytes; Bytes = [byte[]]$bytes
        }
    }
    [pscustomobject]@{ Files = $retiring.ToArray(); Config = $change }
}

function Get-LiteRetiredLayouts([string]$Root) {
    $integrityPath = Join-Path $Root 'config\CheckFileIntergrity.xml'
    if (!(Test-Path -LiteralPath $integrityPath -PathType Leaf)) { return }
    $integrity = Read-LiteLayoutIndex $integrityPath
    $entries = $integrity.SelectNodes('//*[@Path and @Sha256]')
    if (!$entries.Count) { throw 'Unrecognized PC Manager integrity manifest.' }
    $protected = @{}
    foreach ($entry in $entries) { $protected[$entry.GetAttribute('Path').Replace('/', '\')] = $true }

    $pluginConfigs = @{
        'config\plugincfg.xml' = @('UseMachineSkills')
        # The native optimization process still opens BlockingPopup.xml even
        # when its plug-in is unregistered. The old paths remain restorable.
        'components\PCOptimization\config\frame\plugincfg.xml' = @('GarbageCleanupPlugin')
    }
    foreach ($relativeConfig in $pluginConfigs.Keys) {
        $config = Join-Path $Root $relativeConfig
        if (!(Test-Path -LiteralPath $config -PathType Leaf)) { continue }
        $list = Read-LiteLayoutIndex $config
        $plugins = $list.SelectNodes('/plugin-list/plugin/name')
        if (!$plugins.Count) { throw "Unrecognized plug-in registrations: $relativeConfig" }
        foreach ($plugin in $pluginConfigs[$relativeConfig]) {
            if ($plugin -in @($plugins | ForEach-Object { $_.InnerText.Trim() })) { continue }
            foreach ($relative in Get-LiteRetiredLayoutPaths $plugin) {
                if ($protected.ContainsKey($relative)) { continue }
                $file = Join-Path $Root $relative
                if (!(Test-Path -LiteralPath $file -PathType Leaf)) { continue }
                Assert-LiteUnlinkedFile $file
                [pscustomobject]@{ RelativePath = $relative; Path = $file }
            }
        }
    }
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
    foreach ($relative in @((Get-LiteXmlPaths); (Get-LiteRetiredLayoutPaths); (Get-LiteOptionalFilePaths); 'config\CheckFileIntergrity.xml')) {
        $dest = Join-Path $Root $relative
        $old = @($prior.Actions | Where-Object { $_.Destination -eq $dest })
        if (!$old.Count -or $old[-1].Component -ne 'lite' -or $old[-1].Type -notin @('config','lite-remove') -or
            !$old[0].Existed -or $old[0].Type -notin @('copy','config','lite-remove')) { continue }
        $first = $Current | Where-Object { $_.Destination -eq $dest } | Select-Object -First 1
        $before = if ($first) { $first.Sha256 } else { Get-Sha256 $dest }
        # Do not replace a user's subsequent edit with an older backup.
        if ($old[-1].Type -eq 'lite-remove') {
            if ($first -or (Test-Path -LiteralPath $dest)) { continue }
        } elseif (!$before -or $before -ne $old[-1].InstalledSha256) { continue }

        $src = [string]$old[0].Backup
        if (!$src -or [IO.Path]::GetDirectoryName($src) -ne (Join-Path $dir 'backup') -or
            [IO.Path]::GetFileName($src) -notmatch '^(\d+_[\w.@ -]+|lite\d+)\.[a-z0-9]+$' -or
            !$old[0].Sha256 -or (Get-Sha256 $src) -ne $old[0].Sha256) {
            throw "Invalid original Lite backup: $relative"
        }
        $index++
        $copy = Join-Path $NewBackup ('lite' + $index + [IO.Path]::GetExtension($relative))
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
                Type = $old[-1].Type; Component = 'lite'; Destination = $dest; Existed = $true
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
        Assert-LiteUnlinkedFile $file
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
