#!/bin/zsh

set -euo pipefail

APP_PATH="/Applications/Codex 额度.app"
AGENT_LABEL="com.cui.codexquota.launcher"
AGENT_PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"
DOMAIN="gui/$(id -u)"

issues=0
codex_running=0

ok() {
    print -r -- "OK: $1"
}

info() {
    print -r -- "INFO: $1"
}

fail() {
    print -r -- "FAIL: $1" >&2
    (( issues += 1 ))
}

if [[ -d "$APP_PATH" ]]; then
    ok "app is installed at $APP_PATH"
else
    fail "app is missing at $APP_PATH"
fi

if [[ -f "$AGENT_PLIST" ]]; then
    ok "LaunchAgent plist is installed"
else
    fail "LaunchAgent plist is missing at $AGENT_PLIST"
fi

if launchctl print "$DOMAIN/$AGENT_LABEL" >/dev/null 2>&1; then
    ok "LaunchAgent is loaded"
else
    fail "LaunchAgent is not loaded"
fi

if pgrep -x CodexQuotaLauncher >/dev/null 2>&1; then
    ok "CodexQuotaLauncher is running"
else
    fail "CodexQuotaLauncher is not running"
fi

if pgrep -x Codex >/dev/null 2>&1; then
    codex_running=1
    ok "Codex appears to be running"
else
    info "Codex is not running; open Codex to make the menu-bar item appear"
fi

if pgrep -x CodexQuotaApp >/dev/null 2>&1; then
    ok "CodexQuotaApp is running"
elif (( codex_running == 1 )); then
    fail "CodexQuotaApp is not running even though Codex appears to be running"
fi

if (( issues > 0 )); then
    print -r -- "Codex Quota install check failed. Use docs/operator-runbook.md for troubleshooting." >&2
    exit 1
fi

print -r -- "CODEX_QUOTA_INSTALL_CHECK_PASS"
