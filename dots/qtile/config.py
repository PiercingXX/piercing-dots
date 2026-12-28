"""Qtile config based on the PiercingXX Hyprland workflow."""

from __future__ import annotations

import os
import signal
import subprocess

from dwindle import Dwindle
from libqtile import bar, hook, layout, qtile, widget
from libqtile.backend.wayland import InputConfig
from libqtile.config import Click, Drag, Group, Key, Match, Screen
from libqtile.lazy import lazy

# qtile 0.37.1 calls a function that xcffib dropped, so on X11 no window ever
# hides and workspaces pile up (github.com/qtile/qtile/issues/6159)
try:
    from xcffib.xproto import xprotoExtension

    if not hasattr(xprotoExtension, "UnmapWindowUnchecked"):
        xprotoExtension.UnmapWindowUnchecked = xprotoExtension.UnmapWindow
except ImportError:  # Wayland only
    pass

mod = "mod4"
shift = "shift"
alt = "mod1"
ctrl = "control"

SCRIPTS = "~/.scripts/Control-Scripts"
SETTINGS = "~/.scripts/PiercingXX-Settings-Menu"
NOTES = "~/.scripts/Note-Scripts"
MONITOR = f"kitty -o allow_remote_control=yes -o close_on_child_death=yes {SCRIPTS}/launch-server-monitor.sh"

DIRECTIONS = {
    "left": ("h", "Left"),
    "down": ("j", "Down"),
    "up": ("k", "Up"),
    "right": ("l", "Right"),
}


def sh(command):
    """Run through a shell: qtile's own spawn knows no ~, || or $HOME."""
    return lazy.spawn(["bash", "-c", command])


def is_beyond(direction, here, there):
    """How far `there` lies from `here` that way, None if it doesn't."""
    (x, y, w, h), (x2, y2, w2, h2) = here, there
    gap = {
        "left": x - (x2 + w2),
        "right": x2 - (x + w),
        "up": y - (y2 + h2),
        "down": y2 - (y + h),
    }[direction]
    if direction in ("left", "right"):
        overlap = min(y + h, y2 + h2) - max(y, y2)
    else:
        overlap = min(x + w, x2 + w2) - max(x, x2)
    return (gap, -overlap) if gap >= -10 and overlap > 0 else None


def box(thing):
    return thing.x, thing.y, thing.width, thing.height


def nearest(direction, here, things):
    found = [(is_beyond(direction, here, box(t)), i) for i, t in enumerate(things)]
    found = [f for f in found if f[0] is not None]
    return things[min(found)[1]] if found else None


def tiled(window):
    return window is not None and not window.floating


@lazy.function
def focus_to(qtile, direction):
    """Next window that way, on the next monitor too."""
    win, screen = qtile.current_window, qtile.current_screen
    if win and not win.fullscreen:
        shown = [w for s in qtile.screens for w in s.group.windows if w is not win and not w.minimized]
        found = nearest(direction, box(win), shown)
        if found:
            if found.group.screen is not screen:
                qtile.focus_screen(found.group.screen.index, warp=False)
            found.group.focus(found)
            return
    other = nearest(direction, box(screen), qtile.screens)
    if other:
        qtile.focus_screen(other.index)


@lazy.function
def move_to(qtile, direction):
    """Swap with the next window that way, or go to the next monitor."""
    win, screen = qtile.current_window, qtile.current_screen
    if not win or win.fullscreen:
        return
    if win.floating:
        step = {"left": (-100, 0), "right": (100, 0), "up": (0, -100), "down": (0, 100)}
        win.move_floating(*step[direction])
        return
    found = nearest(direction, box(win), [w for w in win.group.windows if w is not win and tiled(w)])
    if found:
        win.group.layout.swap(win, found)
        return
    other = nearest(direction, box(screen), qtile.screens)
    if other:
        win.togroup(other.group.name)
        qtile.focus_screen(other.index)
        other.group.focus(win)


