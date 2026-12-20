# The desktop: Hyprland, Quickshell, SDDM, the boot splash and a few KDE apps (no Plasma). Dotfiles are linked
# from the checkout, not copied. buildVersion below is the OS version: bump the patch number per patch.

{ config, pkgs, lib, ... }:

let
  user = config.kasasagi.user;
  dotfiles = config.kasasagi.dotfiles;
  keyboard = config.kasasagi.keyboard;

  kde = pkgs.kdePackages;

  # fallback icons: stock Papirus-Dark (cached) with blue-grey folders. Stock already ships those; this theme only
  # re-points the folder links at them (what papirus-folders does), instead of rebuilding all of Papirus
  papirusStock = pkgs.papirus-icon-theme;
  papirusReplika = pkgs.runCommand "papirus-replika" { nativeBuildInputs = [ pkgs.gtk3 ]; } ''
    src=${papirusStock}/share/icons/Papirus
    d=$out/share/icons/Papirus-Replika
    mkdir -p $d
    for places in $src/*/places; do
      size=$(basename $(dirname $places))
      [ -L $src/$size ] && continue
      for f in $places/*.svg; do
        [ -L "$f" ] || continue
        t=$(basename "$(readlink -f "$f")")
        case "$t" in
          folder-blue.svg|folder-blue-*.svg|user-blue-*.svg) ;;
          *) continue ;;
        esac
        mkdir -p $d/$size/places
        ln -s "$places/$(echo "$t" | sed 's/-blue/-bluegrey/')" "$d/$size/places/$(basename "$f")"
      done
    done
    for l in $src/*@2x; do [ -d $d/$(readlink $l) ] && ln -s "$(readlink $l)" $d/$(basename $l); done
    sed -e 's/^Name=.*/Name=Papirus-Replika/' -e 's/^Inherits=.*/Inherits=Papirus-Dark,hicolor/' \
      $src/index.theme > $d/index.theme
    gtk-update-icon-cache -q $d
  '';
  # covert's icons: Colloid's grey variant (GPL-3.0, vinceliuice/Colloid-icon-theme 2026-08-10), prebuilt in
  # colloid-grey.tar.zst (4 MB) since only the blue default is in the cache. Regenerate from
  # colloid-icon-theme.override { colorVariants = [ "grey" ]; }: its Colloid-Grey{,-Dark,-Light} plus COPYING
  colloidGrey = pkgs.runCommand "colloid-grey-icon-theme" { nativeBuildInputs = [ pkgs.zstd ]; } ''
    mkdir -p $out/share/icons $out/share/licenses/colloid-grey
    tar -C $out/share/icons --zstd -xf ${./colloid-grey.tar.zst}
    mv $out/share/icons/COPYING $out/share/licenses/colloid-grey/
  '';

  # Departure Mono (OFL): not in nixpkgs
  departure-mono = pkgs.stdenvNoCC.mkDerivation {
    pname = "departure-mono";
    version = "1.500";
    src = pkgs.fetchzip {
      url = "https://github.com/rektdeckard/departure-mono/releases/download/v1.500/DepartureMono-1.500.zip";
      hash = "sha256-XYL76L266MKqClxfbPn/C6+x/vcs7AD56DtiDmQam2A=";
      stripRoot = false;
    };
    installPhase = ''
      install -Dm644 -t $out/share/fonts/opentype $(find . -name "*.otf")
      install -Dm644 $(find . -name LICENSE | head -1) $out/share/licenses/departure-mono/LICENSE
    '';
    meta.license = lib.licenses.ofl;
  };
  # Replika's icons: Pixelitos by ItsZariep (MIT, github.com/ItsZariep/pixelitos-icon-theme; the licence is in the
  # theme), prebuilt in pixelitos.tar.zst. Built from the 16px art once kept in pixelitos-replika/ (in git history up
  # to its removal), plus a 128px set scaled with hard pixels (mogrify -filter point -resize 128x128!)
  pixelitos = pkgs.runCommand "pixelitos-icon-themes" { nativeBuildInputs = [ pkgs.zstd ]; } ''
    mkdir -p $out/share/icons
    tar -C $out/share/icons --zstd -xf ${./pixelitos.tar.zst}
  '';
  replikaColors = pkgs.runCommand "replika-colors" { } ''
    install -Dm644 ${./replika-colors/Replika.colors} $out/share/color-schemes/Replika.colors
  '';

  # login screen theme
  sddmReplika = pkgs.runCommand "sddm-replika" { } ''
    mkdir -p $out/share/sddm/themes
    cp -r ${./sddm-replika} $out/share/sddm/themes/replika
  '';

  # shown on the boot splash and in os-release. Semantic: each small patch bumps the last number (1.0.1, 1.0.2, ...)
  buildVersion = "1.1.0";
  buildCodename = "RHUBARB";

  # the splash's hardware readout, from the machine's /proc snapshot (kasasagi.hwspec)
  hwspec = config.kasasagi.hwspec;
  procLines = name: lib.splitString "\n" (if hwspec != null && builtins.pathExists (hwspec + "/${name}") then builtins.readFile (hwspec + "/${name}") else "");
  cpuLines = procLines "cpuinfo";
  cpuModel =
    let m = lib.filter (l: lib.hasPrefix "model name" l) cpuLines;
    in if m == [ ] then "UNKNOWN CPU"
    else lib.removePrefix " " (lib.last (lib.splitString ":" (builtins.head m)));
  cpuThreads = lib.length (lib.filter (l: lib.hasPrefix "processor" l) cpuLines);
  memGb =
    let m = lib.filter (l: lib.hasPrefix "MemTotal" l) (procLines "meminfo");
    in if m == [ ] then 0
    else (lib.toInt (builtins.head (builtins.match "MemTotal:[ ]+([0-9]+) kB" (builtins.head m))) + 1048575) / 1048576;
  disks = lib.concatMap (l:
    let m = builtins.match " *[0-9]+ +[0-9]+ +([0-9]+) +(nvme[0-9]+n[0-9]+|sd[a-z]+|vd[a-z]+)" l;
    in lib.optional (m != null) { name = builtins.elemAt m 1; gb = lib.toInt (builtins.head m) * 1024 / 1000000000; })
    (procLines "partitions");
  virtVendor =
    if lib.any (l: lib.hasInfix " vmx" l && lib.hasPrefix "flags" l) cpuLines then "VT-X"
    else if lib.any (l: lib.hasInfix " svm" l && lib.hasPrefix "flags" l) cpuLines then "AMD-V"
    else "NONE";
  splashSafe = s: lib.replaceStrings [ "(R)" "(TM)" "  " ] [ "" "" " " ] s;
  splashLines = map (l: lib.stringAsChars (c: if builtins.match "[A-Za-z0-9 ._+/:()-]" c != null then c else "") (splashSafe l))
    ([
      "Kernel ${lib.toUpper config.boot.kernelPackages.kernel.version}"
    ] ++ map lib.toUpper [
      "CPU ${cpuModel} (${toString cpuThreads} THREADS)"
      "MEM ${toString memGb} GB"
    ] ++ map (d: lib.toUpper "DISK ${d.name} ${toString d.gb} GB") disks ++ map lib.toUpper [
      "VIRT ${virtVendor} / KVM ${if lib.any (lib.hasPrefix "kvm") config.boot.kernelModules then "READY" else "OFF"}"
    ]);
  splashPlain = l: lib.toUpper (lib.stringAsChars (c: if builtins.match "[A-Za-z0-9 ._+/:()-]" c != null then c else "") l);
  bannerLead = splashPlain "DICHTUNG WERKE + KASASAGI OS";
  # V1.1.x ｢RHUBARB｣: version white, codename in red. Half-width brackets: Unscii 16 has no 「」
  bannerVersion = splashPlain "V${buildVersion}";
  bannerCodename = "｢${splashPlain buildCodename}｣";
  splashSpecLines = splashLines;
  splashSpecN = 2 + lib.length splashSpecLines;
  splashSpecs = lib.concatStringsSep "\n" ([
    "banner = put(\"${bannerLead}\", 1, 1, 1, mx, spec_y);"
    "version = put(\"${bannerVersion}\", 1, 1, 1, mx + banner.GetWidth() + 8 * k, spec_y);"
    "put(\"${bannerCodename}\", 0.831, 0.098, 0.0, mx + banner.GetWidth() + version.GetWidth() + 16 * k, spec_y);"
    # the generation booted, in red once the feed hands it over (boot-splash-feed: `plymouth update --status`)
    "gen_label = put(\"Generation\", 0.7, 0.7, 0.7, mx, spec_y + pitch);"
    "gen_sprite.SetPosition(mx + gen_label.GetWidth() + 8 * k, spec_y + pitch, 10);"
  ] ++ lib.imap1 (i: l: "put(\"${l}\", 0.7, 0.7, 0.7, mx, spec_y + pitch * ${toString (i + 1)});") splashSpecLines);

  # the disk named on the splash
  diskId =
    let luks = lib.attrValues config.boot.initrd.luks.devices;
    in lib.toUpper (baseNameOf (if luks != [ ] then (builtins.head luks).device else config.fileSystems."/".device));

  # splash fonts: Unifont for the kanji title, Unscii for the text
  unifontFile = pkgs.runCommand "unifont-file" { } ''
    f=$(find -L ${pkgs.unifont} -type f -name 'unifont*.otf' ! -name '*sample*' ! -name '*upper*' ! -name '*_jp*' | head -1)
    [ -n "$f" ] || { echo "no unifont otf:"; find -L ${pkgs.unifont} -type f; exit 1; }
    cp "$f" $out
  '';

  unsciiFile = "${pkgs.unscii}/share/fonts/opentype/unscii-16.otf";

  # boot splash theme
  plymouthReplika = pkgs.runCommand "plymouth-replika" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    d=$out/share/plymouth/themes/replika
    mkdir -p $d
    # the title (鵲神女核心) is drawn here in the pixel font, same one the initrd carries
    export HOME=$TMPDIR
    magick -background none -fill white -font ${unifontFile} -pointsize 128 label:"$(printf '鵲\n神\n女\n核\n心')" PNG32:$d/title.png
    # the Kasasagi OS mark in red, 111 px tall in the 128 square, pixelated to match the font (same shape as
    # KasasagiMark.qml)
    awk 'BEGIN {
      h = sqrt(3) / 2; k = 111 / (5 * h); ox = (128 - 4 * k) / 2; oy = 8
      n = split("1.5 0 1  0 1 2  2 1 2  1.5 2 1  0 3 1  1 3 2  3 3 1", c, " ")
      for (i = 1; i <= n; i += 3) {
        x = c[i]; y = c[i+1]; s = c[i+2]
        printf "polygon %.2f,%.2f %.2f,%.2f %.2f,%.2f\n", ox+x*k, oy+y*h*k, ox+(x+s)*k, oy+y*h*k, ox+(x+s/2)*k, oy+(y+s)*h*k
      }
    }' > tri.draw
    magick -size 128x128 xc:none +antialias -fill '#d41900' -draw @tri.draw \
      -channel A -threshold 50% +channel -filter point -resize 300% PNG32:$d/logo.png
    substitute ${./plymouth-replika/replika.plymouth} $d/replika.plymouth --subst-var-by out $out
    substitute ${./plymouth-replika/replika.script} $d/replika.script \
      --subst-var-by DISK "${diskId}" \
      --subst-var-by SPECS ${lib.escapeShellArg splashSpecs} \
      --subst-var-by SPEC_N "${toString splashSpecN}" \
      --subst-var-by CODE "${lib.replaceStrings [ "." ] [ "-" ] config.boot.kernelPackages.kernel.version}-ARS-SYS-AN"
  '';

  # ~/.config/kdeglobals for KDE apps outside Plasma
  kdeglobals = pkgs.runCommand "kdeglobals" { } ''
    cat ${replikaColors}/share/color-schemes/Replika.colors > $out
    cat >> $out <<'EOF'

    [General]
    ColorScheme=Replika
    AccentColor=2,185,236
    TerminalApplication=kitty
    TerminalService=kitty.desktop
    font=MesloLGS Nerd Font Mono,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1
    menuFont=MesloLGS Nerd Font Mono,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1
    toolBarFont=MesloLGS Nerd Font Mono,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1
    smallestReadableFont=MesloLGS Nerd Font Mono,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1
    fixed=MesloLGS Nerd Font,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1

    [Icons]
    Theme=Pixelitos-Replika

    [KDE]
    widgetStyle=kvantum
    SingleClick=false
    EOF
  '';

  desktopPackages = with pkgs; [
    # the shell
    quickshell
    matugen          # wallpaper colors (Theme.qml)
    cava             # visualizers
    jq curl libnotify
    fastfetch        # desktop fetch card
    kitty
    bluetui                 # Bluetooth TUI, opened from the bar's Bluetooth panel
    helix
    mpv
    ffmpegthumbnailer
    xdg-user-dirs    # xdg-user-dir: where the user's folders are (dl alias, yt-gpi)
    pavucontrol
    pulseaudio       # pactl

    # session tools
    hypridle
    grimblast
    grim slurp wf-recorder
    wl-clipboard
    satty
    brightnessctl
    playerctl
    hyprsunset

    # viewers, in the mode's colours (hypr/viewer-theme.sh); folders and archives open in yazi
    imv
    zathura

    # the secret store, and Qt apps themed outside Plasma (kdeglobals, Kvantum)
    kde.kwallet
    libsecret
    kde.plasma-integration    # applies kdeglobals outside Plasma
    kde.qtsvg
    kde.qtimageformats
    bibata-cursors
  ];
