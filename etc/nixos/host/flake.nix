# This machine: KASASAGI OS (input `kasasagi`, the dotfiles' etc/nixos) plus its own files.
#   update:    git -C @DOTFILES@ pull
#              sudo nix flake update kasasagi --flake /etc/nixos && sudo nixos-rebuild switch
#   rollback:  sudo nixos-rebuild switch --rollback
{
  inputs.kasasagi.url = "path:@DOTFILES@/etc/nixos";
  # a profile with your programs (its own flake), e.g.:
  # inputs.operator = { url = "path:@DOTFILES@/etc/nixos/profiles/operator"; inputs.nixpkgs.follows = "kasasagi/nixpkgs"; };
  # (its flake.nix header has the one-time command for the first switch with it)

  outputs = { kasasagi, ... }@inputs: {
    nixosConfigurations."@HOST@" = kasasagi.lib.mkSystem {
      modules = [
        ./machine.nix
        ./hardware-configuration.nix
        ./disk.nix
        # inputs.operator.nixosModules.default
      ];
    };
  };
}
