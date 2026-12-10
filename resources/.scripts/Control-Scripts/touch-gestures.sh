#!/usr/bin/env bash
# GitHub.com/PiercingXX
# Touchscreen support for Sway and Hyprland: edge/multi-finger gestures
# (lisgd), on-screen keyboard (wvkbd) and accelerometer auto-rotation
# (iio-sensor-proxy). Exits quietly on machines without a touchscreen, so it's
# safe in the shared configs. Started once per session; config reloads don't
# restart it. lisgd reads /dev/input directly, so the user must be in the
# "input" group.
#
#   touch-gestures.sh               start everything (the WM calls this)
#   touch-gestures.sh keyboard      toggle the on-screen keyboard
#   touch-gestures.sh launcher      open the touch app launcher
#   touch-gestures.sh rotation-lock toggle auto-rotation on/off
#   touch-gestures.sh ws-next|ws-prev|close   used by the gestures below
#
# Gestures (1 finger = from a screen edge, 3/4 fingers = anywhere):
#   swipe in from left edge     previous workspace
#   swipe in from right edge    next workspace
#   swipe up from bottom edge   toggle on-screen keyboard
#   swipe down from top edge    notification center
#   3 fingers left / right      next / previous workspace  (same as touchpad)
#   3 fingers up                app launcher               (same as touchpad)
#   3 fingers down              toggle on-screen keyboard  (also a bar button)
#   4 fingers down              close window               (same as touchpad)
#
# Env knobs:
#   TOUCH_ROTATE_OFFSET=0|90|180|270  added to every auto-rotate transform, for
#                                     panels whose "normal" sensor reading
#                                     doesn't match the panel's native mode
#   TOUCH_NO_ROTATE=1                 disable auto-rotation
#   TOUCH_NO_KEYBOARD=1               don't start wvkbd

set -u

runtime="${XDG_RUNTIME_DIR:-/tmp}"
lockflag="$HOME/.cache/piercingxx-rotation-locked"
kbd_bin=wvkbd-mobintl
# wvkbd heights in logical px; its defaults (250/120) are a thin strip on a tablet
kbd_args=(-H "${TOUCH_KBD_HEIGHT:-380}" -L "${TOUCH_KBD_HEIGHT_LANDSCAPE:-300}")
self="$(readlink -f "${BASH_SOURCE[0]}")"

LOG_FILE="${XDG_RUNTIME_DIR:-/tmp}/piercingxx-touch-gestures.log"
log() { printf '%s touch-gestures: %s\n' "$(date +%T)" "$*" >>"$LOG_FILE"; }

if [ -n "${SWAYSOCK:-}" ]; then
    wm=sway
elif [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    wm=hypr
else
    wm=""
fi

# Hyprland 0.57+ takes Lua; dispatch/eval strings are quoted with '' inside
hypr_dispatch() { hyprctl dispatch "$1" >/dev/null; }
hypr_eval() { hyprctl eval "$1" >/dev/null; }

# ---------------------------------------------------------------------------
# Subcommands (bound to gestures and bar buttons)
# ---------------------------------------------------------------------------
case "${1:-}" in
    keyboard)
        pkill -RTMIN -x "$kbd_bin" || { command -v "$kbd_bin" >/dev/null && setsid -f "$kbd_bin" "${kbd_args[@]}" >/dev/null 2>&1; }
        exit 0 ;;
    launcher)
        if command -v nwg-drawer >/dev/null 2>&1; then
            pkill -x nwg-drawer || setsid -f nwg-drawer >/dev/null 2>&1
        else
            bash "$HOME/.scripts/Control-Scripts/wm-app-launcher.sh"
        fi
        exit 0 ;;
    rotation-lock)
        mkdir -p "$(dirname "$lockflag")"
        if [ -e "$lockflag" ]; then
            rm -f "$lockflag"; msg="Auto-rotate on"
        else
            touch "$lockflag"; msg="Auto-rotate locked"
        fi
        command -v notify-send >/dev/null && notify-send -t 1500 "$msg"
        exit 0 ;;
    ws-next|ws-prev)
        case "$wm:$1" in
            sway:ws-next) swaymsg workspace next >/dev/null ;;
            sway:ws-prev) swaymsg workspace prev >/dev/null ;;
            hypr:ws-next) hypr_dispatch "hl.dsp.focus({ workspace = 'e+1' })" ;;
            hypr:ws-prev) hypr_dispatch "hl.dsp.focus({ workspace = 'e-1' })" ;;
        esac
        exit 0 ;;
    close)
        case "$wm" in
            sway) swaymsg kill >/dev/null ;;
            hypr) hypr_dispatch "hl.dsp.window.close()" ;;
        esac
        exit 0 ;;
    "") ;;
    *) echo "usage: $0 [keyboard|launcher|rotation-lock|ws-next|ws-prev|close]" >&2; exit 2 ;;
esac

# ---------------------------------------------------------------------------
# Daemon
# ---------------------------------------------------------------------------
[ -n "$wm" ] || { log "not running under sway or hyprland"; exit 0; }

# One instance per session
# Children (wvkbd, lisgd, monitor-sensor) get fd 9 closed so a dead
# daemon never leaves the lock held and blocks the next start.
exec 9>"$runtime/piercingxx-touch-gestures.lock"
flock -n 9 || exit 0

touch_device() {
    local ev
    for ev in /dev/input/event*; do
        udevadm info -q property -n "$ev" 2>/dev/null | grep -qx 'ID_INPUT_TOUCHSCREEN=1' \
            && { echo "$ev"; return 0; }
    done
    return 1
}

