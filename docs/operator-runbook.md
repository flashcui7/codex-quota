# 本地运行手册

## 安装或覆盖更新

本地 agent 应优先按 [ai-replication-runbook.md](ai-replication-runbook.md) 执行。手动操作时，在项目根目录运行：

```bash
./scripts/check-before-install.sh
./scripts/install-local-app.sh
./scripts/check-after-install.sh
```

脚本会重新构建主程序和后台监听器，验证 plist、签名，以及本机来源图标与构建副本的哈希是否一致，然后替换 `/Applications/Codex 额度.app`，重新注册 LaunchAgent。菜单行需要官方 GPT 模板，应用图标仍使用原 Codex 图标；前置素材或构建检查失败时会在替换旧版本之前停止，安装流程本身不提供自动回滚。公开源码仓库不提交 OpenAI 图标 PNG；图标只在用户本机从已安装的 ChatGPT/Codex Desktop 复制到私有构建产物。

## 安装后检查

```bash
plutil -lint "/Applications/Codex 额度.app/Contents/Info.plist"
plutil -lint "$HOME/Library/LaunchAgents/com.cui.codexquota.launcher.plist"
codesign --verify --deep --strict "/Applications/Codex 额度.app"
launchctl print "gui/$(id -u)/com.cui.codexquota.launcher"
pgrep -alf "CodexQuota(App|Launcher)"
```

预期结果：

- 两个 plist 都返回 `OK`。
- 签名校验退出码为 0。
- LaunchAgent 状态为 `running`。
- `CodexQuotaLauncher` 始终运行。
- 菜单栏状态项只随 Codex 显示。Codex 未运行时，用户主动打开或点击通知可临时查看现有额度窗口；关闭窗口后退出。

