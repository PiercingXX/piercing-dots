#!/bin/sh
# Reopen a Claude Code conversation in this pane; tmux-resurrect types this
# after a restart. Usage: claude-resume.sh <conversation id> [config dir]
id=$1 config=${2:-}
[ -n "$id" ] || { echo "usage: claude-resume.sh <conversation id> [config dir]" >&2; exit 2; }
command -v claude >/dev/null 2>&1 || { echo "claude is not installed" >&2; exit 1; }

# The same conversation open twice would mix up its history
if command -v jq >/dev/null 2>&1; then
    for dir in "" "$HOME"/.config/claude/accounts/*/; do
        [ -z "$dir" ] || [ -d "$dir" ] || continue
        if (
            unset CLAUDE_CONFIG_DIR
            [ -z "$dir" ] || export CLAUDE_CONFIG_DIR="${dir%/}"
            claude agents --json 2>/dev/null </dev/null
        ) | jq -e --arg id "$id" 'any(.[]; .sessionId == $id and .pid != null)' >/dev/null 2>&1; then
            echo "This Claude conversation is already open in another terminal."
            echo "To open it here once that one is closed: claude --resume $id"
            exit 0
        fi
    done
fi

accounts=$HOME/.config/claude/claude-accounts
case "$config" in
    "") unset CLAUDE_CONFIG_DIR ;;
    "$HOME"/.config/claude/accounts/*)
        [ ! -r "$accounts" ] || exec bash "$accounts" run "${config##*/}" --resume "$id"
        export CLAUDE_CONFIG_DIR="$config" ;;
    *) export CLAUDE_CONFIG_DIR="$config" ;;
esac
exec claude --resume "$id"
