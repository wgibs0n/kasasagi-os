#!/bin/sh
# Writes Replika's GTK accent: ~/.config/gtk-3.0/gtk.css and ~/.config/gtk-4.0/gtk.css from kasasagi/gtk/replika-gtk3.css /
# replika-gtk4.css, and GNOME's accent-color (the nearest named colour, for apps that only ask the settings). Real files
# (not linked): edit kasasagi/gtk/ and rerun this (the Home Manager activation runs it on every switch). Open apps keep
# their colours until restarted.
dir="$(dirname "$(readlink -f "$0")")/gtk"
conf="${XDG_CONFIG_HOME:-$HOME/.config}"
status=0

# write <target> <file>: the header plus the file, swapped in whole
write() {
    target="$1"; src="$2"
    mkdir -p "${target%/*}"
    tmp="${target%/*}/.${target##*/}.$$"
    {
        printf '/* Written by ~/.config/kasasagi/gtk-theme.sh: edit kasasagi/gtk/ in the dotfiles, not this file. */\n\n'
        if [ -f "$src" ]; then cat "$src"; fi
    } > "$tmp" && mv -f "$tmp" "$target" || { rm -f "$tmp"; return 1; }
}

write "$conf/gtk-3.0/gtk.css" "$dir/replika-gtk3.css" || status=1
write "$conf/gtk-4.0/gtk.css" "$dir/replika-gtk4.css" || status=1

if command -v dconf >/dev/null 2>&1; then
    dconf write /org/gnome/desktop/interface/accent-color "'orange'" || status=1
fi
exit $status
