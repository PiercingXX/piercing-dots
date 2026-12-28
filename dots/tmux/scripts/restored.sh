#!/bin/sh
# tmux-resurrect hook, after a restore. It picks the active windows and panes by
# moving a client around, which does nothing when no terminal is attached yet.
# Then tell tmux-windows.sh that everything is back.
save=
for dir in "$(tmux show-option -gqv @resurrect-dir)" "$HOME/.tmux/resurrect" \
    "${XDG_DATA_HOME:-$HOME/.local/share}/tmux/resurrect"; do
    [ -n "$dir" ] && [ -r "$dir/last" ] && save=$dir/last && break
done
if [ -n "$save" ]; then
    awk -F '\t' '
        $1 == "pane" && $9 == 1 { print "select-pane", $2 ":" $3 "." $6 }
        $1 == "window" && $6 ~ /\*/ { print "select-window", $2 ":" $3 }' "$save" |
        while read -r command target; do
            tmux "$command" -t "=$target" 2>/dev/null
        done
fi
tmux set-option -g @restored 1
