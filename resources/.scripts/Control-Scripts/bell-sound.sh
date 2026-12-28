#!/usr/bin/env bash
# GitHub.com/PiercingXX
# The sound of kitty's bell (command_on_bell in kitty.conf): Claude Code is done
# or asks, or a program rang. Silent while do not disturb is on, and once a
# second at most. Another sound: replace ~/.config/kitty/bell.wav.

sound="${XDG_CONFIG_HOME:-$HOME/.config}/kitty/bell.wav"
[ -r "$sound" ] || exit 0

# Several terminals often finish together. The lock is held until a second
# after the sound, and a bell that finds it taken stays silent.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/kitty-bell-$UID.lock" || exit 0
flock -n 9 || exit 0

here="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
[ "$("$here/quick-toggle.sh" dnd get 2>/dev/null)" != true ] || exit 0

for player in pw-play paplay aplay; do
    command -v "$player" >/dev/null 2>&1 || continue
    "$player" "$sound" >/dev/null 2>&1 9>&- && break
done
sleep 1
