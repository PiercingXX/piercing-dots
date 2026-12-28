-- If LuaRocks is installed, make sure that packages installed through it are
-- found (e.g. lgi). If LuaRocks is not installed, do nothing.
pcall(require, "luarocks.loader")

-- Standard awesome library
local gears = require("gears")
local awful = require("awful")
require("awful.autofocus")
-- Widget and layout library
local wibox = require("wibox")
-- Theme handling library
local beautiful = require("beautiful")
-- Notification library
local naughty = require("naughty")
local menubar = require("menubar")
-- Tiling like Hyprland
local dwindle = require("dwindle")

-- {{{ Error handling
-- Check if awesome encountered an error during startup and fell back to
-- another config (This code will only ever execute for the fallback config)
if awesome.startup_errors then
    naughty.notify({ preset = naughty.config.presets.critical,
                     title = "Oops, there were errors during startup!",
                     text = awesome.startup_errors })
end

-- Handle runtime errors after startup
do
    local in_error = false
    awesome.connect_signal("debug::error", function (err)
        -- Make sure we don't go into an endless error loop
        if in_error then return end
        in_error = true

        naughty.notify({ preset = naughty.config.presets.critical,
                         title = "Oops, an error happened!",
                         text = tostring(err) })
        in_error = false
    end)
end
    -- }}}

    -- {{{ Variable definitions
    -- Themes define colours, icons, font and wallpapers.
    beautiful.init(gears.filesystem.get_configuration_dir() .. "theme.lua")

    -- Use correct status icon size
    awesome.set_preferred_icon_size(32)

    -- Enable gaps
    beautiful.useless_gap = 8
    beautiful.gap_single_client = true

    -- Fix window snapping
    awful.mouse.snap.edge_enabled = false

    -- This is used later as the default terminal and editor to run.
    terminal = "kitty"
    editor = os.getenv("EDITOR") or "nvim"
    editor_cmd = terminal .. " -e " .. editor

    -- Default modkey.
    -- Usually, Mod4 is the key with a logo between Control and Alt.
    -- If you do not like this or do not have such a key,
    -- I suggest you to remap Mod4 to another key using xmodmap or other tools.
    -- However, you can use another modifier like Mod1, but it may interact with others.
    modkey = "Mod4"

    -- Table of layouts to cover with awful.layout.inc, order matters.
    awful.layout.layouts = {
      dwindle,
      awful.layout.suit.tile,
      awful.layout.suit.max,
    }
-- }}}

mylauncher = awful.widget.launcher({ image = beautiful.awesome_icon,
                                     menu = mymainmenu })

-- Menubar configuration
menubar.utils.terminal = terminal -- Set the terminal for applications that require it
-- }}}

-- Keyboard map indicator and switcher
mykeyboardlayout = awful.widget.keyboardlayout()

