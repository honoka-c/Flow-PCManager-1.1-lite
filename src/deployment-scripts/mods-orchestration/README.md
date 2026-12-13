# Mods Orchestration（声明式模块化组件编排中心）

本目录负责 **FLOW 1.1 Lite** 的组件安装与卸载。`Install.ps1` 和 `Uninstall.ps1` 根据清单处理组件，支持 `-DryRun` 预演、事务备份和逆序回滚。Lite 在原版基线之后应用。[Lite 配置说明](lite/README.md)

## 一、核心编排文件

| 文件 | 说明 |
| :--- | :--- |
| `Install.ps1` / `Uninstall.ps1` | 声明式组件安装与逆序回滚运行时，逐文件复制后校验 SHA-256 |
| `installer-manifest.json` | 声明全部组件的 `installOrder`、`steps`、可选标记与文件哈希 |
| `post-install-expectations.json` | 安装后逐文件与注册表断言清单（由 `Install-V2.ps1!Assert-ComponentExpectations` 消费） |
| `prepare-mod-phase.ps1` | 组件部署前的服务快照与文件锁释放准备脚本 |

## 二、原子组件分类

- **Lite 精简** 由 `lite/Lite.ps1` 处理插件、首页、提醒和设置 XML。可在不运行安装器时对配置副本调用 `Get-LiteChanges` 检查拟修改的文件。重复安装时，如果目标文件仍与上次安装结果一致，会保留首次修改前的备份。
- **核心身份与硬件兼容**：`core-identity`、`murocapi`、`bios-guard`、`driver-unlock`、`collaboration-unlock`、`smartaudio-unlock`
- **录屏与显示增强**：`welook-engine`、`welook-native4k`（4K 120FPS / 100 Mbps 录屏管线编排）、`colorfield-fix`、`anim-safe`、`cc-native-patches`、`hwmdcmod`
- **组件维护** `update-lock`（L1 配置锁定 + L2 更新入口重命名 + hosts 规则，卸载可逆序还原）、`stabilizer`、`user-settings`、`nfcqr`
- **远程与保活**：`remote-identity`、`remote-keepalive`、`remote-proxy`、`remote-reboot-guard`、`remote-server`

> 合规说明：本目录仅含编排脚本与元数据清单，不含第三方闭源二进制文件；`about/` 因涉及官方 Duilib XML 布局修改，为遵守版权边界未收录进开源代码库。
