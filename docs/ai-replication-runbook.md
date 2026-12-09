# AI Replication Runbook / 本地 Agent 复刻手册

For local coding agents only. This runbook is for Codex, Claude Code, Cursor, or another agent that can read local files and run shell commands on the user's Mac.

If you are a web chat assistant without local file and shell access, stop. Tell the user to open this repository in a local coding agent.

## Goal

Build and install Codex Quota from source on the user's Mac without changing the product design, reading private account material, or guessing when checks fail.

## Hard Rules

- Do not read `~/.codex/auth.json`.
- Do not open or parse Codex session file contents.
- Do not read cookies, Keychain items, billing pages, or private web APIs.
- Do not change UI code, replace icons, restore widgets, or redesign the menu bar.
- Do not upload, push, publish, create releases, or initialize Git unless the user explicitly asks.
- Do not enable expiry reminders, request notification permission, or send real test notifications as part of installation. A fresh install defaults off; an update must preserve the user's existing choice.
- Do not report success unless the verification commands below actually pass.

## Flow

1. Confirm you have local file access and shell access on the user's Mac. If not, stop.
2. Read `AGENTS.md`, `NOTICE.md`, `SECURITY.md`, and `docs/replication-checklist.md`.
3. Run the preflight check:

   ```bash
   ./scripts/check-before-install.sh
   ```

   Continue only if it prints `CODEX_QUOTA_READY_TO_INSTALL`.
4. Install from source:

   ```bash
   ./scripts/install-local-app.sh
   ```

5. Run the post-install check:

   ```bash
   ./scripts/check-after-install.sh
   ```

6. If Codex is not running, tell the user to open Codex. Do not treat the missing menu-bar item as failure in that state.
7. Compare the result against `docs/replication-checklist.md`. The install check verifies files and processes, not visual parity or notification delivery. Record native UI and notification checks separately; do not run permission or delivery checks without the user's participation.
8. Report in plain language:
   - whether installation succeeded;
   - which checks passed;
   - whether Codex needs to be opened;
   - which visual or notification checks remain unverified;
   - any blocker and the exact command output that proves it.

## Stop Conditions

Stop instead of improvising when:

- the agent has no local file or shell access;
- preflight does not print `CODEX_QUOTA_READY_TO_INSTALL`;
- install or post-install verification fails;
- Codex/ChatGPT Desktop is missing;
- the user asks for a prebuilt app, `.pkg`, `.dmg`, signing, notarization, widget, dashboard, or UI redesign.

## Optional Developer Checks

For code changes, run the source checks as well:

```bash
swift run CodexQuotaCoreCheck
swift build --product CodexQuotaApp
swift build --product CodexQuotaLauncher
plutil -lint Config/DevInfo.plist Config/com.cui.codexquota.launcher.plist
zsh -n scripts/*.sh
```

`swift test` only counts if it prints a real test execution summary.
