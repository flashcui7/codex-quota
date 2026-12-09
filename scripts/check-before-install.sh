#!/bin/zsh

set -euo pipefail

ROOT="${0:A:h:h}"
source "$ROOT/scripts/image-resource-validation.sh"
INSTALL_PATH="/Applications/Codex 额度.app"
CHATGPT_APP="/Applications/ChatGPT.app"
CODEX_APP="/Applications/Codex.app"
ICON_CANDIDATES=(
    "$CHATGPT_APP/Contents/Resources/icon-codex-light.png"
    "$CODEX_APP/Contents/Resources/icon-codex-light.png"
)
TEMPLATE_CANDIDATES=(
    "$CHATGPT_APP/Contents/Resources/chatgptTemplate@2x.png"
    "$CODEX_APP/Contents/Resources/chatgptTemplate@2x.png"
)
CODEX_EXECUTABLE_CANDIDATES=(
    "$CHATGPT_APP/Contents/Resources/codex-cli/bin/codex"
    "$CHATGPT_APP/Contents/Resources/codex"
    "$CODEX_APP/Contents/Resources/codex-cli/bin/codex"
    "$CODEX_APP/Contents/Resources/codex"
)
LAUNCH_AGENTS="$HOME/Library/LaunchAgents"

issues=0

info() {
    print -r -- "INFO: $1"
}

ok() {
    print -r -- "OK: $1"
}

fail() {
    print -r -- "FAIL: $1" >&2
    (( issues += 1 ))
}

require_command() {
    local command_name="$1"
    if command -v "$command_name" >/dev/null 2>&1; then
        ok "$command_name is available"
    else
        fail "$command_name is missing"
    fi
}

product_version="$(sw_vers -productVersion 2>/dev/null || true)"
major_version="${product_version%%.*}"
if [[ "$major_version" == <-> && "$major_version" -ge 26 ]]; then
    ok "macOS $product_version is supported"
else
    fail "macOS 26 or newer is required; found ${product_version:-unknown}"
fi

machine="$(uname -m)"
if [[ "$machine" == "arm64" ]]; then
    ok "Apple Silicon Mac detected"
else
    fail "Apple Silicon arm64 is required; found $machine"
fi

for tool in swift codesign plutil launchctl ditto shasum install sips osascript; do
    require_command "$tool"
done

if [[ -d "$CHATGPT_APP" || -d "$CODEX_APP" ]]; then
    ok "ChatGPT/Codex Desktop app is installed"
else
    fail "ChatGPT/Codex Desktop app was not found in /Applications"
fi

official_icon_found=0
for candidate in "${ICON_CANDIDATES[@]}"; do
    if [[ -f "$candidate" ]]; then
        official_icon_found=1
        break
    fi
done

if (( official_icon_found == 1 )); then
    ok "local official Codex icon is available"
else
    fail "local official Codex icon is missing in /Applications/ChatGPT.app or /Applications/Codex.app"
fi

if first_valid_image_candidate "${TEMPLATE_CANDIDATES[@]}" >/dev/null; then
    ok "local official GPT template is available"
else
    fail "official GPT template is missing, unreadable, or invalid; install or update ChatGPT/Codex Desktop"
fi

codex_executable_found=0
for candidate in "${CODEX_EXECUTABLE_CANDIDATES[@]}"; do
    if [[ -f "$candidate" && -x "$candidate" ]]; then
        codex_executable_found=1
        break
    fi
done

if (( codex_executable_found == 1 )); then
    ok "local Codex executable is available"
else
    fail "local Codex executable is missing in /Applications/ChatGPT.app or /Applications/Codex.app"
fi

if [[ -f "/Applications/Antigravity.app/Contents/Resources/icon.icns" ]]; then
    ok "local official Antigravity icon is available"
else
    info "Antigravity Desktop app icon not found; Antigravity logo will fall back at runtime"
fi

if [[ -x "$HOME/.local/bin/agy" ]] || command -v agy >/dev/null 2>&1; then
    ok "local Antigravity CLI (agy) is available"
else
    info "Antigravity CLI (agy) is not installed; Antigravity tab will prompt to install agy"
fi

if [[ -w "/Applications" || -w "$INSTALL_PATH" ]]; then
    ok "/Applications is writable for this user"
else
    fail "/Applications is not writable for this user"
fi

if [[ -d "$LAUNCH_AGENTS" ]]; then
    if [[ -w "$LAUNCH_AGENTS" ]]; then
        ok "LaunchAgents directory is writable"
    else
        fail "LaunchAgents directory is not writable: $LAUNCH_AGENTS"
    fi
else
    if [[ -w "$HOME/Library" ]]; then
        info "LaunchAgents directory will be created"
    else
        fail "$HOME/Library is not writable"
    fi
fi

if [[ ! -f "$ROOT/Package.swift" ]]; then
    fail "Package.swift is missing; run this from the Codex Quota repository"
fi

if (( issues > 0 )); then
    print -r -- "Codex Quota is not ready to install. Fix the items above, then rerun this script." >&2
    exit 1
fi

print -r -- "CODEX_QUOTA_READY_TO_INSTALL"
