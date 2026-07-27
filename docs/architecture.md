# 当前架构

## 组成

```text
用户登录
  └─ LaunchAgent: com.cui.codexquota.launcher
       └─ CodexQuotaLauncher
            ├─ 监听 com.openai.codex 启动/退出
            ├─ Codex 启动 → 后台打开 Codex 额度
            └─ Codex 最后一个实例退出 → 关闭 Codex 额度

Codex 额度
  ├─ MenuBarExtra(.window)
  ├─ FSEvents 会话活动信号
  ├─ 3 秒活动防抖 + 300 秒兜底 + 重置点补读
  ├─ 休眠暂停 + 唤醒去重恢复
  ├─ Codex app-server: account/rateLimits/read
  └─ 本地缓存 quota-state-v1.json
```

`CodexQuotaCore` 保存数据模型、投影、刷新单飞、兜底与重置点调度、活动防抖、电源状态、生命周期策略和缓存格式。`CodexQuotaRuntime` 负责启动 Codex app-server、读取官方额度，以及监听会话目录的文件活动。

## 生命周期

后台监听器在用户登录后由 LaunchAgent 静默运行。它监听 `NSWorkspace` 的应用启动和退出通知，并在自身启动时检查 Codex 是否已经运行。

- Codex 启动：清除上一次会话的抑制标记，再后台打开 `/Applications/Codex 额度.app`，不抢焦点。
- Codex 仍有其他实例：不关闭额度工具。
- Codex 最后一个实例退出：正常终止额度工具，并清除抑制标记。
- 用户手动退出额度工具：写入 `suppress-until-codex-relaunch`，当前 Codex 会话不再自动拉起。

额度 App 自身也会检查 Codex 是否运行。若被单独打开但 Codex 未运行，它会直接退出。

## 刷新时序

刷新来源共六种：

1. 额度 App 启动后立即读取。
2. `~/.codex/sessions` 停止变化 3 秒后读取。
3. 每 300 秒兜底读取。
4. 当前 Codex、Spark 的最早重置点早于下一次兜底时，在重置后 30 秒读取。
5. 显示器或 Mac 唤醒后读取。
6. 用户手动点击刷新。

收到 `willSleep` 或 `screensDidSleep` 后，应用取消待执行的活动防抖、300 秒兜底和重置点任务，并阻止新的自动读取。首次 `didWake` 或 `screensDidWake` 恢复调度并读取一次；连续到达的第二个唤醒通知被电源状态门忽略。若睡前读取仍在进行，唤醒读取会在它结束后串行补上，不并发启动第二个 app-server。手动刷新不受休眠门限制。

FSEvents 只返回路径活动信号，不打开或解析会话文件。代码支持读取额度 App 自身进程环境中的 `CODEX_HOME`，但当前 LaunchAgent 不会继承终端里的 `export CODEX_HOME=...`，因此标准安装默认使用 `~/.codex/sessions`。3 秒是防抖等待，不包含 app-server 启动、协议交互、存储和界面更新时间；本机完整链路通常约 6 秒，使用 8 秒窗口验收。这里的“近实时”不是服务端推送或毫秒级实时。

`RefreshCoordinator` 保证同一时刻只有一次真实读取。读取失败时写入失败状态，但保留上一次成功快照。

## 官方额度读取

每次读取都会启动 Codex 附带的 `codex app-server --stdio`，依次发送：

1. `initialize`
2. `initialized`
3. `account/rateLimits/read`

初始化与额度请求分别限时 8 秒、3 秒。JSONL 单行及未完成缓冲最多 1 MiB；超时、超限、协议错误、服务提前退出或成功返回都会进入同一进程回收路径。读取仍是“一次启动、一次请求、一次退出”，不维持常驻 app-server。随后把官方返回投影为菜单栏所需的 Codex、Spark、重置时间和重置券。应用不读取 `auth.json`，也不自行计算 token 使用量。

## 本地状态

当前 SwiftPM 本地安装使用：

- `~/Library/Application Support/CodexQuota/quota-state-v1.json`
- `~/Library/Application Support/CodexQuota/suppress-until-codex-relaunch`

前者保存最后一次额度快照和刷新失败状态，后者只表示“本次 Codex 会话内不要再次拉起额度工具”。

## 构建形态

`Package.swift` 当前只构建：

- `CodexQuotaApp`
- `CodexQuotaLauncher`
- Core、Runtime、检查程序和测试包

公开源码版以 SwiftPM 为唯一构建入口，不包含旧 Xcode 工程、Widget 目标或可重新分发的官方图标素材。开发构建时，脚本会从用户本机已安装的 ChatGPT/Codex Desktop 复制 Codex 图标到私有构建产物中。
