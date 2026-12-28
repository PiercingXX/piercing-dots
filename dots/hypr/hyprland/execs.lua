local host = require("hyprland/host")

-- Machine-specific startup apps live in hyprland/hosts/.
hl.on("hyprland.start", function()
    host.run("startup_early")
    -- Native timed profiles live in ~/.config/hypr/hyprsunset.conf (do not also run the bash scheduler).
    hl.exec_cmd([[bash -lc 'command -v hyprsunset >/dev/null && pgrep -x hyprsunset >/dev/null || hyprsunset']])

    hl.exec_cmd([[bash -lc '[ -x ~/.local/bin/hyprpaper ] && exec ~/.local/bin/hyprpaper || exec hyprpaper']])
    hl.exec_cmd([[bash ~/.scripts/Control-Scripts/toggle-topbar.sh --startup]])
    hl.exec_cmd([[bash -lc 'command -v nm-applet >/dev/null && nm-applet']])
    hl.exec_cmd([[xdg-user-dirs-update]])

    hl.exec_cmd([[bash -lc '
if command -v swaync >/dev/null 2>&1; then
    pgrep -x swaync >/dev/null || swaync
elif command -v notification-daemon >/dev/null 2>&1; then
    pgrep -x notification-daemon >/dev/null || notification-daemon
elif command -v dunst >/dev/null 2>&1; then
    pgrep -x dunst >/dev/null || dunst
fi']])

    hl.exec_cmd([[bash ~/.scripts/Control-Scripts/battery-notify.sh]])
    hl.exec_cmd([[bash ~/.scripts/Control-Scripts/workspace-notify.sh]])
    hl.exec_cmd([[bash ~/.scripts/Control-Scripts/network-notify.sh]])
    hl.exec_cmd([[bash ~/.scripts/Control-Scripts/crash-notify.sh]])
    hl.exec_cmd([[bash ~/.scripts/Control-Scripts/bluetooth-notify.sh]])
    hl.exec_cmd([[bash -lc 'sleep 20 && ~/.scripts/Control-Scripts/update-notify.sh']])

    hl.exec_cmd([[gnome-keyring-daemon --start --components=secrets]])
    hl.exec_cmd([[bash -lc 'for p in \
    /usr/lib/polkit-kde-authentication-agent-1 \
    /usr/lib/x86_64-linux-gnu/libexec/polkit-kde-authentication-agent-1 \
    /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 \
    /usr/libexec/polkit-gnome-authentication-agent-1 \
    /usr/lib/policykit-1-gnome/polkit-gnome-authentication-agent-1 \
    /usr/local/libexec/polkit-gnome-authentication-agent-1; do \
    [ -x "$p" ] && exec "$p"; \
done']])
    hl.exec_cmd([[hypridle]])
    hl.exec_cmd([[dbus-update-activation-environment --all]])
    -- Hand the session env (incl. HYPRLAND_INSTANCE_SIGNATURE so user units can use hyprctl) to systemd --user
    hl.exec_cmd([[bash -c 'sleep 1; vars="WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE HYPRLAND_INSTANCE_SIGNATURE"; if [ -d /run/systemd/system ]; then dbus-update-activation-environment --systemd $vars; else dbus-update-activation-environment $vars; fi']])
    host.run("startup_mid")

    hl.exec_cmd([[bash ~/.scripts/Control-Scripts/wm-clipboard-daemon.sh]])
    -- Touchscreen gestures, on-screen keyboard and auto-rotate (no-op without a touchscreen)
    hl.exec_cmd([[bash ~/.scripts/Control-Scripts/touch-gestures.sh]])
    hl.exec_cmd([[hyprctl setcursor Black-Minimalistic 22]])
    host.run("startup_late")
end)
