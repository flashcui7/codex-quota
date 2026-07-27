#!/bin/zsh

set -euo pipefail

ROOT="${0:A:h:h}"
BUILT_APP="$ROOT/Build/Codex 额度.app"
INSTALLED_APP="/Applications/Codex 额度.app"
STAGED_APP="/Applications/.Codex 额度.app.installing"
AGENT_LABEL="com.cui.codexquota.launcher"
AGENT_SOURCE="$ROOT/Config/$AGENT_LABEL.plist"
AGENT_DIRECTORY="$HOME/Library/LaunchAgents"
AGENT_DESTINATION="$AGENT_DIRECTORY/$AGENT_LABEL.plist"
DOMAIN="gui/$(id -u)"
SUPPRESSION_MARKER="$HOME/Library/Application Support/CodexQuota/suppress-until-codex-relaunch"

"$ROOT/scripts/check-before-install.sh"
"$ROOT/scripts/build-dev-app.sh"

launchctl bootout "$DOMAIN/$AGENT_LABEL" 2>/dev/null || true
pkill -x CodexQuotaApp 2>/dev/null || true

rm -rf "$STAGED_APP"
ditto "$BUILT_APP" "$STAGED_APP"
codesign --verify --deep --strict "$STAGED_APP"

rm -rf "$INSTALLED_APP"
mv "$STAGED_APP" "$INSTALLED_APP"

mkdir -p "$AGENT_DIRECTORY"
install -m 0644 "$AGENT_SOURCE" "$AGENT_DESTINATION"
rm -f "$SUPPRESSION_MARKER"

launchctl enable "$DOMAIN/$AGENT_LABEL" 2>/dev/null || true
launchctl bootstrap "$DOMAIN" "$AGENT_DESTINATION"
launchctl kickstart -k "$DOMAIN/$AGENT_LABEL"

for _ in {1..30}; do
    if pgrep -x CodexQuotaLauncher >/dev/null; then
        break
    fi
    sleep 0.1
done

launchctl print "$DOMAIN/$AGENT_LABEL" >/dev/null
pgrep -x CodexQuotaLauncher >/dev/null

"$ROOT/scripts/check-after-install.sh"

echo "$INSTALLED_APP"
