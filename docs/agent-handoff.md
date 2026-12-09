# 跨 Agent 交接与协作指南 / Cross-Agent Handoff Guide

本文件面向接手本仓库的 **Codex、Antigravity、Claude Code、Cursor** 等本地 Coding Agent，记录最近一次由 Antigravity 完成的多工具架构演进（Commit `418f597` 与 `44bd27d`），说明后续如何安全接手、扩展第三个工具，以及本地多 Agent（含 A2A）配合方式。

---

## 1. 最近做了什么（Antigravity 接手变更总览）

在保留原有 Codex 额度读取、重置券到期明细与 72h/24h 到期提醒零回归的前提下，完成了以下演进：

### 1.1 基线收拢（Commit `418f597`）
- 将此前停留在工作区的 55 个 Codex 改动（重置券到期明细、到期提醒、轻浅表面、官方 GPT 模板图标与 `codex-cli/bin/codex` 路径适配）收拢为完整基线 commit。

### 1.2 Antigravity 多源外显与交互升级（Commit `44bd27d`）
- **核心模型与投影（`Sources/CodexQuotaCore/`）**
  - `QuotaProvider.swift`：定义 `QuotaProvider`（`.codex` / `.antigravity`）、`MenuBarDisplayMode`（`.singleSlot` / `.dualSlot`）、`WatchedAppBundleIdentifiers` 与纯函数切换策略 `QuotaProviderPresentationPolicy`。
  - `AntigravityQuotaModels.swift`：解析官方 `agy usage --json` 返回结构；按 Gemini 主力模型池取最紧窗口（并列时 5 小时优先于本周），过滤 epoch 占位时间（如 `1970-01-01T00:00:00Z`），其余模型池（如 `Claude & GPT`）归入次级池。
  - `AntigravitySnapshotStore.swift` / `AntigravityRefreshCoordinator.swift`：独立持久化至 `antigravity-quota-state-v1.json`，独立刷新协调与错误保留，不与 Codex 的 `quota-state-v1.json` 互相干扰。
  - `ResetBoundaryRefreshScheduler.swift`：新增通用 `schedule(boundaries:capturedAt:now:nextFallbackAt:operation:)` 重载，供 Codex 与 Antigravity 共用重置点 +30s 补读逻辑。
- **官方只读数据源与活动监听（`Sources/CodexQuotaRuntime/`）**
  - `AntigravityUsageReader.swift`：定位官方 `agy` CLI（支持 `ANTIGRAVITY_CLI_PATH`、`~/.local/bin/agy`、Homebrew 与 `PATH`），短生命周期执行 `agy usage --json`（12 秒超时、1 MiB 输出上限、所有退出/异常/取消路径统一调用 `ProcessShutdown.stop` 回收子进程）。
  - 复用 `CodexSessionActivityMonitor` 监听 `~/.gemini/antigravity/conversations` 路径活动做 3 秒防抖刷新，**只听事件、绝不打开或解析会话内容**。
- **菜单栏、面板与双应用生命周期（`App/`）**
  - `App/CodexQuotaLauncher/main.swift` & `App/CodexQuotaApp/AppModel.swift`：同时监听 `com.openai.codex` 与 `com.google.antigravity`，任一启动即后台拉起额度 App，全部退出后关闭。
  - `App/CodexQuotaApp/Views/MenuBarQuotaLabel.swift`：支持单栏位（默认，随面板切换）与双栏位并显（按运行状态各自显隐，在「⋯ 更多」菜单中切换并持久化）。
  - `App/CodexQuotaApp/Views/AntigravityBrandIcon.swift` & `CodexBrandIcon.swift`：引入 `ClientIconNormalizer`，按源图标最高分辨率档位的实心可见框裁切归一化，确保多客户端原色 LOGO 在菜单栏和切换条里尺寸严格一致。
  - `App/CodexQuotaApp/Views/AntigravityPoolSection.swift` & `MenuPanelView.swift` & `OverviewView.swift`：顶部增加 `Codex | Antigravity` 分段切换条；Gemini 主力池默认收起只显示 1 行最紧窗口，点击展开全部窗口；其他模型池默认收起为 54pt 单行；概览窗口同步展示双源状态。
- **构建、验证与文档**
  - `scripts/build-dev-app.sh` / `check-before-install.sh` / `check-after-install.sh`：自动从本机 `/Applications/Antigravity.app/Contents/Resources/icon.icns` 复制官方图标为 `AntigravityIcon.icns` 并核对 SHA-256，不入公开源码库。
  - 同步更新 `DESIGN.md`、`AGENTS.md`、`CHANGELOG.md`、`README.md`、`README.en.md`、`.gitignore`，并新增 `Fixtures/antigravity/usage-sample.json`、`Tests/CodexQuotaCoreTests/AntigravityQuotaTests.swift` 及 `CodexQuotaCoreCheck` 校验项。

---

## 2. 已踩过并根治的坑（后续不要回退）

1. **macOS `MenuBarExtra` 会静默丢弃第二张 `Image`**
   - `MenuBarExtra` 的 `label` 在 AppKit 底层只映射为 `NSStatusBarButton` 的单个 `image` + 单个 `title`。
   - 因此 **LOGO（14pt）+ 间距（4pt）+ 圆环（16pt）必须合成为同一张 `NSImage`**（见 `QuotaMenuBarCompositeImage`），绝不能在 `HStack` 里放两个独立的 `Image`。
   - 合成图不能设 `isTemplate = true`（否则带白色圆角底的客户端 LOGO 会糊成实心方块）；圆环在 `NSImage(size:flipped:drawingHandler:)` 内通过 `NSAppearance.currentDrawing()` 动态判断 `.vibrantDark`/`.darkAqua` 与 `.vibrantLight`/`.aqua`，分别绘制白色/黑色轨道与有效弧。
