#!/bin/sh
# xdg-desktop-portal-termfilechooser wrapper: yazi as the Open/Save dialog, in the mode's theme (hypr/yazi.sh).
# Arguments (xdg-desktop-portal-termfilechooser(5)): multiple directory save path out debug, then TERMCMD's words.
multiple="$1"
directory="$2"
save="$3"
path="$4"
out="$5"
debug="$6"
shift 6

[ "$debug" = 1 ] && set -x

yazi="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/yazi.sh"

if [ "$directory" = 1 ]; then
    # a folder: picked with Enter, or by quitting (q) inside it
    "$@" "$yazi" --chooser-file="$out" --cwd-file="$out.1" "$path"
    if [ ! -s "$out" ] && [ -s "$out.1" ]; then
        cat "$out.1" > "$out"
    fi
    rm -f "$out.1"
else
    # one file, several (multiple) or where to save (save): whatever is picked with Enter
    "$@" "$yazi" --chooser-file="$out" "$path"
fi
