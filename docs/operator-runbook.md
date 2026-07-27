# 本地运行手册

## 安装或覆盖更新

本地 agent 应优先按 [ai-replication-runbook.md](ai-replication-runbook.md) 执行。手动操作时，在项目根目录运行：

```bash
./scripts/check-before-install.sh
./scripts/install-local-app.sh
./scripts/check-after-install.sh
```

脚本会重新构建主程序和后台监听器，验证 plist、签名，以及本机来源图标与安装副本是否一致，然后替换 `/Applications/Codex 额度.app`，重新注册 LaunchAgent。公开源码仓库不提交 OpenAI 图标 PNG；图标只在用户本机从已安装的 ChatGPT/Codex Desktop 复制到私有构建产物。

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
- 只有 Codex 正在运行时，`CodexQuotaApp` 才运行并显示菜单栏状态项。

## 核心检查

```bash
swift run CodexQuotaCoreCheck
swift build --product CodexQuotaApp
swift build --product CodexQuotaLauncher
```

核心检查必须输出 `CODEX_QUOTA_CORE_CHECK_PASS`。当前 Command Line Tools 环境可能只让 `swift test` 完成测试包编译；没有测试执行摘要时，不应把它记录为测试通过。

## 检查刷新是否发生

额度状态文件是：

```text
~/Library/Application Support/CodexQuota/quota-state-v1.json
```

开始一次真实 Codex 任务前记录文件修改时间，任务停止产生会话活动后等待 8 秒，再检查修改时间是否前进。若没有变化：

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

### 只想暂时隐藏额度菜单

在“更多”菜单选择“退出 Codex 额度”。这不会停止后台监听器，只会抑制当前 Codex 会话；下次 Codex 启动时恢复。

## 完全卸载

只有在明确要移除工具时才执行：

```bash
launchctl bootout "gui/$(id -u)/com.cui.codexquota.launcher" 2>/dev/null || true
if launchctl print "gui/$(id -u)/com.cui.codexquota.launcher" >/dev/null 2>&1; then
    echo "LaunchAgent 仍在运行，停止删除文件。" >&2
else
    pkill -x CodexQuotaLauncher 2>/dev/null || true
    pkill -x CodexQuotaApp 2>/dev/null || true
    rm -f "$HOME/Library/LaunchAgents/com.cui.codexquota.launcher.plist"
    rm -rf "/Applications/Codex 额度.app"
fi
```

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
