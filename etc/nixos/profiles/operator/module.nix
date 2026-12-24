# operator: the personal programs and services on top of the base (flake.nix here exports it).
{ config, pkgs, lib, operatorInputs, ... }:

let
  system = pkgs.stdenv.hostPlatform.system;
  late = operatorInputs.late-sh.packages.${system}.late;
  zen-browser = operatorInputs.zen-browser.packages.${system}.default;   # Zen isn't in nixpkgs
  # ours to build and cache: on the profile's own pinned nixpkgs (flake.nix `pins`), so the caches always match
  pinned = import operatorInputs.pins { inherit system; };
  terminal-rain-lightning = pinned.callPackage "${operatorInputs.terminal-rain-lightning}/derivation.nix" { };
  cyber-tui = pinned.rustPlatform.buildRustPackage {
    pname = "cyber-tui";
    version = "0.1.0-unstable-${builtins.substring 0 8 operatorInputs.cyber-tui.lastModifiedDate}";
    src = operatorInputs.cyber-tui;
    cargoLock.lockFile = "${operatorInputs.cyber-tui}/Cargo.lock";
    nativeBuildInputs = [ pinned.pkg-config ];
    buildInputs = [ pinned.openssl ];
  };
  # One Cachix cache per package we compile ourselves (key: the cache's public key from its Cachix page).
  allCaches = [
    { cache = "cyber-tui"; package = cyber-tui; key = "cyber-tui.cachix.org-1:zDymyUeo6YlT4zltDy2kekD5T9+f+MfHEXE3E5tdpJU="; }
    { cache = "late-sh"; package = late; key = "late-sh.cachix.org-1:/tkttXMxKR+WQrzPw8g7qcRBw22R81QMnfEF2vcXTaA="; }
    { cache = "terminal-rain-lightning"; package = terminal-rain-lightning; key = "terminal-rain-lightning.cachix.org-1:XrCE3kJf5nqxP2SVhaRM1VN0fqusY7CeuvzuLtTqrT8="; }
  ];
  user = config.kasasagi.user;
