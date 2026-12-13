# FLOW 1.1 Lite 贡献指南

本分支维护首页、设置中心和专用插件的精简配置。提交 Issue 或 Pull Request 前，请先确认问题出现在 `lite` 分支，以及使用的电脑管家版本。

## 版本规划与贡献方向

- 欢迎对首页、设置和组件编排提出可复现的修复与精简建议。涉及共享组件时，请说明会保留哪些功能。
- 离线预览、真机界面试用和完整安装使用不同的验证流程。请注明实际验证过的范围。

## 提交 Issue 规范

请注明设备、Windows 版本、电脑管家版本、Git 提交和复现步骤。若是协同断线，再补充手机系统、连接发起端、掉线耗时，以及无线网卡和驱动版本。只附脱敏后的关键日志或截图。

## Pull Request 准则

1. **严禁提交任何第三方二进制或隐私数据**：
   - 不得包含 `.exe`、`.dll`、`.bin`、`.mp4`、官方签名文件或任何个人本机绝对路径 / MAC / 序列号 / 账号信息。
2. **代码与测试**：
   - C++ 代理组件（`src/wireless-p2p-wificx`、`src/tablet-gpu-bypass`、`src/wireless-ble-mode`）修改后请同步更新并运行对应单元测试；
   - PowerShell 脚本须兼容 Windows PowerShell 5.1，并保留失败自动回滚能力；
   - 修改 Lite 配置后，请在配置副本上运行 `tests\Test-Lite.ps1`，并检查受影响的首页或设置页；
   - 所有新增脚本与构建文件必须使用相对路径（`$PSScriptRoot` / `%~dp0`），不得写死个人磁盘目录。
3. **协议一致性（分模块授权）**：
   - 向仓库主体提交的代码即同意依据 **[GNU AGPL-3.0](LICENSE)** 开源授权；
   - 向独立分享模块 `src/starriver-share/`（及 `src/deployment-scripts/wireless-tools/share-compat/`）提交的代码即同意遵循 **[PolyForm Noncommercial License 1.0.0](THIRD_PARTY_NOTICES.md)**，且两者之间不得引入源码级耦合。
