#!/bin/sh
# Writes the viewers' configs in Replika's colours: ~/.config/zathura/zathurarc and ~/.config/imv/config, each from
# kasasagi/viewers/<base> plus Replika's part. Real files (not linked): edit kasasagi/viewers/ and rerun this (the Home Manager
# activation runs it on every switch). Windows already open keep their colours until reopened.
dir="$(dirname "$(readlink -f "$0")")/viewers"
conf="${XDG_CONFIG_HOME:-$HOME/.config}"
status=0

# write <target> <comment prefix> <files...>: the files joined, swapped in whole
write() {
    target="$1"; mark="$2"; shift 2
    for f; do [ -f "$f" ] || return 1; done
    mkdir -p "${target%/*}"
    tmp="${target%/*}/.${target##*/}.$$"
    {
        printf '%s Written by ~/.config/kasasagi/viewer-theme.sh: edit kasasagi/viewers/ in the dotfiles, not this file.\n\n' "$mark"
        for f; do cat "$f"; echo; done
    } > "$tmp" && mv -f "$tmp" "$target" || { rm -f "$tmp"; return 1; }
}

write "$conf/zathura/zathurarc" "#" "$dir/zathurarc" "$dir/replika.zathurarc" || status=1
write "$conf/imv/config" "#" "$dir/imv.conf" "$dir/replika.imv" || status=1
exit $status