-- {{{ Wibar
-- Create a textclock widget
mytextclock = wibox.widget.textclock("%H:%M  %a %b %d")

-- Create a wibox for each screen and add it
local taglist_buttons = gears.table.join(
                    awful.button({ }, 1, function(t) t:view_only() end),
                    awful.button({ modkey }, 1, function(t)
                                              if client.focus then
                                                  client.focus:move_to_tag(t)
                                              end
                                          end),
                    awful.button({ }, 3, awful.tag.viewtoggle),
                    awful.button({ modkey }, 3, function(t)
                                              if client.focus then
                                                  client.focus:toggle_tag(t)
                                              end
                                          end),
                    awful.button({ }, 4, function(t) awful.tag.viewnext(t.screen) end),
                    awful.button({ }, 5, function(t) awful.tag.viewprev(t.screen) end)
                )

local tasklist_buttons = gears.table.join(
                     awful.button({ }, 1, function (c)
                                              if c == client.focus then
                                                  c.minimized = true
                                              else
                                                  c:emit_signal(
                                                      "request::activate",
                                                      "tasklist",
                                                      {raise = true}
                                                  )
                                              end
                                          end),
                     awful.button({ }, 3, function()
                                              awful.menu.client_list({ theme = { width = 250 } })
                                          end),
                     awful.button({ }, 4, function ()
                                              awful.client.focus.byidx(1)
                                          end),
                     awful.button({ }, 5, function ()
                                              awful.client.focus.byidx(-1)
                                          end))

local function set_wallpaper(s)
    -- Wallpaper
    if beautiful.wallpaper then
        local wallpaper = beautiful.wallpaper
        -- If wallpaper is a function, call it with the screen
        if type(wallpaper) == "function" then
            wallpaper = wallpaper(s)
        end
        gears.wallpaper.maximized(wallpaper, s, true)
    end
end

for s in screen do
  awful.tag({ "1", "2", "3", "4", "5", "6", "7", "8", "9", "10" }, s, awful.layout.layouts[1])
end

-- Re-set wallpaper when a screen's geometry changes (e.g. different resolution)
screen.connect_signal("property::geometry", set_wallpaper)
awful.screen.connect_for_each_screen(function(s)
    -- Wallpaper
    set_wallpaper(s)

    -- Each screen has its own tag table.

    -- Create a promptbox for each screen
    s.mypromptbox = awful.widget.prompt()
    -- Create an imagebox widget which will contain an icon indicating which layout we're using.
    -- We need one layoutbox per screen.
    s.mylayoutbox = awful.widget.layoutbox(s)
    s.mylayoutbox:buttons(gears.table.join(
                           awful.button({ }, 1, function () awful.layout.inc( 1) end),
                           awful.button({ }, 3, function () awful.layout.inc(-1) end),
                           awful.button({ }, 4, function () awful.layout.inc( 1) end),
                           awful.button({ }, 5, function () awful.layout.inc(-1) end)))
    -- Create a taglist widget
    s.mytaglist = awful.widget.taglist {
        screen  = s,
        filter  = awful.widget.taglist.filter.all,
        buttons = taglist_buttons
    }

    -- Create a tasklist widget
    s.mytasklist = awful.widget.tasklist {
        screen  = s,
        filter  = awful.widget.tasklist.filter.currenttags,
        buttons = tasklist_buttons
    }

    -- Create the wibox
    s.mywibox = awful.wibar({ position = "top", screen = s })

    -- Create systray
    s.systray = wibox.widget.systray()

    -- Add widgets to the wibox
    s.mywibox:setup {
      layout = wibox.layout.align.horizontal,
      { -- Left widgets
        layout = wibox.layout.fixed.horizontal,
        mylauncher,
        s.mytaglist,
        s.mytasklist,
        s.mypromptbox,
      },
      { -- Middle widget
        layout = wibox.layout.fixed.horizontal,
        mytextclock,
      },
      { -- Right widgets
        layout = wibox.layout.fixed.horizontal,
        mykeyboardlayout,
        s.systray,
        s.mylayoutbox,
      },
    }
end)
-- }}}

-- {{{ Mouse bindings
root.buttons(gears.table.join(
    awful.button({ }, 4, awful.tag.viewnext),
    awful.button({ }, 5, awful.tag.viewprev)
))
-- }}}

-- Keyboard map indicator and switcher (Colemak only)
mykeyboardlayout = awful.widget.keyboardlayout({
    layouts = {
        { layout = "us", variant = "colemak" }
    }
})
-- App and script keys are in sxhkd/sxhkdrc, shared with bspwm, herbstluftwm and
-- dwm. sxhkd reads the layout when it starts, so set that first and give
-- awesome a moment to let go of the keys in their old places.
awful.spawn.with_shell("setxkbmap -layout us -variant colemak -option caps:backspace; sleep 1; pkill -x sxhkd; exec sxhkd -c ~/.config/sxhkd/sxhkdrc")
-- A tap on Super opens the launcher
awful.spawn.with_shell("exec python3 ~/.scripts/Control-Scripts/super-tap.py")
awful.spawn.with_shell("bash ~/.scripts/Control-Scripts/wm-clipboard-daemon.sh")
awful.spawn.with_shell("pgrep -x pipewire >/dev/null 2>&1 || (command -v pipewire >/dev/null 2>&1 && pipewire >/dev/null 2>&1 &)")
awful.spawn.with_shell("pgrep -x wireplumber >/dev/null 2>&1 || (command -v wireplumber >/dev/null 2>&1 && wireplumber >/dev/null 2>&1 &)")
awful.spawn.with_shell("pgrep -x pipewire-pulse >/dev/null 2>&1 || (command -v pipewire-pulse >/dev/null 2>&1 && pipewire-pulse >/dev/null 2>&1 &)")
awful.spawn.with_shell("touchpad_dev=$(xinput list --name-only | grep -i touchpad | head -n1 || true); if [ -n \"$touchpad_dev\" ]; then xinput set-prop \"$touchpad_dev\" \"libinput Natural Scrolling Enabled\" 1 2>/dev/null || true; xinput set-prop \"$touchpad_dev\" \"libinput Tapping Enabled\" 1 2>/dev/null || true; xinput set-prop \"$touchpad_dev\" \"libinput Click Method Enabled\" 0 1 2>/dev/null || true; fi")
awful.spawn.once("command -v libinput-gestures >/dev/null && (pgrep -f 'libinput-gestures' || libinput-gestures)")

