#!/bin/sh
# Drop-down terminal: shows/hides the "scratchterm" window, starting it on first use.
# Hyprland: the window rules float it, centre it and park it on the special workspace.
# niri (no hidden workspaces): hiding parks it on this monitor's empty last workspace, which the bar leaves out while
# only the terminal is on it (Compositor.qml); showing brings it to the focused workspace.
# `scratch.sh park [window id]` (niri) parks any window the same way: Super+Shift+X, EINGRIFF's stash.
if [ -n "${NIRI_SOCKET:-}" ]; then
    last() { niri msg --json workspaces | jq -r '. as $all | [$all[] | select(.output == ([$all[] | select(.is_focused)][0].output))] | max_by(.idx) | .idx'; }
    if [ "${1:-}" = park ]; then
        if [ -n "${2:-}" ]; then
            exec niri msg action move-window-to-workspace --window-id "$2" --focus false "$(last)"
        fi
        exec niri msg action move-window-to-workspace --focus false "$(last)"
    fi
    win=$(niri msg --json windows | jq -r 'first(.[] | select(.app_id == "scratchterm")) | "\(.id) \(.is_focused)"')
    [ -z "$win" ] && exec "$(dirname "$0")/float.sh" scratchterm 90 45 kitty --class scratchterm
    id=${win% *}
    if [ "${win#* }" = true ]; then
        exec niri msg action move-window-to-workspace --window-id "$id" --focus false "$(last)"
    fi
    here=$(niri msg --json workspaces | jq -r 'first(.[] | select(.is_focused)) | .idx')
    niri msg action move-window-to-workspace --window-id "$id" --focus false "$here"
    exec niri msg action focus-window --id "$id"
fi
if hyprctl clients -j | jq -e 'any(.[]; .class == "scratchterm")' >/dev/null; then
    exec hyprctl dispatch 'hl.dsp.workspace.toggle_special("scratchterm")' >/dev/null
fi
exec kitty --class scratchterm
