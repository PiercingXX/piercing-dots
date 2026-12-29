#!/usr/bin/env bash
# GitHub.com/PiercingXX
# ssh that comes back by itself: when the connection drops (wifi change, server
# reboot) it resets the terminal and tries again until it is through or you
# press Ctrl-C or close the terminal. A dead connection is noticed after about
# 45 seconds.
#
# Sourced by .bashrc it replaces "ssh" at the prompt. There it only reconnects
# plain logins: a command given to ssh might not be safe to run twice.
# Started as a script (ssh-reconnect.sh SSH-ARGUMENTS) it always reconnects, for
# commands that are, like attaching to tmux.

# What a program on the server may have left switched on: mouse reports, focus
# reports, the alternate screen, a hidden cursor
_ssh_reset_terminal() {
    printf '\e[?1000l\e[?1002l\e[?1003l\e[?1006l\e[?1004l\e[?1049l\e[?25h\e[0m'
}

# 0 if these ssh arguments are a login: a host and no command
_ssh_is_login() {
    local with_value="BbcDEeFIiJLlmOoPpQRSWw" arg letters host="" i
    while [ $# -gt 0 ]; do
        arg="$1"; shift
        case "$arg" in
            --) [ -n "$host" ] || { host="${1:-}"; shift; }
                [ $# -eq 0 ] || return 1 ;;
            -?*)
                letters="${arg#-}"
                for ((i = 0; i < ${#letters}; i++)); do
                    # -N, -f, -W, -O, -Q, -V, -G, -s: not a shell to come back to
                    case "${letters:i:1}" in [NfWOQVGsT]) return 1 ;; esac
                    if [[ $with_value == *"${letters:i:1}"* ]]; then
                        [ "$i" -lt $((${#letters} - 1)) ] || shift
                        break
                    fi
                done ;;
            *)  [ -z "$host" ] || return 1
                host="$arg" ;;
        esac
    done
    [ -n "$host" ]
}

# _ssh_keep login|any SSH-ARGUMENTS
_ssh_keep() {
    local mode="$1" settings rc started=$SECONDS
    local -a alive=()
    shift
    if [ ! -t 0 ] || [ ! -t 1 ] || { [ "$mode" = login ] && ! _ssh_is_login "$@"; }; then
        command ssh "$@"
        return
    fi
    settings="$(command ssh -G "$@" 2>/dev/null)"
    if [ "$mode" = login ] && grep -i '^remotecommand ' <<<"$settings" | grep -qvi ' none$'; then
        command ssh "$@"
        return
    fi
    # Leave it alone where ~/.ssh/config already sets one
    if grep -qx 'serveraliveinterval 0' <<<"$settings"; then
        alive=(-o ServerAliveInterval=15 -o ServerAliveCountMax=3)
    fi

    command ssh "${alive[@]}" "$@"
    rc=$?
    # 255 is ssh's own failure. A quick one never got in: wrong host, wrong key
    [ "$rc" -eq 255 ] || return "$rc"
    _ssh_reset_terminal
    [ $((SECONDS - started)) -ge "${SSH_RECONNECT_AFTER:-30}" ] || return "$rc"

    # In a subshell, so Ctrl-C ends the waiting and not your shell
    (
        wait=2
        trap '_ssh_reset_terminal; echo; exit 130' INT
        trap 'exit 129' HUP
        # Without a terminal nobody can type a password: stop, don't try forever
        while [ -t 0 ] && [ -t 1 ]; do
            printf 'Connection lost. Trying again in %s s (Ctrl-C to stop)\n' "$wait"
            sleep "$wait"
            [ -t 0 ] && [ -t 1 ] || break
            started=$SECONDS
            command ssh -o ConnectTimeout=10 "${alive[@]}" "$@"
            rc=$?
            [ "$rc" -eq 255 ] || exit "$rc"
            _ssh_reset_terminal
            if [ $((SECONDS - started)) -ge 30 ]; then wait=2
            elif [ "$wait" -lt 30 ]; then wait=$((wait * 2 > 30 ? 30 : wait * 2))
            fi
        done
        exit 129
    )
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
    _ssh_keep any "$@"
else
    ssh() { _ssh_keep login "$@"; }
fi
