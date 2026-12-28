#!/usr/bin/env bash
# GitHub.com/PiercingXX
# Quick toggles, bound in the WM configs:
#   Super+Alt+D  dnd     do not disturb (swaync, dunst, mako or GNOME)
#   Super+Alt+M  night   night light (hyprsunset, wlsunset, redshift or GNOME)
# Usage: quick-toggle.sh dnd|night [toggle|on|off|get]
#        quick-toggle.sh bar      one line for Waybar: what is switched on
# "get" prints true or false. Nothing here survives logging out.

# shellcheck disable=SC1091
. "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/../lib/common.sh"

NIGHT_TEMP=2200   # matches dots/hypr/hyprsunset.conf
GNOME_NIGHT=org.gnome.settings-daemon.plugins.color
RUN_DIR="${XDG_RUNTIME_DIR:-/tmp}"

say_state() { notify_replace "toggle-$1" low 2000 "$2" "$3" "${4:-}"; }

missing() {
    notify_replace "toggle-$1" normal 4000 dialog-error "$2" "$3"
    exit 1
}

# Waybar re-reads "bar" on this signal (custom/toggles in modules.json)
refresh_bar() { pkill -RTMIN+9 -x waybar 2>/dev/null || true; }

# --- do not disturb ---------------------------------------------------------
dnd_backend() {
    if [ "$(detect_wm)" = gnome ]; then echo gnome
    elif pgrep -x swaync >/dev/null 2>&1; then echo swaync
    elif pgrep -x dunst >/dev/null 2>&1; then echo dunst
    elif pgrep -x mako >/dev/null 2>&1; then echo mako
    fi
}

dnd_get() {
    case "$(dnd_backend)" in
        swaync) swaync-client -D -sw 2>/dev/null ;;
        dunst)  dunstctl is-paused ;;
        mako)   makoctl mode | grep -qx do-not-disturb && echo true || echo false ;;
        gnome)  [ "$(gsettings get org.gnome.desktop.notifications show-banners)" = false ] && echo true || echo false ;;
        *)      echo false ;;
    esac
}

dnd_set() {
    local on="$1" backend
    backend=$(dnd_backend)
    [ -n "$backend" ] || missing dnd "Do not disturb" "No notification daemon is running."
    # Say it first: once it is on, this bubble would be held back too
    if [ "$on" = true ]; then
        say_state dnd notifications-disabled "Do not disturb on" "Notifications wait in the panel."
        sleep 0.2
    fi
    case "$backend:$on" in
        swaync:true)  swaync-client -dn -sw >/dev/null ;;
        swaync:false) swaync-client -df -sw >/dev/null ;;
        dunst:*)      sleep 1; dunstctl set-paused "$on" ;;
        mako:true)    makoctl mode -a do-not-disturb >/dev/null ;;
        mako:false)   makoctl mode -r do-not-disturb >/dev/null ;;
        gnome:true)   gsettings set org.gnome.desktop.notifications show-banners false ;;
        gnome:false)  gsettings set org.gnome.desktop.notifications show-banners true ;;
    esac
    [ "$on" = true ] || say_state dnd preferences-system-notifications "Do not disturb off"
}

# --- night light ------------------------------------------------------------
# pids of $1 that belong to this session. A nested or second session can have the
# same display name, so the runtime directory has to match as well.
on_this_display() {
    local pid env
    for pid in $(pgrep -u "$(id -u)" -x "$1"); do
        if [ -r "/proc/$pid/environ" ]; then
            env=$(tr '\0' '\n' <"/proc/$pid/environ" 2>/dev/null)
            grep -qxF "WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-}" <<<"$env" || continue
            grep -qxF "XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-}" <<<"$env" || continue
        fi
        echo "$pid"
    done
}

night_backend() {
    if [ "$(detect_wm)" = gnome ]; then echo gnome
    elif [ "$(detect_wm)" = hyprland ] && command_exists hyprsunset; then echo hyprsunset
    elif is_wayland && command_exists wlsunset; then echo wlsunset
    elif ! is_wayland && command_exists redshift; then echo redshift
    fi
}

sunset_ipc() { hyprctl hyprsunset "$@" 2>/dev/null; }

