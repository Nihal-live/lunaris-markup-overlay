# Lunaris Markup Overlay

Static RRO (`com.lunarismarkup.overlay`) for `com.android.systemui` that points the
screenshot editor at Lunaris Markup (`org.lunaris.markup/.MarkupActivity`) instead of
Google Markup (`com.google.android.markup/.AnnotateActivity`) or the ROM default.

The repo also carries the Lunaris Markup APK itself, so a ROM can pull both the app
and the overlay from one place.

## Repo layout

```
lunaris-markup-overlay/
├── Android.bp                          Soong: LunarisMarkupOverlay + LunarisMarkup (android_app_import)
├── AndroidManifest.xml                 overlay APK manifest (package com.lunarismarkup.overlay)
├── res/
│   └── values/
│       └── config.xml                  the two SystemUI string overrides
├── prebuilt/
│   ├── LunarisMarkupOverlay.apk        signed RRO APK (built from res + AndroidManifest.xml)
│   └── LunarisMarkup.apk               Lunaris Markup app (org.lunaris.markup, Android 16 build)
├── scripts/
│   └── build.sh                        rebuilds prebuilt/LunarisMarkupOverlay.apk
├── signing/
│   └── overlay.jks                     test keystore for the overlay (pass: android)
├── LICENSE                             Apache-2.0
└── README.md
```

## What the overlay does

SystemUI reads `config_screenshotEditor` (and `config_preferredScreenshotEditor` on
newer releases) when building the `ACTION_EDIT` intent for a screenshot. Both
resources live in SystemUI's package, so a static RRO in a trusted partition can
override them.

`res/values/config.xml`:

| Resource | Value |
| --- | --- |
| `com.android.systemui:config_screenshotEditor` | `org.lunaris.markup/org.lunaris.markup.MarkupActivity` |
| `com.android.systemui:config_preferredScreenshotEditor` | `org.lunaris.markup/org.lunaris.markup.MarkupActivity` |

`AndroidManifest.xml` bits that matter:

```xml
package="com.lunarismarkup.overlay"
<uses-sdk android:minSdkVersion="30" android:targetSdkVersion="36" />
<application android:hasCode="false" />
<overlay
    android:targetPackage="com.android.systemui"
    android:priority="100"
    android:isStatic="true" />
```

- `hasCode="false"`: it's a resource-only APK (manifest + `resources.arsc`, ~8 KB).
- `isStatic="true"`: preinstalled RROs are enabled at boot by OverlayManagerService,
  no `cmd overlay enable` needed.
- `priority="100"` plus `system_ext`: static overlay priority is `manifest priority`
  plus the partition order. Partition order on Android 16 is
  `system < vendor < odm < oem < product < system_ext`, so an overlay in
  `system_ext` at priority 100 wins over Google Markup overlays that devices ship in
  `product`/`vendor`/`odm` (usually priority 10).
- `targetSdkVersion` only matters for the overlay APK manifest; the build script
  compiles against the device/ROM `framework-res.apk` (`ANDROID_JAR`).

If a ROM also has its own `config_screenshotEditor` overlay (Pixel-style
`ScreenshotEditorOverlay`), remove it. The partition + priority should still win, but
two RROs writing the same keys is not something to leave in a build.

### Why RRO and not SystemUI source changes

Runtime static overlays are applied on top of SystemUI's base APK. Changing the
default `config_screenshotEditor` in
`frameworks/base/packages/SystemUI/res/values/config.xml` won't override an existing
device overlay that points to Google Markup. It also means patching SystemUI for
every ROM update. The RRO is a separate package that targets SystemUI by resource
name, so it survives SystemUI updates as long as the resource names stay the same.

## The Lunaris Markup APK

`prebuilt/LunarisMarkup.apk`:

```
package: org.lunaris.markup
versionName: 16, versionCode: 36
minSdkVersion: 36, targetSdkVersion: 36
signer: Lunaris (CN=Lunaris, O=Lunaris)
activity: org.lunaris.markup/.MarkupActivity
intent-filter: ACTION_EDIT, DEFAULT, scheme content, mimeType image/*
```

