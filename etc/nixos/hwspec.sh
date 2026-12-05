#!/bin/sh
# Snapshot /proc for the boot splash (kasasagi.hwspec):  sudo ./etc/nixos/hwspec.sh [/etc/nixos]
d="${1:-/etc/nixos}/hwspec"
mkdir -p "$d"
for f in cpuinfo meminfo partitions; do cat "/proc/$f" > "$d/$f"; done
echo "wrote $d"