@lazy.function
def resize_to(qtile, direction):
    """100 px; the edge moves the way the key points."""
    win = qtile.current_window
    if not win or win.fullscreen:
        return
    if win.floating:
        step = {"left": (-100, 0), "right": (100, 0), "up": (0, -100), "down": (0, 100)}
        win.resize_floating(*step[direction])
    elif isinstance(win.group.layout, Dwindle):
        win.group.layout.resize(direction)


@lazy.function
def toggle_split(qtile):
    if isinstance(qtile.current_layout, Dwindle):
        qtile.current_layout.toggle_split()


@lazy.function
def toggle_center(qtile):
    """A window alone on an ultrawide sits in the middle."""
    Dwindle.centered = not Dwindle.centered
    for screen in qtile.screens:
        screen.group.layout_all()


@lazy.function
def force_kill(qtile):
    win = qtile.current_window
    if not win:
        return
    if qtile.core.name == "x11":
        subprocess.Popen(["bash", "-c", f"{SCRIPTS}/wm-window.sh kill"])
    else:
        os.kill(win.get_pid(), signal.SIGKILL)


# The same keys as dots/hypr/hyprland/keybinds.lua. On X11 a tap on Super opens
# the launcher too (super-tap.py, started below).
keys = [
    # Launcher, windows
    Key([alt], "Tab", sh(f"{SCRIPTS}/wm-app-launcher.sh"), desc="Launcher"),
    Key([mod], "q", lazy.window.kill(), desc="Close window"),
    Key([mod, shift], "q", force_kill(), desc="Force-quit window"),
    Key([mod], "f", lazy.window.toggle_floating(), desc="Floating on/off"),
    Key([mod, shift], "f", lazy.window.toggle_fullscreen(), desc="Fullscreen on/off"),
    Key([mod], "x", toggle_split(), desc="Turn the split"),
    Key([mod, alt], "c", toggle_center(), desc="Center a lone window on/off"),
    Key([mod], "r", lazy.hide_show_bar("top", "all"), desc="Top bar on/off"),
    Key([mod, shift], "r", lazy.reload_config(), desc="Reload qtile"),
    Key([mod, shift], "c", lazy.shutdown(), desc="Quit qtile"),
    # Screenshots, settings, clipboard
    Key([], "Print", sh(f"{SCRIPTS}/wm-screenshot.sh region"), desc="Screenshot region"),
    Key([shift], "Print", sh(f"{SCRIPTS}/wm-screenshot.sh window"), desc="Screenshot window"),
    Key([mod], "s", sh(f"kitty {SETTINGS}/settings-menu.sh"), desc="Settings menu"),
    Key([mod, shift], "s", sh("pavucontrol"), desc="Audio mixer"),
    Key([mod, alt], "s", sh("XDG_CURRENT_DESKTOP=gnome gnome-control-center"), desc="GNOME settings"),
    Key([mod, shift], "y", sh(f"bash {SCRIPTS}/wm-clipboard-menu.sh"), desc="Clipboard history"),
    Key([mod, alt], "d", sh(f"{SCRIPTS}/quick-toggle.sh dnd"), desc="Do not disturb"),
    Key([mod, alt], "m", sh(f"{SCRIPTS}/quick-toggle.sh night"), desc="Night light"),
    Key([mod], "slash", sh('xdg-open "$HOME/.scripts/Control-Scripts/keybinds.html"'), desc="Show keybinds"),
    # Notes
    Key([mod], "n", sh(f"kitty {NOTES}/open_daily_note.sh --split"), desc="Daily note split"),
    Key([mod, shift], "n", sh(f"kitty {NOTES}/open_daily_note.sh --view"), desc="Daily note view"),
    Key([mod, alt], "n", sh(f"kitty {NOTES}/open_daily_note.sh --todo"), desc="Todo list"),
    Key([mod, shift, alt], "n", sh(f"kitty {NOTES}/open_daily_note.sh --directory"), desc="Notes directory"),
    Key([mod], "i", sh(f"kitty {NOTES}/inventory.sh"), desc="Inventory"),
    # Apps
    Key([mod], "m", sh(f"{MONITOR} -monitor"), desc="Server monitor"),
    Key([mod, shift], "m", sh(f"{MONITOR} -remote"), desc="Server remote"),
    Key([mod], "w", sh("kitty"), desc="Terminal"),
    Key([mod], "t", sh("kitty tmux"), desc="Tmux"),
    Key([mod, shift], "t", sh(f"{SCRIPTS}/tmux-windows.sh"), desc="Bring back all tmux terminals"),
    Key([mod], "z", sh("kitty yazi"), desc="Yazi"),
    Key([mod, shift], "z", sh("nautilus --new-window"), desc="Nautilus"),
    Key([mod], "c", sh("waterfox || flatpak run net.waterfox.waterfox"), desc="Browser"),
    Key([mod], "d", sh("discord || flatpak run com.discordapp.Discord"), desc="Discord"),
    Key([mod], "v", sh("kitty nvim"), desc="Neovim"),
    Key([mod, shift], "v", sh("opencode-desktop"), desc="OpenCode desktop"),
    Key([mod, alt], "v", sh("code"), desc="VS Code"),
    Key([mod], "b", sh("obsidian || flatpak run md.obsidian.Obsidian"), desc="Obsidian"),
    Key([mod], "g", sh("gimp || flatpak run org.gimp.GIMP"), desc="GIMP"),
    Key([mod], "a", sh(f"kitty {SCRIPTS}/launch-skippy-remote.sh"), desc="Skippy remote"),
    Key([mod, shift], "a", sh(f"kitty {SCRIPTS}/launch-ollama-remote.sh --skippy"), desc="Ollama skippy"),
    Key([mod, alt], "a", sh(f"kitty {SCRIPTS}/launch-ollama-remote.sh --gemma"), desc="Ollama gemma"),
    Key([ctrl, alt], "Delete", sh("kitty flatpak run io.missioncenter.MissionCenter"), desc="Mission Center"),
    # Lock, power
    Key([mod], "grave", sh(f"{SCRIPTS}/wm-lock.sh"), desc="Lock"),
    Key(
        [ctrl, alt, shift],
        "k",
        sh('[ "$(uname)" = FreeBSD ] && exec sudo shutdown -p now; sudo shutdown -h now'),
        desc="Shutdown",
    ),
    Key(
        [ctrl, alt, shift],
        "Delete",
        sh("systemctl poweroff || loginctl poweroff || sudo -n shutdown -p now"),
        desc="Power off",
    ),
    # Sound, time, media
    Key([mod], "o", sh(f"bash {SETTINGS}/audio-input-manager.sh --toggle-output"), desc="Toggle audio output"),
    Key([mod], "p", sh(f"{SCRIPTS}/notify-time.sh"), desc="Show time"),
    Key([mod, shift], "p", sh(f"{SCRIPTS}/notify-calendar.sh"), desc="Show calendar"),
    Key([], "XF86AudioPlay", sh("playerctl --all-players play-pause"), desc="Play pause"),
    Key([], "XF86AudioNext", sh("playerctl next"), desc="Next track"),
    Key([], "XF86AudioPrev", sh("playerctl previous"), desc="Previous track"),
    Key([], "XF86AudioRaiseVolume", sh(f"{SCRIPTS}/volume.sh inc"), desc="Volume up"),
    Key([], "XF86AudioLowerVolume", sh(f"{SCRIPTS}/volume.sh dec"), desc="Volume down"),
    Key([], "XF86AudioMute", sh(f"{SCRIPTS}/volume.sh mute"), desc="Mute"),
    Key([], "XF86AudioMicMute", sh(f"{SCRIPTS}/mic-toggle-notify.sh"), desc="Mic mute"),
    Key([], "XF86MonBrightnessDown", sh(f"{SCRIPTS}/brightness.sh dec"), desc="Brightness down"),
    Key([], "XF86MonBrightnessUp", sh(f"{SCRIPTS}/brightness.sh inc"), desc="Brightness up"),
]