# On by schedule right now? 20:00-04:00, as in dots/hypr/hyprsunset.conf
night_scheduled() {
    local h
    h=$((10#$(date +%H)))
    [ "$h" -ge 20 ] || [ "$h" -lt 4 ]
}

# hyprsunset takes orders over a socket. When that is gone (someone emptied
# $XDG_RUNTIME_DIR/hypr) start it afresh in the wanted state instead.
hyprsunset_restart() {
    local on="$1" pid scheduled=false args=()
    for pid in $(on_this_display hyprsunset); do kill "$pid" 2>/dev/null; done
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        [ -z "$(on_this_display hyprsunset)" ] && break
        sleep 0.1
    done
    night_scheduled && scheduled=true
    # Same as the schedule: run it plain, so the schedule stays in charge
    if [ "$on" != "$scheduled" ]; then
        if [ "$on" = true ]; then args=(-t "$NIGHT_TEMP"); else args=(-i); fi
    fi
    setsid hyprsunset "${args[@]}" </dev/null >/dev/null 2>&1 &
    echo "$! $on" >"$RUN_DIR/pxx-night"
}

night_get() {
    local pid="" state=""
    case "$(night_backend)" in
        hyprsunset)
            [ -n "$(on_this_display hyprsunset)" ] || { echo false; return; }
            # "temperature" keeps its last value while off, so ask for identity
            case "$(sunset_ipc identity get)" in
                true)  echo false ;;
                false) echo true ;;
                *)  [ -r "$RUN_DIR/pxx-night" ] && read -r pid state <"$RUN_DIR/pxx-night"
                    if [ -n "$pid" ] && on_this_display hyprsunset | grep -qx "$pid"; then echo "$state"
                    elif night_scheduled; then echo true
                    else echo false
                    fi ;;
            esac ;;
        wlsunset) [ -n "$(on_this_display wlsunset)" ] && echo true || echo false ;;
        redshift) [ -e "$RUN_DIR/pxx-night" ] && echo true || echo false ;;
        gnome)    gsettings get "$GNOME_NIGHT" night-light-enabled ;;
        *)        echo false ;;
    esac
}

night_set() {
    local on="$1" pid
    case "$(night_backend)" in
        hyprsunset)
            if [ -z "$(on_this_display hyprsunset)" ]; then
                setsid hyprsunset </dev/null >/dev/null 2>&1 &
                sleep 0.5
            fi
            if [ "$on" = true ]; then
                sunset_ipc temperature "$NIGHT_TEMP" | grep -qx ok || hyprsunset_restart true
            else
                sunset_ipc identity | grep -qx ok || hyprsunset_restart false
            fi ;;
        wlsunset)
            for pid in $(on_this_display wlsunset); do kill "$pid" 2>/dev/null; done
            if [ "$on" = true ]; then
                # Day and night one degree apart: warm at any hour until switched off
                setsid wlsunset -t "$NIGHT_TEMP" -T $((NIGHT_TEMP + 1)) -S 06:00 -s 18:00 \
                    </dev/null >/dev/null 2>&1 &
            fi ;;
        redshift)
            if [ "$on" = true ]; then
                redshift -P -O "$NIGHT_TEMP" >/dev/null 2>&1 && : >"$RUN_DIR/pxx-night"
            else
                redshift -x >/dev/null 2>&1
                rm -f "$RUN_DIR/pxx-night"
            fi ;;
        gnome) gsettings set "$GNOME_NIGHT" night-light-enabled "$on" ;;
        *) missing night "Night light" "Needs hyprsunset, wlsunset or redshift." ;;
    esac
    if [ "$on" = true ]; then
        say_state night night-light-symbolic "Night light on" "${NIGHT_TEMP}K"
    else
        say_state night night-light-disabled-symbolic "Night light off"
    fi
}

# --- entry ------------------------------------------------------------------
# The night light shows itself, so the bar only reports do not disturb
if [ "${1:-}" = bar ]; then
    [ "$(dnd_get)" = true ] && echo DND
    exit 0
fi

what="${1:-}" action="${2:-toggle}"
case "$what" in
    dnd|night) ;;
    *) echo "Usage: ${0##*/} dnd|night [toggle|on|off|get] | bar" >&2; exit 2 ;;
esac
case "$action" in
    get)    "${what}_get"; exit ;;
    on)     "${what}_set" true ;;
    off)    "${what}_set" false ;;
    toggle) if [ "$("${what}_get")" = true ]; then "${what}_set" false; else "${what}_set" true; fi ;;
    *) echo "Usage: ${0##*/} $what [toggle|on|off|get]" >&2; exit 2 ;;
esac
refresh_bar
