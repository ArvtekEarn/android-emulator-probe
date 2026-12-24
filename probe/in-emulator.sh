#!/usr/bin/env bash
# Round 7: does changing the phone's language work without a reboot of the emulator?
set -u; mkdir -p out; . probe/system-locale.sh
{ echo "before: $(adb shell am get-config | head -1)"; set_system_locale ar-EG; adb shell getprop persist.sys.locale
  adb shell am start -W -a android.settings.SETTINGS; adb shell uiautomator dump /sdcard/u.xml; adb shell cat /sdcard/u.xml | grep -o 'text="[^"]*"' | head -12; } 2>&1 | tee out/action-report.txt
