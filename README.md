# Lunaris Markup Overlay

A tiny prebuilt Runtime Resource Overlay (RRO) that makes Android's SystemUI open
**Lunaris Markup** (`org.lunaris.markup`) when you tap **Edit** on a screenshot,
taking the place of Google Markup (`com.google.android.markup`) or whatever editor
the ROM ships with.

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

- Android 11+ (API 30+)
- Lunaris Markup installed and enabled: `org.lunaris.markup` — build it from
  [Lunaris-AOSP/packages_apps_LunarisMarkup](https://github.com/Lunaris-AOSP/packages_apps_LunarisMarkup)
  or add that repo to your ROM tree (`PRODUCT_PACKAGES += LunarisMarkup`)
- No dependency on Google Markup; Google Markup can be removed/disabled (see below)

## Repository layout

```
AndroidManifest.xml              RRO manifest (package com.lunarismarkup.overlay, target com.android.systemui)
res/values/config.xml            the two overridden resources
prebuilt/LunarisMarkupOverlay.apk signed, ready-to-include overlay APK
signing/overlay.jks              public test signing key (store/key password: android)
scripts/build.sh                 rebuilds the prebuilt overlay APK
scripts/build-module.sh          rebuilds the KernelSU/Magisk module zip
Android.bp                       Soong module for ROM integration
module/                          KernelSU/Magisk module source (overlay + service.sh)
dist/LunarisMarkupOverlay-KernelSU-Magisk.zip  flashable root module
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

2. Add the overlay (and Lunaris Markup itself if you do not already have it) to your
   product makefile:

   ```make
   PRODUCT_PACKAGES += \
       LunarisMarkupOverlay \
       LunarisMarkup
   ```

   `Android.bp` uses `android_app_import` with `certificate: "presigned"` and
   `system_ext_specific: true`. If your ROM has no `system_ext` partition, change it
   to `product_specific: true`.

3. If your ROM ships its own overlay that points SystemUI at Google Markup (for
   example a Pixel-style `ScreenshotEditorOverlay`), remove that overlay or make sure
   this one wins. With this overlay in `system_ext` at priority 100, it usually wins
   automatically, but removing the old one avoids duplicate/conflicting overlays.

4. Rebuild the ROM.

Without Soong, copy the APK directly:

```make
PRODUCT_COPY_FILES += \
    packages/overlays/LunarisMarkupOverlay/prebuilt/LunarisMarkupOverlay.apk:$(TARGET_COPY_OUT_SYSTEM_EXT)/overlay/LunarisMarkupOverlay.apk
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
- Add `LunarisMarkup` to `PRODUCT_PACKAGES` so screenshots can open it.

The overlay plus excluding Google Markup from GApps is the cleanest result.

### 2. Root module (KernelSU / Magisk) — no ROM rebuild needed

`dist/LunarisMarkupOverlay-KernelSU-Magisk.zip` is a ready module for rooted ROMs. It
contains:

- `system/system_ext/overlay/LunarisMarkupOverlay.apk` — the overlay
- `service.sh` — runs after boot and disables Google Markup for every user:

  ```sh
  until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done
  sleep 5
  USERS="$(pm list users 2>/dev/null | sed -n 's/.*UserInfo{\([0-9][0-9]*\):.*/\1/p')"
  for user in $USERS; do
      pm disable-user --user "$user" com.google.android.markup >/dev/null 2>&1
      pm enable --user "$user" org.lunaris.markup >/dev/null 2>&1
  done
  ```

Install: open KernelSU/Magisk → Modules → Install from storage → pick the zip →
reboot. Requirements: the device is rooted with KernelSU/Magisk, and Lunaris Markup
is already installed (the module does not include the Lunaris Markup app itself).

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

- This repo contains only the overlay and root-module glue; it does not bundle
  Google Markup or the Lunaris Markup app.
- License: Apache-2.0