internal_output() {
    case "$wm" in
        sway) swaymsg -t get_outputs -r 2>/dev/null ;;
        hypr) hyprctl -j monitors all 2>/dev/null ;;
    esac | grep -oE '"name": *"(eDP|DSI|LVDS)[^"]*"' | head -n1 | sed -E 's/.*"([^"]+)"$/\1/'
}

# Hyprland: names of the touchscreens, for per-device transform/output rules
hypr_touch_names() {
    hyprctl -j devices 2>/dev/null | jq -r '.touch[]?.name' 2>/dev/null
}

map_touch() {
    local n
    case "$wm" in
        sway) swaymsg "input type:touch map_to_output $out" >/dev/null ;;
        hypr)
            hypr_eval "hl.config({ input = { touchdevice = { output = '$out' } } })"
            for n in $(hypr_touch_names); do
                hypr_eval "hl.device({ name = '$n', output = '$out' })"
            done ;;
    esac
}

dev="$(touch_device)" || { log "no touchscreen; nothing to do"; exit 0; }
[ -r "$dev" ] || log "can't read $dev (add $USER to the input group); gestures will fail"
out="$(internal_output)"
log "$wm: touchscreen $dev, panel ${out:-<none>}"

# Keep touch on the panel; it then rotates along with the output
[ -n "$out" ] && map_touch

# On-screen keyboard, hidden until the bottom-edge swipe, 3-finger swipe down or bar button
if [ "${TOUCH_NO_KEYBOARD:-0}" != 1 ] && command -v "$kbd_bin" >/dev/null 2>&1; then
    pgrep -x "$kbd_bin" >/dev/null || setsid -f "$kbd_bin" "${kbd_args[@]}" --hidden >/dev/null 2>&1 9>&-
fi

# lisgd reads the output rotation once at startup, so it's restarted on every
# rotation. Raw touch coords are in the panel's native frame; lisgd maps
# gestures through the current transform itself.
lisgd_pid=""
start_lisgd() {
    command -v lisgd >/dev/null 2>&1 || { log "lisgd not installed; gestures off"; return; }
    [ -n "$lisgd_pid" ] && kill "$lisgd_pid" 2>/dev/null && wait "$lisgd_pid" 2>/dev/null
    lisgd -d "$dev" \
        -g "1,LR,L,*,R,$self ws-prev" \
        -g "1,RL,R,*,R,$self ws-next" \
        -g "1,DU,B,*,R,$self keyboard" \
        -g "1,UD,T,*,R,swaync-client -t -sw" \
        -g "3,RL,*,*,R,$self ws-next" \
        -g "3,LR,*,*,R,$self ws-prev" \
        -g "3,DU,*,*,R,$self launcher" \
        -g "3,UD,*,*,R,$self keyboard" \
        -g "4,UD,*,*,R,$self close" \
        >/dev/null 2>&1 9>&- &
    lisgd_pid=$!
}

cleanup() {
    [ -n "$lisgd_pid" ] && kill "$lisgd_pid" 2>/dev/null
    [ -n "${sensor_pid:-}" ] && kill "$sensor_pid" 2>/dev/null
    exit 0
}
trap cleanup INT TERM HUP

start_lisgd

if [ "${TOUCH_NO_ROTATE:-0}" = 1 ] || [ -z "$out" ] || ! command -v monitor-sensor >/dev/null 2>&1; then
    log "auto-rotate off"
    wait "$lisgd_pid" 2>/dev/null
    exit 0
fi

# Hyprland replaces the whole monitor rule, so carry over the live mode,
# position and scale and only change the transform.
hypr_rotate() {
    local t=$1 spec n
    spec="$(hyprctl -j monitors all 2>/dev/null | jq -r --arg o "$out" \
        '.[] | select(.name == $o) | "\(.width)x\(.height)@\(.refreshRate) \(.x)x\(.y) \(.scale)"')"
    [ -n "$spec" ] || return
    set -- $spec
    hypr_eval "hl.monitor({ output = '$out', mode = '$1', position = '$2', scale = $3, transform = $t })"
    hypr_eval "hl.config({ input = { touchdevice = { transform = $t } } })"
    for n in $(hypr_touch_names); do
        hypr_eval "hl.device({ name = '$n', transform = $t })"
    done
}

rotate_to() {
    local base deg t
    [ -e "$lockflag" ] && return
    # wl_output transform order, which sway and Hyprland share (mutter turns
    # the other way)
    case "$1" in
        normal)    base=0 ;;
        left-up)   base=270 ;;
        bottom-up) base=180 ;;
        right-up)  base=90 ;;
        *) return ;;
    esac
    deg=$(( (base + ${TOUCH_ROTATE_OFFSET:-0}) % 360 ))
    case "$wm" in
        sway)
            t=$deg; [ "$t" -eq 0 ] && t=normal
            swaymsg "output $out transform $t" >/dev/null ;;
        hypr)
            t=$(( deg / 90 ))
            hypr_rotate "$t" ;;
    esac
    log "orientation $1 -> transform $t"
    start_lisgd
}

# monitor-sensor prints the current orientation first, then one line per change
coproc SENSOR { stdbuf -oL monitor-sensor --accel 2>/dev/null || stdbuf -oL monitor-sensor; } 9>&-
sensor_pid=$SENSOR_PID
while IFS= read -r line <&"${SENSOR[0]}"; do
    case "$line" in
        *"orientation changed:"*) rotate_to "${line##*: }" ;;
        # Startup reading: "Has accelerometer (orientation: normal, tilt: face-up)".
        # Lying flat it always says "normal", so keep the config's transform then.
        *"Has accelerometer (orientation: "*)
            o="${line##*orientation: }"
            case "$line" in
                *face-up*|*face-down*) log "flat at start; keeping configured transform" ;;
                *) rotate_to "${o%%[,)]*}" ;;
            esac ;;
    esac
done
log "monitor-sensor exited"
cleanup
