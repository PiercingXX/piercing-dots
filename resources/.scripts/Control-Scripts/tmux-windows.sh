#!/usr/bin/env bash
# GitHub.com/PiercingXX
# Bring back all tmux terminals: one kitty window for each tmux session that
# isn't open on this computer. After a reboot it starts tmux first and waits
# until tmux has restored the saved sessions.
#   tmux-windows.sh            this computer, and the servers in TMUX_HOSTS
#   tmux-windows.sh HOST...    only these servers ("local" is this computer)
# TMUX_HOSTS="valkyrie user@host" goes in ~/.config/piercingxx/remotes.conf.
# Servers need key (not password) logins.

# shellcheck disable=SC1091
. "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/../lib/common.sh"

TMUX_HOSTS=""
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/piercingxx/remotes.conf"
# shellcheck disable=SC1090
[ -r "$CONF" ] && . "$CONF"

case "${1:-}" in -h|--help) sed -n '3,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;; esac
if [ $# -gt 0 ]; then
    hosts=("$@")
else
    read -ra hosts <<< "local $TMUX_HOSTS"
fi

tell() { notify-send -u "${3:-low}" -- "$1" "$2" 2>/dev/null || printf '%s\n' "$1: $2"; }

start_tmux() {
    local i
    tmux has-session 2>/dev/null || tmux new-session -d -c "$HOME" || return 1
    # tmux-continuum restores right after the server starts, and moves the
    # terminals that are already open around while it does
    [ "$(tmux show-option -gqv @continuum-restore)" = on ] && saved_sessions || return 0
    for ((i = 0; i < 100; i++)); do
        [ -z "$(tmux show-option -gqv @restored)" ] || return 0
        (($(date +%s) - $(tmux display-message -p '#{start_time}') < 20)) || return 0
        sleep 0.2
    done
}

saved_sessions() {
    local dir
    dir="$(tmux show-option -gqv @resurrect-dir)"
    for dir in "$dir" "$HOME/.tmux/resurrect" "${XDG_DATA_HOME:-$HOME/.local/share}/tmux/resurrect"; do
        [ -n "$dir" ] && [ -e "$dir/last" ] && return 0
    done
    return 1
}

# Runs here or on a server. Prints "open NAME" or "closed NAME" for each session.
# A session counts as open if one of its terminals came from the computer that
# asks: one that only your laptop shows is opened here too.
# shellcheck disable=SC2016
list_sessions='PATH=$PATH:/usr/local/bin:/opt/homebrew/bin
command -v tmux >/dev/null 2>&1 || exit 3
me=${SSH_CONNECTION%% *}
open=$(tmux list-clients -F "#{client_pid} #{session_name}" 2>/dev/null | while read -r pid name; do
    if [ -r "/proc/$pid/environ" ]; then
        from=$(tr "\0" "\n" < "/proc/$pid/environ" | sed -n "s/^SSH_CONNECTION=//p")
        [ "${from%% *}" = "$me" ] || continue
    fi
    printf "%s\n" "$name"
done)
tmux list-sessions -F "#{session_name}" 2>/dev/null | while IFS= read -r name; do
    [ "$name" != scratch ] || continue # the floating pane of tmux-floax
    if printf "%s\n" "$open" | grep -qxF -- "$name"; then echo "open $name"; else echo "closed $name"; fi
done
exit 0'

bring_back() {
    local host="$1" sessions state name quoted opened=0 open=0 place="on $1"
    if [ "$host" = local ]; then
        place="here"
        start_tmux || { tell "tmux didn't start" "Run tmux in a terminal to see why." normal; return; }
        sessions="$(env -u SSH_CONNECTION sh -c "$list_sessions")"
    else
        sessions="$(ssh -o BatchMode=yes -o ConnectTimeout=5 -- "$host" "exec sh -s" <<< "$list_sessions" 2>/dev/null)"
        case $? in
            0) ;;
            3) tell "No tmux on $host" "Install it there first." normal; return ;;
            *) tell "Can't reach $host" "The server has to be on and accept your SSH key." normal; return ;;
        esac
    fi
    while read -r state name; do
        [ -n "$name" ] || continue
        if [ "$state" = open ]; then ((++open)); continue; fi
        if [ "$host" = local ]; then
            setsid -f env -u TMUX -u TMUX_PANE kitty tmux attach-session -t "=$name" >/dev/null 2>&1
        else
            printf -v quoted '%q' "=$name"
            setsid -f kitty "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/ssh-reconnect.sh" -t -- "$host" \
                "PATH=\$PATH:/usr/local/bin:/opt/homebrew/bin tmux attach-session -t $quoted" >/dev/null 2>&1
        fi
        ((++opened))
    done <<< "$sessions"
    [ "$opened" -eq 0 ] || return 0
    if [ "$open" -gt 0 ]; then
        tell "Nothing to bring back" "Every tmux terminal $place is already open."
    elif [ "$host" != local ]; then
        tell "Nothing to bring back" "No tmux sessions on $host."
    fi
}

command_exists tmux || die "tmux is not installed."
command_exists kitty || die "kitty is not installed."
for host in "${hosts[@]}"; do
    bring_back "$host" &
done
wait
