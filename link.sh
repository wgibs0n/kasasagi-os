#!/usr/bin/env bash
# Symlinks the contents of home/ into $HOME (and, with --etc, etc/ into /etc),
# so the repo is the single source of truth.
#
#   ./link.sh             link everything under home/
#   ./link.sh --etc       also link etc/ (uses sudo)
#   ./link.sh --dry-run   show what would happen, change nothing
#   ./link.sh --unlink    remove the links this script created
#
# Real files already at a target are moved to <target>.bak-<timestamp>.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
DRY=0 UNLINK=0 ETC=0

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY=1 ;;
    --unlink) UNLINK=1 ;;
    --etc) ETC=1 ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 1 ;;
  esac
done

# Directories we descend into and link entry by entry, because other things
# live alongside ours (caches, other apps' configs, hardware-configuration.nix).
HOME_CONTAINERS=(.config .config/systemd .config/systemd/user .local .local/bin .local/share .local/share/dbus-1 .local/share/dbus-1/services)
ETC_CONTAINERS=(nixos)

is_container() {
  local rel="$1"; shift
  local c
  for c in "$@"; do [ "$c" = "$rel" ] && return 0; done
  return 1
}

run() {
  if [ "$DRY" = 1 ]; then echo "  [dry] $*"; else "$@"; fi
}

# link_one <source> <target> <sudo-prefix or empty>
link_one() {
  local src="$1" dst="$2" sudo="$3"

  if [ "$UNLINK" = 1 ]; then
    if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
      echo "unlink  $dst"
      run $sudo rm "$dst"
    fi
    return
  fi

  if [ -L "$dst" ]; then
    if [ "$(readlink "$dst")" = "$src" ]; then
      echo "ok      $dst"
      return
    fi
    echo "relink  $dst (was -> $(readlink "$dst"))"
    run $sudo rm "$dst"
  elif [ -e "$dst" ]; then
    echo "backup  $dst -> $dst.bak-$STAMP"
    run $sudo mv "$dst" "$dst.bak-$STAMP"
  fi

  echo "link    $dst -> $src"
  run $sudo mkdir -p "$(dirname "$dst")"
  run $sudo ln -s "$src" "$dst"
}

# walk <source root> <target root> <sudo> <container...>
walk() {
  local root="$1" target="$2" sudo="$3"; shift 3
  local -a containers=("$@")
  local dir="$root"

  walk_dir() {
    local srcdir="$1" rel="$2" entry name childrel
    for entry in "$srcdir"/* "$srcdir"/.[!.]*; do
      [ -e "$entry" ] || [ -L "$entry" ] || continue
      name="$(basename "$entry")"
      childrel="${rel:+$rel/}$name"
      if [ -d "$entry" ] && is_container "$childrel" "${containers[@]}"; then
        walk_dir "$entry" "$childrel"
      else
        link_one "$entry" "$target/$childrel" "$sudo"
      fi
    done
  }

  walk_dir "$dir" ""
}

[ "$DRY" = 1 ] && echo "dry run, nothing will be changed"

walk "$REPO/home" "$HOME" "" "${HOME_CONTAINERS[@]}"

if [ "$ETC" = 1 ]; then
  walk "$REPO/etc" /etc "sudo" "${ETC_CONTAINERS[@]}"
fi
