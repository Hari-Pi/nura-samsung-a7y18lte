#!/bin/sh
# a7y18lte: take the video codec firmware from the phone's own VENDOR partition
# (mounted read-only, no journal replay). It is not redistributable, so it is
# not part of any package. Without it the hardware decoder fails to open.
set -eu
FW=/lib/firmware/s5p-mfc-v10.fw
PART=/dev/disk/by-partlabel/VENDOR
M=/run/a7-vendor

[ -s "$FW" ] && exit 0
mkdir -p "$M"
mount -t ext4 -o ro,noload "$PART" "$M"
trap 'umount "$M"; rmdir "$M"' EXIT
install -Dm644 "$M"/firmware/mfc_fw.bin "$FW.new"
mv "$FW.new" "$FW"
