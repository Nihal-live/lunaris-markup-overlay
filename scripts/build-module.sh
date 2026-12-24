#!/usr/bin/env bash
# Rebuilds the KernelSU/Magisk module zip in dist/
set -euo pipefail

cd "$(dirname "$0")/.."

if [ ! -f "prebuilt/LunarisMarkupOverlay.apk" ]; then
    echo "error: prebuilt/LunarisMarkupOverlay.apk missing; run scripts/build.sh first" >&2
    exit 1
fi

mkdir -p dist module/system/system_ext/overlay
cp prebuilt/LunarisMarkupOverlay.apk module/system/system_ext/overlay/LunarisMarkupOverlay.apk

OUT="dist/LunarisMarkupOverlay-KernelSU-Magisk.zip"
rm -f "$OUT"
(cd module && zip -r -9 "../$OUT" . -x '.*' >/dev/null)
echo "Built $OUT"
