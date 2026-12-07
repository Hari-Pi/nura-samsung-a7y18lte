#!/bin/sh
# Build the BOOT image: uniLoader (with the kernel, DTB and initramfs inside),
# repacked into the phone's own stock BOOT image so the bootloader accepts it.
#
#   boot/pack-boot.sh <rootfs-boot-dir> <stock-BOOT.img> <stock-dtb> <out.img>
#
# <rootfs-boot-dir>  /boot of the installed rootfs (vmlinuz, initramfs, dtbs/)
# <stock-BOOT.img>   BOOT image read from your own phone (not distributed here)
# <stock-dtb>        the DTB taken from that image's DTBH table
#                    (boot/dtbh.py unpack), packed back as chip 3, rev 255
# Needs: git, make, aarch64-linux-gnu-gcc, python3, magiskboot in PATH.
set -eu
UNILOADER_GIT=https://github.com/ivoszbg/uniLoader.git
UNILOADER_REF=974f08b
HERE=$(cd "$(dirname "$0")" && pwd)
BOOT=$(realpath "$1"); STOCK=$(realpath "$2"); DTB=$(realpath "$3"); OUT=$(realpath "$4")
LIMIT=32000000   # BOOT partition payload limit

T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
git clone -q "$UNILOADER_GIT" "$T/uniLoader"
cd "$T/uniLoader"
git checkout -q "$UNILOADER_REF"
for p in "$HERE"/uniloader-patches/*.patch; do git apply "$p"; done
mkdir -p blob
cp "$BOOT/vmlinuz" blob/Image
cp "$BOOT/dtbs/exynos/exynos7885-a7y18lte.dtb" blob/dtb
cp "$BOOT/initramfs" blob/ramdisk
make -s ARCH=aarch64 CROSS_COMPILE=aarch64-linux-gnu- jackpotlte_defconfig
make -s ARCH=aarch64 CROSS_COMPILE=aarch64-linux-gnu- -j"$(nproc)"
size=$(stat -c %s uniLoader)
[ "$size" -lt "$LIMIT" ] || { echo "uniLoader is $size bytes, over the BOOT limit" >&2; exit 1; }

mkdir "$T/img" && cd "$T/img"
cp "$STOCK" BOOT.img
magiskboot unpack BOOT.img >/dev/null
cp "$T/uniLoader/uniLoader" kernel
python3 -I "$HERE/dtbh.py" pack extra "$DTB:3:255"
magiskboot repack BOOT.img "$OUT" >/dev/null

# Check that the payload and DTBH table really are inside the result.
mkdir check && cd check
magiskboot unpack "$OUT" >/dev/null
cat kernel kernel_dtb 2>/dev/null | cmp - "$T/uniLoader/uniLoader"
cmp extra ../extra
sha256sum "$OUT"
