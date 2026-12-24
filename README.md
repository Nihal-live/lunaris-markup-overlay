# Lunaris Markup Overlay

Makes the screenshot editor in Android open Lunaris Markup instead of Google Markup.
It is just a resource overlay (RRO) for SystemUI, so the only thing it changes is
which editor SystemUI launches when you hit Edit on a screenshot.

Two prebuilt APKs are in the repo:

- `prebuilt/LunarisMarkupOverlay.apk` – the overlay
- `prebuilt/LunarisMarkup.apk` – Lunaris Markup app (`org.lunaris.markup`)

The overlay sets `config_screenshotEditor` and `config_preferredScreenshotEditor` to
`org.lunaris.markup/org.lunaris.markup.MarkupActivity`. It targets
`com.android.systemui`, is static, and has priority 100. It goes into `system_ext`,
which has the highest partition priority (`system < vendor < odm < oem < product < system_ext`),
so it beats the Google Markup overlay that most devices ship in product or vendor.

I went with an overlay instead of editing SystemUI directly because runtime overlays
get applied on top of SystemUI's resources. If a ROM already has an overlay pointing
at Google Markup, changing SystemUI's default value in source won't do anything. The
overlay also doesn't need any SystemUI changes, so it won't conflict when the ROM is
updated.

## Requirements

The overlay works on Android 11+.

The bundled `prebuilt/LunarisMarkup.apk` comes from an Android 16 build and has
`minSdk 36`, so it only works on Android 16 ROMs. On older Android versions, build
Lunaris Markup from
[Lunaris-AOSP/packages_apps_LunarisMarkup](https://github.com/Lunaris-AOSP/packages_apps_LunarisMarkup)
and use that APK instead.

## Adding it to a ROM

1. Clone this repo into your source tree:

   ```sh
   git clone https://github.com/Nihal-live/lunaris-markup-overlay packages/overlays/LunarisMarkupOverlay
   ```

2. Add both modules to your product makefile:

   ```make
   PRODUCT_PACKAGES += \
       LunarisMarkupOverlay \
       LunarisMarkup
   ```

3. Rebuild the ROM.

`Android.bp` defines two `android_app_import` modules, `LunarisMarkupOverlay` and
`LunarisMarkup`, both with `certificate: "presigned"` and
`system_ext_specific: true`. If your ROM doesn't have a `system_ext` partition,
change both to `product_specific: true`.

If you already build Lunaris Markup from source, or you're on Android < 16, remove
the `LunarisMarkup` import from `Android.bp` and use your own package instead.

If your ROM has its own overlay that points SystemUI at Google Markup (Pixel-style
`ScreenshotEditorOverlay` for example), remove it. This overlay should win because
of the priority and partition, but leaving both around is messy.

Without Soong, you can just copy the APKs in your product makefile:

```make
PRODUCT_COPY_FILES += \
    packages/overlays/LunarisMarkupOverlay/prebuilt/LunarisMarkupOverlay.apk:$(TARGET_COPY_OUT_SYSTEM_EXT)/overlay/LunarisMarkupOverlay.apk \
    packages/overlays/LunarisMarkupOverlay/prebuilt/LunarisMarkup.apk:$(TARGET_COPY_OUT_SYSTEM_EXT)/app/LunarisMarkup/LunarisMarkup.apk
```

## About Google Markup

Adding this to a build does **not** delete or disable Google Markup. If GApps installs
`com.google.android.markup`, that app stays in the ROM. The overlay only makes
SystemUI use Lunaris Markup for screenshots, so Google Markup just sits there unused
for editing.

If you actually want Google Markup out of your build, remove `MarkupGoogle` /
`com.google.android.markup` from your GApps package or product makefiles. That is
GApps stuff, not something this repo can do from here.

## Rebuilding the overlay APK

You need `aapt2`, `zipalign`, `apksigner` and `keytool`. In Termux or on a device you
can point `ANDROID_JAR` at the system `framework-res.apk`:

```sh
ANDROID_JAR=/system/framework/framework-res.apk ./scripts/build.sh
```

The signing key in `signing/overlay.jks` is just a public test key. Password is
`android` for both store and key.

## Credits

`prebuilt/LunarisMarkup.apk` is from
[Lunaris-AOSP/packages_apps_LunarisMarkup](https://github.com/Lunaris-AOSP/packages_apps_LunarisMarkup),
Apache-2.0, Copyright Lunaris AOSP. The APK is included as-is and is signed with
Lunaris's key.

Repo is Apache-2.0 too.
