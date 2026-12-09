# Changelog / 更新记录

## Unreleased

- Add Antigravity quota display via the official read-only CLI (`agy usage --json`) with independent caching (`antigravity-quota-state-v1.json`), FSEvents activity debouncing on `~/.gemini/antigravity/conversations` (path activity only), and primary Gemini pool + expandable secondary pools (e.g. Claude & GPT).
- Support switchable single-slot (default) and dual-slot menu-bar modes in the same app, prefixing each status item with its normalized 14 pt official client app logo + 16 pt ring + percentage, and watching both `com.openai.codex` and `com.google.antigravity`.
- Restore quota refresh after Codex Desktop moves its bundled CLI to `codex-cli/bin/codex`; keep support for the previous layout in runtime discovery and install checks.
- Add opt-in, alert-only reset-credit expiry notifications at 72 and 24 hours, with persistent deduplication and owned-notification cleanup on disable or uninstall. Native permission and notification-click acceptance remains pending; see the [dated verification record](docs/implementation/reset-credit-reminders-evidence.md).
- Open current, expanded credit details in the existing overview window from notifications; permit one-shot inspection without Codex and clean up queries on app termination.
- Calibrate the menu-panel background to retain subtle native-material transmission instead of an almost opaque white fill.
- Add grouped reset-credit expiry details with explicit unknown/stale states and backward-compatible cached data.
- Refine the menu panel to show only Codex, use the official GPT menu template, and align reset-credit expiry columns across collapsed and expanded states.
- Adjust the content background and single-outline reset-credit coupon toward the confirmed preview. Native collapsed/expanded visual acceptance remains pending.
- Keep raw Spark data for diagnostics while excluding it from menu values and reset-boundary refreshes.
- Prepare the source tree for a public GitHub repository.
- Add MIT license, community docs, privacy notes, and AI agent guidance.
- Rewrite the GitHub landing README as a Chinese-first human entry and add a secondary English README.
- Add source-level Swift GitHub Actions checks on `macos-26`.
- Separate human-facing README content from local-agent replication instructions.
- Add local-agent replication runbook, replication checklist, and source-install guard scripts.
- Add a cropped real-app README preview and explicit pure AI / vibe coding disclosure.
- Keep the public edition focused on the menu-bar app and launcher.
- Remove generated build outputs, committed OpenAI artwork, Apple/system screenshots, historical visual research, stale Xcode project files, unused Widget source, and unused design-cache snapshots from the public tree.
