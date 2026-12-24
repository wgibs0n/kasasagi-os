#!/usr/bin/env bash
# Photograph the bar's panels for the key map's PANELS page (CheatSheet.qml): each one opened through its IPC toggle,
# shot with grim at the output's full resolution, then closed. Run it in Replika, from a terminal on the monitor you
# want the shots from, with the panels showing what you'd like in the manual (radio on, Wi-Fi up, ...).
#   tools/panel-shots.sh            the six bar panels, unattended
#   tools/panel-shots.sh --pick     also the switcher and the display organizer: draw a box round each with slurp
set -euo pipefail

out="$(cd "$(dirname "$0")/.." && pwd)/manual"
mkdir -p "$out"

# the open panel's rectangle (logical coordinates, as grim takes them)
geom() {
    hyprctl layers -j | jq -r 'first(.[] | .levels[] | .[] | select(.namespace == "qs-panel") | "\(.x),\(.y) \(.w)x\(.h)") // empty'
}

shoot() { # target file
    qs ipc call "$1" toggle >/dev/null
    sleep 0.9
    g="$(geom)"
    if [ -z "$g" ]; then
        echo "skip $2: the panel did not open" >&2
    else
        grim -g "$g" "$out/$2.png"
        echo "$out/$2.png  ($g)"
    fi
    qs ipc call "$1" toggle >/dev/null
    sleep 0.5
}

shoot media signal
shoot audio mixer
shoot network network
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
