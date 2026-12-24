#!/bin/sh
# Print this machine's name for the tmux status bar: its Tailscale name if it
# has one, else the hostname. A trailing distro is dropped
# (main-rig-archlinux -> main-rig).
name=$(timeout 2 tailscale status --json --peers=false 2>/dev/null |
    sed -n 's/.*"DNSName": *"\([^."]*\).*/\1/p' | head -n 1)
[ -n "$name" ] || name=$(uname -n | cut -d. -f1)
printf '%s\n' "$name" | sed -E 's/(.)-(archlinux|arch|debian|ubuntu|fedora|freebsd)$/\1/'
