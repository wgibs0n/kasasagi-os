#!/bin/sh
# Writes herdr's config.toml from herdr/base.toml plus herdr/<mode>.toml and has a running herdr server reload it:
# `herdr-theme.sh [replika|bartmoss|cogitator|covert]`; with no mode, the one in force. herdr can't include files, so its
# config.toml is a real file (not linked): edit hypr/herdr/ and rerun this (blackice.sh and covert.sh run it on every
# mode change, the Home Manager activation on every switch).
dir="$(dirname "$(readlink -f "$0")")/herdr"
mode="$1"
if [ -z "$mode" ]; then
    if [ "$(cat "${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/covert" 2>/dev/null)" = on ]; then mode=covert
    elif [ -s "${XDG_CACHE_HOME:-$HOME/.cache}/kitty-blackice.conf" ]; then mode=bartmoss
    elif [ -s "${XDG_CACHE_HOME:-$HOME/.cache}/kitty-cogitator.conf" ]; then mode=cogitator
    else mode=replika; fi
fi
[ -f "$dir/base.toml" ] && [ -f "$dir/$mode.toml" ] || exit 1
hdir="${XDG_CONFIG_HOME:-$HOME/.config}/herdr"
mkdir -p "$hdir"
tmp="$hdir/.config.toml.$$"
{
    printf '# Written by ~/.config/hypr/herdr-theme.sh (%s): edit hypr/herdr/ in the dotfiles, not this file.\n\n' "$mode"
    cat "$dir/base.toml"
    echo
    cat "$dir/$mode.toml"
} > "$tmp" && mv -f "$tmp" "$hdir/config.toml" || { rm -f "$tmp"; exit 1; }
# only when a server is up (herdr is self-installed in ~/.local/bin, which Quickshell's PATH may lack)
herdr="$(command -v herdr || echo "$HOME/.local/bin/herdr")"
[ -S "$hdir/herdr.sock" ] && [ -x "$herdr" ] && "$herdr" server reload-config >/dev/null 2>&1
exit 0
