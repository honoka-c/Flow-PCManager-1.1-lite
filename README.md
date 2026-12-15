<div align="center">

<img src="assets/FlowBrand.png" alt="流光标志" width="112" />

# 流光 · FLOW 1.1 Lite

基于流光 1.1 的精简分支，面向华为电脑管家 14.0.7.310。保留手机协同、华为分享和录屏，精简首页、设置中心及相关组件配置。

</div>

## 下载与安装

两种预发行包均面向 **Windows 10/11 x64**。根据电脑上现有的安装情况选择。

| 当前电脑 | 安装包 | 使用方式 |
| --- | --- | --- |
| 当前未安装流光或华为电脑管家 | 完整离线 EXE | 核对 EXE 对应的 SHA-256 后，双击运行安装向导。安装包包含华为电脑管家 14.0.7.310，可以从空白环境开始安装。 |
| 已装流光 1.1 或华为电脑管家 | 配置 ZIP | 底座须为默认目录下的华为电脑管家 **14.0.7.310**。核对 ZIP 对应的 SHA-256，解压后退出管家、设置中心和协同窗口。双击 `Install.cmd` 安装，双击 `Restore.cmd` 还原本次配置变更。 |

从 [v0.2.0-rc5 发布页](https://github.com/honoka-c/Flow-PCManager-1.1-lite/releases/tag/v0.2.0-rc5) 下载对应安装包和校验文件。升级、清理范围和连接问题的处理方法见[安装说明与注意事项](packaging/lite/README.md)。

## Lite 精简范围

| 板块 | 本分支的改动 |
| --- | --- |
| 首页与侧栏 | 保留「首页」「我的设备」「华为分享」。移除 AI 空间、AI 纪要、移动应用引擎、应用市场、快捷服务、玩机技巧和电脑优化的界面入口。 |
| 首页推荐 | 精简电脑清理、静谧通话和性能调节的首页卡片。保留手机多屏协同等入口，实际推荐卡片以当前界面为准。 |
| 设置中心 | 中文界面保留「智慧互联」「辅助功能」「通用」。辅助功能保留快捷录屏、键盘设置及带分组标题的隔空手势入口。通用保留开机启动、设备名称和文件存储。 |
| 插件与提醒 | 移除 AI 空间、应用市场、移动应用引擎、玩机技巧等专用插件注册，以及垃圾清理和弹窗拦截的子插件注册。关闭相关的部分引导提醒。 |
| 流光弹窗拦截 | 移除 PopupGuard 源码和本分支的安装步骤。此前已安装的独立后台组件需要按原版本的维护流程处理。 |

首页入口恢复和侧栏空白修复已在真机上验证。首页的静谧通话和性能调节只移除了快捷卡片。共享的电脑优化主插件仍承载驱动、启动和性能管理。隔空手势的识别效果取决于设备支持。

## 保留的功能

本分支沿用流光 1.1 的多屏协同、华为分享、云空间、录屏、维护中心和安装流程。安装器使用电脑管家原生设置程序，在组件事务内应用 Lite 配置。多屏协同与分享的后台配置保留供现有模块使用。

真机已验证首页和设置中心的界面精简。完整安装路径已在一台测试电脑上执行，超级终端和远程 PC 的安装后处理见[注意事项](packaging/lite/README.md#注意事项)。其他机型的兼容性仍待验证。

## 界面预览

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
| [安装与打包](packaging/lite) | 完整 EXE、配置 ZIP、安装条件与本地构建 |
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
