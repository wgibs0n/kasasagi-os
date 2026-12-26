#!/usr/bin/env bash
# Photograph the bar's panels for the key map's PANELS page (CheatSheet.qml): each one opened through its IPC toggle
# and cropped to the panel alone. Most panels sit on a full-screen surface, so the crop is found by difference: the
# focused output shot with the panel closed and open, compared below the bar. Run it in Replika on an empty
# workspace (a still backdrop keeps the difference to the panel), with the panels showing what you'd like in the
# manual (radio on, Wi-Fi up, ...).
#   tools/panel-shots.sh            five bar panels, unattended (not the network one, see below)
#   tools/panel-shots.sh network    only the panels named (signal mixer network bluetooth battery calendar)
#   tools/panel-shots.sh --pick     also the switcher and the display organizer: draw a box round each with slurp
set -euo pipefail

out="$(cd "$(dirname "$0")/.." && pwd)/manual"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$out"

mon="$(hyprctl monitors -j | jq -c '.[] | select(.focused)')"
output="$(jq -r .name <<<"$mon")"
scale="$(jq -r .scale <<<"$mon")"
# the bar (Theme.barHeight, 40 logical px) changes when a panel opens (its tab lights): left out of the comparison
bar="$(awk -v s="$scale" 'BEGIN { printf "%d", 40 * s + 0.5 }')"

shoot() { # ipc target, file
    grim -o "$output" "$tmp/closed.png"
    qs ipc call "$1" toggle >/dev/null
    sleep 0.9
    grim -o "$output" "$tmp/open.png"
    qs ipc call "$1" toggle >/dev/null
    # the backdrop isn't quite still (mist, lights), so take the largest connected change: the panel and its frame
    box="$(magick "$tmp/open.png" "$tmp/closed.png" -compose difference -composite -colorspace gray \
        -fill black -draw "rectangle 0,0 100000,$bar" -threshold 8% \
        -define connected-components:verbose=true -define connected-components:area-threshold=500 \
        -connected-components 8 null: 2>/dev/null |
        awk '$NF ~ /^graya?\(255|white/ { split($2, g, /[x+]/); a = g[1] * g[2]; if (a > best) { best = a; box = $2 } }
             END { print box }')"
    case "$box" in
        0x0* | "") echo "skip $2: the panel did not open" >&2 ;;
        *)
            magick "$tmp/open.png" -crop "$box" +repage "$out/$2.png"
            echo "$out/$2.png  ($box)"
            ;;
    esac
    sleep 0.5
}

if [ $# -gt 0 ] && [ "$1" != "--pick" ]; then
    # only the panels named: signal mixer network bluetooth battery calendar
    for name in "$@"; do
        case "$name" in
            signal) shoot media signal ;;
            mixer) shoot audio mixer ;;
            network | bluetooth | battery | calendar) shoot "$name" "$name" ;;
            *) echo "no panel called $name" >&2 ;;
        esac
    done
    exit 0
fi

shoot media signal
shoot audio mixer
# the network panel lists Wi-Fi, VPN and tunnel names: shot on its own (`tools/panel-shots.sh network`), checked first
shoot bluetooth bluetooth
shoot battery battery
shoot calendar calendar

if [ "${1:-}" = "--pick" ]; then
    for p in "switcher:Super+Tab" "displays:Super+Shift+D"; do
        name="${p%%:*}"
        echo "Open the ${name} (${p#*:}), then draw a box round it."
        g="$(slurp)" && grim -g "$g" "$out/$name.png" && echo "$out/$name.png  ($g)"
    done
fi
