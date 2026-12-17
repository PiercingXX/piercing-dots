# ~/.bash_profile (PiercingXX, FreeBSD)
# A login bash (console, SSH) reads this file and never ~/.bashrc, and FreeBSD
# ships no ~/.bash_profile, so the aliases (xx, ff ...) and fastfetch were missing.
# Load the POSIX login settings first, then the interactive bash setup.
[ -r "$HOME/.profile" ] && . "$HOME/.profile"
case $- in *i*) [ -r "$HOME/.bashrc" ] && . "$HOME/.bashrc" ;; esac
