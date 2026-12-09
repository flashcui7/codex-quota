# Codex Quota / Codex 额度

![Platform](https://img.shields.io/badge/platform-macOS%2026-lightgrey)
![Swift](https://img.shields.io/badge/Swift-6.2-orange)
![License](https://img.shields.io/badge/license-MIT-blue)

[English](README.en.md)

Codex 与 Antigravity 的菜单栏额度小电量表。

![Codex Quota preview](docs/assets/preview.png)

历史版本实机截图，包含已移除的 Spark 和旧图标，不代表当前视觉验收结果；额度数字来自截图时的本机状态。

Codex Quota 是一个非官方的本地小工具。它把当前最紧张的 Codex 与 Antigravity（Gemini 主力池）剩余额度放到 Mac 菜单栏里，支持单栏位切换与双栏位并显，点开后能看到 Codex、重置券到期信息、Antigravity 各模型池剩余以及上次刷新时间。

它只做一件很小的事：让你不用打开设置页，也能扫一眼知道额度还剩多少。

这是一个纯 AI / vibe coding 项目：需求梳理、代码、文档、设计说明和 README 均由 AI 根据作者指令生成。作者负责提出需求、选择方向、确认视觉效果和本机验收。

本项目与 OpenAI 或 Google 没有官方关系。商标和素材边界见 [NOTICE.md](NOTICE.md)。

## 你会得到什么

- 菜单栏：各客户端原版官方 LOGO + 16pt 圆环 + 环外百分比，圆环和数字来自同一个额度值；支持「单栏位随面板切换」和「双栏位并显」。
- 面板：顶部原生分段切换 `Codex | Antigravity`，下方一个大百分比，分别展示 Codex + 可展开重置券、或 Antigravity 主力池（默认收起仅显最紧窗口）与可展开的其他模型池，底部提供刷新和更多。
- 生命周期：菜单栏随 Codex 或 Antigravity 启停；两者均未运行时，也能点击通知临时查看额度窗口。
- 到期提醒：可在“更多”中开启，在重置券到期前 3 天、1 天提醒；默认关闭，点击通知可查看明细。
- 数据：只读官方本地额度接口（`codex app-server` 与 `agy usage --json`），不读会话正文或账号凭据。

## 适合谁

- 你正在用 Codex 桌面版，希望不用打开设置页也能看到额度。
- 你会从源码构建，或者愿意让本地 agent 帮你构建。
- 你不是在找下载即用的安装包。

网页聊天 AI 不能直接安装这个工具。它看不到你的本机文件，也不能运行命令或把东西装进 Mac 菜单栏。请使用 Codex、Claude Code、Cursor 这类本地 coding agent。

## 这不是下载即用 App

这个仓库放的是源码和复刻方法，不提供预编译 App。懂代码的人可以自己构建；不懂代码的人可以交给 Codex、Claude Code、Cursor 这类能访问本机文件和终端的本地 agent 来安装。

## 使用前确认

- 你的 Mac 是 M 系列芯片，系统是 macOS 26 或更新版本。
- 你已经安装并登录了 Codex/ChatGPT 桌面版。
- 你能用 Codex、Claude Code、Cursor 这类本地 agent 打开这个仓库。
- 你允许这个 agent 在你的 Mac 上构建源码，并安装一个菜单栏小助手。
- 如果其中任何一项不满足，让 agent 先停下来告诉你缺什么。

## 让本地 agent 安装

用 Codex、Claude Code、Cursor 或其他本地 agent 打开这个仓库，然后发送：

```text
请按照 AGENTS.md 的复刻安装流程，从这个仓库源码安装 Codex Quota。不要读取我的账号凭据、Codex 会话正文、Cookie、Keychain 或账单页面。不要改 UI，不要换图标，不要上传、push 或发布任何东西。安装后告诉我是否成功，以及你验证了什么。
```

完整复刻方法给 agent 看：[AGENTS.md](AGENTS.md) 和 [docs/ai-replication-runbook.md](docs/ai-replication-runbook.md)。

## 隐私边界

Codex Quota 是本地小工具，尽量少碰数据。

- 不读取 `auth.json`。
- 不打开 Codex 对话文件。
- 不保存访问令牌。
- 不读取 Cookie、Keychain、账单页面或私有网页接口。
- 不用本地 token 数估算额度。

它只监听本机 Codex 是否有活动，用来判断什么时候刷新；不会打开对话文件。

## 从源码复刻

给开发者和本地 agent 的细节不放在首页：

- [AGENTS.md](AGENTS.md)：本地 agent 的入口和硬规则。
- [docs/ai-replication-runbook.md](docs/ai-replication-runbook.md)：源码复刻安装流程。
- [docs/operator-runbook.md](docs/operator-runbook.md)：排查和手动操作。
- [docs/replication-checklist.md](docs/replication-checklist.md)：视觉和行为验收清单。

## 文档

- [README.en.md](README.en.md)：英文说明。
- [PRODUCT.md](PRODUCT.md)：产品范围。
- [DESIGN.md](DESIGN.md)：视觉与交互契约。
- [CONTRIBUTING.md](CONTRIBUTING.md)：贡献指南。
- [SECURITY.md](SECURITY.md)：安全和隐私报告方式。

## 许可证

MIT。见 [LICENSE](LICENSE)。
