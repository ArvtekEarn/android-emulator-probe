#!/usr/bin/env bash
# Runs as the script of reactivecircus/android-emulator-runner: proves the script was reached.
mkdir -p out
echo "script reached: API $(adb shell getprop ro.build.version.sdk | tr -d '\r'), boot_completed=$(adb shell getprop sys.boot_completed | tr -d '\r')" | tee out/action-report.txt
echo "::notice title=action variant::script reached on API $(adb shell getprop ro.build.version.sdk | tr -d '\r')"
