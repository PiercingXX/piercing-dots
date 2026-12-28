#!/bin/sh
# tmux alert-bell hook: a program in <window> rang the bell (Claude Code does
# when it finishes or needs you). Mark the window until it gets the focus.
# Usage: bell.sh <window id>
window=$1

# Someone is looking at it
tmux list-clients -F '#{client_flags} #{window_id}' | grep -q "focused.* $window\$" && exit 0

tmux set-option -w -t "$window" @alert 1

# Kitty shows a notification for Claude Code itself (claude-hook.sh). It can't
# for a tmux inside another tmux, or when no terminal shows this session.
info=$(tmux display-message -p -t "$window" \
    '#{?#{||:#{==:#{pane_current_command},ssh},#{==:#{session_attached},0}},1,0} #{pane_title}')
[ "${info%% *}" = 1 ] || exit 0
command -v notify-send >/dev/null 2>&1 || exit 0
notify-send -a tmux -- "Terminal needs you" "${info#* }" 2>/dev/null
exit 0
