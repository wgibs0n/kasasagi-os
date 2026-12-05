#!/bin/sh
# Cogitator colour mode for everything outside Quickshell: `cogitator.sh on|off`. Run by BlackIce.qml.
# Hyprland's borders are repainted live, running kitties recoloured over their sockets (new ones include
# ~/.cache/kitty-cogitator.conf), tmux and herdr switched (tmux-theme.sh, herdr-theme.sh). Off goes back to covert's
# colours while covert is on, else Replika's (the border colours mirror hyprland.lua).
kdir="$HOME/.config/kitty"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/kitty-cogitator.conf"
covert_on() { [ "$(cat "${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/covert" 2>/dev/null)" = on ]; }

paint() { # focused border, inactive border
    hyprctl eval "hl.config({ general = { col = { active_border = \"rgb(${1#\#})\", inactive_border = \"rgb(${2#\#})\" } } })" >/dev/null
}

case "$1" in
on)
    paint '#c8452c' '#1a3320'
    mkdir -p "${cache%/*}"
    cp "$kdir/cogitator.conf" "$cache"
    conf="$kdir/cogitator.conf"
    mode=cogitator
    ;;
off)
    # covert.sh (run by Covert.qml) paints covert's borders
    covert_on || paint '#D41900' '#2a2a2a'
    : > "$cache"
    if covert_on; then conf="$kdir/covert.conf" mode=covert; else conf="$kdir/replika.conf" mode=replika; fi
    ;;
*) echo "usage: $0 on|off" >&2; exit 2 ;;
esac

"$HOME/.config/hypr/tmux-theme.sh" "$mode"
"$HOME/.config/hypr/herdr-theme.sh" "$mode"

for sock in /tmp/kitty-*; do
    [ -S "$sock" ] && kitty @ --to "unix:$sock" set-colors --all --configured "$conf" 2>/dev/null
done
exit 0
