#!/bin/sh
# Copy this repository's packages into a pmaports checkout:
#   ci/sync-pmaports.sh /path/to/pmaports
# The device and kernel go to device/testing, the Mesa fork to temp/.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
APORTS=${1:?usage: $0 /path/to/pmaports}
[ -d "$APORTS/device/testing" ] || { echo "not a pmaports checkout: $APORTS" >&2; exit 1; }

for p in device-samsung-a7y18lte linux-samsung-a7y18lte; do
	rm -rf "$APORTS"/device/*/"$p"
	cp -r "$ROOT/$p" "$APORTS/device/testing/$p"
done
mkdir -p "$APORTS/temp"
rm -rf "$APORTS/temp/mesa"
cp -r "$ROOT/mesa-a7y18lte" "$APORTS/temp/mesa"
echo "synced into $APORTS"
