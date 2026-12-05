# The devops shell's zsh (ops enter starts zsh with ZDOTDIR here): your own setup first, then the OPS env tag and tmux
# kept inside the environment.
ZDOTDIR=$HOME
[[ -r ~/.zshrc ]] && source ~/.zshrc

# the environment in the prompt's tag slot (where SSH shows), in the same style
_ops_tag() {
  [[ $_ssh_tag == *"OPS "* ]] || _ssh_tag+="%K{#0B5D3B}%F{#ffffff}%B OPS ${(U)OPS_ENV} %b%f%k "
}
precmd_functions+=(_ops_tag)

# tmux: nix develop leaves $SHELL pointing at its own bash, which tmux would start its panes in; zsh instead. And the
# environment's own tmux server (-L ops-<env>): its panes start from this shell's environment (the tools, the
# credentials, the tag), and a tmux started outside never ends up on it
export SHELL=${commands[zsh]:-$SHELL}
tmux() { command tmux -L "ops-${OPS_ENV:-default}" "$@" }

# zsh started from here (a tmux pane, a nested shell) comes back through this file too, so it's in the environment
export ZDOTDIR=${${(%):-%x}:A:h}
