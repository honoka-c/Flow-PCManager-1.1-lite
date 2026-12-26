<div align="center">

<img src="assets/FlowBrand.png" alt="流光标志" width="112" />

# 流光 · FLOW 1.1 Lite

基于流光 1.1 的精简分支，面向华为电脑管家 14.0.7.310。保留手机协同、华为分享和录屏，精简首页、设置中心及相关组件配置。

</div>

## RC7 正式版 · Windows 10/11 x64

| 当前安装情况 | 双击运行的安装包 | 校验文件 |
| --- | --- | --- |
| 全新安装，电脑上没有流光和华为电脑管家 | [完整安装包 · 508.84 MiB](https://github.com/honoka-c/Flow-PCManager-1.1-lite/releases/download/v0.2.0-rc7/Flow-PCManager-Lite-0.2.0-rc7-Setup-local.exe) | [SHA256](https://github.com/honoka-c/Flow-PCManager-1.1-lite/releases/download/v0.2.0-rc7/Flow-PCManager-Lite-0.2.0-rc7-Setup-local.sha256) |
| 默认路径安装的指定 Lite RC4，或从该 RC4 升级的 RC6 | [合并升级包 · 2.03 MiB](https://github.com/honoka-c/Flow-PCManager-1.1-lite/releases/download/v0.2.0-rc7/Flow-PCManager-Lite-RC4-RC6-to-RC7-Update.exe) | [SHA256](https://github.com/honoka-c/Flow-PCManager-1.1-lite/releases/download/v0.2.0-rc7/Flow-PCManager-Lite-RC4-RC6-to-RC7-Update.exe.sha256) |

完整包内含华为电脑管家 14.0.7.310 x64。**RC5、独立安装的 RC6、原版流光 1.1 和普通华为电脑管家均不适用此升级包。** 安装前请退出管家、设置、多屏协同和录屏，安装后建议重启。

## RC7 更新日志

- **电脑优化**　清理优化后台程序、专用清理库、管家弹窗拦截管理组件和配套界面资源，同步更新安装及完整性检查清单。
- **显示增强**　调用华为卸载程序移除 LCD_Service，完整包同步精简色彩修复资源。显示色彩可能重置，旧 RC6 备份无法恢复该服务。
- **合并升级**　符合条件的 RC4 可一步升级到 RC7，已应用 RC6 的电脑会跳过已完成的步骤。
- **自上次公开版 RC5 以来**　合并 RC6 的首页、辅助功能、控制中心和首次启动页精简，停用四类驱动更新推荐。此前产生的通知可能仍会显示。

两个 EXE 均已通过安装包完整性与 SHA256 检查。升级包已在 RC4 文件副本和一台 RC6 电脑上验证。RC7 完整包的全新安装和跨机型互联仍待实测。

[查看全部附件](https://github.com/honoka-c/Flow-PCManager-1.1-lite/releases/tag/v0.2.0-rc7) · [安装与常见问题](packaging/lite/README.md)

## 相比原版流光 1.1，Lite 做了哪些调整

| 板块 | Lite RC7 的变化 |
| --- | --- |
| 首页与侧栏 | 侧栏保留首页、我的设备和华为分享。移除 AI 空间、AI 纪要、应用市场、移动应用引擎、快捷服务、玩机技巧和电脑优化入口。移除 PC 克隆、电脑清理、静谧通话和性能调节推荐卡片。 |
| 设置中心 | 保留智慧互联、辅助功能和通用。移除电脑优化、电池管理、显示管理、系统和更新、键盘设置及服务与体验选项，保留隔空手势、快捷录屏与文件存储设置。 |
| 控制中心与提醒 | 移除专业色彩和护眼模式入口，停用驱动更新推荐。首次启动的体验计划、两类闲时更新和消息推送默认关闭且禁用，保留协议确认。 |
| 组件与安装 | 完整包精简 AI 空间、应用市场和移动应用引擎中经版本核对的专用文件，清理电脑优化组件与显示增强服务。供首页、消息中心等使用的共享库继续保留。 |
| 弹窗拦截 | 移除流光 PopupGuard 的安装步骤，清理管家优化模块中的拦截组件。旧版单独安装的 PopupGuard 需按原版维护流程处理。 |

保留多屏协同、超级终端、华为分享、远程 PC、云空间、录屏和流光维护中心。华为分享沿用原生计时规则。设备功能取决于硬件、驱动与账号状态。

## 界面预览

截图来自早期 Lite 版本。RC7 已移除图中的 PC 克隆推荐。

<table>
  <tr>
    <th scope="col">首页</th>
    <th scope="col">我的设备</th>
  </tr>
  <tr>
    <td><a href="assets/lite/home.png"><img src="assets/lite/home.png" width="320" alt="Lite 首页"></a></td>
    <td><a href="assets/lite/devices.png"><img src="assets/lite/devices.png" width="320" alt="Lite 我的设备页面"></a></td>
  </tr>
  <tr>
    <th scope="col">设置中心 · 智慧互联</th>
    <th scope="col">设置中心 · 辅助功能</th>
  </tr>
  <tr>
    <td><a href="assets/lite/settings.png"><img src="assets/lite/settings.png" width="320" alt="智慧互联设置，显示多设备协同和远程访问"></a></td>
    <td><a href="assets/lite/accessibility.png"><img src="assets/lite/accessibility.png" width="320" alt="辅助功能设置，显示隔空手势和快捷录屏"></a></td>
  </tr>
</table>

## 离线对照预览

准备一份来自对应版本的本地配置副本，其中包含 `config`、`res` 和可选的 `components`。生成预览还需要副本中的 `res\drawable` 图片和 `res\values\zh_CN.res` 中文资源。以下路径是示例。

~~~powershell
.\tests\Test-Lite.ps1 -SourceRoot 'D:\PCM-copy'
.\tests\New-LitePreview.ps1 -SourceRoot 'D:\PCM-copy'
~~~

用浏览器打开生成的 `preview\Flow-Lite.html`，切换版本、首页和设置中心，查看各板块前后差异。预览里的账户和开关状态是示例，动态卡片和硬件选项以真机为准。`tests\lite-preview.html` 是生成脚本读取的模板。仓库提供模板和生成脚本，生成文件及其本机资源留在 `preview\`。

## 目录与测试

| 目录 | 说明 |
| --- | --- |
| [Lite 配置](src/deployment-scripts/mods-orchestration/lite) | 首页与设置布局转换、专用插件配置和安装回滚处理 |
| [安装编排](src/deployment-scripts/mods-orchestration) | 安装顺序、默认组件、备份与卸载 |
| [安装引擎](src/deployment-scripts/installer) | 基线探测、组件部署与安装结果检查 |
| [测试与预览](tests) | XML 转换回归测试、材料核对和离线预览 |
| [安装与打包](packaging/lite) | 完整 EXE、合并升级包、安装条件与本地构建 |
| [架构说明](docs/ARCHITECTURE.md) | Lite 与上游共有组件之间的关系 |

Lite 的 XML 转换可在 Windows PowerShell 5.1 或 PowerShell 7 上检查。使用 `Test-Lite.ps1` 可以验证转换结果、重复转换和保留功能的布局。若有原始安装材料副本，可用下列命令核对材料及组件清单。正式安装测试需要另外进行。

~~~powershell
.\tests\Test-LitePayload.ps1 -PackageRoot 'D:\FLOW-copy'
~~~

## 构建与反馈

克隆或更新后切到 `lite` 分支。查看布局和进行离线测试只需 PowerShell 和浏览器。需要重新构建继承的原生组件时，按对应目录的说明准备 Windows 工具链和合法获取的基础材料。[原生组件构建与安装说明](src/deployment-scripts/README.md)

提交问题时注明电脑管家版本和 Git 提交，并说明是离线预览、真机布局试用还是完整安装。协同断线请注明由手机还是电脑发起、连接后多久掉线，以及经过脱敏的报错或截图。[Lite 贡献指南](CONTRIBUTING.md)

## 许可与使用范围

本分支基于独立开源项目流光 1.1，用于个人学习和兼容性测试。Git 源码包含脚本和文档，二进制测试附件在 Releases 单独列出。华为电脑管家和第三方组件适用各自的许可。[免责声明](DISCLAIMER.md) · [第三方许可说明](THIRD_PARTY_NOTICES.md)

仓库主体遵循 [AGPL-3.0](LICENSE)。星河互联独立模块遵循 [PolyForm Noncommercial 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0/)，致谢 [SoulLinkIly/HiShare](https://github.com/SoulLinkIly/HiShare)。[上游流光 1.1 项目](https://github.com/NaiDao233/Flow-PCManager-1.1)
