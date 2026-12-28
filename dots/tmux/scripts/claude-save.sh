#!/bin/sh
# tmux-resurrect hook, after a save: write the conversation open in each Claude
# Code pane into the save file, so a restore reopens it.
# Usage: claude-save.sh <save file>
file=$1
tab=$(printf '\t')
panes=$(tmux list-panes -a -f '#{&&:#{@claude_session},#{==:#{pane_current_command},claude}}' \
    -F "#{session_name}$tab#{window_index}$tab#{pane_index}$tab#{@claude_session} #{@claude_config}")
[ -n "$panes" ] || exit 0
tmp=$(mktemp) || exit 0
printf '%s\n' "$panes" | awk -F '\t' -v OFS='\t' '
    NR == FNR { claude[$1 FS $2 FS $3] = $4; next }
    $1 == "pane" && ($2 FS $3 FS $6) in claude {
        $11 = ":~/.config/tmux/scripts/claude-resume.sh " claude[$2 FS $3 FS $6]
        sub(/ +$/, "", $11)
    }
    { print }' - "$file" > "$tmp" && [ -s "$tmp" ] && cat "$tmp" > "$file"
rm -f "$tmp"
