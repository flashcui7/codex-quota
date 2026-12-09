#!/bin/zsh

set -euo pipefail

SCRIPT_DIR="${0:A:h}"
source "$SCRIPT_DIR/image-resource-validation.sh"
APP_PATH="/Applications/Codex 额度.app"
AGENT_LABEL="com.cui.codexquota.launcher"
AGENT_PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"
DOMAIN="gui/$(id -u)"

issues=0
codex_running=0
antigravity_running=0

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

if is_readable_positive_dimension_image "$APP_PATH/Contents/Resources/GPTTemplate.png"; then
    ok "official GPT menu template is installed"
else
    fail "official GPT menu template is missing or unreadable"
fi

if [[ -f "/Applications/Antigravity.app/Contents/Resources/icon.icns" ]]; then
    if [[ -f "$APP_PATH/Contents/Resources/AntigravityIcon.icns" ]]; then
        ok "official Antigravity client icon is installed"
    else
        fail "official Antigravity client icon is missing in built app bundle"
    fi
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

codex_state="$(osascript -e 'application id "com.openai.codex" is running' 2>/dev/null || true)"
if [[ "$codex_state" == "true" ]]; then
    codex_running=1
    ok "Codex is running (com.openai.codex)"
elif [[ "$codex_state" == "false" ]]; then
    info "Codex is not running"
else
    fail "Could not determine whether Codex is running"
fi

antigravity_state="$(osascript -e 'application id "com.google.antigravity" is running' 2>/dev/null || true)"
if [[ "$antigravity_state" == "true" ]]; then
    antigravity_running=1
    ok "Antigravity is running (com.google.antigravity)"
elif [[ "$antigravity_state" == "false" ]]; then
    info "Antigravity is not running"
else
    info "Could not determine whether Antigravity is running"
fi

if (( codex_running == 1 || antigravity_running == 1 )); then
    # LaunchAgent may be ready before NSWorkspace finishes opening the menu app.
    for _ in {1..50}; do
        if pgrep -x CodexQuotaApp >/dev/null 2>&1; then
            break
        fi
        sleep 0.1
    done
fi

if pgrep -x CodexQuotaApp >/dev/null 2>&1; then
    ok "CodexQuotaApp is running"
elif (( codex_running == 1 || antigravity_running == 1 )); then
    fail "CodexQuotaApp is not running even though a watched app appears to be running"
fi

if (( issues > 0 )); then
    print -r -- "Codex Quota install check failed. Use docs/operator-runbook.md for troubleshooting." >&2
    exit 1
fi

print -r -- "CODEX_QUOTA_INSTALL_CHECK_PASS"
