# Codex Quota

![Platform](https://img.shields.io/badge/platform-macOS%2026-lightgrey)
![Swift](https://img.shields.io/badge/Swift-6.2-orange)
![License](https://img.shields.io/badge/license-MIT-blue)

[中文说明](README.md)

Codex Quota is a small, unofficial menu-bar “battery meter” for Codex. It shows the lowest remaining quota in the macOS menu bar, then opens a compact panel with Codex, Spark, reset credits, and the latest refresh time.

This repository contains source code and a reproducible build recipe. It does not provide a prebuilt app download.

Codex Quota is not affiliated with OpenAI. Trademark and asset notes are in [NOTICE.md](NOTICE.md).

## Who It Is For

- You use the Codex desktop app on macOS and want quota visible without opening settings.
- You are comfortable building from source, or you can ask a local coding agent such as Codex, Claude Code, or Cursor to do it.
- You are not looking for a one-click app download.

Web chatbots cannot install this for you because they cannot see your files, run commands, or install a local menu-bar app. Use a local coding agent with file and shell access.

## Before You Start

- Your Mac uses Apple Silicon and runs macOS 26 or newer.
- You have installed and signed in to the Codex/ChatGPT desktop app.
- You can open this repository in a local agent such as Codex, Claude Code, or Cursor.
- You allow that agent to build the source code and install a small menu-bar helper on your Mac.
- If any item is missing, the agent should stop and tell you what is missing.

## Ask a Local Agent to Install

Open this repository in Codex, Claude Code, Cursor, or another local coding agent and send:

```text
Install Codex Quota from this repository by following AGENTS.md. Use the replication install flow. Do not read my account credentials, Codex session contents, cookies, Keychain items, or billing pages. Do not change the UI, replace the icon, upload, push, or publish anything. After installation, tell me whether it worked and what you verified.
```

The agent-facing recipe lives in [AGENTS.md](AGENTS.md) and [docs/ai-replication-runbook.md](docs/ai-replication-runbook.md).

## What It Does

- Shows a small ring and percentage in the menu bar.
- Opens a compact panel for Codex, Spark, reset credits, refresh, and quit.
- Appears when Codex starts and closes when Codex exits.
- Refreshes from Codex's read-only local quota interface.
- Keeps the last successful value if a refresh temporarily fails.

## Privacy

Codex Quota is local and deliberately narrow.

- It does not read `auth.json`.
- It does not open Codex conversation files.
- It does not store access tokens.
- It does not read cookies, Keychain items, billing pages, or private web APIs.
- It does not estimate usage from local token counts.

It only watches for local Codex activity so it knows when to refresh; it does not open conversation files.

## Build From Source

Developer and local-agent details are kept out of this human-facing page:

- [AGENTS.md](AGENTS.md): local agent routing and hard rules.
- [docs/ai-replication-runbook.md](docs/ai-replication-runbook.md): source replication install flow.
- [docs/operator-runbook.md](docs/operator-runbook.md): troubleshooting and manual operations.
- [docs/replication-checklist.md](docs/replication-checklist.md): visual and behavior checks.

## Docs

- [README.md](README.md): Chinese introduction.
- [PRODUCT.md](PRODUCT.md): product scope.
- [DESIGN.md](DESIGN.md): visual and interaction contract.
- [CONTRIBUTING.md](CONTRIBUTING.md): contribution guide.
- [SECURITY.md](SECURITY.md): security and privacy reporting.

## License

MIT. See [LICENSE](LICENSE).
