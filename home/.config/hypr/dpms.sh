#!/bin/sh
# dpms.sh enable|disable: screens on / off (used by hypridle.conf). niri turns them back on by itself at the next
# key press or pointer move.
[ "$1" = disable ] && exec niri msg action power-off-monitors
exec niri msg action power-on-monitors
