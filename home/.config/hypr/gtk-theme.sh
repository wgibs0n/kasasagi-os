#!/bin/sh
# Writes the GTK accent for the mode: ~/.config/gtk-3.0/gtk.css and ~/.config/gtk-4.0/gtk.css from
# hypr/gtk/<mode>-gtk3.css / <mode>-gtk4.css (a mode without them gets an empty override, GTK's own blue), and
# GNOME's accent-color (the nearest named colour, for apps that only ask the settings). `gtk-theme.sh
# [replika|covert]`; with no mode, the one in force. Real files (not linked): edit hypr/gtk/ and rerun this (covert.sh
# runs it on every mode change, the Home Manager activation on every switch). Open apps keep their colours until
# restarted.
dir="$(dirname "$(readlink -f "$0")")/gtk"
mode="$1"
if [ -z "$mode" ]; then
    if [ "$(cat "${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/covert" 2>/dev/null)" = on ]; then mode=covert
    else mode=replika; fi
fi
conf="${XDG_CONFIG_HOME:-$HOME/.config}"
status=0

# write <target> <file>: the header plus the file (if the mode has one), swapped in whole
write() {
    target="$1"; src="$2"
    mkdir -p "${target%/*}"
    tmp="${target%/*}/.${target##*/}.$$"
    {
        printf '/* Written by ~/.config/hypr/gtk-theme.sh (%s): edit hypr/gtk/ in the dotfiles, not this file. */\n\n' "$mode"
        if [ -f "$src" ]; then cat "$src"; fi
    } > "$tmp" && mv -f "$tmp" "$target" || { rm -f "$tmp"; return 1; }
}

write "$conf/gtk-3.0/gtk.css" "$dir/$mode-gtk3.css" || status=1
write "$conf/gtk-4.0/gtk.css" "$dir/$mode-gtk4.css" || status=1

case "$mode" in
    replika) accent=orange ;;
    *) accent=blue ;;
esac
if command -v dconf >/dev/null 2>&1; then
    dconf write /org/gnome/desktop/interface/accent-color "'$accent'" || status=1
fi
exit $status