# Focus, move (Shift) and resize (Alt) with HJKL or the arrows
for direction, names in DIRECTIONS.items():
    for name in names:
        keys.extend(
            [
                Key([mod], name, focus_to(direction), desc=f"Focus {direction}"),
                Key([mod, shift], name, move_to(direction), desc=f"Move window {direction}"),
                Key([mod, alt], name, resize_to(direction), desc=f"Resize {direction}"),
            ]
        )

# Workspaces: Shift takes the window along, Alt sends it and stays
groups = [Group(str(i)) for i in range(1, 11)]
for group in groups:
    name, key = group.name, group.name[-1]
    keys.extend(
        [
            Key([mod], key, lazy.group[name].toscreen(), desc=f"Workspace {name}"),
            Key([mod, shift], key, lazy.window.togroup(name, switch_group=True), desc=f"Move window to {name}"),
            Key([mod, alt], key, lazy.window.togroup(name), desc=f"Send window to {name}"),
        ]
    )

layouts = [Dwindle()]

widget_defaults = dict(
    font="JetBrainsMono Nerd Font",
    fontsize=13,
    padding=5,
)

extension_defaults = widget_defaults.copy()

wl_input_rules = {
    "type:keyboard": InputConfig(
        kb_layout="us",
        kb_variant="colemak",
        kb_options="caps:backspace",
    ),
}

