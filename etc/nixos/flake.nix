# KASASAGI OS. Machines use it as the `kasasagi` input of their own /etc/nixos flake (host/ is the template).
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, ... }@inputs: {
    # the base OS plus a machine's own modules
    lib.mkSystem = { modules ? [ ] }: nixpkgs.lib.nixosSystem {
      specialArgs = { inherit inputs; };
      modules = [ ./configuration.nix ] ++ modules;
    };
  };
}