-- Status notification daemons (single-instance, safe across awesome restarts)
for _, daemon in ipairs({ "battery-notify.sh", "network-notify.sh", "crash-notify.sh", "bluetooth-notify.sh" }) do
  awful.spawn.with_shell("bash ~/.scripts/Control-Scripts/" .. daemon)
end

local function notify_workspace_change()
  awful.spawn.with_shell("bash ~/.config/awesome/scripts/workspace-notify-awesome.sh")
end


-- Window keys, same as Hyprland. App and script keys are in sxhkd/sxhkdrc.
local function key(mods, name, description, group, action)
  return awful.key(mods, name, action, { description = description, group = group })
end

globalkeys = gears.table.join(
    key({ modkey }, "x", "switch side by side / stacked", "layout", dwindle.togglesplit),
    key({ modkey, "Mod1" }, "c", "center a window that is alone on an ultrawide", "layout", dwindle.togglecenter),
    key({ modkey }, "r", "show or hide the top bar", "layout", function()
        for s in screen do s.mywibox.visible = not s.mywibox.visible end
    end),
    key({ modkey, "Shift" }, "r", "restart awesome", "awesome", awesome.restart),
    key({ modkey, "Shift" }, "c", "quit awesome", "awesome", function() awesome.quit() end)
)

-- Vim keys or arrows: focus, Shift moves the window, Alt moves its edge.
-- Focus and move go on to the next monitor.
for name, dir in pairs({ h = "left", j = "down", k = "up", l = "right",
                         Left = "left", Down = "down", Up = "up", Right = "right" }) do
    globalkeys = gears.table.join(globalkeys,
        key({ modkey }, name, "focus " .. dir, "window", function()
            awful.client.focus.global_bydirection(dir)
            if client.focus then client.focus:raise() end
        end),
        key({ modkey, "Shift" }, name, "move " .. dir, "window", function()
            local c = client.focus
            if not c then return end
            if c.floating then
                local step = { left = { -100, 0 }, right = { 100, 0 }, up = { 0, -100 }, down = { 0, 100 } }
                c:relative_move(step[dir][1], step[dir][2], 0, 0)
            else
                awful.client.swap.global_bydirection(dir)
            end
        end),
        key({ modkey, "Mod1" }, name, "resize " .. dir, "window", function() dwindle.resize(dir) end)
    )
end

clientkeys = gears.table.join(
    key({ modkey }, "q", "close", "window", function(c) c:kill() end),
    key({ modkey, "Shift" }, "q", "force quit", "window", function()
        awful.spawn.with_shell("bash ~/.scripts/Control-Scripts/wm-window.sh kill")
    end),
    key({ modkey }, "f", "float or tile", "window", awful.client.floating.toggle),
    key({ modkey, "Shift" }, "f", "fullscreen", "window", function(c)
        c.fullscreen = not c.fullscreen
        c:raise()
    end)
)

-- Workspaces: go there / Shift takes the window along / Alt sends it and stays.
-- Keycodes 10 to 19 are the number row, whatever the layout.
for i = 1, 10 do
    local code = "#" .. i + 9
    globalkeys = gears.table.join(globalkeys,
        key({ modkey }, code, "workspace " .. i, "workspace", function()
            local tag = awful.screen.focused().tags[i]
            if tag then
                tag:view_only()
                notify_workspace_change()
            end
        end),
        key({ modkey, "Shift" }, code, "take the window to " .. i, "workspace", function()
            local c = client.focus
            local tag = c and c.screen.tags[i]
            if tag then
                c:move_to_tag(tag)
                tag:view_only()
                c:emit_signal("request::activate", "key.move", { raise = true })
                notify_workspace_change()
            end
        end),
        key({ modkey, "Mod1" }, code, "send the window to " .. i, "workspace", function()
            local c = client.focus
            local tag = c and c.screen.tags[i]
            if tag then c:move_to_tag(tag) end
        end)
    )
