# Contributing / 贡献指南

## English

Thanks for taking a look at this small utility. The project is intentionally narrow: it is a quiet local Codex quota indicator, not a usage dashboard.

Before opening a pull request:

- Read [AGENTS.md](AGENTS.md), [PRODUCT.md](PRODUCT.md), and [DESIGN.md](DESIGN.md).
- Keep the public source edition focused on the menu bar. The existing overview window also shows notification details; opt-in reset-credit reminders at 72 and 24 hours are the only alert feature. Discuss any widget, charts, other alerts, multi-account management, or settings screens in an issue before implementing them.
- Do not read `auth.json`, session file contents, cookies, Keychain data, billing pages, or private web APIs.
- Do not commit OpenAI, Apple, or third-party artwork unless the asset license clearly permits redistribution.
- Keep visual changes small and document them in `DESIGN.md` before touching SwiftUI code.
- Run the [core checks](docs/operator-runbook.md#核心检查) and paste the exact command output in the pull request.

Good first issues are usually documentation fixes, test coverage, build-script portability, and small reliability improvements.

## 中文

欢迎参与。这个项目刻意保持很窄：它是一只安静的 Codex 额度“电量表”，不是完整用量仪表盘。

提交 PR 前请先：

- 阅读 [AGENTS.md](AGENTS.md)、[PRODUCT.md](PRODUCT.md) 和 [DESIGN.md](DESIGN.md)。
- 公开源码版以菜单栏为主，现有概览窗口也用于查看通知明细；提醒仅限默认关闭的重置券到期前 72 / 24 小时通知。桌面 Widget、图表、其他提醒、多账号或设置中心需先通过 Issue 讨论。
- 不读取 `auth.json`、会话正文、Cookie、Keychain、账单网页或私有网页接口。
- 不提交 OpenAI、Apple 或第三方视觉素材，除非对应许可证明确允许重新分发。
- 视觉改动要小，且先更新 `DESIGN.md`，再改 SwiftUI。
- 运行[核心检查](docs/operator-runbook.md#核心检查)，并在 PR 里贴出真实命令输出。

适合作为起步的问题通常是文档修正、测试补充、构建脚本兼容性和小范围可靠性改进。
