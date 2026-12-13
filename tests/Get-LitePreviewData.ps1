function Get-LitePreviewData {
    param([Parameter(Mandatory)][string]$SourceRoot)

    # Use the same bytes for both views. Only the layout-specific card URLs
    # contain literal ampersands; the plugin list declares its own GB encoding.
    function Read-PreviewDocument([string]$Path, [byte[]]$Bytes) {
        if ($Path -like 'config\OperationHomePage\*') {
            $text = [Text.Encoding]::UTF8.GetString($Bytes)
            $text = $text -replace '&(?!amp;|lt;|gt;|quot;|apos;|#\d+;|#x[\da-f]+;)', '&amp;'
            $Bytes = [Text.Encoding]::UTF8.GetBytes($text)
        }
        $doc = [Xml.XmlDocument]::new()
        $doc.XmlResolver = $null
        $stream = [IO.MemoryStream]::new($Bytes)
        $reader = [Xml.XmlReader]::Create($stream)
        try { $doc.Load($reader) }
        finally { $reader.Dispose(); $stream.Dispose() }
        return $doc
    }

    # Allow only the short action IDs of the notebook's built-in offline cards.
    # Do not expose external links, account data or arbitrary source paths.
    $labels = @{
        '7_7667712_7667716_0' = @('AI 纪要', '音频一键转写 概要轻松提取')
        '4_HwMdcCenter.exe'   = @('华为控制中心', '一键访问 便捷操控')
        '1_GarbageCleanup'   = @('电脑清理', '电脑空间一键释放')
        '4_DFSSearchUI.exe'  = @('智慧搜索', '搜索本地和附近设备的文件')
        '1_DoctorScan'       = @('全面扫描', '轻松扫描 快速优化')
        '2_HomePageUrl'      = @('华为消费者业务', '全场景智慧生活体验')
        '1_PCMigration'      = @('安装 PC 克隆', '')
        '1_PhoneCoordinate'  = @('手机多屏协同', '')
        '1_AudioFeature'     = @('静谧空间通话', '')
        '1_PadFiledinate'    = @('管理平板文件', '')
        '1_PerformanceAdjust' = @('性能调节', '')
        '1_BackupPicture'    = @('图片备份', '')
        '1_OneHotspot'       = @('一键热点', '')
        '1_DriverManager'    = @('驱动管理', '')
    }
    function Get-PreviewCards([Xml.XmlNode]$HomeConfig, [string]$Group) {
        foreach ($card in $HomeConfig.SelectNodes("/config/$Group/feature")) {
            $url = $card.GetAttribute('url')
            $image = $card.GetAttribute('ico').Replace('/', '\')
            if (!$labels.ContainsKey($url) -or $image -notmatch '^drawable\\OperationHomePage\\[\w @.-]+\.png$') {
                continue
            }
            $label = $labels[$url]
            [pscustomobject]@{
                Title    = $label[0]
                Image    = $image
                Subtitle = if ($card.HasAttribute('subtitle')) { $label[1] } else { '' }
                Url      = $url
            }
        }
    }

    $paths = @{
        Plugins = 'config\plugincfg.xml'
        Main    = 'res\layout\mainpage.xml'
        Home    = 'config\OperationHomePage\OperationHomePageLocalNoteBookCfg.xml'
        Layout  = 'res\layout\OperationHomePage\OperationHomePageUIWithAiZone.xml'
        Options = 'res\layout\setting2.xml'
    }
    $documents = @{ Before = @{}; After = @{} }
    foreach ($key in $paths.Keys) {
        $relative = $paths[$key]
        $source = [IO.File]::ReadAllBytes((Join-Path $SourceRoot $relative))
        $documents.Before[$key] = Read-PreviewDocument $relative $source
        $documents.After[$key] = Read-PreviewDocument $relative (ConvertTo-LiteXml $relative $source)
    }

    # The host inserts some rows dynamically, so include both a visible
    # navigation anchor and the corresponding active plugin in each decision.
    $navigation = [ordered]@{
        '首页'         = @('mymatebookTitle', 'OperationHomePage')
        'AI 空间'      = @('AIAssistantBtn', 'AIAssistantPlugin')
        '我的设备'     = @('myMultiDeviceTitle', 'hwa_plugin_multiDevice')
        '华为分享'     = @('myHwShareTitle', 'hwa_plugin_hwshare')
        '移动应用引擎' = @('MobileAppEngineBtn', 'HwMobileAppEngine')
        '安装应用市场' = @('AppGallery', 'AppGalleryPlugin')
        '快捷服务'     = @('myserviceTitle', 'SelfServicePlugin')
        '玩机技巧'     = @('MenuMyService', 'UseMachineSkills')
        '电脑优化'     = @('myComputerOptTitle', 'PCOptimizePlugin')
    }
    $pages = @{
        seting_wenjian        = '智慧互联'
        seting_new_power      = '电脑优化'
        seting_battery_health = '电池管理'
        seting_display        = '显示管理'
        seting_accessibility  = '辅助功能'
        tab_set_basic         = '通用'
        seting_qudong         = '系统和更新'
    }
    $visible = "[not(ancestor-or-self::*[@visible='false' or @enabled='false'])]"
    $result = [ordered]@{}
    foreach ($phase in 'Before','After') {
        $view = $documents[$phase]
        $active = @($view.Plugins.SelectNodes('/plugin-list/plugin[open="1"]/name') | ForEach-Object { $_.InnerText.Trim() })
        $nav = foreach ($entry in $navigation.GetEnumerator()) {
            $anchor, $plugin = $entry.Value
            if ($plugin -in $active -and $view.Main.SelectSingleNode("//*[@name='menuPanel']//*[@name='$anchor']$visible")) {
                $entry.Key
            }
        }
        $settings = foreach ($option in $view.Options.SelectNodes("//*[@name='seting_menu_layout']//Option$visible")) {
            $name = $option.GetAttribute('name')
            if ($pages.ContainsKey($name)) { $pages[$name] }
        }
        # The host can reveal initially hidden rows. Check their controls too.
        $controls = @{}
        # The XML also implements some toggle switches as skinned push buttons.
        $switches = "//*[@name='tab_setting']//*[self::Option or (self::Button and
            (@name='btnSafeManageBtn' or @name='btnAutoReapirOpen' or @name='btnAutoResolution'))][@name and not(@enabled='false')]"
        foreach ($control in $view.Options.SelectNodes($switches)) {
            $controls[$control.GetAttribute('name')] = ($control.GetAttribute('selected') -eq 'true')
        }
        $result[$phase] = [pscustomobject]@{
            Nav      = @($nav)
            Hero     = @(Get-PreviewCards $view.Home 'sellfeature')
            Cards    = @(Get-PreviewCards $view.Home 'commonfeature')
            GestureMenu = $null -ne $view.Options.SelectSingleNode("//*[@name='LiteGestureMenu']$visible")
            Ai       = 'AIAssistantPlugin' -in $active -and
                       $null -ne $view.Home.SelectSingleNode('/config/aifeature/feature') -and
                       $null -ne $view.Layout.SelectSingleNode("//*[@name='HomePageMiddleLayout']$visible")
            Settings = @($settings)
            Controls = $controls
        }
    }
    $result.Labels = Get-PreviewStrings $SourceRoot @($documents.Before.Options, $documents.After.Options)
    return [pscustomobject]$result
}