It's the unmodified APK from a Lunaris AOSP Android 16 build, signed with Lunaris's
key, so `certificate: "presigned"` works in Soong. Because it has `minSdk 36`, it
only installs on Android 16. For Android 11–15 ROMs, build the app from
[Lunaris-AOSP/packages_apps_LunarisMarkup](https://github.com/Lunaris-AOSP/packages_apps_LunarisMarkup)
and use that build instead; the overlay itself still works down to API 30.

## Adding it to a ROM

1. Clone into the tree:

   ```sh
   git clone https://github.com/Nihal-live/lunaris-markup-overlay \
       packages/overlays/LunarisMarkupOverlay
   ```

2. Add both modules to the product makefile (`device/<vendor>/<device>/<device>.mk`,
   `vendor/<rom>/config/common.mk`, etc.):

   ```make
   PRODUCT_PACKAGES += \
       LunarisMarkupOverlay \
       LunarisMarkup
   ```

3. Rebuild the ROM.

`Android.bp`:

```bp
android_app_import {
    name: "LunarisMarkupOverlay",
    apk: "prebuilt/LunarisMarkupOverlay.apk",
    certificate: "presigned",
    system_ext_specific: true,
}

android_app_import {
    name: "LunarisMarkup",
    apk: "prebuilt/LunarisMarkup.apk",
    certificate: "presigned",
    system_ext_specific: true,
}
```

- `system_ext_specific: true` installs the overlay into `/system_ext/app/...` and the
  app into `/system_ext/app/LunarisMarkup/...`. PackageManager scans both as system
  packages and OverlayManagerService picks up the overlay by its `<overlay>` tag.
  If your ROM has no `system_ext` partition, switch both to
  `product_specific: true` (this still sits above `vendor`/`odm`/`oem`, and the
  overlay keeps priority 100).
- If you already build `LunarisMarkup` from source, drop the second import and keep
  your own package name in `PRODUCT_PACKAGES`.
- No sepolicy changes, permissions, or init scripts are needed. The overlay declares
  no permissions.

Without Soong, copy both APKs:

```make
PRODUCT_COPY_FILES += \
    packages/overlays/LunarisMarkupOverlay/prebuilt/LunarisMarkupOverlay.apk:$(TARGET_COPY_OUT_SYSTEM_EXT)/overlay/LunarisMarkupOverlay.apk \
    packages/overlays/LunarisMarkupOverlay/prebuilt/LunarisMarkup.apk:$(TARGET_COPY_OUT_SYSTEM_EXT)/app/LunarisMarkup/LunarisMarkup.apk
```

### Checking it after boot

```sh
adb shell cmd overlay list com.android.systemui | grep -i lunaris
# [x] com.lunarismarkup.overlay

adb shell cmd overlay lookup com.android.systemui \
    com.android.systemui:string/config_screenshotEditor
# org.lunaris.markup/org.lunaris.markup.MarkupActivity
```

Then take a screenshot and hit Edit; Lunaris Markup should open.

## Google Markup is not removed

Adding this repo to a build does **not** delete or disable Google Markup. If GApps
installs `com.google.android.markup`, the APK stays in the ROM and in the package
list. The overlay only changes SystemUI's editor resource, so Google Markup remains
installed but isn't launched for screenshot editing.

To actually keep Google Markup out of a build, remove `MarkupGoogle` /
`com.google.android.markup` from your GApps package or GApps product makefile before
the build. That's separate from this repo and depends on which GApps package you use.
Don't try to do it from this overlay; an RRO can't uninstall packages.

## Rebuilding the overlay APK

Tools: `aapt2`, `zipalign`, `apksigner`, `keytool` (Termux packages or Android build
tools).

```sh
ANDROID_JAR=/system/framework/framework-res.apk ./scripts/build.sh
```

`scripts/build.sh` does:

1. `aapt2 compile --dir res -o compiled.zip`
2. `aapt2 link` with `AndroidManifest.xml`, the compiled resources, and
   `-I "$ANDROID_JAR"` → `unsigned.apk`
3. `zipalign -p 4`
4. `apksigner sign` with `signing/overlay.jks` (alias `lunarismarkup`, store/key
   password `android`) → `prebuilt/LunarisMarkupOverlay.apk`
5. `apksigner verify`

If `signing/overlay.jks` is missing the script generates a new key. Replace it with
your own key for a real ROM (the keystore in the repo is a public test key). The
module is `certificate: "presigned"`, so it picks up whichever certificate signs the
APK.

To rebuild the Lunaris Markup app itself, use the
[LunarisMarkup source repo](https://github.com/Lunaris-AOSP/packages_apps_LunarisMarkup)
(`PRODUCT_PACKAGES += LunarisMarkup`). That needs the TensorFlow Lite dependencies
from the Lunaris tree, which is why this repo ships the APK prebuilt.

## Credits

`prebuilt/LunarisMarkup.apk` is from
[Lunaris-AOSP/packages_apps_LunarisMarkup](https://github.com/Lunaris-AOSP/packages_apps_LunarisMarkup),
Apache-2.0, Copyright Lunaris AOSP, included unmodified. This repo is Apache-2.0 too.
