#!/bin/sh
# Super+E: the focused window's next height preset (niri/config.kdl). niri's own full step pins the height, which leaves
# any other window in the column a 1 px sliver, so the step after two thirds is made here instead: a stacked window
# moves out to a column of its own, a lone or tabbed one goes back to filling the column. Floating windows use the presets.
screen=$(niri msg --json focused-output | jq '.logical.height')
step=$(niri msg --json windows | jq -r --argjson screen "$screen" '
    (first(.[] | select(.is_focused)) // empty) as $w
    | select($w.layout.pos_in_scrolling_layout != null)
    | $w.layout.tile_size[1] as $h
    | ([.[] | select(.workspace_id == $w.workspace_id
        and .layout.pos_in_scrolling_layout[0]? == $w.layout.pos_in_scrolling_layout[0]) | .layout.tile_size[1]]) as $col
    # tabs overlap: at two thirds each, their heights add up to more than the screen
    | if ($col | length) > 1 and ($col | add) <= $screen and $h / ($col | add) > 0.65 then "out"
      elif $h > $screen * 0.58 and $h < $screen * 0.9 and (($col | length) == 1 or ($col | add) > $screen) then "fill"
      else empty end')
case $step in
out) exec niri msg action consume-or-expel-window-right ;;
fill) exec niri msg action reset-window-height ;;
esac
exec niri msg action switch-preset-window-height
