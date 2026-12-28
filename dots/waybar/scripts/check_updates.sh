#!/bin/bash
# GitHub.com/PiercingXX
# Waybar custom/updates: number of pending updates as JSON, the package list as
# tooltip. Prints an empty text when there are none, which hides the module.
counter="$HOME/.scripts/Control-Scripts/update-count.sh"
[ -x "$counter" ] || { echo '{"text":""}'; exit 0; }
# SpheniscaOS updates itself
. "$HOME/.scripts/lib/common.sh" 2>/dev/null && is_managed_os && { echo '{"text":""}'; exit 0; }
"$counter" --json | sed 's/"text":"0"/"text":""/'
