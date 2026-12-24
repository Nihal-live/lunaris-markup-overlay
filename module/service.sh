#!/system/bin/sh
# Disables Google Markup for all users after boot. The overlay APK shipped in
# system/system_ext/overlay already makes SystemUI launch Lunaris Markup; this
# script hides Google Markup because GApps installs it on a read-only partition
# and it cannot literally be uninstalled without rebuilding the ROM.

# Wait until Android has finished booting so `pm` and package state are ready.
until [ "$(getprop sys.boot_completed)" = "1" ]; do
    sleep 2
done

# Give PackageManager a moment to settle after boot.
sleep 5

USERS="$(pm list users 2>/dev/null | sed -n 's/.*UserInfo{\([0-9][0-9]*\):.*/\1/p')"

for user in $USERS; do
    # Disable Google Markup (harmless if it is not installed).
    pm disable-user --user "$user" com.google.android.markup >/dev/null 2>&1
    # Make sure Lunaris Markup is enabled.
    pm enable --user "$user" org.lunaris.markup >/dev/null 2>&1
done