function Get-PreviewStrings([string]$SourceRoot, [Xml.XmlDocument[]]$Layouts) {
    # Read only text bound in these layouts. The 14.0.7.310 Simplified Chinese
    # ICU bundle is a little-endian ResB v2 string table.
    $bytes = [IO.File]::ReadAllBytes((Join-Path $SourceRoot 'res\values\zh_CN.res'))
    function Read-Offset([int]$at) { [BitConverter]::ToUInt32($bytes,$at) }
    if ($bytes.Length -lt 64 -or [Text.Encoding]::ASCII.GetString($bytes,12,4) -ne 'ResB' -or
        $bytes[8] -ne 0 -or $bytes[16] -ne 2) { throw 'Unexpected Chinese resource format' }
    $base = [BitConverter]::ToUInt16($bytes,0)
    $rootOffset = $base + 4 * ((Read-Offset $base) -band 0x0fffffff)
    $table = $base + 4 * ((Read-Offset ($rootOffset+4)) -band 0x0fffffff)
    $pool = $base + 4 * (Read-Offset ($base+8))
    $count = Read-Offset $table
    if (!$count -or $table + 4 + 8 * $count -gt $bytes.Length) { throw 'Invalid string index' }
    $wanted = @{}
    foreach ($layout in $Layouts) {
        foreach ($control in $layout.SelectNodes('//*[@text]')) {
            if ($control.GetAttribute('text') -match "bind='(IDS_\w+)'") { $wanted[$Matches[1]] = $true }
        }
    }
    $labels = @{}
    for ($i=0; $i -lt $count; $i++) {
        $slot = $table + 4 + 4 * $i
        $key = $base + (Read-Offset $slot)
        $end = [Array]::IndexOf($bytes,[byte]0,$key)
        $id = [Text.Encoding]::ASCII.GetString($bytes,$key,$end-$key)
        if (!$wanted.ContainsKey($id)) { continue }
        $value = Read-Offset ($slot + 4 * $count)
        if (($value -shr 28) -ne 6) { throw "Unexpected resource type for $id" }
        $pos = $pool + 2 * ($value -band 0x0fffffff)
        $first = [BitConverter]::ToUInt16($bytes,$pos)
        if ($first -ge 0xdc00 -and $first -le 0xdfff) {
            if ($first -ge 0xdfef) { throw "Unsupported resource length for $id" }
            $pos += 2
            $length = 2 * ($first - 0xdc00)
        } else {
            $length = 0
            while ([BitConverter]::ToUInt16($bytes,$pos+$length)) { $length += 2 }
        }
        $labels[$id.Substring(4)] = [Text.Encoding]::Unicode.GetString($bytes,$pos,$length)
    }
    return $labels
}