in
{
  users.users.${user} = {
    extraGroups = [ "docker" "incus-admin" "netbird-wt0" ];
    packages = with pkgs; [
      # LocalSend 1.18.0 misses zlib; drop once nixpkgs fixes it
      (symlinkJoin {
        name = "localsend-with-zlib";
        paths = [ localsend ];
        nativeBuildInputs = [ makeWrapper ];
        postBuild = "wrapProgram $out/bin/localsend_app --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ zlib ]}";
      })
      obsidian
      logseq_2
      yubioath-flutter
      eyedropper
      nom
      # adb / fastboot
      android-tools
    ];
  };

  nixpkgs.overlays = [
    operatorInputs.helium.overlays.default
  ];

  # Our caches. The first switch with this profile passes the same list by hand (the command in flake.nix's header).
  nix.settings = {
    substituters = map (c: "https://${c.cache}.cachix.org") allCaches;
    trusted-public-keys = map (c: c.key) allCaches;
  };

  # Push each package to its own cache: run bin/cachix-push-all from
  #   nix build /etc/nixos#nixosConfigurations.<host>.config.system.build.cachixPush --no-link --print-out-paths
  system.build.cachixPush = pkgs.writeShellApplication {
    name = "cachix-push-all";
    runtimeInputs = [ pkgs.cachix ];
    text = lib.concatMapStringsSep "\n" (c: "cachix push ${c.cache} ${c.package}") allCaches;
  };

  systemd.services.syncthing.environment.STNODEFAULTFOLDER = "true"; # Don't create default ~/Sync folder
  services.syncthing = {
    enable = true;
    user = "${user}";
    dataDir = "/home/${user}";
    configDir = "/home/${user}/.config/syncthing";
  };

  virtualisation.docker.enable = true;
  virtualisation.incus.enable = true;
  # Flatpak, for apps nixpkgs doesn't have yet or that move faster than it (Ladybird's alpha); apps are added by hand
  # (flatpak install --user <ref>) and keep themselves current with flatpak update. Flathub is added on boot
  services.flatpak.enable = true;
  systemd.services.flathub = {
    description = "Add the Flathub remote";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig.Type = "oneshot";
    script = "${config.services.flatpak.package}/bin/flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo";
  };
  services.tailscale.enable = true;
  services.netbird.clients.wt0 = {
    port = 51821;
    ui.enable = true;
    openFirewall = true;
    openInternalFirewall = true;
  };
  # tailscaled on nftables, not iptables-compat
  systemd.services.tailscaled.serviceConfig.Environment = [
    "TS_DEBUG_FIREWALL_MODE=nftables"
  ];

  # for uv's prebuilt CPython, and the herdr and Hermes installs below
  programs.nix-ld.enable = true;

  home-manager.users.${user} = { pkgs, lib, ... }: {
    home.packages = with pkgs; [
      zen-browser
      jellyfin-desktop
      teams-for-linux
      late
      ffmpeg   # cliamp
      yt-dlp   # cliamp
      skaffold
      crispy-doom
      quakespasm
      rtorrent
      vlc
      tabiew
      opencode
    ];

    # npm globals in ~/.npm-global
    home.sessionPath = [ "$HOME/.npm-global/bin" ];
    home.file.".npmrc".text = "prefix=\${HOME}/.npm-global\n";

    home.activation.installUvTools = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      # (offline, say at first boot before the network's up, it just says so: a failure here mustn't fail the activation)
      $DRY_RUN_CMD ${pkgs.uv}/bin/uv tool install --quiet terminaltexteffects \
        || echo "installUvTools: couldn't install terminaltexteffects (offline?); the next switch retries"
    '';

    # herdr and Hermes come from their own installers into $HOME and update themselves (herdr update, hermes
    # update); this only installs whichever is missing, on a new machine. Same offline rule as above.
    home.activation.installSelfUpdating = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      PATH="${lib.makeBinPath (with pkgs; [ curl bash coreutils gnutar gzip xz git findutils gnused gnugrep gawk which ])}:$PATH"
      [ -x "$HOME/.local/bin/herdr" ] || { $DRY_RUN_CMD sh -c 'curl -fsSL https://herdr.dev/install.sh | sh' \
        || echo "installSelfUpdating: couldn't install herdr (offline?); the next switch retries"; }
      [ -x "$HOME/.hermes/hermes-agent/.hermes/bin/hermes" ] || { $DRY_RUN_CMD sh -c 'curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash -s -- --non-interactive' \
        || echo "installSelfUpdating: couldn't install Hermes (offline?); the next switch retries"; }
      [ -x "$HOME/.local/bin/claude" ] || { $DRY_RUN_CMD sh -c 'curl -fsSL https://claude.ai/install.sh | bash' \
        || echo "installSelfUpdating: couldn't install Claude Code (offline?); the next switch retries"; }
    '';
  };

  # KVM
  programs.virt-manager.enable = true;
  users.groups.libvirtd.members = [ user ];
  virtualisation.libvirtd.enable = true;
  virtualisation.spiceUSBRedirection.enable = true;

  environment.systemPackages = with pkgs; [
    librewolf
    gcc
    wasm
    just
    glow
    btop
    nmap
    uv
    hugo
    zola
    lazygit
    imagemagick
    gh
    rustup
    envio
    harper
    terminal-rain-lightning
    cyber-tui
    operatorInputs.agenix.packages.${system}.default
    pfetch
    nodejs
    cbonsai
    offpunk
    remmina
    onlyoffice-desktopeditors
    rendercv
    yt-dlp
    cachix
    helium
    w3m
    xorriso
  ];

  environment.variables.SSL_CERT_FILE = "/etc/ssl/certs/ca-bundle.crt";

  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };

  networking.wg-quick.interfaces.wg0.configFile = "/etc/nixos/files/wireguard/wg0.conf";
  networking.wg-quick.interfaces.wg0.autostart = false;

  networking.firewall = {
    trustedInterfaces = [ "tailscale0" ];
    # VMs: DHCP and DNS only
    interfaces.virbr0 = { allowedUDPPorts = [ 53 67 ]; allowedTCPPorts = [ 53 ]; };
    # LocalSend, Tailscale
    allowedTCPPorts = [ 53317 ];
    allowedUDPPorts = [ config.services.tailscale.port 53317 ];
    checkReversePath = "loose";
  };

  services.pcscd.enable = true;   # YubiKey Authenticator
}