end

-- Control floating windows with mouse
clientbuttons = gears.table.join(
    awful.button({ }, 1, function (c)
        c:emit_signal("request::activate", "mouse_click", {raise = true})
    end),
    awful.button({ modkey }, 1, function (c)
        c:emit_signal("request::activate", "mouse_click", {raise = true})
        awful.mouse.client.move(c)
    end),
    awful.button({ modkey }, 3, function (c)
        c:emit_signal("request::activate", "mouse_click", {raise = true})
        awful.mouse.client.resize(c)
    end)
)

-- Set keys
root.keys(globalkeys)
-- }}}

-- {{{ Rules
-- Rules to apply to new clients (through the "manage" signal).
awful.rules.rules = {
    -- All clients will match this rule.
    { rule = { },
      properties = { border_width = beautiful.border_width,
                     border_color = beautiful.border_normal,
                     focus = awful.client.focus.filter,
                     raise = true,
                     keys = clientkeys,
                     buttons = clientbuttons,
                     screen = awful.screen.preferred,
     }
    },
    -- Floating clients.
    { rule_any = {
        -- Note that the name property shown in xprop might be set slightly after creation of the client
        -- and the name shown there might not match defined rules here.
        class = {
          "VimWiki",
          "DotFile"
        },
        name = {
          "Event Tester",  -- xev.
        },
        role = {
          "AlarmWindow",  -- Thunderbird's calendar.
        }
      }, properties = { floating = true }},

    -- Remove titlebars to normal clients and dialogs
    { rule_any = {type = { "normal", "dialog" }
      }, properties = { titlebars_enabled = false }

    },

    { rule = { class = "Thunderbird" },
      properties = { screen = math.min(2, screen.count()), tag = "4" }
    },
    { rule = { class = "discord" },
      properties = { screen = math.min(2, screen.count()), tag = "3" }
    },
    { rule = { class = "mpv" },
      properties = { screen = 1, fullscreen = true }
    },
}
-- }}}

-- {{{ Signals
-- Signal function to execute when a new client appears.
client.connect_signal("manage", function (c)
    -- New windows go after the others
    if not awesome.startup then awful.client.setslave(c) end

    if awesome.startup
      and not c.size_hints.user_position
      and not c.size_hints.program_position then
        -- Prevent clients from being unreachable after screen count changes.
        awful.placement.no_offscreen(c)
    end
end)

-- Functions

-- Add a titlebar if titlebars_enabled is set to true in the rules.
client.connect_signal("request::titlebars", function(c)
    -- buttons for the titlebar
    local buttons = gears.table.join(
        awful.button({ }, 1, function()
            c:emit_signal("request::activate", "titlebar", {raise = true})
            awful.mouse.client.move(c)
        end),
        awful.button({ }, 3, function()
            c:emit_signal("request::activate", "titlebar", {raise = true})
            awful.mouse.client.resize(c)
        end)
    )

    awful.titlebar(c) : setup {
        { -- Left
            awful.titlebar.widget.iconwidget(c),
            buttons = buttons,
            layout  = wibox.layout.fixed.horizontal
        },
        { -- Middle
            { -- Title
                align  = "center",
                widget = awful.titlebar.widget.titlewidget(c)
            },
            buttons = buttons,
            layout  = wibox.layout.flex.horizontal
        },
        layout = wibox.layout.align.horizontal
    }
end)

-- Enable sloppy focus, so that focus follows mouse.
client.connect_signal("mouse::enter", function(c)
    c:emit_signal("request::activate", "mouse_enter", {raise = false})
end)

client.connect_signal("focus", function(c) c.border_color = beautiful.border_focus end)
client.connect_signal("unfocus", function(c) c.border_color = beautiful.border_normal end)
-- }}}
