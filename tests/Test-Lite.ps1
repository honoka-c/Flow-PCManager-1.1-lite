#requires -Version 5.1
<#
    Read-only regression check for 14.0.7.310. SourceRoot is a directory with
    PC Manager's config and res trees. All conversions take place in memory.
#>
param([Parameter(Mandatory)][string]$SourceRoot)
$ErrorActionPreference = 'Stop'
$mods = Join-Path $PSScriptRoot '..\src\deployment-scripts\mods-orchestration'
. (Join-Path $mods 'lite\Lite.ps1')

$manifest = Get-Content -LiteralPath (Join-Path $mods 'installer-manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$ids = @($manifest.components.id)
foreach ($group in 'defaults','installOrder') {
    if ($manifest.$group -notcontains 'lite' -or $manifest.$group -contains 'popupguard' -or
        $manifest.$group -contains 'display-mgmt') { throw "Invalid $group" }
    foreach ($id in $manifest.$group) { if ($ids -notcontains $id) { throw "Missing component $id" } }
}
if ($manifest.installOrder.IndexOf('lite') -lt $manifest.installOrder.IndexOf('native-baseline')) {
    throw 'Lite must run after the baseline'
}
function Assert-Node([string]$XPath, [bool]$Present = $true) {
    if (($null -ne $doc.SelectSingleNode($XPath)) -ne $Present) { throw "$relative failed check $XPath" }
}
function Read-XmlBytes([byte[]]$Data) {
    $xml = [Xml.XmlDocument]::new()
    $xml.XmlResolver = $null
    $stream = [IO.MemoryStream]::new($Data)
    try { $xml.Load($stream) } finally { $stream.Dispose() }
    return $xml
}

$root = (Resolve-Path -LiteralPath $SourceRoot).Path
$changes = @(Get-LiteChanges $root)
$count = 0
foreach ($relative in Get-LiteXmlPaths) {
    $path = Join-Path $root $relative
    if (![IO.File]::Exists($path)) { continue }
    $original = [IO.File]::ReadAllBytes($path)
    $bytes = ConvertTo-LiteXml $relative $original
    if ((Get-LiteDigest $bytes) -ne (Get-LiteDigest (ConvertTo-LiteXml $relative $bytes))) {
        throw "Unstable output for $relative"
    }
    $doc = Read-XmlBytes $bytes
    switch -Wildcard ($relative) {
        'config\plugincfg.xml' {
            foreach ($id in 'HWAccountServicePlugin','HiCloudPlugin','hwa_plugin_hwshare','hwa_plugin_multiDevice',
                            'PCOptimizePlugin','StartManagerPlugin','AppMgPlugin','RemotePCPlugin') {
                Assert-Node "/plugin-list/plugin[name='$id']"
            }
            foreach ($id in 'AIAssistantPlugin','AppGalleryPlugin','UseMachineSkills','HwMobileAppEngine',
                            'StartMobileAppEnginePlugin','SelfServicePlugin','SmartChargePlugin','FeaturePromotion') {
                Assert-Node "/plugin-list/plugin[name='$id']" $false
            }
        }
        'config\ComponentInstallConfig.xml' {
            Assert-Node '/Modules/Module[@Name="PCOptimization_Setup.exe"]' $false
            Assert-Node '/Modules/Module[@Name="LCDEnhancement_Setup.exe"]'
        }
        'config\PCOptimize\features.xml' {
            Assert-Node '/config/feature[.="GarbageCleanup" or .="PopUpBlocking"]' $false
            foreach ($id in 'Startup','DriverManager','PerformanceAdjust') { Assert-Node "/config/feature[.='$id']" }
        }
        'components\PCOptimization\config\frame\plugincfg.xml' {
            Assert-Node '/plugin-list/plugin[name="GarbageCleanupPlugin" or name="PopUpBlockingPlugin"]' $false
            Assert-Node '/plugin-list/plugin[name="PcOptimizationMsgPlugin"]'
        }
        'config\product_adapter\TipsUnifiedControlList.xml' {
            $retiredTips = @('500028','500056','500061','500071')
            foreach ($id in $retiredTips) { Assert-Node "//tiplist[@PopupId='$id' and @Enabled='false']" }
            $before = Read-XmlBytes $original
            foreach ($tip in $before.SelectNodes('//tiplist')) {
                if ($tip.PopupId -notin $retiredTips) {
                    Assert-Node "//tiplist[@PopupId='$($tip.PopupId)' and @Enabled='$($tip.Enabled)']"
                }
            }
        }
        'config\product_adapter\PlatformPackage.xml' {
            Assert-Node '/packagelist'
            Assert-Node '/packagelist/package[(@id="200" and @appname="AndroidEmulator") or (@id="201" and @appname="AndroidEmulatorPatch")]' $false
        }
        'config\product_adapter\ProductFeature.xml' {
            foreach ($id in 'aiminutes','aizone','aizoneOTA','aizoneOTAWnd','mobileAppEngine') {
                Assert-Node "/productfeature/$id/support[not(normalize-space())]"
            }
            $before = Read-XmlBytes $original
            foreach ($id in 'remotePowerOn','smartquickrecord','dfssearchfeature','distributedcommunication') {
                $key = "/productfeature/$id"
                Assert-Node $key
                if ($before.SelectSingleNode($key).InnerText -cne $doc.SelectSingleNode($key).InnerText) { throw "Changed $id" }
            }
        }
        'config\OperationHomePage\*' {
            Assert-Node '//feature[contains(@url,"HwWisdomDispatcher") or @url="1_PCMigration" or @url="1_GarbageCleanup" or @title="IDS_OPERATION_HOME_PAGE_AI_MINUTES"]' $false
            $expectedCards = '1_PhoneCoordinate','1_PadFiledinate','1_BackupPicture','1_OneHotspot','1_DriverManager'
            $actualCards = @($doc.SelectNodes('/config/commonfeature/feature') | ForEach-Object { $_.GetAttribute('url') })
            if (($actualCards -join ',') -cne ($expectedCards -join ',')) { throw "Unexpected recommendations in $relative" }
            $slots = @($doc.SelectNodes('/config/aifeature/feature') | ForEach-Object { $_.GetAttribute('url') })
            if (($slots -join ',') -cne ($expectedCards -join ',')) { throw "Invalid fallback links in $relative" }
            Assert-Node '//feature[@url="1_AudioFeature" or @url="1_PerformanceAdjust"]' $false
        }
        'res\layout\mainpage*.xml' {
            Assert-Node '//*[@name="myHwShareTitle" and not(@visible="false")]'
            Assert-Node '//*[@name="MenuMyService" and @visible="false" and @float="true" and @maxheight="1"]'
            $before = Read-XmlBytes $original
            $menu = '//*[@name="menuPanel"]/*'
            if ($doc.SelectNodes($menu).Count -ne $before.SelectNodes($menu).Count) { throw "Menu structure changed in $relative" }
            Assert-Node '//*[@name="ComputerOptimizationLayout" and @visible="false"]'
            if ($relative -eq 'res\layout\mainpage.xml') {
                Assert-Node '//*[@name="myMultiDeviceTitle"]'
                Assert-Node '//*[@name="mycloudTitle"]'
                Assert-Node '//*[@name="AIAssistantLayout" and @visible="false"]'
                Assert-Node '//*[@name="PCMigrationLayout" and @visible="false"]'
            }
        }
        'res\layout\OperationHomePage\*' {
            foreach ($id in 'HomePageMiddleLayout','HomePageTextInputLayout') {
                Assert-Node "//*[@name='$id' and @float='true' and @maxheight='1' and @visible='false']"
            }
            Assert-Node '//*[@name="HomePageBottomLayout" and not(@visible="false")]'
        }
        'res\layout\setting2*.xml' {
            Assert-Node '//*[@name="GarbageCleanUp" or @name="PopUpBlocking"]' $false
            Assert-Node '//*[@name="opt_set_force_update" and not(@enabled="false")]' $false
            foreach ($id in 'seting_battery_health_option_layout','seting_display_option_layout',
                'basic_setting_push_message_layout','basic_setting_bigdata_ux_plan_layout','set_recommend_VLayout',
                'setting_service_repair','autoPowerOnLayout','auto_update','layoutOnekey') {
                Assert-Node "//*[@name='$id' and @visible='false']"
            }
            # Compare retained settings against the input, including sub-controls and order.
            $before = Read-XmlBytes $original
            if ($relative -eq 'res\layout\setting2.xml') {
                Assert-Node '//*[@name="seting_new_power_option_layout" and @float="true" and @visible="false"]//Option[@visible="false"]'
                Assert-Node '//*[@name="label_set_update" and @float="true" and @visible="false"]'
                $row = $doc.SelectSingleNode('//*[@name="LiteGestureMenu" and @visible="true"]')
                if (!$row -or $row.SelectNodes('.//Button').Count -ne 3) { throw 'Gesture menu missing' }
                $caption = $row.SelectSingleNode('./*[1][self::Label and not(@name)]')
                if (!$caption -or $caption.GetAttribute('text') -cne "bind='IDS_UG_TITLE'" -or
                    $row.SelectNodes('./Label').Count -ne 1) { throw 'Missing or duplicate gesture caption' }
                $style = $doc.SelectSingleNode('//*[@name="lb_record_title"]')
                foreach ($attribute in 'font','textcolor','padding','height','width','align','valign') {
                    if ($caption.GetAttribute($attribute) -ne $style.GetAttribute($attribute)) {
                        throw "Gesture caption style mismatch: $attribute"
                    }
                }
                foreach ($button in $row.SelectNodes('.//Button')) {
                    $target = $button.GetAttribute('userdata')
                    Assert-Node "//*[@name='tab_setting']/*[@name='$target']"
                }
                # Compare already prepared layouts directly. With an original layout,
                # undo just the new wrapper in memory to compare its existing controls.
                if (!$before.SelectSingleNode('//*[@name="LiteGestureMenu"]')) {
                    $hint = $doc.SelectSingleNode('//*[@name="UltrasonicGestureOption"]')
                    foreach ($child in @($row.SelectNodes('./VerticalLayout | ./Control'))) { [void]$hint.AppendChild($child) }
                    [void]$row.ParentNode.RemoveChild($row)
                }
            }
            foreach ($key in @(
                '//*[@name="seting_wenjian_layout"]',
                '//*[@name="seting_accessibility_layout"]',
                '//*[@name="tab_set_basic_layout"]/VerticalLayout/VerticalLayout[.//Option[@name="btn_set_start"]]',
                '//*[@name="modifyDeviceLayout"]',
                '//*[@name="FileStoragePathLayout"]'
            )) {
                Assert-Node $key
                if ($before.SelectSingleNode($key).OuterXml -cne $doc.SelectSingleNode($key).OuterXml) {
                    throw "Retained setting changed in $relative at $key"
                }
            }
        }
        default { throw "Missing test for $relative" }
    }
    $count++
}
"Verified $count XML files in memory. $($changes.Count) would change."
