#!/bin/sh
# yazi in the mode's theme (the cache copy made by covert.sh). Used by Super+N and zsh's `yazi`.
cache="${XDG_CACHE_HOME:-$HOME/.cache}"
if [ -s "$cache/kitty-covert.conf" ] && [ -f "$cache/yazi-covert/theme.toml" ]; then
    export YAZI_CONFIG_HOME="$cache/yazi-covert"
fi
exec yazi "$@"
