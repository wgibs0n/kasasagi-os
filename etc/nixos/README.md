# KASASAGI OS

The OS as a flake. Each machine has its own small flake in `/etc/nixos` that uses this one as its `kasasagi` input.

- `configuration.nix`, `desktop.nix`: the base system and the desktop.
- `kasasagi.nix`: a machine's settings (`kasasagi.user`, `.fullName`, `.dotfiles`, `.hwspec`).
- `profiles/`: opt-in programs and services, each its own flake with its own inputs (`profiles/operator`); a machine
  adds one as an input, so the base never locks them. A profile's `flake.nix` header says how to turn it on (the
  first switch passes its binary caches by hand).
- `host/`: the template for a machine's `/etc/nixos`.

## Install

From the NixOS ISO (UEFI, online), with this repo cloned: `sudo ./install.sh /dev/<disk>` (at the repo root).

On an existing NixOS: put the checkout at `~/Workbench/kasasagi-os`, fill in `host/flake.nix` and `host/machine.nix` in
`/etc/nixos`, run `sudo ./etc/nixos/hwspec.sh`, then `sudo nixos-rebuild switch`.

The desktop's keyboard layouts are `kasasagi.keyboard` in `host/machine.nix` (default `us`; a list such as
`"us,latam"` puts the first one on the login screen, the lock screen and sudo, Super+Space switches).

## Update

```sh
git -C ~/Workbench/kasasagi-os pull
sudo nix flake update kasasagi --flake /etc/nixos && sudo nixos-rebuild switch   # plus your profile's input, if any
```

Pins: `nix flake update --flake ./etc/nixos`, commit `flake.lock`, then update as above.
Rollback: `sudo nixos-rebuild switch --rollback`.

## By hand

- Security key: `pamu2fcfg -N > ~/.config/Yubico/u2f_keys`.