screens = [
    Screen(
        top=bar.Bar(
            [
                widget.GroupBox(highlight_method="line", this_current_screen_border="#ffffff", hide_unused=True),
                widget.WindowName(),
                widget.Systray(),
                widget.Battery(format="BAT {percent:2.0%} {char}"),
                widget.Clock(format="%Y-%m-%d %a %I:%M %p"),
            ],
            28,
            background="#000000",
        ),
    )
]

mouse = [
    Drag([mod], "Button1", lazy.window.set_position_floating(), start=lazy.window.get_position()),
    Drag([mod], "Button3", lazy.window.set_size_floating(), start=lazy.window.get_size()),
    Click([mod], "Button2", lazy.window.bring_to_front()),
]

dgroups_key_binder = None
dgroups_app_rules = []
follow_mouse_focus = True
bring_front_click = False
cursor_warp = False
floating_layout = layout.Floating(
    border_focus="#ffffff",
    border_normal="#666666",
    border_width=2,
    float_rules=[
        *layout.Floating.default_float_rules,
        Match(title="branchdialog"),
        Match(title="pinentry"),
        Match(wm_class="pavucontrol"),
        Match(wm_class="blueman-manager"),
    ],
)
auto_fullscreen = True
focus_on_window_activation = "smart"
reconfigure_screens = True
auto_minimize = True

# Required for some Java UI toolkits.
wmname = "LG3D"


