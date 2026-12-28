#!/bin/sh
# Writes herdr's config.toml from herdr/base.toml plus herdr/replika.toml and has a running herdr server reload it.
# herdr can't include files, so its config.toml is a real file (not linked): edit kasasagi/herdr/ and rerun this (the Home
# Manager activation runs it on every switch).
dir="$(dirname "$(readlink -f "$0")")/herdr"
[ -f "$dir/base.toml" ] && [ -f "$dir/replika.toml" ] || exit 1
hdir="${XDG_CONFIG_HOME:-$HOME/.config}/herdr"
mkdir -p "$hdir"
tmp="$hdir/.config.toml.$$"
{
    printf '# Written by ~/.config/kasasagi/herdr-theme.sh: edit kasasagi/herdr/ in the dotfiles, not this file.\n\n'
    cat "$dir/base.toml"
    echo
    cat "$dir/replika.toml"
} > "$tmp" && mv -f "$tmp" "$hdir/config.toml" || { rm -f "$tmp"; exit 1; }
# only when a server is up (herdr is self-installed in ~/.local/bin, which Quickshell's PATH may lack)
herdr="$(command -v herdr || echo "$HOME/.local/bin/herdr")"
[ -S "$hdir/herdr.sock" ] && [ -x "$herdr" ] && "$herdr" server reload-config >/dev/null 2>&1
exit 0
