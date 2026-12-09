# Agent Guide for Codex Quota / Codex 额度 AI 协作指引

This file is for coding agents working in this repository. Follow the English rules as authoritative; the Chinese text mirrors the same intent for local maintainers.

本文件给代码 agent 使用。英文规则为协作基准，中文说明用于帮助本地维护者快速核对。

## Product Boundary

- Current public scope is the macOS menu-bar app and its lightweight launcher.
- This is a source-replication project, not a prebuilt binary distribution. Do not add `.pkg`, `.dmg`, notarization, or release-binary work unless explicitly requested.
- The existing overview window remains an on-demand recovery and notification-details surface, not the primary product.
- Do not restore the desktop Widget, stale Xcode project, or visual research archive unless the user explicitly asks.
- Do not turn the project into a dashboard, charting tool, general alert system, multi-account manager, or settings center. The only notification feature is opt-in reset-credit expiry reminders at 72 and 24 hours.

## Agent Routing

- This repository targets local coding agents with file and shell access, such as Codex, Claude Code, and Cursor.
- Web chat assistants cannot install or replicate the tool. If there is no local file and shell access, stop and tell the user to use a local coding agent.
- Installation, replication, or source-build requests must follow `docs/ai-replication-runbook.md` first. Do not install from README alone.
- Visual replication checks must use `DESIGN.md` plus `docs/replication-checklist.md`.
- Public-tree cleanup must use `scripts/check-public-tree.sh`; never upload build caches, copied icons, screenshots, secrets, or private local paths.

## Design Boundary

- `DESIGN.md` is the visual source of truth.
- Each menu-bar status item is a 14 pt official client app logo + 16 pt ring + one percentage outside the ring, supporting switchable single-slot (default) and dual-slot modes.
- `QuotaRingPresentation` must drive both the ring and the percentage text.
- Client app logos (Codex, Antigravity, and future tools) render as original full-color icons without monochrome template masking; Codex's panel row keeps the official GPT template.
- Do not add green progress bars, row-level gauges, pie charts, nested cards, custom glass, custom shadows, or redesigned client icons.
- `MenuBarExtra(.window)` owns selected state and window geometry/shadow. Follow DESIGN.md's quiet content-plane background and custom single-outline coupon; do not substitute default glass or SF `ticket` solely because they are native.
- Any visual change to ring placement, panel hierarchy, row information, action count, or density must update `DESIGN.md` before SwiftUI changes.

## Data and Privacy

- The only quota sources are Codex app-server's read-only `account/rateLimits/read` and Antigravity official CLI's read-only `agy usage --json`.
- Do not read `auth.json`, store access tokens, parse session/conversation bodies, inspect cookies, use Keychain data, scrape billing pages, probe undocumented local services, or call private web APIs.
- The session activity monitors may observe path activity under `$CODEX_HOME/sessions` / `~/.codex/sessions` and `~/.gemini/antigravity/conversations`, but must not open or parse session/conversation files.
- Local activity only decides when to refresh; it must never estimate quota or token usage.
- Public source must not commit OpenAI, Apple, or third-party artwork without redistribution rights.

## Lifecycle and Refresh

- LaunchAgent label: `com.cui.codexquota.launcher`.
- App bundle ID: `com.cui.codexquota`.
- Codex bundle ID: `com.openai.codex`.
- Antigravity bundle ID: `com.google.antigravity`.
- Installed app path: `/Applications/Codex 额度.app`.
- Launching Codex or Antigravity opens the quota app in the background; final exit of all watched apps terminates it.
- Manual quit suppresses the quota app for the current watched-app session only.
- An explicit user/notification launch may inspect the existing window without Codex; load the cache and read once, without starting automatic refresh. Close and clean up when inspection ends. Keep notification delivery separate from the app's lifetime.
- Notification clicks reuse the overview window and reveal current reset-credit details. Never redeem a credit, launch Codex, or request notification permission without the user enabling the reminder switch.
- Refresh immediately on app start, first wake, and manual refresh.
- Debounce Codex session activity for 3 seconds before reading.
- Keep the fallback refresh interval at 300 seconds.
- Pause automatic refresh during display or Mac sleep; deduplicate wake notifications.
- If the earliest visible reset boundary is earlier than the next fallback refresh, read once at reset + 30 seconds.

## App-Server Protocol

- Use the strict sequence `initialize -> initialized -> account/rateLimits/read`.
- Default timeouts are 8 seconds for initialization and 3 seconds for the quota request.
- JSONL line and unfinished-buffer limits are 1 MiB.
- Every success, failure, timeout, parse error, or oversized response must clean up the child process.
- Keep the app-server model short-lived: one read, one exit.

## Build and Verification

- Use Swift Package Manager as the public build path.
- Do not initialize Git, commit, push, upload, or create a release from this local workspace unless the user explicitly asks.
- Run:

```bash
swift run CodexQuotaCoreCheck
swift build --product CodexQuotaApp
swift build --product CodexQuotaLauncher
```

- `swift run CodexQuotaCoreCheck` must print `CODEX_QUOTA_CORE_CHECK_PASS`.
- Only claim `swift test` passed if it prints a real execution summary. A compile-only result is not a test run.
- Local replication entrypoint is `docs/ai-replication-runbook.md`; local installation script is `scripts/install-local-app.sh`.
- The public repo does not include OpenAI or Google icon files. `scripts/build-dev-app.sh` copies the Codex app icon and menu-only GPT template from local ChatGPT/Codex Desktop, plus the Antigravity app icon (`icon.icns`) from local Antigravity Desktop into the private built app bundle. Preserve all source files; never redraw them.

## Documentation Order

1. `README.md`: human-facing product entry, privacy boundary, and local-agent prompt.
2. `README.en.md`: English mirror of the human-facing entry.
3. `PRODUCT.md`: product scope and success criteria.
4. `DESIGN.md`: visual and interaction contract.
5. `docs/ai-replication-runbook.md`: local-agent source replication flow.
6. `docs/replication-checklist.md`: visual and behavior replication checks.
7. `docs/architecture.md`: lifecycle, refresh, and data flow.
8. `docs/operator-runbook.md`: install checks and troubleshooting.
9. `docs/agent-handoff.md`: cross-agent handoff notes, gotchas, and A2A collaboration patterns.
