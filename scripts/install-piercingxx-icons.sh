#!/usr/bin/env bash
# GitHub.com/PiercingXX
# Install the PiercingXX folder icon theme for the current user and give the
# folders in resources/icons/folders.conf their symbols (Nautilus shows them).
# Switching the icon theme itself is done by gnome-customizations.sh.

set -euo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
SOURCE="$REPO_ROOT/resources/icons/PiercingXX"
TARGET="${XDG_DATA_HOME:-$HOME/.local/share}/icons/PiercingXX"
LISTS=("$REPO_ROOT/resources/icons/folders.conf" "${XDG_CONFIG_HOME:-$HOME/.config}/piercing-dots.folders")

[ -f "$SOURCE/index.theme" ] || { echo "Error: icon theme is missing: $SOURCE" >&2; exit 1; }

mkdir -p "$(dirname "$TARGET")"
rm -rf "$TARGET"
cp -R "$SOURCE" "$TARGET"
echo "Installed the PiercingXX icon theme."

# Folder symbols are stored by gvfs, which needs the user's session bus
if ! command -v gio >/dev/null 2>&1 || [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    echo "No desktop session; run scripts/install-piercingxx-icons.sh after logging in to set the folder symbols."
    exit 0
fi

current_icon() {
    gio info -a "metadata::custom-icon,metadata::custom-icon-name" "$1" 2>/dev/null \
        | sed -n 's/^ *metadata::\(custom-icon[a-z-]*\): \(.*\)/\1 \2/p'
}

declare -A symbols=()
shopt -s nullglob
for list in "${LISTS[@]}"; do
    [ -r "$list" ] || continue
    while IFS= read -r line || [ -n "$line" ]; do
        line="${line%%#*}"
        [[ "$line" =~ ^[[:space:]]*([^[:space:]].*[^[:space:]])[[:space:]]*=[[:space:]]*([a-z-]+)[[:space:]]*$ ]] || continue
        path="${BASH_REMATCH[1]}" symbol="${BASH_REMATCH[2]}"
        # shellcheck disable=SC2088  # a literal ~ from the list
        [[ "$path" == "~/"* ]] && path="$HOME/${path#"~/"}"
        if [ ! -e "$TARGET/large/places/folder-$symbol.svg" ]; then
            echo "Unknown symbol '$symbol' in $list" >&2
            continue
        fi
        saved_ifs="$IFS"; IFS=
        # shellcheck disable=SC2206  # the glob is meant to expand
        matches=($path)
        IFS="$saved_ifs"
        for folder in "${matches[@]}"; do
            [ -e "$folder" ] || continue
            folder="${folder%/.git}"
            [ -d "$folder" ] && symbols["$folder"]="folder-$symbol"
        done
    done < "$list"
done

count=0
for folder in "${!symbols[@]}"; do
    icon="${symbols[$folder]}"
    now="$(current_icon "$folder")"
    case "$now" in
        "custom-icon-name $icon") count=$((count + 1)); continue ;;
        "") ;;
        "custom-icon-name "*)
            # someone else's choice stays; one of this theme's names is replaced
            [ -e "$TARGET/large/places/${now#custom-icon-name }.svg" ] || continue ;;
        *) continue ;;
    esac
    if gio set "$folder" metadata::custom-icon-name "$icon" 2>/dev/null; then
        count=$((count + 1))
    else
        echo "Could not set the symbol on $folder" >&2
    fi
done
echo "Folder symbols set on $count folders."
