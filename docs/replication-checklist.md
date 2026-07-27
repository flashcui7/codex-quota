# Replication Checklist / 复刻验收清单

This checklist is for local coding agents verifying that a source-built Codex Quota matches the intended product.

## Must Match

- Menu bar shows one small ring on the left and one percentage on the right.
- The ring length and the percentage come from the same quota value.
- The ring is not a pie chart, filled sector, thick progress bar, or green battery bar.
- The panel has one large percentage summary.
- The panel keeps the compact Codex, Spark, and reset-credit rows.
- The footer keeps refresh and more actions only.
- Codex icon comes from the user's installed ChatGPT/Codex Desktop app. Do not redraw, recolor, or replace it.
- No custom glass, nested cards, row-level gauges, decorative charts, heavy shadows, or dashboard layout.
- No desktop widget is restored.

## System-Owned Appearance

Do not chase pixel-perfect screenshots for these parts:

- macOS menu-bar background;
- Liquid Glass panel surface;
- system shadow and corner radius;
- font rasterization;
- wallpaper transmission;
- light, dark, high-contrast, and reduced-transparency adjustments.

Those are owned by macOS. The app must use system behavior instead of drawing its own replacement.

## Behavior Checks

- Codex launch opens the quota app in the background.
- Final Codex exit closes the quota app.
- Manual quit suppresses the quota app only for the current Codex session.
- Refresh does not read `auth.json`, session contents, cookies, Keychain data, billing pages, or private web APIs.
- Failed refresh keeps the last successful data and reports that it may be stale.

## Fail If

- The agent changes UI to match an image by hand.
- The agent adds a widget, chart dashboard, settings center, notification system, or multi-account feature.
- The agent commits copied OpenAI, Apple, or third-party artwork.
- The agent claims installation success without running the post-install check.
