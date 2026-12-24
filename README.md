# Lunaris Markup Overlay

Overlay for SystemUI that makes the screenshot editor open Lunaris Markup instead of
Google Markup. The repo has two prebuilt APKs: the overlay
(`prebuilt/LunarisMarkupOverlay.apk`) and Lunaris Markup itself
(`prebuilt/LunarisMarkup.apk`).

The overlay sets `config_screenshotEditor` and `config_preferredScreenshotEditor` to
`org.lunaris.markup/org.lunaris.markup.MarkupActivity`. It targets
`com.android.systemui` and installs in `system_ext` with priority 100.

## Repo layout

```
lunaris-markup-overlay/
├── Android.bp                          Soong modules: LunarisMarkupOverlay + LunarisMarkup
├── AndroidManifest.xml                 overlay manifest (package com.lunarismarkup.overlay)
├── res/
│   └── values/
│       └── config.xml                  the two SystemUI string overrides
├── prebuilt/
│   ├── LunarisMarkupOverlay.apk        signed overlay APK
│   └── LunarisMarkup.apk               Lunaris Markup app
├── scripts/
│   └── build.sh                        rebuilds prebuilt/LunarisMarkupOverlay.apk
├── signing/
│   └── overlay.jks                     test keystore (password: android)
├── LICENSE                             Apache-2.0
└── README.md
```

## Requirements

- Android 11 or newer for the overlay
- Android 16 for the bundled `prebuilt/LunarisMarkup.apk` (it has `minSdk 36`)
- On Android 11–15, build Lunaris Markup from source
  ([Lunaris-AOSP/packages_apps_LunarisMarkup](https://github.com/Lunaris-AOSP/packages_apps_LunarisMarkup))
  and use that APK instead of the bundled one
- Google Markup is not required. It is also not deleted by this repo: if GApps
  installs it, the app stays installed, and the overlay just makes SystemUI use
  Lunaris Markup for screenshots. To remove Google Markup from a build, remove
  `MarkupGoogle` from your GApps package yourself.
- `aapt2`, `zipalign`, `apksigner`, `keytool` only if you rebuild the overlay APK

## Build steps

1. Clone the repo into your ROM tree:

   ```sh
   git clone https://github.com/Nihal-live/lunaris-markup-overlay packages/overlays/LunarisMarkupOverlay
   ```

2. Add the modules to your product makefile:

   ```make
   PRODUCT_PACKAGES += \
       LunarisMarkupOverlay \
       LunarisMarkup
   ```

   If you already build Lunaris Markup from source (or you're on Android 11–15),
   remove the `LunarisMarkup` module from `Android.bp` and keep using your own
   package.

   If your ROM has no `system_ext` partition, change `system_ext_specific: true` to
   `product_specific: true` in `Android.bp` for both modules.

3. Rebuild the ROM.

Without Soong, copy the APKs in your product makefile:

```make
PRODUCT_COPY_FILES += \
    packages/overlays/LunarisMarkupOverlay/prebuilt/LunarisMarkupOverlay.apk:$(TARGET_COPY_OUT_SYSTEM_EXT)/overlay/LunarisMarkupOverlay.apk \
    packages/overlays/LunarisMarkupOverlay/prebuilt/LunarisMarkup.apk:$(TARGET_COPY_OUT_SYSTEM_EXT)/app/LunarisMarkup/LunarisMarkup.apk
```

After boot you can check that the overlay is active:

```sh
adb shell cmd overlay lookup com.android.systemui \
    com.android.systemui:string/config_screenshotEditor
# org.lunaris.markup/org.lunaris.markup.MarkupActivity
```

## Rebuilding the overlay APK

```sh
ANDROID_JAR=/system/framework/framework-res.apk ./scripts/build.sh
```

This rebuilds `prebuilt/LunarisMarkupOverlay.apk` using the test key in
`signing/overlay.jks`. Replace that key with your own for a real build.

## Credits

`prebuilt/LunarisMarkup.apk` is from
[Lunaris-AOSP/packages_apps_LunarisMarkup](https://github.com/Lunaris-AOSP/packages_apps_LunarisMarkup),
Apache-2.0, Copyright Lunaris AOSP, included unmodified. This repo is Apache-2.0.
