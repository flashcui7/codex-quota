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
  ├─ 可选到期提醒 → macOS 本地通知队列
  └─ 本地缓存 quota-state-v1.json
```

`CodexQuotaCore` 保存数据模型、投影、刷新调度、生命周期策略、缓存格式和纯函数提醒计划。`CodexQuotaRuntime` 负责官方额度读取、会话目录活动监听，以及系统通知队列和提醒去重记录。App 层连接菜单、概览窗口与通知点击，不把通知文案当作额度数据。

## 生命周期

后台监听器在用户登录后由 LaunchAgent 静默运行。它监听 `NSWorkspace` 的应用启动和退出通知，并在自身启动时检查 Codex 是否已经运行。

- Codex 启动：清除上一次会话的抑制标记，再后台打开 `/Applications/Codex 额度.app`，不抢焦点。
- Codex 仍有其他实例：不关闭额度工具。
- Codex 最后一个实例退出：正常终止额度工具，并清除抑制标记。
- 用户手动退出额度工具：写入 `suppress-until-codex-relaunch`，当前 Codex 会话不再自动拉起。

后台拉起带有 `--follow-codex`，Codex 未运行或当前会话已被抑制时直接退出。用户主动打开或点击到期通知则复用 `quota-overview` 窗口；Codex 未运行时允许读取缓存和刷新一次，不启动活动监听或自动调度。窗口关闭后结束未完成的读取再退出。查看期间 Codex 新启动会切回跟随模式，同一会话内的手动退出抑制不会被通知点击清除。真正退出 Codex 时仍由监听器关闭额度 App。

App 终止前会取消自身 reader，回收查询子进程，并禁止尚未开始的读取随后启动；已交给系统的提醒不随 App 退出而取消。

## 刷新时序

刷新来源共六种：

1. 额度 App 启动后立即读取。
2. `~/.codex/sessions` 停止变化 3 秒后读取。
3. 每 300 秒兜底读取。
4. 当前可见 Codex 窗口的重置点早于下一次兜底时，在重置后 30 秒读取；隐藏的 Spark 不参与菜单取值或重置点调度。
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

初始化与额度请求分别限时 8 秒、3 秒。JSONL 单行及未完成缓冲最多 1 MiB；超时、超限、协议错误、服务提前退出或成功返回都会进入同一进程回收路径。读取仍是“一次启动、一次请求、一次退出”，不维持常驻 app-server。随后把官方返回投影为菜单栏所需的 Codex、重置时间和重置券；原始 Spark 数据仍保留供诊断查看。应用不读取 `auth.json`，也不自行计算 token 使用量。

## 本地状态

当前 SwiftPM 本地安装使用：

- `~/Library/Application Support/CodexQuota/quota-state-v1.json`
- `~/Library/Application Support/CodexQuota/suppress-until-codex-relaunch`
- `~/Library/Application Support/CodexQuota/reset-credit-reminders.json`

第一个文件保存最后一次额度快照和刷新失败状态，第二个只表示“本次 Codex 会话内不要再次拉起额度工具”。第三个单独保存提醒开关与系统已接受的档位、数量和通知正文，不改变额度缓存格式。关闭提醒保留到期前的去重记录；卸载时确认系统队列已清空后才删除提醒状态文件。

## 重置券到期提醒

`ResetCreditReminderPlan` 根据有效到期批次生成到期前 72 小时和 24 小时的计划；已进入范围时只补最近一档，过期不补。完整到期时刻和档位组成稳定标识，本地记录阻止刷新、重启和重新授权造成重复。

`ResetCreditReminderCoordinator` 在成功读取后同步系统队列：删除已消失、未知、冲突或零张情况下的旧提醒；部分未知只安排已知批次。读取失败本身不改变已有计划；关闭开关或撤销系统权限仍会清理提醒。状态查询不申请权限，只有用户主动开启开关才可能申请。

协调器串行处理开关、同步和清理，避免关闭后仍有异步任务补入通知。未来档位用同一个标识更新数量或日期文案；已接受且已经过了提醒时刻的档位不再补发。系统适配层区分“定时提醒”和“首次补发”，不能因为安排期间跨过了提醒时刻，就把定时请求改成即时通知。

`SystemResetCreditNotifications` 使用 macOS 普通本地通知，不设置声音或角标，不额外轮询。清理只处理 `codexquota.reset-credit.` 前缀：先读取待发，再读取已投递，将需删除标识同时从两处移除，避免通知正在投递时漏清。卸载还会回读两个队列，确认清理成功。

通知不携带可兑换操作，只传递查看重置券的意图。点击后显示当前快照中的明细，不把通知文案中的旧数量当作最新结果。投递遵守 macOS 通知、专注模式及开关机状态，不能保证准时弹出。

## 构建形态

`Package.swift` 当前只构建：

- `CodexQuotaApp`
- `CodexQuotaLauncher`
- Core、Runtime、`CodexQuotaCoreCheck`、诊断用 `CodexQuotaProbe` 和测试包

公开源码版以 SwiftPM 为唯一构建入口，不包含旧 Xcode 工程、Widget 目标或可重新分发的官方图标素材。开发构建时，脚本会从用户本机已安装的 ChatGPT/Codex Desktop 复制 Codex 应用图标与菜单行的 GPT 模板到私有构建产物中，并核对原文件和副本的哈希。
