#!/usr/bin/env bash
# GitHub.com/PiercingXX
# Paste into a kitty window. A picture on the clipboard, pasted while the window
# is in ssh, is copied to that server and its path is pasted there instead, so
# Claude Code and friends can open it. Everything else is a normal kitty paste.
#   kitty.conf: map <key> launch --type=background --allow-remote-control ... <window id>
# Finds ssh in the window itself or in the active pane of a local tmux. It sees
# the first hop only: ssh from inside an ssh session still goes to the first server.
# Needs jq, and key (not password) logins on the server.

# shellcheck disable=SC1091
. "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/../lib/common.sh"

window="${1:?usage: kitty-paste.sh <kitty window id>}"
keep_days=7 # pictures older than this are deleted from the server on the next paste

plain_paste() {
    kitten @ action --match "id:$window" paste_from_clipboard
    exit
}

fail() {
    notify-send -u normal "Picture not pasted" "$1" 2>/dev/null
    exit 1
}

clip_types() {
    if is_wayland; then wl-paste --list-types; else xclip -selection clipboard -t TARGETS -o; fi 2>/dev/null
}

clip_image() {
    if is_wayland; then wl-paste --type "$1"; else xclip -selection clipboard -t "$1" -o; fi 2>/dev/null
}

# Pids in the foreground of the terminal that <pid> runs on
foreground_pids() {
    local tty
    tty="$(ps -o tty= -p "$1" 2>/dev/null | tr -d ' ')"
    [ -n "$tty" ] && [ "$tty" != '?' ] || return 0
    ps -o pid=,pgid=,tpgid= -t "$tty" 2>/dev/null | awk '$2 == $3 { print $1 }'
}

# Fill ssh_cmd and target (the host) from the ssh command line of <pid>.
# Only options that decide how to reach the host are kept (no tty, no forwards).
ssh_cmd=() target=""
read_ssh() {
    local -a argv=()
    local opt value
    mapfile -d '' -t argv < "/proc/$1/cmdline" 2>/dev/null || return 1
    [ "${argv[0]##*/}" = ssh ] || return 1
    ssh_cmd=(ssh) target=""
    set -- "${argv[@]:1}"
    while [ $# -gt 0 ]; do
        case "$1" in
            -W*) return 1 ;; # a jump host's helper, not the session
            -[BbcDEeFIiJLlmOoPpQRSw]*)
                opt="${1:0:2}" value="${1:2}"
                [ -n "$value" ] || { shift; value="${1:-}"; }
                case "$opt" in -[bcFIiJlmopS]) ssh_cmd+=("$opt" "$value") ;; esac
                ;;
            -[46C]) ssh_cmd+=("$1") ;;
            -*) ;;
            *)
                [ -z "$target" ] || break # the remote command
                target="$1" # ssh also takes options after the host
                ;;
        esac
        shift
    done
    [ -n "$target" ]
}

find_ssh() {
    local shell pid client pane
    local -a pids=()
    # Not kitty's own foreground_processes: that list is empty while tmux runs
    shell="$(kitten @ ls --match "id:$window" | jq -r '.[].tabs[].windows[].pid')"
    [ -n "$shell" ] || return 1
    mapfile -t pids < <(foreground_pids "$shell")
    for pid in "${pids[@]}"; do
        read_ssh "$pid" && return 0
    done
    # A local tmux: look at the pane this window is showing
    command_exists tmux || return 1
    while read -r client pane; do
        [[ " ${pids[*]} " == *" $client "* ]] || continue
        for pid in $(foreground_pids "$pane"); do
            read_ssh "$pid" && return 0
        done
    done < <(tmux list-clients -F '#{client_pid} #{pane_pid}' 2>/dev/null)
    return 1
}

types="$(clip_types)"
# Text wins: spreadsheets and editors offer a picture of the text next to it
grep -qE '^(text/plain|UTF8_STRING|STRING|TEXT)' <<< "$types" && plain_paste
mime="$(grep -m1 -xE 'image/(png|jpeg|webp|gif)' <<< "$types")" || plain_paste
command_exists jq || plain_paste
find_ssh || plain_paste

host="${target#*@}"
ext="${mime#image/}"

picture="$(mktemp)" || fail "Couldn't create a temporary file."
trap 'rm -f "$picture"' EXIT
clip_image "$mime" > "$picture"
[ -s "$picture" ] || fail "Couldn't read the picture from the clipboard."

# Runs on the server in whatever shell the user has there, so hand it to sh
# shellcheck disable=SC2016
remote='umask 077; d="$HOME/.cache/pasted-images"; mkdir -p "$d" &&
find "$d" -type f -name "paste-*" -mtime +'"$keep_days"' -exec rm -f {} + 2>/dev/null
f="$d/paste-$(date +%Y%m%d-%H%M%S)-$$.'"$ext"'"; cat > "$f" && [ -s "$f" ] && printf "%s\n" "$f"'
path="$("${ssh_cmd[@]}" -T -o BatchMode=yes -o ConnectTimeout=10 \
    -o ClearAllForwardings=yes -- "$target" "exec sh -c '$remote'" < "$picture" 2>/dev/null | tail -n 1)"

[[ "$path" =~ ^/[A-Za-z0-9_./@+-]+\.$ext$ ]] ||
    fail "Couldn't copy it to $host. The server has to accept your SSH key (ssh-copy-id $host)."

printf '%s ' "$path" | kitten @ send-text --match "id:$window" --bracketed-paste=auto --stdin
