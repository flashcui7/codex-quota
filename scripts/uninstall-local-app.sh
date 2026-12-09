#!/bin/zsh

set -euo pipefail

APP_PATH="/Applications/Codex 额度.app"
AGENT_LABEL="com.cui.codexquota.launcher"
AGENT_PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"
DOMAIN="gui/$(id -u)"
SUPPORT_DIR="$HOME/Library/Application Support/CodexQuota"
SUPPRESSION_MARKER="$SUPPORT_DIR/suppress-until-codex-relaunch"

launchctl bootout "$DOMAIN/$AGENT_LABEL" 2>/dev/null || true
launchctl disable "$DOMAIN/$AGENT_LABEL" 2>/dev/null || true

pkill -x CodexQuotaLauncher 2>/dev/null || true
pkill -x CodexQuotaApp 2>/dev/null || true

for _ in {1..30}; do
    pgrep -x CodexQuotaApp >/dev/null || break
    sleep 0.1
done
if pgrep -x CodexQuotaApp >/dev/null; then
    print -r -- "Codex Quota is still closing. Retry uninstall after it exits." >&2
    exit 1
fi

REMINDER_VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CodexQuotaResetCreditRemindersVersion' "$APP_PATH/Contents/Info.plist" 2>/dev/null || true)
if [[ "$REMINDER_VERSION" == "1" && -x "$APP_PATH/Contents/MacOS/CodexQuotaApp" ]]; then
    # Use the installed application's identity, without starting its normal UI/readers.
    # A failed cleanup must leave the app available for a retry.
    "$APP_PATH/Contents/MacOS/CodexQuotaApp" --clear-reset-credit-notifications
fi

rm -f "$AGENT_PLIST"
rm -f "$SUPPRESSION_MARKER"
rm -rf "$APP_PATH"

if [[ -d "$APP_PATH" || -f "$AGENT_PLIST" ]] \
    || pgrep -x CodexQuotaLauncher >/dev/null 2>&1 \
    || pgrep -x CodexQuotaApp >/dev/null 2>&1; then
    print -r -- "Codex Quota uninstall did not finish cleanly." >&2
    exit 1
fi

print -r -- "CODEX_QUOTA_UNINSTALL_COMPLETE"
print -r -- "Local support data, if any, was left in: $SUPPORT_DIR"
