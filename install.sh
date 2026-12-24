#!/usr/bin/env bash
# Installs KASASAGI OS from the NixOS ISO (UEFI, online), erasing one disk: ESP + LUKS2 btrfs (@ @home @nix @log), zram.
#   sudo ./install.sh /dev/vda [--user name] [--host name]
set -euo pipefail

DISK="${1:-}"
USER_NAME=""
HOST_NAME=""
shift || true
while [ $# -gt 0 ]; do
  case "$1" in
    --user) USER_NAME="$2"; shift 2 ;;
    --host) HOST_NAME="$2"; shift 2 ;;
    *) echo "unknown option: $1" >&2; exit 1 ;;
  esac
done

# ---------------------------------------------------------------- banner (figlet Jazmine), DOS-setup style
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(sed -n 's/^ *buildVersion = "\([^"]*\)".*/\1/p' "$REPO/etc/nixos/desktop.nix")"
CODENAME="$(sed -n 's/^ *buildCodename = "\([^"]*\)".*/\1/p' "$REPO/etc/nixos/desktop.nix")"
# DOS-setup colours: white on DOS blue bars, the logo and codename red, the maker blue. Full colour where the
# terminal has it; the console's 16 colours otherwise (bold there is the bright shade, not grey).
if [[ "${COLORTERM:-}" == truecolor || "${COLORTERM:-}" == 24bit ]]; then
  RED=$'\e[38;2;243;67;32m'; BLUE=$'\e[38;2;40;110;230m'; DIM=$'\e[38;2;126;127;124m'; WHITE=$'\e[1;38;2;235;235;235m'
  BAR=$'\e[1;38;2;255;255;255;48;2;0;0;168m'; LQ="｢"; RQ="｣"
else
  RED=$'\e[1;31m'; BLUE=$'\e[1;34m'; DIM=$'\e[37m'; WHITE=$'\e[1;37m'; BAR=$'\e[1;37;44m'; LQ="["; RQ="]"   # the console font has no ｢｣
fi
OFF=$'\e[0m'
bar() { printf "%s %-74s %s\n" "$BAR" "$1" "$OFF"; }
echo
bar "KASASAGI OS Setup"
printf "\n%s" "$RED"
cat <<'BANNER'
 o   o      .oo .oPYo.      .oo .oPYo.      .oo .oPYo. o   .oPYo. .oPYo.
 8  .P     .P 8 8          .P 8 8          .P 8 8    8 8   8    8 8
o8ob'     .P  8 `Yooo.    .P  8 `Yooo.    .P  8 8      8   8    8 `Yooo.
 8  `b   oPooo8     `8   oPooo8     `8   oPooo8 8   oo 8   8    8     `8
 8   8  .P    8      8  .P    8      8  .P    8 8    8 8   8    8      8
 8   8 .P     8 `YooP' .P     8 `YooP' .P     8 `YooP8 8   `YooP' `YooP'
:..::....:::::..:.....:..:::::..:.....:..:::::..:....8 ..:::.....::.....:
:::::::::::::::::::::::::::::::::::::::::::::::::::::8 ::::::::::::::::::
:::::::::::::::::::::::::::::::::::::::::::::::::::::..::::::::::::::::::
BANNER
printf "%s%s%72s%s\n\n" "$OFF" "$BLUE" "MADE BY KESTREL RESEARCH" "$OFF"
printf " %sThe KASASAGI OS Installation Program%s\n" "$WHITE" "$OFF"
printf " Version %s  %s%s%s%s%s\n" "${VERSION:-?}" "$RED" "$LQ" "${CODENAME:-?}" "$RQ" "$OFF"
printf " Built to Werksnorm KR-23. Issued for field use, not for resale.\n"
printf " %sThis unit remains in service until recalled.%s\n\n" "$DIM" "$OFF"
printf " Setup installs KASASAGI OS on one disk: encrypted, with the whole desktop.\n"
printf " %sEverything on the disk you choose will be erased.%s\n\n" "$WHITE" "$OFF"
bar "Press Ctrl+C at any prompt to quit Setup."
echo

[ "$(id -u)" -eq 0 ] || { echo "run as root (sudo)" >&2; exit 1; }
[ -b "$DISK" ] || { echo "usage: $0 /dev/<disk> [--user name] [--host name]" >&2; exit 1; }
[ -d /sys/firmware/efi ] || { echo "not booted in UEFI mode" >&2; exit 1; }

if [ -z "$USER_NAME" ]; then
  read -r -p "Username: " USER_NAME
fi
[[ "$USER_NAME" =~ ^[a-z_][a-z0-9_-]*$ ]] || { echo "invalid username: $USER_NAME" >&2; exit 1; }
if [ -z "$HOST_NAME" ]; then
  read -r -p "Hostname [nixos]: " HOST_NAME
  HOST_NAME="${HOST_NAME:-nixos}"
fi
[[ "$HOST_NAME" =~ ^[a-zA-Z0-9][a-zA-Z0-9-]*$ ]] || { echo "invalid hostname: $HOST_NAME" >&2; exit 1; }
read -r -p "Time zone (e.g. America/Hermosillo, Europe/Berlin) [UTC]: " TIME_ZONE
TIME_ZONE="${TIME_ZONE:-UTC}"
[ -e "/etc/zoneinfo/$TIME_ZONE" ] || { echo "unknown time zone: $TIME_ZONE" >&2; exit 1; }
read -r -p "Console keyboard (e.g. us, la-latin1, de) [us]: " KEY_MAP
KEY_MAP="${KEY_MAP:-us}"
read -r -p "Desktop keyboard layouts, first is the default (e.g. us, latam, us,latam, de) [us]: " KB_LAYOUT
KB_LAYOUT="${KB_LAYOUT:-us}"
[[ "$KB_LAYOUT" =~ ^[a-z0-9_,()-]+$ ]] || { echo "invalid keyboard layout: $KB_LAYOUT" >&2; exit 1; }

[ -f "$REPO/etc/nixos/configuration.nix" ] || { echo "can't find the repo's etc/nixos" >&2; exit 1; }

echo "This will ERASE everything on $DISK:"
lsblk -o NAME,SIZE,MODEL "$DISK"
read -r -p "Type the disk path again to confirm: " confirm
[ "$confirm" = "$DISK" ] || { echo "aborted"; exit 1; }

# ---------------------------------------------------------------- partition
swapoff -a || true
umount "/home/$USER_NAME" 2>/dev/null || true   # left over from an earlier run
umount -R /mnt 2>/dev/null || true
cryptsetup close cryptroot 2>/dev/null || true
wipefs -af "$DISK"
sgdisk --zap-all "$DISK"
sgdisk -n1:0:+1GiB -t1:ef00 -c1:ESP "$DISK"
sgdisk -n2:0:0 -t2:8309 -c2:cryptroot "$DISK"
partprobe "$DISK"
udevadm settle
ESP=/dev/disk/by-partlabel/ESP
LUKS=/dev/disk/by-partlabel/cryptroot

# ---------------------------------------------------------------- encryption + btrfs
# asked once and confirmed (a * per key typed), then used for both format and unlock
read_masked() {
  local c out=""
  printf '%s' "$1"
  while IFS= read -r -s -n1 c; do
    [ -z "$c" ] && break                                   # Enter
    if [ "$c" = $'\x7f' ] || [ "$c" = $'\b' ]; then       # Backspace
      [ -n "$out" ] && { out="${out%?}"; printf '\b \b'; }
    else
      out+="$c"; printf '*'
    fi
  done
  echo
  REPLY="$out"
}
while :; do
  read_masked "Disk encryption passphrase: "; PASS="$REPLY"
  read_masked "Again, to confirm: "; PASS2="$REPLY"
  if [ -z "$PASS" ]; then echo "empty; try again"
  elif [ "$PASS" != "$PASS2" ]; then echo "they don't match; try again"
  else break; fi
done
unset PASS2
printf '%s' "$PASS" | cryptsetup luksFormat --type luks2 --label cryptroot --batch-mode --key-file=- "$LUKS"
printf '%s' "$PASS" | cryptsetup open --key-file=- "$LUKS" cryptroot
unset PASS

mkfs.fat -F 32 -n BOOT "$ESP"
mkfs.btrfs -f -L nixos /dev/mapper/cryptroot

mount /dev/mapper/cryptroot /mnt
for sv in @ @home @nix @log; do btrfs subvolume create "/mnt/$sv"; done
umount /mnt

OPTS="compress=zstd,noatime"
mount -o "subvol=@,$OPTS" /dev/mapper/cryptroot /mnt
mkdir -p /mnt/{boot,home,nix,var/log}
mount -o "subvol=@home,$OPTS" /dev/mapper/cryptroot /mnt/home
mount -o "subvol=@nix,$OPTS" /dev/mapper/cryptroot /mnt/nix
mount -o "subvol=@log,$OPTS" /dev/mapper/cryptroot /mnt/var/log
mount -o umask=0077 "$ESP" /mnt/boot

# ---------------------------------------------------------------- /etc/nixos: this machine only (from host/)
nixos-generate-config --root /mnt
CONF=/mnt/etc/nixos
# stateVersion from the generated configuration.nix, then drop it
STATE_VERSION="$(sed -n 's/^ *system.stateVersion = "\([^"]*\)".*/\1/p' "$CONF/configuration.nix")"
rm -f "$CONF/configuration.nix"
DOTFILES_PATH="/home/$USER_NAME/Workbench/kasasagi-os"
sed "s|@DOTFILES@|$DOTFILES_PATH|g; s|@HOST@|$HOST_NAME|g" "$REPO/etc/nixos/host/flake.nix" > "$CONF/flake.nix"
sed "s|@HOST@|$HOST_NAME|; s|@USER@|$USER_NAME|; s|@FULLNAME@||; s|@TIMEZONE@|$TIME_ZONE|; s|@KEYMAP@|$KEY_MAP|; s|@LAYOUT@|$KB_LAYOUT|; s|@STATEVERSION@|${STATE_VERSION:-26.05}|" \
  "$REPO/etc/nixos/host/machine.nix" > "$CONF/machine.nix"
"$REPO/etc/nixos/hwspec.sh" "$CONF" >/dev/null

cat > "$CONF/disk.nix" <<EOF
# written by install.sh: btrfs mount options and zram swap
{ ... }:
{
  fileSystems."/".options = [ "compress=zstd" "noatime" ];
  fileSystems."/home".options = [ "compress=zstd" "noatime" ];
  fileSystems."/nix".options = [ "compress=zstd" "noatime" ];
  fileSystems."/var/log".options = [ "compress=zstd" "noatime" ];

  zramSwap.enable = true;
}
EOF

# ---------------------------------------------------------------- dotfiles, install
export NIX_CONFIG="experimental-features = nix-command flakes"

DOTFILES="/mnt/home/$USER_NAME/Workbench/kasasagi-os"
mkdir -p "$(dirname "$DOTFILES")"
cp -a "$REPO" "$DOTFILES"
# plugins: zsh into the dotfiles (~/.zsh links there), tmux into ~/.tmux/plugins
ZSH_PLUGIN_DIR="$DOTFILES/home/.zsh" TMUX_PLUGIN_DIR="/mnt/home/$USER_NAME/.tmux/plugins" "$REPO/install-plugins.sh" \
  || echo "warning: some plugins didn't clone; run ~/Workbench/kasasagi-os/install-plugins.sh after the first login"

# the flake's input path is /home/<user>/...; make it exist here too
mkdir -p "/home/$USER_NAME"
mount --bind "/mnt/home/$USER_NAME" "/home/$USER_NAME"
trap 'umount "/home/$USER_NAME" 2>/dev/null || true' EXIT
# lock first: nixos-install would write flake.lock mid-build and fail on the changed hash
nix flake lock "$CONF"
nixos-install --no-root-passwd --flake "$CONF#$HOST_NAME"
umount "/home/$USER_NAME"

nixos-enter --root /mnt -c "chown -R $USER_NAME:users /home/$USER_NAME"
echo "Set the password for $USER_NAME:"
nixos-enter --root /mnt -c "passwd $USER_NAME"

# security key, tied to the new hostname
read -r -p "Register a security key now (touch it, enter its PIN)? [y/N] " WANT_KEY
case "$WANT_KEY" in
  [yY]*)
    KEYDIR="/mnt/home/$USER_NAME/.config/Yubico"
    mkdir -p "$KEYDIR"
    nix-shell -p pam_u2f --run "pamu2fcfg -N -u $USER_NAME -o pam://$HOST_NAME -i pam://$HOST_NAME" > "$KEYDIR/u2f_keys" \
      || echo "warning: key registration failed; run 'pamu2fcfg -N > ~/.config/Yubico/u2f_keys' after first boot"
    nixos-enter --root /mnt -c "chown -R $USER_NAME:users /home/$USER_NAME/.config" ;;
esac

echo; bar "Setup is complete."; echo
echo "Reboot, unlock the disk, then log in (SDDM -> Hyprland)."
echo "This machine's config is /etc/nixos (machine.nix, flake.nix); to update the OS later:"
echo "  git -C ~/Workbench/kasasagi-os pull && sudo nix flake update kasasagi --flake /etc/nixos && sudo nixos-rebuild switch"
