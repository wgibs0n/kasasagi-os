# KASASAGI OS base: the OS, the desktop (desktop.nix) and what the dotfiles need. Personal programs go in profiles/,
# machine settings in the machine's /etc/nixos (see kasasagi.nix, host/).

{ config, pkgs, lib, inputs, ... }:

{
  imports =
    [ ./kasasagi.nix
      inputs.home-manager.nixosModules.home-manager
      ./desktop.nix
    ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages_latest;
  # Intel panel flicker after resume with a second monitor:
  # boot.kernelParams = [ "i915.enable_psr=0" ];

  networking.networkmanager.enable = true;
  # .ovpn imports for the network panel
  networking.networkmanager.plugins = [ pkgs.networkmanager-openvpn ];

  # for Flatpak, which can't read NixOS's /etc/localtime link
  environment.etc."timezone" = lib.mkIf (config.time.timeZone != null) { text = "${config.time.timeZone}\n"; };

  i18n.defaultLocale = lib.mkDefault "en_US.UTF-8";

  services.printing.enable = true;

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # the X11 bell module crashes pipewire when Xwayland exits
    extraConfig.pipewire."90-no-x11-bell"."context.properties"."module.x11.bell" = false;
  };

  users.users.${config.kasasagi.user} = {
    isNormalUser = true;
    description = config.kasasagi.fullName;
    extraGroups = [ "networkmanager" "wheel" "systemd-journal" ];
    shell = pkgs.zsh;
  };

  programs.zsh.enable = true;
  # ~/.zshrc runs a cached compinit itself
  programs.zsh.enableGlobalCompInit = false;
  programs.zoxide.enable = true;
  # the firewall rules below are nftables
  networking.nftables.enable = true;
  services.resolved.enable = true;

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.backupFileExtension = "bak";
  home-manager.users.${config.kasasagi.user} = { pkgs, lib, ... }: {
    home.stateVersion = lib.mkDefault "26.05";
    home.sessionPath = [ "$HOME/.local/bin" ];
  };

  programs.dconf.enable = true;
  programs.dconf.profiles.user.databases = [{
    settings."org/gnome/desktop/interface".color-scheme = "prefer-dark";
  }];

  environment.variables.EDITOR = "hx";
  environment.variables.VISUAL = "hx";

  nixpkgs.config.allowUnfree = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # what the dotfiles call (the desktop's own are in desktop.nix)
  environment.systemPackages = with pkgs; [
    wget
    git
    tmux
    adw-gtk3
    bat
    cliphist
    yazi
    libfido2
    pam_u2f
    fzf
    direnv
    bash
    python3
    unzip
    dig
    efibootmgr
    ffmpegthumbnailer
    ripgrep
    age
    openssl
    ffmpeg
    jq
    wl-clipboard
    # tasks in the terminal: Taskwarrior 3 and its TUI (config in home/.config/task/taskrc)
    taskwarrior3
    taskwarrior-tui
  ];

  networking.firewall = {
    enable = true;
    # pings and refused connections are logged for the shell's alerts, then dropped
    allowPing = false;
    extraInputRules = ''
      icmp type echo-request limit rate 10/second burst 20 packets log prefix "ping: " drop
      icmpv6 type echo-request limit rate 10/second burst 20 packets log prefix "ping: " drop
      tcp flags syn / fin,syn,rst,ack limit rate 10/second burst 20 packets log prefix "refused connection: "
    '';
  };

  # a security key (~/.config/Yubico/u2f_keys), with its PIN
  security.pam.services = {
    login.u2f.enable = true;
    sudo.u2f.enable = true;
  };
  security.pam.u2f.settings.pinverification = 1;

  systemd.network.wait-online.enable = false;
  boot.initrd.systemd.network.wait-online.enable = false;
}
