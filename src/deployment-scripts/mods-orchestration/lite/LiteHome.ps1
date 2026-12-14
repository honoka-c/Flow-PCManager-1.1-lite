function Hide-LiteLayout([System.Xml.XmlElement]$Section) {
    # Native code can show a group again. A zero height consumes the remaining
    # space in a vertical layout. Exclude the group from the layout flow too.
    $Section.SetAttribute('visible','false')
    $Section.SetAttribute('enabled','false')
    $Section.SetAttribute('mouse','false')
    $Section.SetAttribute('float','true')
    $Section.SetAttribute('pos','0,0,1,1')
    $Section.SetAttribute('padding','0,0,0,0')
    foreach ($size in 'height','maxheight','width','maxwidth') {
        $Section.SetAttribute($size,'1')
    }
}

function Update-LiteHomeLayout {
    param(
        [Parameter(Mandatory)][System.Xml.XmlDocument]$Document,
        [Parameter(Mandatory)][string]$RelativePath
    )

    $path = $RelativePath.Replace('/', '\')
    if ($path -in @(
        'config\OperationHomePage\OperationHomePageLocalNoteBookCfg.xml',
        'config\OperationHomePage\OperationHomePageLocalAllInOneCfg.xml',
        'config\OperationHomePage\OperationHomePageLocalStationCfg.xml'
    )) {
        # Only remove the shortcuts. Audio and performance also serve other screens.
        $cards = $Document.SelectNodes('/config/sellfeature/feature | /config/commonfeature/feature')
        if (!$cards.Count) { throw "Unsupported homepage cards: $path" }
        foreach ($card in @($cards)) {
            $shortcut = $card.ParentNode.LocalName -eq 'commonfeature' -and (
                $card.GetAttribute('url') -in @('1_AudioFeature', '1_PerformanceAdjust') -or
                $card.GetAttribute('title') -in @('IDS_OPERATION_HOME_PAGE_SILENT_SPACE', 'IDS_OPERATION_HOME_PAGE_PERFORMANCE_TURN')
            )
            if ($shortcut -or $card.GetAttribute('url') -in @('1_PCMigration', '1_GarbageCleanup') -or
                $card.GetAttribute('title') -in @(
                    'IDS_OPERATION_HOME_PAGE_AI_MINUTES',
                    'IDS_OPERATION_HOME_PAGE_GARBAGE_CLEANUP',
                    'IDS_PC_MIGRATION_TITLE_TEXT'
                )) {
                [void]$card.ParentNode.RemoveChild($card)
            }
        }
        # 14.0.7.310 aborts homepage creation when a feature group has no
        # supported links. Supply the same local shortcuts in the unused slots.
        $slots = $Document.SelectSingleNode('/config/aifeature')
        if ($null -ne $slots) {
            $shortcuts = $Document.SelectNodes('/config/commonfeature/feature')
            if (!$shortcuts.Count) { throw "Missing homepage shortcuts: $path" }
            foreach ($feature in @($slots.SelectNodes('./feature'))) {
                [void]$slots.RemoveChild($feature)
            }
            foreach ($shortcut in $shortcuts) {
                [void]$slots.AppendChild($shortcut.CloneNode($true))
            }
        }
        return
    }

    if ($path -eq 'res\layout\OperationHomePage\OperationHomePageUIWithAiZone.xml') {
        $layout = $Document.SelectSingleNode('/Window/VerticalLayout')
        if ($null -eq $layout) { throw "Unsupported homepage layout: $path" }
        $title = $layout.SelectSingleNode("Text[@text=""BIND='IDS_OPERATION_HOME_PAGE_AI_ASSISTANT'""]")
        if ($null -ne $title) { [void]$layout.RemoveChild($title) }
        $sections = $layout.SelectNodes("HorizontalLayout[@name='HomePageMiddleLayout' or @name='HomePageTextInputLayout']")
    } elseif ($path -in @('res\layout\mainpage.xml', 'res\layout\mainpage_whitelogo.xml')) {
        $menu = $Document.SelectSingleNode("//VerticalLayout[@name='left_nav_bar']/VerticalLayout[@name='menuPanel']")
        if ($null -eq $menu) { throw "Unsupported navigation layout: $path" }
        $sections = $menu.SelectNodes("*[
            @name='AIAssistantLayout' or @name='myserviceGroupTitle' or @name='MenuMyService' or
            @name='myservice' or @name='myComputerOptGroupTitle' or @name='ComputerOptimizationLayout' or
            @name='PCMigrationLayout' or @name='myComputerOpt'
        ]")
    } else {
        return
    }

    # Preserve all menu child indexes and named controls for the native host.
    foreach ($section in $sections) {
        Hide-LiteLayout $section
        foreach ($control in $section.SelectNodes('.//*[@name]')) {
            $control.SetAttribute('visible', 'false')
            $control.SetAttribute('enabled', 'false')
            if ($control.LocalName -eq 'Label') {
                $control.SetAttribute('bkcolor', '#00000000')
            }
            if ($control.GetAttribute('name') -in 'AIAssistantBtn','MobileAppEngineBtn','DownLoadProgress','AppGallery','AppGalleryDownloadCancel') {
                foreach ($attribute in @($control.Attributes)) {
                    if ($attribute.Value -match 'drawable[/\\](AiZone|MobileAppEngine|AppGalleryPlugin)[/\\]') {
                        $control.RemoveAttribute($attribute.Name)
                    }
                }
            }
        }
    }
}
