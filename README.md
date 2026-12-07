<img width="994" height="902" alt="ninsei-banner" src="https://github.com/user-attachments/assets/179e76b5-4e4d-4e80-a333-5213f3e08310" />

On any other distro, use the [`release`](https://github.com/wgibs0n/kasasagi-os) branch. Its README covers the features, the themes and the shortcuts.

## Install

From the NixOS Minimal ISO (UEFI, online):

```sh
git clone -b ninsei https://github.com/wgibs0n/kasasagi-os.git
cd kasasagi-os
sudo ./install.sh /dev/<disk>
```

> [!WARNING]
> This erases the whole disk. The installer asks for a username, hostname, time zone, keyboard layout and a disk passphrase (LUKS2 + btrfs), and offers to register a security key.

When it finishes, reboot, unlock the disk and log in (SDDM, then Hyprland). `--user` and `--host` answer the first two questions up front. The repo ends up in `~/Workbench/kasasagi-os`.

### On an existing NixOS

KASASAGI OS is a flake that your own flake takes as an input. Clone the repo to `~/Workbench/kasasagi-os` (the desktop links its configs from that checkout, so it has to stay there), then write `/etc/nixos/flake.nix`:

```nix
{
  inputs.kasasagi.url = "path:/home/<user>/Workbench/kasasagi-os/etc/nixos";

  outputs = { kasasagi, ... }: {
    nixosConfigurations.<host> = kasasagi.lib.mkSystem {
      modules = [
        ./hardware-configuration.nix
        {
          networking.hostName = "<host>";
          kasasagi.user = "<user>";
          system.stateVersion = "<the release you first installed>";
        }
      ];
    };
  };
}
```

Then `sudo nixos-rebuild switch --flake /etc/nixos#<host>`. It sets up systemd-boot, so the machine needs UEFI. The optional settings (`kasasagi.fullName`, `.dotfiles`, `.hwspec` for the boot splash) and the program profiles are in [`etc/nixos/README.md`](etc/nixos/README.md).

## Update

```sh
git -C ~/Workbench/kasasagi-os pull
sudo nix flake update kasasagi --flake /etc/nixos && sudo nixos-rebuild switch
```

<br>

## Credits and license

[CREDITS.md](CREDITS.md) lists the data, fonts and projects used. The code is released into the public domain, see [LICENSE](LICENSE).
