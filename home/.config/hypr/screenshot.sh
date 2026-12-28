#!/bin/sh
# Screenshots with grimblast (grim + slurp with Hyprland's window list) and satty to annotate. Works across monitors.
# Under niri: grim + slurp (a box, no window clicks, no frozen screen).
#   screenshot.sh area    drag a box or click a window: copy to clipboard + save   (Mod+Shift+S)
#   screenshot.sh edit    drag a box or click a window: open in satty to annotate  (Mod+Shift+A)
#   screenshot.sh output  whole focused monitor: copy + save                      (Print)
# The screen is frozen while picking. Files go to Screenshots in your pictures folder (XDG). Esc while selecting cancels.
f="${XDG_CONFIG_HOME:-$HOME/.config}/user-dirs.dirs"; [ -r "$f" ] && . "$f"
dir="${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"
mkdir -p "$dir"
file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"

# selection colors: dimmed screen, accent-colored outline
# the selection fades out (hyprland.lua): --wait lets it finish first or the capture catches it. The screen is
# frozen, so the wait changes nothing in the picture
export SLURP_ARGS="-d -b #00000077 -c #7f9cc0ff -s #7f9cc022 -w 2"

# grab <mode> <file>: grimblast under Hyprland; grim and slurp under niri
grab() {
    if [ -n "${NIRI_SOCKET:-}" ]; then
        case $1 in
            area) g=$(slurp $SLURP_ARGS) || return 1; grim -g "$g" "$2" ;;
            output) grim -o "$(niri msg --json focused-output | jq -r .name)" "$2" ;;
        esac
    elif [ "$1" = area ]; then
        grimblast --freeze --wait 0.5 save area "$2" >/dev/null
    else
        grimblast save output "$2" >/dev/null
    fi
}

case "${1:-area}" in
    area)
        grab area "$file" || exit 0
        wl-copy --type image/png < "$file"
        ;;
    edit)
        # grimblast's own `edit` opens satty under its frozen screen until a click; so grimblast only captures, then
        # satty opens
        tmp="${XDG_RUNTIME_DIR:-/tmp}/screenshot-edit.png"
        grab area "$tmp" || exit 0
        # empty XDG_DATA_DIRS: GTK otherwise loads every icon theme (~2 s before the window shows); satty's icons are built in
        XDG_DATA_DIRS=/nonexistent satty --filename "$tmp" --output-filename "$dir/%Y-%m-%d_%H-%M-%S.png"
        rm -f "$tmp"
        exit 0
        ;;
    output)
        grab output "$file" || exit 1
        wl-copy --type image/png < "$file"
        ;;
    *)
        echo "usage: $0 area|edit|output" >&2
        exit 2
        ;;
esac

notify-send -a Screenshot -i "$file" -t 2500 "Screenshot copied" "Saved to $(echo "$dir" | sed "s|^$HOME|~|")"
