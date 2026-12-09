#!/bin/zsh

set -euo pipefail

ROOT="${0:A:h:h}"
source "$ROOT/scripts/image-resource-validation.sh"
APP_PRODUCT="CodexQuotaApp"
LAUNCHER_PRODUCT="CodexQuotaLauncher"
BUNDLE="$ROOT/Build/Codex 额度.app"
CONTENTS="$BUNDLE/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"
BIN_DIR="$ROOT/.build/arm64-apple-macosx/debug"
ICON_CANDIDATES=(
    "/Applications/ChatGPT.app/Contents/Resources/icon-codex-light.png"
    "/Applications/Codex.app/Contents/Resources/icon-codex-light.png"
)
OFFICIAL_ICON=""
TEMPLATE_CANDIDATES=(
    "/Applications/ChatGPT.app/Contents/Resources/chatgptTemplate@2x.png"
    "/Applications/Codex.app/Contents/Resources/chatgptTemplate@2x.png"
)
OFFICIAL_TEMPLATE=""
ANTIGRAVITY_ICON="/Applications/Antigravity.app/Contents/Resources/icon.icns"

cd "$ROOT"
for candidate in "${ICON_CANDIDATES[@]}"; do
    if [[ -f "$candidate" ]]; then
        OFFICIAL_ICON="$candidate"
        break
    fi
done

if [[ -z "$OFFICIAL_ICON" ]]; then
    echo "Missing local Codex icon in /Applications/ChatGPT.app or /Applications/Codex.app" >&2
    echo "Install or update ChatGPT/Codex Desktop before building this private local app bundle." >&2
    exit 1
fi

if ! OFFICIAL_TEMPLATE="$(first_valid_image_candidate "${TEMPLATE_CANDIDATES[@]}")"; then
    echo "Missing or invalid local official GPT template; install or update ChatGPT/Codex Desktop." >&2
    exit 1
fi

swift build --product "$APP_PRODUCT"
swift build --product "$LAUNCHER_PRODUCT"

rm -rf "$BUNDLE"
mkdir -p "$MACOS" "$RESOURCES"
cp "$BIN_DIR/$APP_PRODUCT" "$MACOS/$APP_PRODUCT"
cp "$BIN_DIR/$LAUNCHER_PRODUCT" "$RESOURCES/$LAUNCHER_PRODUCT"
cp "$OFFICIAL_ICON" "$RESOURCES/CodexIcon.png"
cp "$OFFICIAL_TEMPLATE" "$RESOURCES/GPTTemplate.png"
if [[ -f "$ANTIGRAVITY_ICON" ]]; then
    cp "$ANTIGRAVITY_ICON" "$RESOURCES/AntigravityIcon.icns"
fi
cp "$ROOT/Config/DevInfo.plist" "$CONTENTS/Info.plist"

SIGN_IDENTITY="${CODEX_QUOTA_SIGN_IDENTITY:--}"

codesign --force --sign "$SIGN_IDENTITY" --timestamp=none \
    "$RESOURCES/$LAUNCHER_PRODUCT"
codesign --force --sign "$SIGN_IDENTITY" --timestamp=none "$BUNDLE"

plutil -lint "$CONTENTS/Info.plist"
plutil -lint "$ROOT/Config/com.cui.codexquota.launcher.plist"
codesign --verify --deep --strict "$BUNDLE"

SOURCE_HASH="$(shasum -a 256 "$OFFICIAL_ICON" | awk '{print $1}')"
BUILT_HASH="$(shasum -a 256 "$RESOURCES/CodexIcon.png" | awk '{print $1}')"
if [[ "$SOURCE_HASH" != "$BUILT_HASH" ]]; then
    echo "Official Codex icon hash mismatch" >&2
    exit 1
fi

TEMPLATE_SOURCE_HASH="$(shasum -a 256 "$OFFICIAL_TEMPLATE" | awk '{print $1}')"
TEMPLATE_BUILT_HASH="$(shasum -a 256 "$RESOURCES/GPTTemplate.png" | awk '{print $1}')"
if [[ "$TEMPLATE_SOURCE_HASH" != "$TEMPLATE_BUILT_HASH" ]]; then
    echo "Official GPT template hash mismatch" >&2
    exit 1
fi

if [[ -f "$ANTIGRAVITY_ICON" ]]; then
    AGY_SOURCE_HASH="$(shasum -a 256 "$ANTIGRAVITY_ICON" | awk '{print $1}')"
    AGY_BUILT_HASH="$(shasum -a 256 "$RESOURCES/AntigravityIcon.icns" | awk '{print $1}')"
    if [[ "$AGY_SOURCE_HASH" != "$AGY_BUILT_HASH" ]]; then
        echo "Official Antigravity icon hash mismatch" >&2
        exit 1
    fi
fi

echo "$BUNDLE"
