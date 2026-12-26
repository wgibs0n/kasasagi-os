#!/usr/bin/env bash
# Puts the rice's fonts and cursors where apps look for them, all inside the user's home.
#   share/assets.sh     prints each path it created, one per line (the installer keeps the list for uninstall)
# Anything already in place is left alone and not listed. Downloads are pinned and checked by sha256.
set -euo pipefail

data="${XDG_DATA_HOME:-$HOME/.local/share}"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/kasasagi"
tmp="$(mktemp -d)"
trap 'chmod -R u+w "$tmp" 2>/dev/null; rm -rf "$tmp"' EXIT

free() { [ ! -e "$1" ] && [ ! -L "$1" ]; }

# fetch <url> <sha256>: the file in the cache, downloaded once
fetch() {
  local f="$cache/${1##*/}"
  if ! echo "$2  $f" | sha256sum -c --status 2>/dev/null; then
    mkdir -p "$cache"
    curl -fsSL --retry 2 -o "$f.part" "$1"
    mv "$f.part" "$f"
    echo "$2  $f" | sha256sum -c --status || { rm -f "$f"; echo "assets: $1 doesn't match its checksum" >&2; exit 1; }
  fi
  printf %s "$f"
}

# take <dir> <dest>: a theme unpacked into tmp moves into place
take() {
  free "$2" || return 0
  mkdir -p "$(dirname "$2")"
  mv "$1" "$2"
  echo "$2"
}

# cursors: Bibata Modern Ice, and Original Ice for covert (GPL-3.0)
f="$(fetch https://github.com/ful1e5/Bibata_Cursor/releases/download/v2.0.7/Bibata-Modern-Ice.tar.xz \
  a68cae60c4dc706350e194ebc91c5fe48bc7bc9d59e119555834a2a7ee5078ef)"
tar -C "$tmp" -xJf "$f"
take "$tmp/Bibata-Modern-Ice" "$data/icons/Bibata-Modern-Ice"
f="$(fetch https://github.com/ful1e5/Bibata_Cursor/releases/download/v2.0.7/Bibata-Original-Ice.tar.xz \
  c96ec7515179cadcefa30f7aefd449830e4e0ab878ee13afbc96aa5906692916)"
tar -C "$tmp" -xJf "$f"
take "$tmp/Bibata-Original-Ice" "$data/icons/Bibata-Original-Ice"

# fonts not packaged on both distros, in one folder of their own
fonts="$data/fonts/kasasagi"
if free "$fonts"; then
  mkdir -p "$tmp/fonts" "$tmp/meslo" "$tmp/departure"
  f="$(fetch https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/Meslo.tar.xz \
    6b6624632dc6873dfb7681c3f818e7c01ab601ab707690b6440933bbe57e2b11)"
  tar -C "$tmp/meslo" -xJf "$f"
  cp "$tmp/meslo"/MesloLGSNerdFont*.ttf "$tmp/fonts/"
  for l in "$tmp/meslo"/LICENSE*; do [ -f "$l" ] && cp "$l" "$tmp/fonts/LICENSE-Meslo"; done
  f="$(fetch https://github.com/rektdeckard/departure-mono/releases/download/v1.500/DepartureMono-1.500.zip \
    bf3e48059aeef4617ec585bdea81dcc3491c576b3e7a472f52faf40e09ee5c3a)"
  python3 -c 'import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' "$f" "$tmp/departure"
  find "$tmp/departure" -name '*.otf' -exec cp {} "$tmp/fonts/" \;
  find "$tmp/departure" -name 'LICENSE*' -exec cp {} "$tmp/fonts/LICENSE-DepartureMono" \;
  # unscii (public domain) is served over plain http only: the checksum is what vouches for it
  cp "$(fetch http://viznut.fi/unscii/unscii-16.otf 5fdad32e8532afbb498291197ecabf30fbe4348472495f77fff03543ce84362a)" "$tmp/fonts/"
  cp "$(fetch http://viznut.fi/unscii/unscii-8.otf edb173cc88866fccc55419255b28cc5b4651a4336468086d4210656797634ac8)" "$tmp/fonts/"
  take "$tmp/fonts" "$fonts"
  command -v fc-cache >/dev/null && fc-cache -f "$fonts" >/dev/null 2>&1 || true
fi
