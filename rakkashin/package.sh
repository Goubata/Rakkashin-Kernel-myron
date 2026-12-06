#!/bin/sh
# Package a built kernel for myron.
#   rakkashin/package.sh <out-dir> <anykernel3-base-dir> <version> [stock-boot.img]
# The control module version comes from control-module/module.prop.
# anykernel3-base-dir: an AnyKernel3 tree with arm64 tools (busybox and
# magiskboot from Magisk; the 32-bit tools of stock AnyKernel3 don't run on
# this SoC). Writes Rakkashin-Kernel-<version>-myron-AnyKernel3.zip and, if a
# stock boot.img is given, Rakkashin-Kernel-<version>-myron-boot.img built
# from it (that one only matches the firmware the stock boot.img came from).
set -e
KSRC=$(cd "$(dirname "$0")/.." && pwd)
OUT=$1 AK=$2 VER=$3 BOOT=$4
[ -f "$OUT/arch/arm64/boot/Image" ] && [ -d "$AK/tools" ] && [ -n "$VER" ] || {
	echo "usage: $0 <out-dir> <anykernel3-base-dir> <version> [stock-boot.img]" >&2; exit 1; }
DEST=$(pwd)
STAGE=$(mktemp -d)
cp -r "$AK"/. "$STAGE"/
rm -f "$STAGE/Image" "$STAGE"/Image.* "$STAGE"/*.zip
cp "$KSRC/rakkashin/anykernel3/anykernel.sh" "$STAGE/anykernel.sh"
cp "$OUT/arch/arm64/boot/Image" "$STAGE/Image"
# control module: shipped inside the kernel zip and on its own
MVER=$(sed -n 's/^version=//p' "$KSRC/rakkashin/control-module/module.prop")
MZIP="$DEST/Rakkashin-Kernel-Control-$MVER-myron.zip"
rm -f "$MZIP"
(cd "$KSRC/rakkashin/control-module" && zip -qr9 "$MZIP" . -x '.git*')
cp "$MZIP" "$STAGE/rakkashin-control.zip"
echo "wrote $(basename "$MZIP")"
(cd "$STAGE" && zip -qr9 "$DEST/Rakkashin-Kernel-$VER-myron-AnyKernel3.zip" . -x '.git*')
rm -rf "$STAGE"
echo "wrote Rakkashin-Kernel-$VER-myron-AnyKernel3.zip"
if [ -n "$BOOT" ]; then
	python3 "$KSRC/rakkashin/repack_boot.py" "$BOOT" "$OUT/arch/arm64/boot/Image" \
		"$DEST/Rakkashin-Kernel-$VER-myron-boot.img"
	echo "wrote Rakkashin-Kernel-$VER-myron-boot.img"
fi
