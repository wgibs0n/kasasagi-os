#!/usr/bin/env bash
# Clones or updates the zsh and tmux plugins (into ZSH_PLUGIN_DIR / TMUX_PLUGIN_DIR, default ~/.zsh, ~/.tmux/plugins).
set -euo pipefail

ZSH_DIR="${ZSH_PLUGIN_DIR:-$HOME/.zsh}"
TMUX_DIR="${TMUX_PLUGIN_DIR:-$HOME/.tmux/plugins}"
PLUGINS=(
  "https://github.com/Aloxaf/fzf-tab $ZSH_DIR/fzf-tab"
  "https://github.com/zsh-users/zsh-autosuggestions $ZSH_DIR/zsh-autosuggestions"
  "https://github.com/zsh-users/zsh-syntax-highlighting $ZSH_DIR/zsh-syntax-highlighting"
  "https://github.com/tmux-plugins/tpm $TMUX_DIR/tpm"
  "https://github.com/tmux-plugins/tmux-resurrect $TMUX_DIR/tmux-resurrect"
  "https://github.com/tmux-plugins/tmux-continuum $TMUX_DIR/tmux-continuum"
)

for entry in "${PLUGINS[@]}"; do
  read -r url dest <<<"$entry"
  if [ -d "$dest/.git" ]; then
    echo "update  $dest"
    git -C "$dest" pull --ff-only --quiet
  else
    echo "clone   $url -> $dest"
    mkdir -p "$(dirname "$dest")"
    git clone --depth 1 --quiet "$url" "$dest"
  fi
done
