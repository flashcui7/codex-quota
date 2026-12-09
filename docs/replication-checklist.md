# Replication Checklist / 复刻验收清单

This checklist is for local coding agents verifying that a source-built Codex Quota matches the intended product.

## Must Match

- Menu bar shows one small ring on the left and one percentage on the right.
- The ring length and the percentage come from the same quota value.
- The ring is not a pie chart, filled sector, thick progress bar, or green battery bar.
- The panel has one large percentage summary.
- The summary names its source (for example, “Codex · 本周剩余”); its percentage, source, window, and reset date come from the same quota item.
- The panel keeps only the compact Codex and reset-credit rows. Spark never determines the menu-bar percentage or summary.
- Panel total width remains 360 pt, including 20 pt padding on each side. Codex remains a 54 pt row. Dividers sit below the summary, below Codex, and above the footer.
- Percentages and the reset-credit count with its unit share one right alignment. The disclosure chevron follows the reset-credit label, not its count.
- Reset credits use the confirmed single-outline coupon drawing: 18×12 pt, 1.25 pt rounded stroke, short tear line at the left and a short vertical stub mark at the right, centered in a 22 pt frame. Do not substitute the double-bordered SF `ticket`. Row labels and values remain 15 pt regular; expiry lines remain 13 pt regular.
- A reset-credit section with a subtitle is 64 pt collapsed; each additional ordinary expanded line adds 28 pt. Expiry lines align with the row label at a 34 pt inset, without nested backgrounds.
- Expiry rows have quantity, date, time, and expiry-label columns, with 12 pt gaps and minimum widths of 36, 60, 46, and 26 pt. Measure all batches before choosing visible rows, using the same 13 pt regular tabular-digit font. Collapsing or expanding must not move any column horizontally.
- Expiry content fits within 286 pt. Unusually long text may wrap and grow the row; never truncate expiry information, shrink the font, or widen the panel.
- The footer keeps refresh and more actions only.
- The menu Codex row uses the official GPT template from the user's installed ChatGPT/Codex Desktop app: an 18 pt mark centered in the existing 22 pt frame. Let the system render its template color; never redraw it. The application icon and diagnostic-window icon stay unchanged.
- The full content plane has one system-window-background wash at 84% opacity (100% with Reduce Transparency). Preserve subtle native-material transmission instead of covering it with near-opaque white; background text must not compete with expiry information. Preserve dark-mode adaptation, and do not hard-code the reference image's color cast. Compare captures under the same appearance and backdrop when checking material changes.
- No custom glass, blur, nested cards, row-level gauges, decorative charts, heavy shadows, or dashboard layout.
- No desktop widget is restored.

## System-Owned Appearance

Do not chase pixel-perfect screenshots for these parts:

- macOS menu-bar background;
- host glass outside the quiet content plane;
- system shadow and corner radius;
- font rasterization;
- wallpaper transmission;
- light, dark, high-contrast, and reduced-transparency adjustments.

Those are owned by macOS. Do not replace the host window, but verify the quiet content background and coupon silhouette against real renders. Correct source parameters alone do not establish visual parity.

## Behavior Checks

- Codex launch opens the quota app in the background.
- Final Codex exit closes the quota app.
- Manual quit suppresses the quota app only for the current Codex session.
- Refresh does not read `auth.json`, session contents, cookies, Keychain data, billing pages, or private web APIs.
- Failed refresh keeps the last successful data and reports that it may be stale.
- Opening the menu starts with reset credits collapsed. Click or keyboard activation on the header reveals additional expiry groups; VoiceOver exposes the action and state.
- The first known expiry batch appears once, with its count and complete date/time together. Expansion appends later batches without repeating the first.
- VoiceOver reads each four-column expiry row as one complete item, rather than four disconnected fragments.
- Missing Codex data shows “暂无 Codex 额度信息”, including the menu-bar accessibility value. Spark alone does not count as Codex data; available reset credits remain visible. Raw account data and the diagnostic window are preserved.
- A lower percentage or earlier reset belonging to Spark cannot change the visible Codex value or its reset-boundary refresh.
- Credits with exactly the same expiry instant are grouped; available records are sorted earliest first, using the system time zone and a year for cross-year dates.
- Distinct batches that would display the same minute include seconds so their labels remain distinguishable; other batches keep minute precision.
- Missing expiry information is explicit. Unknown dates and old caches must never be converted into fabricated per-credit dates or counts.
- Conflicting totals or an elapsed expiry show “到期信息待刷新” without stale detail lines or a locally decremented total.
- Zero credits or a fully visible single group do not offer an empty disclosure action.
- Reset-credit reminders default off; only explicitly enabling the More-menu switch requests ordinary notification permission. No sound, badge, critical alert, or repeated permission prompts.
- Known expiry batches receive one reminder at 72 hours and one at 24 hours before expiry. Late first discovery catches up only the latest stage; refresh/restart/reauthorization never duplicates it. Unknown dates are never inferred.
- Successful reads reconcile pending and delivered reminders; removed/zero/unknown/conflicting batches cancel obsolete notifications. Failed reads leave previously scheduled notifications unchanged. Disable and uninstall clean up only this feature's notifications.
- Clicking a notification reuses the existing overview window, focuses reset credits, and shows all current batches. It must not create a second window, open Codex, or redeem credits; the menu remains collapsed on normal opening.
- User/notification launch without Codex supports cache plus one read, with no automatic polling. Closing the overview finishes cleanup and exits; starting Codex during inspection upgrades to ordinary following. Same-session manual-quit suppression remains effective.

## Native Notification Acceptance

These checks require the user's participation. Installation must not enable reminders, change existing preferences, request permission, or send test notifications for the user.

- Record permission granted and denied separately; denial leaves the switch off and does not trigger another prompt.
- Test notification clicks with the app running and fully exited. Both must reveal current credit details in the same overview window.
- Test Codex starting and exiting during inspection, and closing the overview during a read; no query process may remain.
- Verify disable and uninstall remove owned pending and delivered notifications without affecting other notifications.
- Record each check as passed, failed, or unverified. Unit tests, the install-check marker, and generated previews cannot replace these native checks. See the [dated acceptance record](implementation/reset-credit-reminders-evidence.md).

## Fail If

- The agent changes UI to match an image by hand.
- The agent adds a widget, chart dashboard, settings center, general notification system beyond the specified reset-credit reminders, or multi-account feature.
- The agent commits copied OpenAI, Apple, or third-party artwork.
- The agent claims installation success without running the post-install check.
- The agent claims visual parity from a generated preview instead of comparing the installed native collapsed and expanded states.
