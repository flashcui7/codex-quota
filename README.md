# Codex Quota / Codex 额度

![Platform](https://img.shields.io/badge/platform-macOS%2026-lightgrey)
![Swift](https://img.shields.io/badge/Swift-6.2-orange)
![License](https://img.shields.io/badge/license-MIT-blue)

[English](README.en.md)

Codex Quota 是一个非官方的 Codex 菜单栏“小电量表”。它把当前最紧张的 Codex 剩余额度放到 Mac 菜单栏里，点开后能看到 Codex、Spark、重置券和上次刷新时间。

这个仓库不是下载 App 的地方。它放的是源码和复刻方法：懂代码的人可以自己构建；不懂代码的人可以交给 Codex、Claude Code、Cursor 这类能访问本机文件和终端的本地 agent 来安装。

本项目与 OpenAI 没有官方关系。商标和素材边界见 [NOTICE.md](NOTICE.md)。

## 适合谁

- 你正在用 Codex 桌面版，希望不用打开设置页也能看到额度。
- 你会从源码构建，或者愿意让本地 agent 帮你构建。
- 你不是在找下载即用的安装包。

网页聊天 AI 不能直接安装这个工具。它看不到你的本机文件，也不能运行命令或把东西装进 Mac 菜单栏。请使用 Codex、Claude Code、Cursor 这类本地 coding agent。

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

## 它做什么

- 在菜单栏显示一个小圆环和百分比。
- 点开后显示 Codex、Spark、重置券、刷新和退出。
- Codex 启动时出现，Codex 退出后关闭。
- 从 Codex 的只读本地额度接口刷新数据。
- 刷新失败时保留上一次成功数据。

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
