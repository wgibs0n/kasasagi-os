#!/bin/sh
# Applies a mode's look outside Quickshell: `covert.sh covert|replika`, run by Covert.qml on every mode change;
# `covert.sh hypr covert|replika` only redoes Hyprland's settings (after a Hyprland reload).
#   covert    Hyprland: 1 px grey focus border, shadows, narrow gaps, stronger blur, eased animations; kitty, the
#             cursor, yazi, tmux, herdr, helix, zathura and imv in covert's colours (GTK and Qt apps keep one look)
#   replika   back to hyprland.lua's values (mirrored below) and Replika's colours
# One `hyprctl eval` per setting (eval runs one expression).
ev() { hyprctl eval "$1" >/dev/null; }

# one run at a time: a quick double toggle (or a toggle and a reload's reapply) must not interleave, or the two runs
# write the same theme files at once
exec 7>"${XDG_RUNTIME_DIR:-/tmp}/kasasagi-covert.lock"
command -v flock >/dev/null && flock 7

# running kitties recoloured over their sockets (kitty.conf listen_on); new ones include the cache file
kdir="$HOME/.config/kitty"
kcache="${XDG_CACHE_HOME:-$HOME/.cache}/kitty-covert.conf"
kitties() { for sock in /tmp/kitty-*; do [ -S "$sock" ] && kitty @ --to "unix:$sock" "$@" 2>/dev/null; done; }

# Hyprland's live settings per mode; a Hyprland reload resets them to hyprland.lua's, so `covert.sh hypr <mode>`
# redoes only these (Covert.qml, after a reload)
hypr_covert() {
    ev 'hl.curve("covertEase", { type = "bezier", points = { { 0.22, 1 }, { 0.36, 1 } } })'
    ev 'hl.config({ general = { border_size = 1, gaps_in = 6, gaps_out = { top = 8, right = 7, bottom = 7, left = 7 }, col = { active_border = "rgba(d8dde1ff)", inactive_border = "rgba(00000000)" } } })'
    ev 'hl.config({ decoration = { rounding = 0, rounding_power = 2, dim_inactive = false, dim_strength = 0.15, shadow = { enabled = true, range = 12, render_power = 3, color = "rgba(00000078)", color_inactive = "rgba(00000078)" }, blur = { size = 10, passes = 4, vibrancy = 0.3, brightness = 0.85, noise = 0.012 } } })'
    ev 'hl.config({ group = { col = { border_active = "rgba(d8dde1ff)", border_inactive = "rgba(00000000)", border_locked_active = "rgba(d8432fff)", border_locked_inactive = "rgba(d8432f44)" } } })'
    ev 'hl.config({ group = { groupbar = { font_family = "Montserrat", font_size = 12, rounding = 0, gradient_rounding = 0, col = { active = "rgba(b9bfc4e6)", inactive = "rgba(11161acc)", locked_active = "rgba(d8432fe6)", locked_inactive = "rgba(2a1410cc)" }, text_color = "rgb(0a0d10)", text_color_inactive = "rgb(8a9298)" } } })'
    ev 'hl.animation({ leaf = "windowsIn", enabled = true, speed = 2.5, bezier = "covertEase", style = "popin 94%" })'
    ev 'hl.animation({ leaf = "windowsOut", enabled = true, speed = 2, bezier = "covertEase", style = "popin 94%" })'
    ev 'hl.animation({ leaf = "windowsMove", enabled = true, speed = 2.5, bezier = "covertEase" })'
    ev 'hl.animation({ leaf = "fade", enabled = true, speed = 2.5, bezier = "covertEase" })'
    ev 'hl.animation({ leaf = "border", enabled = true, speed = 3, bezier = "covertEase" })'
    ev 'hl.animation({ leaf = "borderangle", enabled = false })'
    ev 'hl.animation({ leaf = "layers", enabled = true, speed = 1.8, bezier = "covertEase", style = "popin 97%" })'
    ev 'hl.animation({ leaf = "workspaces", enabled = true, speed = 3, bezier = "covertEase", style = "slidefade 10%" })'
    # Bibata's sharp Original cut (apps with their own cursor keep theirs)
    hyprctl setcursor Bibata-Original-Ice 24 >/dev/null
}
hypr_replika() {
    ev 'hl.config({ general = { border_size = 2, gaps_in = 0, gaps_out = 0 } })'
    ev 'hl.config({ general = { col = { active_border = "rgb(F34320)", inactive_border = "rgb(2a2a2a)" } } })'
    ev 'hl.config({ decoration = { rounding = 0, rounding_power = 2, dim_inactive = false, dim_strength = 0.15, shadow = { enabled = false, range = 18, render_power = 3, color = "rgba(00000099)", color_inactive = "rgba(00000099)" }, blur = { size = 8, passes = 3, vibrancy = 0.1696, brightness = 0.9, noise = 0.02 } } })'
    ev 'hl.config({ group = { col = { border_active = "rgb(f0d22a)", border_inactive = "rgb(4d430d)", border_locked_active = "rgb(F34320)", border_locked_inactive = "rgb(4a1208)" } } })'
    ev 'hl.config({ group = { groupbar = { font_family = "monoMMM_5", font_size = 14, rounding = 0, gradient_rounding = 0, col = { active = "rgb(f0d22a)", inactive = "rgb(242424)", locked_active = "rgb(F34320)", locked_inactive = "rgb(2a1410)" }, text_color = "rgb(141414)", text_color_inactive = "rgb(8a8a86)" } } })'
    ev 'hl.animation({ leaf = "windowsIn", enabled = true, speed = 4, bezier = "out", style = "slide" })'
    ev 'hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.5, bezier = "snap", style = "popin 90%" })'
    ev 'hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, bezier = "out" })'
    ev 'hl.animation({ leaf = "fade", enabled = true, speed = 4, bezier = "snap" })'
    ev 'hl.animation({ leaf = "border", enabled = true, speed = 8, bezier = "out" })'
    ev 'hl.animation({ leaf = "borderangle", enabled = false })'
    ev 'hl.animation({ leaf = "layers", enabled = true, speed = 4, bezier = "out", style = "slide" })'
    ev 'hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "out", style = "slidefade 8%" })'
    hyprctl setcursor Bibata-Modern-Ice 24 >/dev/null   # hyprland.lua's cursor
}

