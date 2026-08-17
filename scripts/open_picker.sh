#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(
    cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &&
        pwd
)"

PROJECT_DIR="$SCRIPT_DIR/.."

WALLPAPER_ROOT="${HOME}/Pictures/Wallpaper"

THEME_DATA="${HOME}/.local/share/theme_data"

if [[ ! -f "$THEME_DATA" ]]; then
    echo "Theme file does not exist: $THEME_DATA" >&2
    exit 2
fi

THEME="$(
    sed -n 's/^THEME_NAME=//p' "$THEME_DATA"
)"

WALLPAPER_DIR="$WALLPAPER_ROOT/themes/$THEME"

if [[ ! -d "$WALLPAPER_DIR" ]]; then
    echo "Wallpaper directory does not exist: $WALLPAPER_DIR" >&2
    exit 2
fi

echo "Theme: $THEME"
echo "Wallpaper directory: $WALLPAPER_DIR"

source "$SCRIPT_DIR/cache_paths.sh"

mkdir -p "$(wallpaper_cache_dir)"

export QS_WALLPAPER_DIR="$WALLPAPER_DIR"
export QS_SET_WALLPAPER_SCRIPT="$SCRIPT_DIR/set_wallpaper.sh"
export QS_SYNC_THUMBS_SCRIPT="$SCRIPT_DIR/sync_thumbs.sh"

quickshell \
    -p "$PROJECT_DIR/Main.qml"
