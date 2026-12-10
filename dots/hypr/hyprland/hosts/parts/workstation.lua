-- Workstation startup apps: Synology Drive, Hyprland plugins, the
-- SteelSeries headset sink, EasyEffects and Docker Desktop.
-- Sections run inside the hyprland.start handler in execs.lua.
return {
    startup_early = function()
        hl.exec_cmd([[~/.config/hypr/hyprland/scripts/SynoDrive.sh]])
    end,

    startup_mid = function()
        hl.exec_cmd([[bash -c 'command -v hyprpm >/dev/null && hyprpm reload']])

        hl.exec_cmd([=[bash -lc 'preferred=$(pactl list short sinks 2>/dev/null | awk "{print \$2}" | grep -i "SteelSeries_Arctis_Nova_Pro_Wireless" | head -n1); if [[ -n "$preferred" ]]; then pactl set-default-sink "$preferred"; wpctl set-default "$preferred" 2>/dev/null || true; pactl list short sink-inputs 2>/dev/null | awk "{print \$1}" | while read -r id; do pactl move-sink-input "$id" "$preferred" 2>/dev/null || true; done; else default_sink=$(pactl get-default-sink 2>/dev/null || true); if [[ "$default_sink" == *"iec958"* ]]; then candidate=$(pactl list short sinks 2>/dev/null | awk "{print \$2}" | grep -E "usb|hdmi|analog" | grep -v "iec958" | head -n1); [[ -n "$candidate" ]] && pactl set-default-sink "$candidate"; fi; fi']]=])
        hl.exec_cmd([[bash -lc 'command -v easyeffects >/dev/null && easyeffects --gapplication-service']])
    end,

    startup_late = function()
        hl.exec_cmd([[bash -lc 'systemctl --user list-unit-files 2>/dev/null | grep -q "^docker-desktop.service" && systemctl --user start docker-desktop']])
    end,
}