@hook.subscribe.startup
def autostart() -> None:
    startup_commands = [
        # Session env to D-Bus activation / systemd --user (WAYLAND_DISPLAY or DISPLAY)
        "bash -c 'vars=\"WAYLAND_DISPLAY DISPLAY XAUTHORITY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE\"; if [ -d /run/systemd/system ]; then dbus-update-activation-environment --systemd $vars; else dbus-update-activation-environment $vars; fi'",
        "xsetroot -cursor_name left_ptr",
        "bash -lc 'command -v libinput-gestures >/dev/null && (pgrep -x libinput-gestures || libinput-gestures -d)'",
        "bash -lc '[ -x ~/.config/hypr/hyprland/scripts/SynoDrive.sh ] && ~/.config/hypr/hyprland/scripts/SynoDrive.sh'",
        "bash -lc 'command -v nm-applet >/dev/null && nm-applet'",
        "xdg-user-dirs-update",
        "bash -lc 'command -v picom >/dev/null && picom --experimental-backends'",
        "bash -lc 'if command -v swaync >/dev/null 2>&1; then pgrep -x swaync >/dev/null || swaync; elif command -v notification-daemon >/dev/null 2>&1; then pgrep -x notification-daemon >/dev/null || notification-daemon; elif command -v dunst >/dev/null 2>&1; then pgrep -x dunst >/dev/null || dunst; fi'",
        "bash ~/.scripts/Control-Scripts/battery-notify.sh",
        "bash ~/.scripts/Control-Scripts/workspace-notify.sh",
        "bash ~/.scripts/Control-Scripts/network-notify.sh",
        "bash ~/.scripts/Control-Scripts/crash-notify.sh",
        "bash ~/.scripts/Control-Scripts/bluetooth-notify.sh",
        "bash -lc 'sleep 20 && ~/.scripts/Control-Scripts/update-notify.sh'",
        "gnome-keyring-daemon --start --components=secrets",
        "bash -lc 'for p in /usr/lib/polkit-kde-authentication-agent-1 /usr/lib/x86_64-linux-gnu/libexec/polkit-kde-authentication-agent-1 /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 /usr/libexec/polkit-gnome-authentication-agent-1 /usr/lib/policykit-1-gnome/polkit-gnome-authentication-agent-1; do [ -x \"$p\" ] && exec \"$p\"; done'",
        "bash -lc 'pgrep -x pipewire >/dev/null || (command -v pipewire >/dev/null && pipewire >/dev/null 2>&1 &)'",
        "bash -lc 'pgrep -x wireplumber >/dev/null || (command -v wireplumber >/dev/null && wireplumber >/dev/null 2>&1 &)'",
        "bash -lc 'pgrep -x pipewire-pulse >/dev/null || (command -v pipewire-pulse >/dev/null && pipewire-pulse >/dev/null 2>&1 &)'",
        "bash -lc 'command -v easyeffects >/dev/null && easyeffects --gapplication-service'",
        "bash ~/.scripts/Control-Scripts/wm-clipboard-daemon.sh",
        "bash -lc 'systemctl --user list-unit-files 2>/dev/null | grep -q \"^docker-desktop.service\" && systemctl --user start docker-desktop'",
    ]

    if qtile.core.name == "x11":
        startup_commands.insert(
            0,
            # A tap on Super alone opens the launcher
            "python3 ~/.scripts/Control-Scripts/super-tap.py",
        )
        startup_commands.insert(
            0,
            "bash -lc 'if xinput list | grep -q \"Goodix Capacitive TouchScreen\"; then command -v xrandr >/dev/null && for out in DSI-1 eDP-1 eDP-2; do if xrandr --query | grep -q \"^${out} connected\"; then xrandr --output \"${out}\" --rotate right; xinput set-prop \"Goodix Capacitive TouchScreen\" \"Coordinate Transformation Matrix\" 0 1 0 -1 0 1 0 0 1 2>/dev/null; break; fi; done; fi'",
        )
        startup_commands.insert(0, "setxkbmap -layout us -variant colemak -option caps:backspace")
        startup_commands.insert(0, "bash -lc 'command -v feh >/dev/null && ([ -d ~/Pictures/backgrounds ] && feh --bg-fill ~/Pictures/backgrounds/$(ls ~/Pictures/backgrounds | shuf -n1) 2>/dev/null || true)'")
    elif qtile.core.name == "wayland":
        startup_commands.insert(
            0,
            "bash -lc 'if command -v wlr-randr >/dev/null; then for _ in 1 2 3; do for out in DSI-1 eDP-1 eDP-2; do wlr-randr --output \"${out}\" --transform 90 >/dev/null 2>&1 && { xinput set-prop \"Goodix Capacitive TouchScreen\" \"Coordinate Transformation Matrix\" 0 1 0 -1 0 1 0 0 1 2>/dev/null; exit 0; }; done; sleep 1; done; fi'",
        )

    for cmd in startup_commands:
        subprocess.Popen(["bash", "-lc", cmd], env=os.environ.copy())