`CODEX_QUOTA_INSTALL_CHECK_PASS` 只说明安装文件和相关进程检查通过，不代表界面、读屏或系统通知已经验收。实机检查按[复刻清单](replication-checklist.md#native-notification-acceptance)逐项记录；已有结果见[提醒功能验收记录](implementation/reset-credit-reminders-evidence.md)，不能沿用为其他安装的通过证明。

## 核心检查

```bash
swift run CodexQuotaCoreCheck
swift build --product CodexQuotaApp
swift build --product CodexQuotaLauncher
```

核心检查必须输出 `CODEX_QUOTA_CORE_CHECK_PASS`。当前 Command Line Tools 环境可能只让 `swift test` 完成测试包编译；没有测试执行摘要时，不应把它记录为测试通过。

如果测试包编译成功却没有执行摘要，可显式给生成的测试入口提供系统 Testing 框架路径。以下命令执行完整测试，包括菜单取值、展示状态和重置点调度，不需要安装完整 Xcode：

```bash
swift test --enable-swift-testing --disable-xctest \
  -Xswiftc -F -Xswiftc /Library/Developer/CommandLineTools/Library/Developer/Frameworks
```

只有看到 `Test run with ... tests ... passed` 才记录为通过。不要将单独的 `Build complete` 当作测试结果。

## 重置券到期信息

收起时显示最早一批的张数和到期时间；有其他批次或部分到期时间未知时，点击“重置券”展开。只有一批且到期信息完整，或没有可用券时不显示展开箭头。

- “部分到期时间未知”：官方总数比有明确日期的记录多；展开可看已知批次及未知数量。
- “到期时间未知”：没有逐券到期信息，包括升级后首次刷新前的旧缓存。
- “到期信息待刷新”：缓存到期点已经过去，或明细数量与官方总数冲突；使用页脚刷新，不根据缓存自行扣减总数。

日期跟随本机时区，跨年显示年份，同分钟内不同到期点补显示秒数。数量、日期、时间和“到期”分列，收起和展开共用列宽。面板保持打开时，也会在到期点隐藏已失效明细；这只是界面更新，不增加官方接口的读取频率。

## 开启或关闭到期提醒

在菜单面板右下角“更多”中开启“重置券到期提醒”。默认关闭，首次开启才申请系统通知权限；拒绝后保持未开启，可在“系统设置 → 通知 → Codex 额度”允许通知后重新开启。

- 每批在到期前 3 天、1 天各提醒一次；首次发现已临近到期的券只补最近的一次。
- 通知显示张数和准确到期时间，无声音、角标或自动用券操作。点击后打开现有额度窗口，直接显示当前重置券明细。
- App 退出不撤销已安排通知；成功刷新发现券已消失时会撤销。App 未运行期间无法得知券已使用，所以文案保留“如已使用，请忽略”。
- 关闭开关会清除本功能的待发与旧通知。重新开启不会补发已经提醒过的档位。
- 勿扰、专注模式和关机可能影响投递，不能承诺准时弹出。

安装验收不得替用户开启提醒、申请权限或发送真实测试通知；覆盖更新也不应重置用户已有的提醒选择。授权、拒绝授权及冷/热启动点击验收需要用户主动参与，并单独记录结果。

## 检查刷新是否发生

额度状态文件是：

```text
~/Library/Application Support/CodexQuota/quota-state-v1.json
```

开始一次真实 Codex 任务前记录文件中的 `snapshot.capturedAt`，任务停止产生会话活动后等待 8 秒，再检查成功快照的时间是否前进且 `failure` 已清除。文件修改时间前进本身不代表成功刷新，因为失败记录也会保存。若成功快照没有变化：

1. 确认 Codex 正在运行。
2. 确认 `~/.codex/sessions` 存在。终端里的 `export CODEX_HOME=...` 不会自动传给当前 LaunchAgent；若定制了 LaunchAgent 环境，再检查对应目录。
3. 在菜单面板点击手动刷新，判断是活动监听问题还是官方读取问题。
4. 即使活动监听失效，300 秒兜底仍应更新。

显示器或 Mac 休眠后，自动读取应暂停；首次唤醒会立即恢复并读取一次。当前可见额度的最早重置点若早于下一次兜底，会在重置后 30 秒补读；已经跨边界读取或已经尝试过的边界不重复。

## 常见状态

### Codex 已运行，但额度菜单未出现

先检查 LaunchAgent：

```bash
launchctl print "gui/$(id -u)/com.cui.codexquota.launcher"
```

若未运行，重新执行安装脚本。若用户已选择过“退出 Codex 额度”，需要真正退出并重新启动 Codex，当前会话的抑制标记才会清除。

### 菜单显示旧数据

面板会保留最后一次成功快照。先尝试手动刷新；若仍失败，确认 Codex 自带的 app-server 可执行文件存在，并查看面板中的失败类型。初始化阶段限时 8 秒，初始化完成后的额度请求限时 3 秒；超时或响应超过 1 MiB 时都会保留旧快照并回收查询进程。

程序优先在系统登记的 Codex 应用中查找 `Contents/Resources/codex-cli/bin/codex`，并兼容旧位置 `Contents/Resources/codex`；找不到时再检查 `/Applications/ChatGPT.app` 和 `/Applications/Codex.app`。Codex 更新后若出现 `codexNotInstalled`，先核对这两个位置，不要修改 Codex 本体、建立替代软链接或删除额度缓存。

### 只想暂时隐藏额度菜单

在“更多”菜单选择“退出 Codex 额度”。这不会停止后台监听器，只会抑制当前 Codex 会话；下次 Codex 启动时恢复。

## 完全卸载

只有在明确要移除工具时才执行：

```bash
./scripts/uninstall-local-app.sh
```

脚本先停止后台跟随与额度 App，再使用已安装 App 的身份清除本功能的待发通知和通知中心旧提醒。支持提醒的版本会先输出 `CODEX_QUOTA_NOTIFICATIONS_CLEARED`；完整卸载结束输出 `CODEX_QUOTA_UNINSTALL_COMPLETE`。清理失败就保留 App 供重试，不直接删除安装包留下孤立通知。

删除后确认 `launchctl print` 查不到该标签，`pgrep -x CodexQuotaLauncher` 和 `pgrep -x CodexQuotaApp` 都没有结果，再视为卸载完成。

上述操作保留本地额度缓存。若同时确认要删除缓存、手动退出标记和旧版本遗留的 `quota-snapshot-v1.json`，再执行：

```bash
rm -rf "$HOME/Library/Application Support/CodexQuota"
```

安装脚本会原位替换 App，没有自动回滚。更新前如需保留回滚能力，应先备份当前 `/Applications/Codex 额度.app` 和 LaunchAgent plist。

## 固定标识和路径

| 项目 | 值 |
| --- | --- |
| 主程序 bundle ID | `com.cui.codexquota` |
| Codex bundle ID | `com.openai.codex` |
| LaunchAgent 标签 | `com.cui.codexquota.launcher` |
| 主程序 | `/Applications/Codex 额度.app` |
| LaunchAgent plist | `~/Library/LaunchAgents/com.cui.codexquota.launcher.plist` |
| 缓存目录 | `~/Library/Application Support/CodexQuota/` |
