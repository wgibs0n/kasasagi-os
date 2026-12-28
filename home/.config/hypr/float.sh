#!/bin/sh
# float.sh <app id> <width %> <height %> <command...>: runs the command, then floats, sizes and centres its window once
# it appears. kitty sets its app id after its window opens, too late for config.kdl's window rules, so the drop-down
# terminal and the file picker go through here.
app=$1 w=$2 h=$3
shift 3
before=$(niri msg --json windows | jq -c --arg a "$app" '[.[] | select(.app_id == $a) | .id]')
(
    for _ in $(seq 60); do
        sleep 0.05
        id=$(niri msg --json windows | jq -r --arg a "$app" --argjson b "$before" \
            'first(.[] | select(.app_id == $a and (.id as $i | $b | index($i) | not))) | .id')
        if [ -n "$id" ]; then
            niri msg action move-window-to-floating --id "$id"
            niri msg action set-window-width --id "$id" "$w%"
            niri msg action set-window-height --id "$id" "$h%"
            niri msg action center-window --id "$id"
            break
        fi
    done
) &
exec "$@"
