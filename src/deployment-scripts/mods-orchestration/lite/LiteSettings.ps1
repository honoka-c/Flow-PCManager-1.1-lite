function Update-LiteSettingsLayout {
    param(
        [Parameter(Mandatory)] [System.Xml.XmlDocument] $Document,
        [Parameter(Mandatory)] [string] $RelativePath,
        [switch] $KeepInstalledPanels
    )

    if ($RelativePath.Replace('/', '\') -notmatch '^res\\layout\\setting2(?:@(?:en_US|ar_SA))?\.xml$') {
        throw "Unsupported settings layout: $RelativePath"
    }

    function Get-SettingsElement([System.Xml.XmlNode] $Parent, [string] $XPath) {
        $matchesFound = $Parent.SelectNodes($XPath)
        if ($matchesFound.Count -ne 1) {
            throw "Unexpected structure in $RelativePath at $XPath"
        }
        return $matchesFound[0]
    }

    # Resolve all anchors before changing the document. HwSettings links the menu
    # to tab pages by name, and also expects their original order to be preserved.
    $tabs = Get-SettingsElement $Document '//TabLayout[@name="tab_setting"]'
    $menu = Get-SettingsElement $Document '//*[@name="seting_menu_layout"]'
    $pages = @{}
    $entries = @{}
    foreach ($id in 'seting_new_power', 'seting_battery_health', 'seting_display', 'seting_qudong') {
        $pages[$id] = Get-SettingsElement $tabs "./*[@name='${id}_layout']"
        $entries[$id] = Get-SettingsElement $menu "./*[@name='${id}_option_layout'][.//Option[@userdata='${id}_layout']]"
    }

    $power = Get-SettingsElement $pages.seting_new_power './*[@name="seting_new_power_vert"]'
    $system = Get-SettingsElement $pages.seting_qudong './VerticalLayout[@vscrollbar="true"]'
    $service = Get-SettingsElement $tabs './*[@name="tab_set_basic_layout"]//*[@name="label_set_update"]'
    $serviceRows = Get-SettingsElement $service './VerticalLayout'

    $cards = @(
        Get-SettingsElement $power './*[@name="setting_service_repair"]'
        Get-SettingsElement $pages.seting_battery_health './/*[@name="powerSafeManageLayout"]'
        Get-SettingsElement $pages.seting_battery_health './/*[@name="turboCharge_mode_layout"]'
        Get-SettingsElement $serviceRows './*[@name="basic_setting_push_message_layout"]'
        Get-SettingsElement $serviceRows './*[@name="basic_setting_bigdata_ux_plan_layout"]'
        Get-SettingsElement $serviceRows './*[@name="set_recommend_VLayout"]'
        Get-SettingsElement $system './*[@name="autoPowerOnLayout"]'
        Get-SettingsElement $system './*[@name="auto_update"]'
        Get-SettingsElement $system './*[@name="appGallery_Switch_VLayout"]'
        $system.SelectNodes('./*[@name="force_Update_VLayout"]')
        Get-SettingsElement $system './*[@name="layoutOnekey"]'
    )

    # The two optional PCOptimization panels are absent in the localized layouts.
    $panels = $power.SelectNodes('./*[@name="PopUpBlocking" or @name="GarbageCleanUp"]')
    foreach ($panel in @($panels)) {
        if ($KeepInstalledPanels) { Hide-LiteLayout $panel }
        else { [void] $power.RemoveChild($panel) }
    }

    # Keep controls that the native settings program looks up by name. These XML
    # defaults do not change preferences already saved by the user.
    foreach ($card in $cards) {
        $card.SetAttribute('visible', 'false')
        foreach ($control in $card.SelectNodes('.//Button | .//Option')) {
            $control.SetAttribute('enabled', 'false')
            if ($control.HasAttribute('selected')) {
                $control.SetAttribute('selected', 'false')
            }
        }
    }

    # Preserve any other visible controls, e.g. browser protection or a survey.
    $visibleRow = './*[not(self::Control) and not(@visible="false")]'
    if (!$serviceRows.SelectSingleNode($visibleRow)) {
        Hide-LiteLayout $service
        foreach ($child in $service.SelectNodes('./*')) { $child.SetAttribute('visible', 'false') }
    }
    $collapse = @('seting_battery_health', 'seting_display')
    if (!$power.SelectSingleNode($visibleRow)) { $collapse += 'seting_new_power' }
    if (!$system.SelectSingleNode($visibleRow)) { $collapse += 'seting_qudong' }

    foreach ($id in $collapse) {
        $pages[$id].SetAttribute('visible', 'false')
        Hide-LiteLayout $entries[$id]
        $option = $entries[$id].SelectSingleNode('.//Option')
        $option.SetAttribute('enabled', 'false')
        $option.SetAttribute('visible', 'false')
        $option.SetAttribute('autochangeparentheight', 'false')
    }

    # Hardware detection may hide the native hint container on this PC.
    # Keep its name and hint, and give the original three links their own row.
    # Their native subpages, switches and device support rules remain unchanged.
    $access = $tabs.SelectSingleNode('./*[@name="seting_accessibility_layout"]')
    if ($RelativePath.Replace('/', '\') -eq 'res\layout\setting2.xml') {
        $hint = Get-SettingsElement $access './/*[@name="UltrasonicGestureOption"]'
        $row = $access.SelectSingleNode('.//*[@name="LiteGestureMenu"]')
        if (!$row) {
            $links = Get-SettingsElement $hint './VerticalLayout[.//Button[@name="GestureUpDownBtn"]]'
            $gap = Get-SettingsElement $hint './Control'
            $row = $hint.CloneNode($false)
            $row.SetAttribute('name', 'LiteGestureMenu')
            $row.SetAttribute('visible', 'true')
            [void] $row.AppendChild($links)
            [void] $row.AppendChild($gap)
            [void] $hint.ParentNode.InsertAfter($row, $hint)
        }
        # UltraSoundHint belongs to the hardware-dependent row. The menu also
        # needs its own caption when that row is hidden, including on upgrades.
        if (!$row.SelectSingleNode('./Label')) {
            $style = Get-SettingsElement $access './/*[@name="quick_screen_record"]/Label[@name="lb_record_title"]'
            $caption = $style.CloneNode($false)
            $caption.RemoveAttribute('name')
            $caption.SetAttribute('text', "bind='IDS_UG_TITLE'")
            [void] $row.PrependChild($caption)
        }
    }
}
