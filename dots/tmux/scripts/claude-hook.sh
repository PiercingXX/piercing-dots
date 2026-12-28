#!/bin/sh
# Claude Code hook. Alerts when Claude finishes or needs you, and remembers in
# the tmux pane which conversation runs there (claude-save.sh uses that).
# Added to ~/.claude/settings.json by ~/.scripts/Useful-Scripts/setup-claude-alerts.sh
command -v jq >/dev/null 2>&1 || exit 0
input=$(cat)
get() { printf '%s' "$input" | jq -r "$1 // empty" 2>/dev/null; }

# True if this Claude is the one on the pane's screen, not a "claude -p" that
# some program in the pane started
owns_pane() {
    [ -n "${TMUX_PANE:-}" ] || return 1
    tty=$(tmux display-message -p -t "$TMUX_PANE" '#{pane_tty}' 2>/dev/null)
    pid=$PPID
    for _ in 1 2 3 4; do
        # shellcheck disable=SC2046
        set -- $(ps -o ppid=,tty=,comm= -p "$pid" 2>/dev/null)
        [ $# -ge 3 ] || return 1
        if [ "$3" = claude ]; then
            [ "/dev/$2" = "$tty" ]
            return
        fi
        pid=$1
    done
    return 1
}

case "$(get .hook_event_name)" in
    SessionStart)
        owns_pane || exit 0
        tmux set-option -p -t "$TMUX_PANE" @claude_session "$(get .session_id)" \; \
            set-option -p -t "$TMUX_PANE" @claude_config "${CLAUDE_CONFIG_DIR:-}" \; \
            set-option -p -t "$TMUX_PANE" allow-passthrough all # alerts from windows you aren't viewing
        exit 0 ;;
    SessionEnd)
        owns_pane || exit 0
        tmux set-option -pu -t "$TMUX_PANE" @claude_session \; \
            set-option -pu -t "$TMUX_PANE" @claude_config \; \
            set-option -pu -t "$TMUX_PANE" allow-passthrough
        exit 0 ;;
    Stop)
        # Agents are still working and will wake Claude: not finished yet
        busy=$(get '[.background_tasks[]? | select(.type == "subagent" or .type == "workflow" or .type == "teammate")] | length')
        [ "${busy:-0}" = 0 ] || exit 0
        title="Claude finished" body=$(get .last_assistant_message) ;;
    StopFailure)
        title="Claude stopped: $(get .error)" body=$(get .last_assistant_message) ;;
    Notification)
        title="Claude needs you" body=$(get .message) ;;
    *) exit 0 ;;
esac

folder=$(get .cwd)
title="$title · ${folder##*/}"
[ -z "${SSH_CONNECTION:-}" ] || title="$title · $(uname -n)"
body=$(printf '%s' "$body" | tr -s '[:space:]' ' ' | cut -c1-200)

# Kitty's notification sequence (only shown while its window isn't focused), then
# a bell. Claude Code writes it to the terminal, through tmux if needed.
b64() { printf '%s' "$1" | base64 | tr -d '\n'; }
esc=$(printf '\033')
id=claude-$$
jq -nc --arg seq "$esc]99;i=$id:d=0:o=unfocused:e=1;$(b64 "$title")$esc\\$esc]99;i=$id:p=body:e=1;$(b64 "${body:- }")$esc\\" \
    '{terminalSequence: ($seq + "\u0007")}'
