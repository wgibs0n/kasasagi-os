# operator: a personal profile, the programs and services with the flakes they come from.
# A machine adds it as an input (its nixpkgs following kasasagi's) and operator.nixosModules.default to its modules;
# nobody else locks these.
#
# Turning it on (once per machine): uncomment the operator input and module in /etc/nixos/flake.nix, then
#   sudo nix flake lock /etc/nixos
# and run the first switch with the profile's binary caches passed in, so nothing compiles (module.nix writes them
# into nix.conf, so later rebuilds need no flags):
#
# sudo nixos-rebuild switch --option extra-substituters "https://cyber-tui.cachix.org https://late-sh.cachix.org https://terminal-rain-lightning.cachix.org" --option extra-trusted-public-keys "cyber-tui.cachix.org-1:zDymyUeo6YlT4zltDy2kekD5T9+f+MfHEXE3E5tdpJU= late-sh.cachix.org-1:/tkttXMxKR+WQrzPw8g7qcRBw22R81QMnfEF2vcXTaA= terminal-rain-lightning.cachix.org-1:XrCE3kJf5nqxP2SVhaRM1VN0fqusY7CeuvzuLtTqrT8="
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # the packages we build and push to our own caches (cyber-tui, terminal-rain-lightning) build on this, never on
    # the machine's nixpkgs, so their hashes stay put and the caches keep hitting; moving it means one cachix-push-all
    pins.url = "github:NixOS/nixpkgs/nixos-unstable";
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    helium.url = "github:oxcl/nix-flake-helium-browser";
    late-sh.url = "github:mpiorowski/late-sh";
    zen-browser.url = "github:youwen5/zen-browser-flake";
    terminal-rain-lightning = { url = "github:rmaake1/terminal-rain-lightning"; flake = false; };
    cyber-tui = { url = "github:Levvonci/Cyber-Tui"; flake = false; };
  };

  outputs = inputs: {
    nixosModules.default = {
      imports = [ inputs.agenix.nixosModules.default ./module.nix ];
      _module.args.operatorInputs = inputs;
    };
  };
}