in
{
  # ---------------------------------------------------------------- identity (os-release; ID stays "nixos")
  system.nixos = {
    distroName = "Kasasagi OS";
    vendorName = "Dichtung Werke";
    extraOSReleaseArgs = {
      VERSION = "${buildVersion} (${buildCodename})";
      VERSION_ID = buildVersion;
      VERSION_CODENAME = lib.toLower buildCodename;
      PRETTY_NAME = "Kasasagi OS ${buildVersion} (${buildCodename})";
      ANSI_COLOR = "0;38;2;2;185;236";
    };
  };

  # pfetch: a Kasasagi logo
  nixpkgs.overlays = [
    (final: prev: {
      pfetch = prev.pfetch.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace pfetch --replace-fail '            [Nn]obara*)' ${lib.escapeShellArg ''
            ([Kk]asasagi*)
                read_ascii 1 <<EOF
          ''${c1}       ▲
          ''${c1}      ▲ ▲
          ''${c1}     ▲   ▲
          ''${c1}    ▲ ▲ ▲ ▲
          ''${c1}   ▲       ▲
          ''${c1}  ▲ ▲     ▲ ▲
          ''${c1} ▲   ▲   ▲   ▲
          ''${c1}▲ ▲ ▲ ▲ ▲ ▲ ▲ ▲
          EOF
                ;;

                        [Nn]obara*)''}
        '';
      });
    })
  ];

  # ---------------------------------------------------------------- login: SDDM (Wayland greeter)
  services.displayManager = {
    defaultSession = "hyprland";
    sddm = {
      enable = true;
      wayland.enable = true;
      package = kde.sddm;             # Qt 6, for the theme
      theme = "replika";
      # cursor: NixOS has no /usr/share/icons, so point XCURSOR_PATH at the system's
      settings = {
        Theme = { CursorTheme = "Bibata-Modern-Ice"; CursorSize = 24; };
        General.GreeterEnvironment = "XCURSOR_PATH=/run/current-system/sw/share/icons";
      };
    };
  };
  systemd.services.display-manager.environment.XCURSOR_PATH = "/run/current-system/sw/share/icons";
  environment.systemPackages = [ replikaColors papirusStock papirusReplika colloidGrey pixelitos pkgs.qt6Packages.qtstyleplugin-kvantum sddmReplika ] ++ desktopPackages;

  # ---------------------------------------------------------------- boot splash
  boot.plymouth = {
    enable = true;
    theme = "replika";
    themePackages = [ plymouthReplika ];
    font = unsciiFile;
  };
  # the font, after switch-root
  environment.etc."plymouth/fonts/unscii-16.otf".source = unsciiFile;
  boot.consoleLogLevel = 3;
  boot.kernelParams = [ "quiet" "splash" "udev.log_level=3" ];

  # unit status lines on the splash, at boot and shutdown
  systemd.services.boot-splash-feed = {
    description = "Show unit status on the boot splash";
    wantedBy = [ "sysinit.target" ];
    after = [ "plymouth-start.service" "systemd-journald.socket" ];
    before = [ "plymouth-quit.service" ];
    unitConfig.DefaultDependencies = false;
    path = [ pkgs.systemd pkgs.coreutils pkgs.plymouth ];
    script = ''
      # the generation booted (the profile link pointing at it), for the splash's Generation line; told to plymouth
      # with each line, so the shutdown splash gets it too
      gen=""
      for l in /nix/var/nix/profiles/system-*-link; do
        if [ "$(readlink -f "$l")" = "$(readlink -f /run/booted-system)" ]; then
          gen=''${l##*/system-}
          gen=''${gen%-link}
        fi
      done
      journalctl -f -n 0 -o cat _PID=1 \
        | stdbuf -oL tr '[:lower:]' '[:upper:]' \
        | stdbuf -oL cut -c1-72 \
        | while IFS= read -r line; do
            # no break when plymouth is away: it comes back for the shutdown splash
            if plymouth --ping; then
              if [ -n "$gen" ]; then plymouth update --status="GEN $gen"; fi
              plymouth display-message --text="$line"
            fi
          done
    '';
  };

  # the greeter's keyboard; Hyprland reads the same list from ~/.config/kasasagi/keyboard (below)
  services.xserver.xkb = {
    layout = config.kasasagi.keyboard;
    options = "grp:win_space_toggle";
  };

  # ---------------------------------------------------------------- hyprland (main session)
  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
  };
  # the fallback lock, and its PAM service
  programs.hyprlock.enable = true;
  # hyprlock's own hypridle service would double the one hyprland.lua starts
  services.hypridle.enable = lib.mkForce false;

  # react to the lid soon after a wake (default: 30 s)
  services.logind.settings.Login.HoldoffTimeoutSec = 2;

  # started by hyprland.lua
  environment.etc."hypr/autostart.lua".text = ''
    hl.exec_cmd("${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent")
    -- unlocks KWallet with the login password (SDDM's PAM hands it over)
    hl.exec_cmd("${kde.kwallet-pam}/libexec/pam_kwallet_init")
  '';

  # the folders xdg-user-dirs-update creates in a new home (no Desktop, Public or Templates); scripts use these names
  environment.etc."xdg/user-dirs.defaults".text = ''
    DOWNLOAD=Downloads
    PROJECTS=Workbench
    DOCUMENTS=Documents
    MUSIC=Music
    PICTURES=Pictures
    VIDEOS=Videos
  '';

  # ---------------------------------------------------------------- portals: Hyprland (screen), yazi (Open/Save
  # dialogs, through termfilechooser: home/.config/xdg-desktop-portal-termfilechooser), KDE and GTK (rest)
  xdg.portal = {
    enable = true;
    extraPortals = [ kde.xdg-desktop-portal-kde pkgs.xdg-desktop-portal-gtk pkgs.xdg-desktop-portal-termfilechooser ];
    config.hyprland = {
      default = lib.mkForce [ "hyprland" "kde" "gtk" ];
      "org.freedesktop.impl.portal.FileChooser" = [ "termfilechooser" ];
      "org.freedesktop.impl.portal.ScreenCast" = [ "hyprland" ];
      "org.freedesktop.impl.portal.Screenshot" = [ "hyprland" ];
      "org.freedesktop.impl.portal.Inhibit" = [ "none" ];
    };
  };

  # ---------------------------------------------------------------- services the bar/apps use
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;
  services.udisks2.enable = true;
  services.gvfs.enable = true;
  hardware.bluetooth.enable = true;
  # Intel's VA-API driver (iHD): without it browsers decode video on the CPU. libva picks it on Intel by itself and
  # skips it elsewhere
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];
  # a pairing agent, or pairing from the bar hangs (PIN devices: bluetoothctl). Started with an adapter
  # (bluetooth.target), so a machine without one doesn't fail it
  systemd.services.bt-agent = {
    description = "Bluetooth pairing agent (auto-accept)";
    after = [ "bluetooth.service" ];
    requires = [ "bluetooth.service" ];
    wantedBy = [ "bluetooth.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.bluez-tools}/bin/bt-agent -c NoInputNoOutput";
      Restart = "on-failure";
    };
  };
  services.udev.packages = [ pkgs.brightnessctl ];
  users.users.${user}.extraGroups = [ "video" ];

  # KWallet as the Secret Service (no Plasma to start it)
  services.dbus.packages = [
    (pkgs.writeTextDir "share/dbus-1/services/org.freedesktop.secrets.service" ''
      [D-BUS Service]
      Name=org.freedesktop.secrets
      Exec=${kde.kwallet}/bin/ksecretd
    '')
  ];
  # unlocked at login; on "login", since SDDM's PAM is a substack of it
  security.pam.services.login.kwallet = {
    enable = true;
    package = kde.kwallet-pam;
  };
  # security key on the lock screens
  security.pam.services.hyprlock.u2f.enable = true;

  environment.sessionVariables.QT_QPA_PLATFORMTHEME = "kde";

  # an applications menu, for the "Open with" lists of Qt apps and the KDE portal
  environment.etc."xdg/menus/applications.menu".text = ''
    <!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN"
     "http://www.freedesktop.org/standards/menu-spec/1.0/menu.dtd">
    <Menu>
      <Name>Applications</Name>
      <DefaultAppDirs/>
      <DefaultDirectoryDirs/>
      <Include><All/></Include>
    </Menu>
  '';

  # ---------------------------------------------------------------- fonts
  fonts.packages = with pkgs; [
    nerd-fonts.meslo-lg
    ibm-plex
    adwaita-fonts
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    unscii
    montserrat
    departure-mono
  ];

  # ---------------------------------------------------------------- home: dotfiles, theming, defaults
  home-manager.users.${user} = { config, lib, ... }:
    let
      link = path: config.lib.file.mkOutOfStoreSymlink "${dotfiles}/home/${path}";
    in
    {
      xdg.configFile = lib.genAttrs [
        "hypr" "quickshell" "kitty" "helix" "cava" "k9s" "satty" "yazi" "fish" "fastfetch"
        "xdg-desktop-portal-termfilechooser"
      ] (name: { source = link ".config/${name}"; }) // {
        "nom/config.yml".source = link ".config/nom/config.yml";
        "kasasagi/keyboard".text = keyboard + "\n";
        # (herdr's config.toml is a real file: see home.activation.herdrConfig)
        # Kvantum themes, one per mode
        "Kvantum/Replika".source = ./kvantum-replika;
        "Kvantum/Covert".source = ./kvantum-covert;
      };

      home.file = {
        ".zshrc".source = link ".zshrc";
        ".alias".source = link ".alias";
        ".zsh".source = link ".zsh";
        ".tmux.conf".source = link ".tmux.conf";
        ".local/bin/tte-rotate".source = link ".local/bin/tte-rotate";
        ".local/bin/qs-restart".source = link ".local/bin/qs-restart";
        # keep dunst from taking the notification name while Quickshell restarts
        ".local/share/dbus-1/services/org.knopwob.dunst.service".source = link ".local/share/dbus-1/services/org.knopwob.dunst.service";
        # gpg shares the YubiKey through pcscd instead of claiming it
        ".gnupg/scdaemon.conf".text = ''
          disable-ccid
          pcsc-shared
        '';
      };

      # SIGNAL's radio daemon (quickshell/radiod.py), apart from the shell so it plays through restarts
      systemd.user.services.signal-radio = {
        Unit = {
          Description = "SIGNAL radio";
          After = [ "pipewire.service" "wireplumber.service" "graphical-session.target" ];
          PartOf = [ "graphical-session.target" ];
        };
        Service = {
          ExecStart = "${pkgs.python3}/bin/python3 %h/.config/quickshell/radiod.py";
          Environment = [ "PATH=/run/current-system/sw/bin:/etc/profiles/per-user/${user}/bin" ];
          Restart = "on-failure";
          RestartSec = 2;
        };
        Install.WantedBy = [ "graphical-session.target" ];
      };

      # these run after linkGeneration: they need the links (ordered only after writeBoundary, they ran first)
      # a real file: KDE apps write to it
      home.activation.kdeglobals = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        run install -Dm644 ${kdeglobals} "$HOME/.config/kdeglobals"
        # put covert's font, icons and colours back over the fresh Replika file while covert is on
        (
          export PATH="/run/current-system/sw/bin:/etc/profiles/per-user/${user}/bin:$PATH"
          # (only once the hypr scripts are linked in: a home that isn't set up yet just keeps the fresh Replika file)
          if [ -x "$HOME/.config/hypr/covert.sh" ]; then
            run "$HOME/.config/hypr/covert.sh" kde || true
          fi
        )
      '';

      # a real file: herdr can't include files, so hypr/herdr-theme.sh writes it from hypr/herdr/ (the shared base plus
      # the mode in force); covert.sh rewrites it on every mode change
      home.activation.herdrConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        (
          export PATH="/run/current-system/sw/bin:/etc/profiles/per-user/${user}/bin:$PATH"
          # (only once the hypr scripts are linked in)
          if [ -x "$HOME/.config/hypr/herdr-theme.sh" ]; then
            run "$HOME/.config/hypr/herdr-theme.sh" || true
          fi
        )
      '';

      # real files: zathura and imv can't include a mode's colours, so hypr/viewer-theme.sh writes their configs from
      # hypr/viewers/ (the shared base plus the mode in force); covert.sh rewrites them on every mode change
      home.activation.viewerConfigs = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        (
          export PATH="/run/current-system/sw/bin:/etc/profiles/per-user/${user}/bin:$PATH"
          # (only once the hypr scripts are linked in)
          if [ -x "$HOME/.config/hypr/viewer-theme.sh" ]; then
            run "$HOME/.config/hypr/viewer-theme.sh" || true
          fi
        )
      '';

      # a real file: covert.sh switches it
      home.activation.kvantumConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        kv="$HOME/.config/Kvantum/kvantum.kvconfig"
        if [ -L "$kv" ] || [ ! -e "$kv" ]; then
          # a fresh home has no ~/.config/Kvantum yet: without it the write fails and fails the whole activation
          run mkdir -p "$(dirname "$kv")"
          run rm -f "$kv"
          run sh -c 'printf "[General]\ntheme=Replika\n" > "$1"' sh "$kv"
        fi
      '';

      # GTK apps: dark, same icons, cursor and font
      gtk = {
        enable = true;
        theme = { name = "adw-gtk3-dark"; package = pkgs.adw-gtk3; };
        iconTheme = { name = "Papirus-Replika"; package = papirusReplika; };
        font = { name = "Adwaita Sans"; size = 10; };
      };
      home.pointerCursor = {
        enable = true;
        name = "Bibata-Modern-Ice";
        package = pkgs.bibata-cursors;
        size = 24;
        gtk.enable = true;
      };
      dconf.settings."org/gnome/desktop/interface" = {
        color-scheme = "prefer-dark";
        monospace-font-name = "MesloLGS Nerd Font 10";
      };

      # folders (and archives, picked in their folder: Enter extracts) open in yazi, in the mode's theme
      xdg.desktopEntries.files = {
        name = "Files";
        genericName = "File manager";
        exec = "kitty --class files ${config.home.homeDirectory}/.config/hypr/yazi.sh %f";
        terminal = false;
        categories = [ "System" "FileManager" ];
        mimeType = [ "inode/directory" ];
      };

      # default apps
      xdg.mimeApps = {
        enable = true;
        defaultApplications =
          let
            all = app: types: lib.genAttrs types (_: app);
          in
          all "files.desktop" [ "inode/directory" ]
          // all "imv.desktop" [
            "image/jpeg" "image/png" "image/gif" "image/webp" "image/bmp" "image/tiff"
            "image/svg+xml" "image/avif" "image/heif"
          ]
          // all "org.pwmt.zathura.desktop" [ "application/pdf" "application/epub+zip" ]
          // all "files.desktop" [
            "application/zip" "application/x-tar" "application/x-compressed-tar"
            "application/gzip" "application/x-bzip2-compressed-tar" "application/x-xz-compressed-tar"
            "application/zstd" "application/x-7z-compressed" "application/vnd.rar" "application/x-rar"
          ]
          // all "Helix.desktop" [ "text/plain" "text/markdown" "application/x-shellscript" ]
          // all "mpv.desktop" [ "video/mp4" "video/x-matroska" "video/webm" "audio/mpeg" "audio/flac" "audio/ogg" ]
          // all "zen.desktop" [ "text/html" "x-scheme-handler/http" "x-scheme-handler/https" ];
      };
    };
}