2. **不同客户端图标（`.icns` vs `.png`）视觉尺寸不统一**
   - `.icns` 在 14pt 绘制时会命中低分辨率档位，而 `.png` 常带 15%–20% 透明阴影外边距。
   - 必须通过 `ClientIconNormalizer.normalize(_:)` 取最高分辨率档位并按 `alpha > 160` 实心边界裁剪归一化（保留 1.5% 抗锯齿余量）。后续接入 Claude Code、Cursor 等新工具图标时直接复用该归一化器。
3. **单栏位模式下的菜单栏与面板同步**
   - `AppModel.selectedProvider` 是单栏位菜单栏与面板的唯一真源；只在启动、应用启动/退出边界由 `QuotaProviderPresentationPolicy` 自动切换，不应在视图读取层覆盖用户手动切换。
4. **测试注入隔离**
   - `AppModel.init` 中当外部注入了测试 `quotaReader` 且未传 `antigravityQuotaReader` 时，不自动发现本机真实 `agy`，保证离线单测确定性。

---

## 3. Codex 后续接手检查清单

### 3.1 开工前阅读顺序
1. `AGENTS.md`（产品边界、隐私红线、构建验证命令）
2. `DESIGN.md`（视觉与交互冻结契约——任何影响布局、密度、图标、圆环的改动必须先改文档并经用户确认）
3. 本文件 `docs/agent-handoff.md`（最近演进上下文与踩坑记录）
4. `docs/architecture.md`（生命周期与刷新时序）

### 3.2 接入第 N 个新工具（如 Claude Code）时的标准模式
- **数据源**：仅允许官方只读 CLI / 本地公开协议，禁止读凭据、Cookie、Keychain 或探测未公开本地服务。
- **隔离性**：新增独立 `SnapshotStore` JSON 文件、独立 `RefreshCoordinator`、独立 FSEvents 活动监听与防抖器，确保任一源失败不拖垮其他源。
- **视觉一致性**：菜单栏前置 14pt 经 `ClientIconNormalizer` 归一化后的该客户端原版 LOGO + 16pt 圆环 + 环外百分比；面板遵循单大数、360pt 宽、单层轻浅表面、次级池默认收起。

### 3.3 交付前必跑验证
```bash
swift run CodexQuotaCoreCheck          # 必须输出 CODEX_QUOTA_CORE_CHECK_PASS
swift build --product CodexQuotaApp
swift build --product CodexQuotaLauncher
./scripts/install-local-app.sh         # 本机实机安装并输出 CODEX_QUOTA_INSTALL_CHECK_PASS
```
推送公开仓库前，务必先清理本地构建缓存并跑公开树检查：
```bash
rm -rf .build Build
./scripts/check-public-tree.sh         # 必须输出 CODEX_QUOTA_PUBLIC_TREE_READY
```
*注：在纯 CommandLineTools 环境下 `swift test` 可能仅编译不输出测试执行汇总，未看到真实执行汇总前不得宣称 `swift test` 已运行通过。*

---

## 4. 跨 Agent（Codex ↔ Antigravity）协作与 A2A 配合模式

在本机同一仓库下，建议按复杂度从低到高选用以下配合方式：

### 方式 1：仓库契约交接（最稳，默认启用）
- 把 Git 历史 + `AGENTS.md` + `DESIGN.md` + `docs/agent-handoff.md` 当作共享长期记忆。
- 每次实质性迭代结束时，接手方在 `docs/agent-handoff.md` 顶部补充简短的交接记录（改了什么、踩了什么坑、遗留什么待验收项），避免下一个 Agent 重复排障或推翻已有视觉共识。

### 方式 2：优势分工 + Git 分支 / Worktree 互审
- **视觉/交互原型**：由 Antigravity 先用生成式 HTML 交互预览与用户对齐视觉，再回写 `DESIGN.md`。
- **底层实现/系统排障/对抗审查**：两个 Agent 可在不同分支或 `git worktree` 并行开发，或采用“A 实现、B 做交付前只读对抗审查（查并发、进程回收、隐私红线与边界条件）”的双视角质检。

### 方式 3：本地 CLI 非交互互调（最轻量的本机 A2A）
两个工具都支持官方非交互 CLI 模式，可在需要第二意见或跨模型交叉验证时直接互调：
- **Antigravity 调用 Codex（只读审查或子任务）**：
  ```bash
  codex exec "请以只读视角审查当前 git diff 中的 Swift 并发安全、子进程回收与 DESIGN.md 一致性"
  ```
- **Codex 调用 Antigravity（只读评审或分析）**：
  ```bash
  agy -p "请审查当前 git diff 的 UI 交互边界与 DESIGN.md 契约匹配度" --output-format json
  ```
- **防冲突原则**：CLI 互调默认限定为**只读分析/代码审查**；如果确实需要委托写代码，应先切出独立 `git worktree`，禁止两个 Agent 同时写入同一个工作区目录。

### 方式 4：MCP 共享工具层 & 远端 A2A 协议（按需演进）
- **本地 MCP Server**：若后续频繁跨 Agent 执行重复验收（如一键跑 CoreCheck、查缓存状态、检查公开树、对比设计基准），可把这些只读/受控校验封装为本地 MCP 工具，供 Codex 与 Antigravity 共用，保证口径 100% 一致。
- **A2A（Agent2Agent）标准协议**：适合跨进程/跨机器的长期自动化服务协作（通过 Agent Card 声明能力、JSON-RPC 传递异步 Task 与 Artifact）；对于当前单机本地 Swift 小工具开发，优先用 **方式 1 + 方式 2 + 方式 3** 即可覆盖 95% 协作需求，无需引入常驻服务复杂度。
