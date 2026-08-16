#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd
)"

# shellcheck source=cache_paths.sh
source "$SCRIPT_DIR/cache_paths.sh"

SOURCE_DIR="${1:-}"

if [[ -z "$SOURCE_DIR" ]]; then
    echo "Usage: $0 <wallpaper-directory>" >&2
    exit 2
fi

if [[ ! -d "$SOURCE_DIR" ]]; then
    echo "Wallpaper directory does not exist: $SOURCE_DIR" >&2
    exit 2
fi

THEME_NAME="$(basename "$SOURCE_DIR")"
THUMB_DIR="$(wallpaper_cache_dir)/thumbs/$THEME_NAME"

mkdir -p "$THUMB_DIR"

EXPECTED="$(mktemp)"
trap 'rm -f "$EXPECTED"' EXIT

while IFS= read -r -d '' source; do
    name="$(basename "$source")"
    extension="${name##*.}"
    extension="${extension,,}"

    case "$extension" in
    jpg | jpeg | png | webp | gif)
        thumbnail_name="${name}.jpg"
        destination="$THUMB_DIR/$thumbnail_name"

        printf '%s\n' "$thumbnail_name" >>"$EXPECTED"

        if [[ -f "$destination" && "$destination" -nt "$source" ]]; then
            continue
        fi

        temporary="${destination}.tmp.jpg"

        if magick \
            "$source" \
            -auto-orient \
            -thumbnail '480x270>' \
            -quality 80 \
            "$temporary"; then
            mv -f "$temporary" "$destination"
        else
            rm -f "$temporary"
        fi
        ;;
    esac
done < <(
    find "$SOURCE_DIR" \
        -maxdepth 1 \
        -type f \
        -print0
)

# Remove thumbnails whose source files no longer exist.
while IFS= read -r -d '' thumbnail; do
    name="$(basename "$thumbnail")"

    if ! grep -Fqx -- "$name" "$EXPECTED"; then
        rm -f "$thumbnail"
    fi
done < <(
    find "$THUMB_DIR" \
        -maxdepth 1 \
        -type f \
        -print0
)
