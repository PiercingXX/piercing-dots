#!/usr/bin/env bash
# GitHub.com/PiercingXX
# Claude Code alerts: a desktop notification and an amber dot on the tmux window
# when Claude finishes or needs you, and each conversation back in its pane after
# a reboot. Adds hooks to ~/.claude/settings.json (kept as it is otherwise, with a
# backup). Safe to run again. Run it on every machine that runs Claude Code.
#   setup-claude-alerts.sh            add
#   setup-claude-alerts.sh --remove   take it out again
set -euo pipefail

HOOK='~/.config/tmux/scripts/claude-hook.sh'
SETTINGS="$(readlink -m "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json")"

command -v jq >/dev/null 2>&1 || { echo "jq is not installed." >&2; exit 1; }
[ -x "$HOME/${HOOK#\~/}" ] || { echo "$HOOK is missing: install piercing-dots first." >&2; exit 1; }

case "${1:-}" in
    "") add=true ;;
    --remove) add=false ;;
    *) sed -n '3,9p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac

mkdir -p "$(dirname "$SETTINGS")"
[ -s "$SETTINGS" ] || echo '{}' > "$SETTINGS"

new="$(jq --arg hook "$HOOK" --argjson add "$add" '
    def without: map(.hooks |= map(select(.command != $hook))) | map(select(.hooks | length > 0));
    .hooks = ((.hooks // {}) | map_values(without) | with_entries(select(.value | length > 0)))
    | if $add then
        {type: "command", command: $hook, timeout: 10} as $h
        | reduce ("SessionStart", "SessionEnd", "Stop", "StopFailure") as $e (.;
            .hooks[$e] += [{hooks: [$h]}])
        | .hooks.Notification += [{
            matcher: "permission_prompt|elicitation_dialog|elicitation_url_dialog|agent_needs_input",
            hooks: [$h]}]
        # The hook does this: without it Claude Code would notify a second time
        | .preferredNotifChannel = "notifications_disabled"
      else
        if .preferredNotifChannel == "notifications_disabled" then del(.preferredNotifChannel) else . end
      end
    | if .hooks == {} then del(.hooks) else . end' "$SETTINGS")"

if [ "$new" = "$(jq . "$SETTINGS")" ]; then
    echo "Nothing to change in $SETTINGS"
    exit 0
fi
cp -p "$SETTINGS" "$SETTINGS.before-alerts"
printf '%s\n' "$new" > "$SETTINGS"
echo "Updated $SETTINGS (the old one is $SETTINGS.before-alerts)."
echo "Open Claude Code windows use it after a restart."
