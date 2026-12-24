#!/usr/bin/env bash
# Rebuilds prebuilt/LunarisMarkupOverlay.apk
set -euo pipefail

cd "$(dirname "$0")/.."

ANDROID_JAR="${ANDROID_JAR:-/system/framework/framework-res.apk}"
KEYSTORE="signing/overlay.jks"
OUT="prebuilt/LunarisMarkupOverlay.apk"
TMPDIR="$(mktemp -d)"
trap 'rm -rf "$TMPDIR"' EXIT

if [ ! -f "$ANDROID_JAR" ]; then
    echo "error: resource include not found: $ANDROID_JAR" >&2
    echo "Set ANDROID_JAR to a framework-res.apk / android.jar" >&2
    exit 1
fi

aapt2 compile --dir res -o "$TMPDIR/compiled.zip"

aapt2 link -o "$TMPDIR/unsigned.apk" \
    -I "$ANDROID_JAR" \
    --manifest AndroidManifest.xml \
    "$TMPDIR/compiled.zip" \
    --min-sdk-version 30 \
    --target-sdk-version 36 \
    --version-code 1 \
    --version-name 1.0

zipalign -f -p 4 "$TMPDIR/unsigned.apk" "$TMPDIR/aligned.apk"

if [ ! -f "$KEYSTORE" ]; then
    mkdir -p signing
    keytool -genkeypair \
        -keystore "$KEYSTORE" \
        -alias lunarismarkup \
        -keyalg RSA -keysize 2048 -validity 10000 \
        -storepass android -keypass android \
        -dname "CN=Lunaris Markup Overlay"
fi

apksigner sign \
    --v1-signing-enabled=true \
    --v2-signing-enabled=true \
    --v3-signing-enabled=true \
    --min-sdk-version 23 \
    --ks "$KEYSTORE" \
    --ks-pass pass:android \
    --key-pass pass:android \
    --out "$OUT" \
    "$TMPDIR/aligned.apk"

rm -f "$OUT.idsig"
apksigner verify "$OUT"
echo "Built $OUT"
