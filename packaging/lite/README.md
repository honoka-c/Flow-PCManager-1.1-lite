# 流光 Lite 安装与升级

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

## 安装步骤

1. 下载适用的 EXE 和同一行的校验文件。在下载目录用 PowerShell 运行 `Get-FileHash .\Flow-PCManager-Lite*.exe -Algorithm SHA256`，按文件名核对哈希。
2. 结束传输并退出相关程序，双击安装包，按向导完成安装。升级包会核对安装记录、程序和配置。若提示版本不匹配，请停止升级。
3. 升级后 Windows 应用列表可能仍显示 RC4。查看 `C:\Program Files\FLOW PCManager Lite\RC7-Update\applied.txt`，成功时内容为 `0.2.0-rc7`。

## 注意事项

- 超级终端搜不到设备时，开启双方 WLAN 和蓝牙并靠近设备。若仍无法发现，可在电脑管家退出并重新登录华为账号。
- 重装后远程 PC 显示离线时，在智慧生活的「远程 PC」中重新添加当前电脑，使用新卡片连接。
- 旧版配置 ZIP 的 Restore.cmd 仅适用于对应的配置备份。RC7 合并升级包会实际移除组件，无法通过旧配置还原整个升级。

[项目说明与精简范围](../../README.md) · [历次发布](https://github.com/honoka-c/Flow-PCManager-1.1-lite/releases)
