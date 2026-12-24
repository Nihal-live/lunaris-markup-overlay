# Lunaris Markup Overlay

A tiny prebuilt Runtime Resource Overlay (RRO) that makes Android's SystemUI open
**Lunaris Markup** (`org.lunaris.markup`) when you tap **Edit** on a screenshot,
taking the place of Google Markup (`com.google.android.markup`) or whatever editor
the ROM ships with.

The repo also ships the **prebuilt Lunaris Markup app** (`prebuilt/LunarisMarkup.apk`)
so implementers do not have to build it separately.

It overrides two SystemUI string resources:

| Resource | Value |
| --- | --- |
| `config_screenshotEditor` | `org.lunaris.markup/org.lunaris.markup.MarkupActivity` |
| `config_preferredScreenshotEditor` | `org.lunaris.markup/org.lunaris.markup.MarkupActivity` |

The overlay is static (`isStatic=true`), not mutable, targets `com.android.systemui`,
and uses `android:priority="100"` in the `system_ext` partition, so it outranks
Google Markup overlays that devices usually ship in `product` / `vendor` / `odm`.
Partition priority order: `system < vendor < odm < oem < product < system_ext`.

## Requirements

- Android 11+ (API 30+) for the overlay
- **Bundled Lunaris Markup APK requires Android 16 (API 36)**: `prebuilt/LunarisMarkup.apk`
  was extracted from a Lunaris AOSP Android 16 build (`versionCode 36`, `minSdk 36`,
  package `org.lunaris.markup`). On older ROMs build Lunaris Markup from source instead:
  [Lunaris-AOSP/packages_apps_LunarisMarkup](https://github.com/Lunaris-AOSP/packages_apps_LunarisMarkup)
  (Apache-2.0).
- No dependency on Google Markup; Google Markup can be removed/disabled (see below)

## Repository layout

```
AndroidManifest.xml              RRO manifest (package com.lunarismarkup.overlay, target com.android.systemui)
res/values/config.xml            the two overridden resources
prebuilt/LunarisMarkupOverlay.apk signed RRO overlay APK
prebuilt/LunarisMarkup.apk       prebuilt Lunaris Markup app (org.lunaris.markup, Android 16)
signing/overlay.jks              public test signing key for the overlay (store/key password: android)
scripts/build.sh                 rebuilds the prebuilt overlay APK
scripts/build-module.sh          rebuilds the KernelSU/Magisk module zip
Android.bp                       Soong modules: LunarisMarkupOverlay + LunarisMarkup
module/                          KernelSU/Magisk module source
dist/LunarisMarkupOverlay-KernelSU-Magisk.zip  flashable root module (overlay + Lunaris Markup apk)
```

## Why an overlay and not a direct SystemUI edit?

- **Portable and clean:** the RRO works across ROMs and Android versions, is easy to
  include with `PRODUCT_PACKAGES` or `PRODUCT_COPY_FILES`, and easy to remove. It does
  not touch SystemUI source, so no merge conflicts when updating the ROM.
- **Direct SystemUI editing is unreliable:** changing SystemUI's default
  `config_screenshotEditor` in `frameworks/base/packages/SystemUI/res/values/config.xml`
  only works when building from source, and runtime static overlays (such as a device
  overlay pointing at Google Markup) are applied *on top of* the base resources, so
  they still win. `android:priority` + partition order is what decides the winner.
- Lunaris Markup's own README recommends using a resource overlay to point SystemUI
  at it.

## Include in a ROM build

1. Clone this repo into the source tree:

   ```sh
   git clone https://github.com/Nihal-live/lunaris-markup-overlay packages/overlays/LunarisMarkupOverlay
   ```

2. Add both modules to your product makefile:

   ```make
   PRODUCT_PACKAGES += \
       LunarisMarkupOverlay \
       LunarisMarkup
   ```

   `Android.bp` contains two `android_app_import` modules, both with
   `certificate: "presigned"` and `system_ext_specific: true`:
   `LunarisMarkupOverlay` (the RRO) and `LunarisMarkup` (the app).
   If your ROM has no `system_ext` partition, change both to `product_specific: true`.
   If you already build Lunaris Markup from source (or need an older-Android build),
   use that instead and remove the `LunarisMarkup` import from `Android.bp`.

3. If your ROM ships its own overlay that points SystemUI at Google Markup (for
   example a Pixel-style `ScreenshotEditorOverlay`), remove that overlay or make sure
   this one wins. With this overlay in `system_ext` at priority 100, it usually wins
   automatically, but removing the old one avoids duplicate/conflicting overlays.

4. Rebuild the ROM.

Without Soong, copy both APKs directly:

```make
PRODUCT_COPY_FILES += \
    packages/overlays/LunarisMarkupOverlay/prebuilt/LunarisMarkupOverlay.apk:$(TARGET_COPY_OUT_SYSTEM_EXT)/overlay/LunarisMarkupOverlay.apk \
    packages/overlays/LunarisMarkupOverlay/prebuilt/LunarisMarkup.apk:$(TARGET_COPY_OUT_SYSTEM_EXT)/app/LunarisMarkup/LunarisMarkup.apk
```

## Removing / deleting Google Markup

An RRO has no executable code (`hasCode=false`) and cannot uninstall, disable, or
hide another package. The overlay alone already makes SystemUI ignore Google Markup
and launch Lunaris Markup instead. To truly remove Google Markup from a ROM, use one
of these:

### 1. ROM build (recommended for ROM maintainers)

Google Markup is normally added by GApps (`MarkupGoogle`, package
`com.google.android.markup`), not by AOSP. There is no generic Soong directive to
subtract a package from GApps — remove it where GApps adds it:

- If GApps are integrated into your tree: remove `MarkupGoogle` /
  `com.google.android.markup` from the GApps product makefiles or package list
  (e.g. `vendor/gapps`, `vendor/google`, etc.), and do not add it to
  `PRODUCT_PACKAGES`.
- If you use a GApps package configuration (MindTheGapps/OpenGApps style): use its
  config to skip Markup, or exclude the Markup package.
- If GApps are flashed as a prebuilt zip: remove the Markup APK from the zip or use a
  GApps build that excludes it.
- `LunarisMarkup` is already provided by this repo's `Android.bp`.

The overlay plus excluding Google Markup from GApps is the cleanest result.

### 2. Root module (KernelSU / Magisk) — no ROM rebuild needed

`dist/LunarisMarkupOverlay-KernelSU-Magisk.zip` is a ready module for rooted ROMs. It
contains:

- `system/system_ext/overlay/LunarisMarkupOverlay.apk` — the overlay
- `LunarisMarkup.apk` — the prebuilt Lunaris Markup app
- `service.sh` — runs after boot, disables Google Markup for every user, and installs
  the bundled Lunaris Markup app if the ROM does not already ship it:

  ```sh
  MODDIR=${0%/*}
  until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done
  sleep 5
  USERS="$(pm list users 2>/dev/null | sed -n 's/.*UserInfo{\([0-9][0-9]*\):.*/\1/p')"
  for user in $USERS; do
      pm disable-user --user "$user" com.google.android.markup >/dev/null 2>&1
  done
  if ! pm list packages org.lunaris.markup 2>/dev/null | grep -q .; then
      pm install -r "$MODDIR/LunarisMarkup.apk" >/dev/null 2>&1
  fi
  for user in $USERS; do
      pm enable --user "$user" org.lunaris.markup >/dev/null 2>&1
  done
  ```

Install: open KernelSU/Magisk → Modules → Install from storage → pick the zip →
reboot. Requirements: the device is rooted with KernelSU/Magisk, and it runs
Android 16 if you rely on the bundled Lunaris Markup APK (on older Android build
Lunaris Markup from source and install it first; the module skips the bundled app
if `org.lunaris.markup` is already installed).

Notes:
- On a stock read-only system, the module can only **disable** Google Markup, not
  delete it from the partition. It re-runs every boot, so a GApps update that
  re-enables Google Markup gets corrected on the next boot.
- Without the module, you can do the same manually from root:
  `su -c 'pm disable-user --user 0 com.google.android.markup'`.

### 3. Code inside a normal APK

Not viable — an ordinary app cannot uninstall or disable another app without root or
system privileges, and an RRO has no code at all.

## Rebuilding the prebuilt APK

Requires `aapt2`, `zipalign`, `apksigner` and `keytool` (available in Termux or the
Android build environment).

```sh
# On a device, framework-res.apk can be used as the resource include:
ANDROID_JAR=/system/framework/framework-res.apk ./scripts/build.sh

# Then rebuild the KernelSU/Magisk module zip (requires zip):
./scripts/build-module.sh
```

## Notes

- `prebuilt/LunarisMarkup.apk` comes from
  [Lunaris-AOSP/packages_apps_LunarisMarkup](https://github.com/Lunaris-AOSP/packages_apps_LunarisMarkup)
  (Apache-2.0, Copyright Lunaris AOSP); it is included unmodified and signed with
  Lunaris's key.
- This repo does not bundle Google Markup.
- License: Apache-2.0
