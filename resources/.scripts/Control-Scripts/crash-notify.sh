#!/usr/bin/env bash
# GitHub.com/PiercingXX
# Says so when an app crashes or the computer runs out of memory (any WM; needs
# systemd's journal and jq). "Details" on the notification opens the report.
#
# Only apps: whatever runs inside a terminal, tmux or a build job is left out,
# you or the agent in there can see it. Programs you don't want to hear about go
# in ~/.config/piercingxx/crash-ignore, one name per line.

# shellcheck disable=SC1091
. "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/../lib/common.sh"

QUIET=300       # seconds before the same app is reported again
OOM_GRACE=15    # apps that go down along with a memory kill aren't news
IGNORE_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/piercingxx/crash-ignore"

# See /usr/include/systemd/sd-messages.h
COREDUMP=fc2e22bc6ee647b6b90729ab34a250b1
OOMD_KILL=d989611b15e44c9dbf31e3c81256e4ed

for tool in journalctl jq notify-send; do
    command_exists "$tool" || { echo "crash-notify: $tool not found." >&2; exit 1; }
done

ignored() {
    # Desktop helpers that start again by themselves
    case "$1" in xdg-desktop-portal*|at-spi*) return 0 ;; esac
    [ -r "$IGNORE_FILE" ] && grep -qxF -- "$1" "$IGNORE_FILE"
}

# 0 for an app of this desktop. A terminal, tmux and systemd-run each put what
# they start in a scope of their own; apps are in app-*.scope, in a service or
# directly in the desktop's session.
is_app() {
    local user_unit="$1" unit="$2"
    case "$user_unit" in
        run-*) return 1 ;;
        app-*|*.service) return 0 ;;
        ?*) return 1 ;;
    esac
    # Not another login, such as someone's ssh session
    case "$unit" in
        session-*.scope) [ -z "${XDG_SESSION_ID:-}" ] || [ "$unit" = "session-$XDG_SESSION_ID.scope" ] ;;
        *) return 0 ;;
    esac
}

# The replacements are quoted, a bare & would stand for the match (bash 5.2+)
escape() { local s="${1//&/"&amp;"}"; s="${s//</"&lt;"}"; printf '%s' "${s//>/"&gt;"}"; }

crash_bubble() {
    local name="$1" pid="$2" signal="$3" answer
    answer=$(timeout 3600 notify-send -u normal -t 10000 -i dialog-error \
        -A details=Details "$name crashed" "$(escape "${signal:-It stopped unexpectedly}")" 2>/dev/null)
    case $? in
        0|124) ;;
        *) notify-send -u normal -i dialog-error "$name crashed" "coredumpctl info $pid" ;;
    esac
    [ "$answer" = details ] && command_exists kitty || return 0
    # shellcheck disable=SC2016
    exec kitty sh -c 'coredumpctl -1 info "$1" 2>&1 | less -R' _ "$pid"
}

# Journal lines in, one line per event out: kind, time, name, pid, signal,
# user unit, unit. \u001f between them, so empty fields stay in place.
events() {
    jq --unbuffered -r --arg uid "$(id -u)" --arg coredump "$COREDUMP" '
        def text: if type == "string" then gsub("[[:cntrl:]]"; " ") else "" end;
        ((.__REALTIME_TIMESTAMP // "0") | tonumber / 1000000 | floor | tostring) as $time
        | if .MESSAGE_ID == $coredump then
            select(.COREDUMP_UID == $uid)
            | (.COREDUMP_EXE | text | sub(" \\(deleted\\)$"; "") | split("/") | last // "") as $exe
            | ["crash", $time, (if $exe != "" then $exe else (.COREDUMP_COMM | text) end),
               (.COREDUMP_PID | text), (.COREDUMP_SIGNAL_NAME | text),
               (.COREDUMP_USER_UNIT | text), (.COREDUMP_UNIT | text)]
          elif ._TRANSPORT == "kernel" then
            # The whole computer was out of memory; a build that hit its own
            # limit says "Memory cgroup out of memory" and is left out
            (.MESSAGE | text | capture("^Out of memory: Killed process (?<pid>[0-9]+) \\((?<name>.*)\\) total-vm"))
            | ["memory", $time, .name, .pid, "", "", ""]
          else
            ((.USER_UNIT // .UNIT) | text) as $unit
            | select($unit != "" and ($unit | endswith(".slice") | not))
            | ["memory", $time, ($unit | sub("\\.(scope|service)$"; "") | sub("^app-"; "") | sub("-[0-9]+$"; "")), "", "", "", ""]
          end
        | join("\u001f")' 2>/dev/null
}

report() {
    local kind time name pid signal user_unit unit now last_oom=0
    local -A told=()
    while IFS=$'\x1f' read -r kind time name pid signal user_unit unit; do
        [ -n "$name" ] || name="A program"
        now=$(date +%s)
        if [ "$kind" = memory ]; then
            last_oom=$time
        else
            is_app "$user_unit" "$unit" || continue
            ignored "$name" && continue
            [ $((time - last_oom)) -gt "$OOM_GRACE" ] || continue
        fi
        [ $((now - ${told["$kind $name"]:-0})) -ge "$QUIET" ] || continue
        told["$kind $name"]=$now
        if [ "$kind" = memory ]; then
            notify-send -u critical -i dialog-warning "Out of memory" "$(escape "$name") was closed to free some."
        else
            crash_bubble "$name" "$pid" "$signal" 9>&- &
        fi
    done
}

# For testing: crash-notify.sh --stdin < journal.json
if [ "${1:-}" = --stdin ]; then events | report; wait; exit; fi

single_instance crash-notify || exit 0
while true; do
    journalctl -f -n 0 -o json \
        "MESSAGE_ID=$COREDUMP" + "MESSAGE_ID=$OOMD_KILL" + _TRANSPORT=kernel PRIORITY=3 \
        2>/dev/null 9>&- | events 9>&- | report
    sleep 5
done
