#!/usr/bin/env bash

set -euo pipefail

THEME_DATA="${QS_THEME_DATA:-${HOME}/.local/share/theme_data}"
WALLPAPER="${1:-}"

if [[ -z "$WALLPAPER" ]]; then
    echo "Usage: $0 <wallpaper-path>" >&2
    exit 2
fi

if [[ ! -f "$THEME_DATA" ]]; then
    echo "Theme file does not exist: $THEME_DATA" >&2
    exit 2
fi

# Set the current wallpaper path in the theme_data file

if grep -q '^WALLPAPER=' "$THEME_DATA"; then
    sed -i "s|^WALLPAPER=.*$|WALLPAPER=$WALLPAPER|" "$THEME_DATA"
else
    printf '\nWALLPAPER=%s\n' "$WALLPAPER" >>"$THEME_DATA"
fi

# Run the wallpaper script to apply the new wallpaper

wallpaper "$WALLPAPER"
