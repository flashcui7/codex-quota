#!/bin/zsh

set -euo pipefail

ROOT="${0:A:h:h}"
PREVIEW_PATH="docs/assets/preview.png"
PREVIEW_SHA256="343ee338474ea5a48abc7a5aac5774406ae9863e8e430d84cd10dbdc73c1b11e"
issues=0

report_issue() {
    print -r -- "FAIL: $1" >&2
    (( issues += 1 ))
}

relative_path() {
    local file="$1"
    print -r -- "${file#$ROOT/}"
}

if [[ -d "$ROOT/.build" ]]; then
    report_issue "build cache is present: .build/"
fi

if [[ -d "$ROOT/Build" ]]; then
    report_issue "built app output is present: Build/"
fi

while IFS= read -r file; do
    lower="${file:l}"
    relative="$(relative_path "$file")"
    case "$lower" in
        *.png|*.jpg|*.jpeg|*.gif|*.icns|*.zip|*.tar|*.tgz|*.dmg|*.pkg)
            if [[ "$relative" == "$PREVIEW_PATH" ]]; then
                actual_preview_sha="$(shasum -a 256 "$file" | awk '{print $1}')"
                if [[ "$actual_preview_sha" != "$PREVIEW_SHA256" ]]; then
                    report_issue "public preview hash changed: $relative"
                fi
            else
                report_issue "public tree contains a media/archive artifact: $relative"
            fi
            ;;
    esac
done < <(find "$ROOT" \
    \( -path "$ROOT/.git" -o -path "$ROOT/.build" -o -path "$ROOT/Build" \) -prune \
    -o -type f -print)

while IFS= read -r file; do
    report_issue "public tree contains a large file over 1 MiB: $(relative_path "$file")"
done < <(find "$ROOT" \
    \( -path "$ROOT/.git" -o -path "$ROOT/.build" -o -path "$ROOT/Build" \) -prune \
    -o -type f -size +1024k -print)

private_markers=(
    "$HOME"
    "${TMPDIR:-}"
    "/var/"'folders'
    "codex-"'clipboard'
    "token用量显示-"'private'
)
api_key_marker="OPENAI_"'API_KEY'
secret_pattern="sk-[A-Za-z0-9_-]{20,}|${api_key_marker}|BEGIN (RSA|OPENSSH|PRIVATE) KEY|ghp_[A-Za-z0-9_]+|github_pat_[A-Za-z0-9_]+|/Users/[A-Za-z0-9._-]+"

while IFS= read -r file; do
    if grep -I -E -n "$secret_pattern" "$file" >/dev/null 2>&1; then
        report_issue "public tree contains a private path or secret-like text: $(relative_path "$file")"
    fi

    for marker in "${private_markers[@]}"; do
        if [[ -z "$marker" ]]; then
            continue
        fi

        if grep -I -F -n "$marker" "$file" >/dev/null 2>&1; then
            report_issue "public tree contains a private path or local artifact marker: $(relative_path "$file")"
            break
        fi
    done
done < <(find "$ROOT" \
    \( -path "$ROOT/.git" -o -path "$ROOT/.build" -o -path "$ROOT/Build" \) -prune \
    -o -type f -print)

if (( issues > 0 )); then
    print -r -- "Codex Quota public tree is not ready. Remove the files or text above, then rerun this script." >&2
    exit 1
fi

print -r -- "CODEX_QUOTA_PUBLIC_TREE_READY"
