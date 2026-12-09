#!/bin/zsh

is_readable_positive_dimension_image() {
    local image_path="$1"
    local dimensions

    [[ -f "$image_path" && -r "$image_path" ]] || return 1
    dimensions="$(sips -g pixelWidth -g pixelHeight "$image_path" 2>/dev/null)" || return 1

    print -r -- "$dimensions" | awk '
        $1 == "pixelWidth:" && $2 ~ /^[0-9]+$/ && $2 > 0 { width = $2 }
        $1 == "pixelHeight:" && $2 ~ /^[0-9]+$/ && $2 > 0 { height = $2 }
        END { exit !(width > 0 && height > 0) }
    '
}

first_valid_image_candidate() {
    local candidate

    for candidate in "$@"; do
        if is_readable_positive_dimension_image "$candidate"; then
            print -r -- "$candidate"
            return 0
        fi
    done

    return 1
}
