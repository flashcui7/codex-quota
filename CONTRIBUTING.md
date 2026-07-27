# Contributing / 贡献指南

## English

Thanks for taking a look at this small utility. The project is intentionally narrow: it is a quiet local Codex quota indicator, not a usage dashboard.

Before opening a pull request:

- Read [AGENTS.md](AGENTS.md), [PRODUCT.md](PRODUCT.md), and [DESIGN.md](DESIGN.md).
- Keep the public source edition menu-bar only. Do not add a desktop widget, charts, alerts, multi-account management, or settings screens without a prior issue.
- Do not read `auth.json`, session file contents, cookies, Keychain data, billing pages, or private web APIs.
- Do not commit OpenAI, Apple, or third-party artwork unless the asset license clearly permits redistribution.
- Keep visual changes small and document them in `DESIGN.md` before touching SwiftUI code.
- Run the core checks listed in the README and paste the exact command output in the pull request.

Good first issues are usually documentation fixes, test coverage, build-script portability, and small reliability improvements.

## 中文

欢迎参与。这个项目刻意保持很窄：它是一只安静的 Codex 额度“电量表”，不是完整用量仪表盘。

提交 PR 前请先：

- 阅读 [AGENTS.md](AGENTS.md)、[PRODUCT.md](PRODUCT.md) 和 [DESIGN.md](DESIGN.md)。
- 保持公开源码版只做菜单栏。不要在未讨论前加入桌面 Widget、图表、提醒、多账号或设置中心。
- 不读取 `auth.json`、会话正文、Cookie、Keychain、账单网页或私有网页接口。
- 不提交 OpenAI、Apple 或第三方视觉素材，除非对应许可证明确允许重新分发。
- 视觉改动要小，且先更新 `DESIGN.md`，再改 SwiftUI。
- 运行 README 中的核心检查，并在 PR 里贴出真实命令输出。

适合作为起步的问题通常是文档修正、测试补充、构建脚本兼容性和小范围可靠性改进。
