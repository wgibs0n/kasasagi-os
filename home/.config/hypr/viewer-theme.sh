#!/bin/sh
# Writes the viewers' configs in the mode's colours: ~/.config/zathura/zathurarc and ~/.config/imv/config, each from
# hypr/viewers/<base> plus the mode's part. `viewer-theme.sh [replika|covert]`; with no mode, the one in force.
# Real files (not linked): edit hypr/viewers/ and rerun this (covert.sh runs it on every mode change, the Home Manager
# activation on every switch). Windows already open keep their colours until reopened.
dir="$(dirname "$(readlink -f "$0")")/viewers"
mode="$1"
if [ -z "$mode" ]; then
    if [ "$(cat "${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/covert" 2>/dev/null)" = on ]; then mode=covert
    else mode=replika; fi
fi
conf="${XDG_CONFIG_HOME:-$HOME/.config}"
status=0

# write <target> <comment prefix> <files...>: the files joined, swapped in whole
write() {
    target="$1"; mark="$2"; shift 2
    for f; do [ -f "$f" ] || return 1; done
    mkdir -p "${target%/*}"
    tmp="${target%/*}/.${target##*/}.$$"
    {
        printf '%s Written by ~/.config/hypr/viewer-theme.sh (%s): edit hypr/viewers/ in the dotfiles, not this file.\n\n' \
            "$mark" "$mode"
        for f; do cat "$f"; echo; done
    } > "$tmp" && mv -f "$tmp" "$target" || { rm -f "$tmp"; return 1; }
}

write "$conf/zathura/zathurarc" "#" "$dir/zathurarc" "$dir/$mode.zathurarc" || status=1
write "$conf/imv/config" "#" "$dir/imv.conf" "$dir/$mode.imv" || status=1
exit $status
