#!/usr/bin/env bash
# GitHub.com/PiercingXX
# Window actions Hyprland has and the other window managers don't.
#   wm-window.sh kill     force-quit the focused window (Super+Shift+Q)
#   wm-window.sh center   on/off: a window alone on an ultrawide sits in the middle,
#                         as wide as a normal screen; a second one uses the whole
#                         screen again (Super+Alt+C; sway, i3, bspwm, herbstluftwm)

. "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/../lib/common.sh"

SHAPE_W=4 SHAPE_H=3    # width : height of the centered window
ULTRAWIDE=2            # monitors at least this many times wider than high
GAP=10                 # normal outer gap in the sway and i3 configs

wm=$(detect_wm)
runtime="${XDG_RUNTIME_DIR:-/tmp}"
pidfile="$runtime/wm-window-center.$UID.pid"

kill_window() {
    local pid
    if [ "$wm" = sway ]; then
        pid=$(swaymsg -t get_tree -r | jq -r '.. | objects | select(.focused == true) | .pid // empty' | head -n1)
        [ -n "$pid" ] && kill -9 "$pid"
    else
        xdotool getactivewindow windowkill
    fi
}

# side_gap WIDTH HEIGHT TILED_WINDOWS -> empty space on each side, 0 for none
side_gap() {
    if [ "$3" -eq 1 ] && [ "$1" -ge $(($2 * ULTRAWIDE)) ]; then
        echo $((($1 - $2 * SHAPE_W / SHAPE_H) / 2))
    else
        echo 0
    fi
}

ipc() { if [ "$wm" = sway ]; then swaymsg "$@"; else i3-msg "$@"; fi; }

# Set the space for the workspace in use
arrange() {
    local w h n side
    case "$wm" in
        sway|i3)
            read -r w h n < <(
                ipc -t get_tree | jq -r --argjson ws "$(ipc -t get_workspaces)" '
                    ($ws[] | select(.focused)) as $f
                    | (.nodes[] | select(.name == $f.output) | .rect) as $out
                    | (.. | objects | select(.type == "workspace" and .name == $f.name)) as $w
                    | [$out.width, $out.height,
                       ([$w | recurse(.nodes[]?) | select(.type == "con" and (.nodes | length) == 0)] | length)]
                    | @tsv')
            side=$(side_gap "${w:-0}" "${h:-1}" "${n:-0}")
            [ "$side" -gt 0 ] || side=$GAP
            ipc "gaps horizontal current set $side" >/dev/null
            ;;
        bspwm)
            read -r w h < <(bspc query -T -m focused | jq -r '[.rectangle.width, .rectangle.height] | @tsv')
            n=$(bspc query -N -d focused -n .leaf.tiled.window | wc -l)
            side=$(side_gap "$w" "$h" "$n")
            bspc config -d focused left_padding "$side"
            bspc config -d focused right_padding "$side"
            ;;
        herbstluftwm)
            read -r _ _ w h < <(herbstclient monitor_rect)
            n=$(herbstclient layout | grep -o '0x[0-9a-f]*' | wc -l)
            side=$(side_gap "$w" "$h" "$n")
            read -r up _ down _ < <(herbstclient list_padding)
            herbstclient pad '' "$up" "$side" "$down" "$side"
            ;;
    esac
}

restore() {
    local d
    case "$wm" in
        sway|i3) ipc "gaps horizontal all set $GAP" >/dev/null ;;
        bspwm)
            for d in $(bspc query -D); do
                bspc config -d "$d" left_padding 0
                bspc config -d "$d" right_padding 0
            done ;;
        herbstluftwm)
            for d in $(herbstclient list_monitors | cut -d: -f1); do
                read -r up _ down _ < <(herbstclient list_padding "$d")
                herbstclient pad "$d" "$up" 0 "$down" 0
            done ;;
    esac
}

events() {
    case "$wm" in
        sway|i3)      ipc -t subscribe -m '["window","workspace"]' ;;
        bspwm)        bspc subscribe node_add node_remove node_state node_transfer desktop_focus ;;
        herbstluftwm) herbstclient --idle 'tag_changed|focus_changed|window_.*' ;;
    esac
}

center() {
    local pid
    pid=$(cat "$pidfile" 2>/dev/null)
    if [ -n "$pid" ] && grep -qs wm-window "/proc/$pid/cmdline"; then
        kill -- "-$pid"
        command rm -f "$pidfile"
        restore
        return
    fi
    case "$wm" in sway|i3|bspwm|herbstluftwm) ;; *) return ;; esac
    setsid -f bash "$0" center-daemon >/dev/null 2>&1
}

case "${1:-}" in
    kill)   kill_window ;;
    center) center ;;
    center-daemon)
        echo $$ > "$pidfile"
        arrange
        events | while read -r _; do arrange; done
        ;;
    *) echo "usage: ${0##*/} kill|center" >&2; exit 2 ;;
esac
