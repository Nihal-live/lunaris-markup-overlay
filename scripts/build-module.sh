#!/usr/bin/env bash
# Rebuilds the KernelSU/Magisk module zip in dist/
set -euo pipefail

cd "$(dirname "$0")/.."

for f in prebuilt/LunarisMarkupOverlay.apk prebuilt/LunarisMarkup.apk; do
    if [ ! -f "$f" ]; then
        echo "error: $f missing; run scripts/build.sh and make sure prebuilt/LunarisMarkup.apk exists" >&2
        exit 1
    fi
done

mkdir -p dist module/system/system_ext/overlay
cp prebuilt/LunarisMarkupOverlay.apk module/system/system_ext/overlay/LunarisMarkupOverlay.apk
cp prebuilt/LunarisMarkup.apk module/LunarisMarkup.apk
chmod 0644 module/LunarisMarkup.apk
chmod 0755 module/service.sh

OUT="dist/LunarisMarkupOverlay-KernelSU-Magisk.zip"
rm -f "$OUT"
(cd module && zip -r -9 "../$OUT" . -x '.*' >/dev/null)
echo "Built $OUT"
