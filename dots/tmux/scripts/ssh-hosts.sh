#!/bin/sh
# Note in every ssh pane which host it is on (@ssh), for the session tree
# (prefix w): the tree opens at once and can't wait for ssh-host.sh itself.
dir=$(dirname "$0")
tmux list-panes -a -F '#{pane_id} #{pane_pid} #{pane_current_command}' | while read -r pane pid cmd; do
    [ "$cmd" = ssh ] && tmux set-option -p -t "$pane" @ssh "$("$dir/ssh-host.sh" "$pid")"
done
exit 0