case "$1" in
hypr)
    case "$2" in
    covert) hypr_covert ;;
    replika) hypr_replika ;;
    *) echo "usage: $0 hypr covert|replika" >&2; exit 2 ;;
    esac
    exit 0
    ;;
covert)
    hypr_covert
    { cat "$kdir/covert.conf"; echo "background_opacity 0.88"; } > "$kcache"
    kitties set-colors --all --configured "$kdir/covert.conf"
    kitties set-background-opacity --all 0.88
    # yazi reads its theme once and ~/.config/yazi is read-only: a recoloured theme.toml copy in the cache (zsh's
    # yazi function points YAZI_CONFIG_HOME at it), the rest linked
    ydir="$HOME/.config/yazi"
    ycache="${XDG_CACHE_HOME:-$HOME/.cache}/yazi-covert"
    if [ -f "$ydir/theme.toml" ]; then
        mkdir -p "$ycache"
        for f in "$ydir"/*; do
            [ "${f##*/}" = theme.toml ] || ln -sfn "$f" "$ycache/${f##*/}"
        done
        sed -e '/^hovered/s/#F34320/#e9eaea/; /^hovered/s/#ffffff/#0a0d10/' \
            -e '/marker_selected\|count_selected/s/#F34320/#e8b63a/g; /count_selected/s/#ffffff/#0a0d10/' \
            -e '/find_keyword/s/#ff2a0d/#e8b63a/' \
            -e '/border/s/#F34320/#3a4148/' \
            -e '/^cwd/s/#02b9ec/#e8b63a/' \
            -e '/perm_exec/s/#F34320/#4fd1a5/' \
            -e '/btn_yes/s/#F34320/#4fd1a5/; /btn_yes/s/#ffffff/#0a0d10/' \
            -e '/{audio,video}/s/#ffffff/#29b6d8/' \
            -e '/application\/{zip/s/#ff2a0d/#8a8478/' \
            -e '/is = "exec"/s/#ff2a0d/#4fd1a5/' \
            -e '/url = "\*\/"/s/#7e7f7c/#e8b63a/; /url = "\*", fg/s/#d8d8d0/#e6dcc6/' \
            -e '/progress_normal/s/#F34320/#9aa1a7/' \
            -e '/active\|normal_main/s/#F34320/#e9eaea/g; /active\|normal_main/s/#ffffff/#0a0d10/g' \
            -e 's/#F34320/#9aa1a7/g; s/#ff2a0d/#d8432f/g; s/#02b9ec/#29b6d8/g' \
            -e 's/#161616/#0b0e12/g; s/#101010/#11161a/g; s/#242424/#1a2026/g; s/#4a4a4a/#4a535b/g' \
            -e 's/#7e7f7c/#8a9298/g; s/#8a0f00/#8a2a1c/g; s/#d8d8d0/#e6e8ea/g' \
            "$ydir/theme.toml" > "$ycache/theme.toml"
        [ -f "$ydir/covert-icons.toml" ] && cat "$ydir/covert-icons.toml" >> "$ycache/theme.toml"
    fi
    ;;
replika)
    hypr_replika
    : > "$kcache"
    kitties set-background-opacity --all 1
    kitties set-colors --all --configured "$kdir/replika.conf"
    ;;
*) echo "usage: $0 covert|replika|hypr <mode>" >&2; exit 2 ;;
esac
# tmux, herdr, zathura, imv and the GTK accent in the mode's colours (tmux-theme.sh, herdr-theme.sh,
# viewer-theme.sh, gtk-theme.sh)
"$HOME/.config/hypr/tmux-theme.sh" "$1"
"$HOME/.config/hypr/herdr-theme.sh" "$1"
"$HOME/.config/hypr/viewer-theme.sh" "$1"
"$HOME/.config/hypr/gtk-theme.sh" "$1"
# helix: config.toml's theme "mode" inherits the mode's built-in theme (written here, gitignored); SIGUSR1 has running
# editors reload it
case "$1" in
covert) hxtheme=ayu_dark ;;
*)      hxtheme=ashen ;;
esac
mkdir -p "$HOME/.config/helix/themes"
printf 'inherits = "%s"\n' "$hxtheme" > "$HOME/.config/helix/themes/mode.toml"
pkill -USR1 -x .hx-wrapped 2>/dev/null
exit 0
