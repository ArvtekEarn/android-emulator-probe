#!/usr/bin/env bash
# Rehearses the screen helpers of ui.sh on Android's own screens (no app is installed): the save dialog, the file picker,
# the status bar in demo mode, a share from the Files app. Everything goes to $OUT.
set -u
OUT=${OUT:-ci-out}; mkdir -p out "$OUT"; REPORT=out/action-report.txt; : > "$REPORT"
say() { echo "$(date -u +%T) $*" | tee -a "$REPORT"; }
. probe/ui.sh
say "script reached: API $(adb shell getprop ro.build.version.sdk | tr -d '\r')"
clean_bar
adb shell am start -W -a android.settings.SETTINGS >/dev/null; sleep 3; shot bar-1; clean_bar; shot bar-2; demo exit; sleep 1; clean_bar; shot bar-3; adb shell am broadcast -a com.android.systemui.demo -e command clock -e hhmm 1000 | tee -a "$REPORT"; adb logcat -d | grep -i demo | tail -20 | tee -a "$REPORT"; shot bar-4
echo hello > sample.zip; adb push sample.zip /sdcard/Download/sample.zip >/dev/null
adb shell "am start -W -a android.intent.action.CREATE_DOCUMENT -c android.intent.category.OPENABLE -t application/pdf --es android.intent.extra.TITLE 'Bob - chat record.pdf'" >/dev/null
if wait_text 'SAVE|Save' 40; then keep_ui save-dialog; tap_text 'SAVE|Save'; sleep 4; keep_ui after-save; fi
say "after save: $(adb shell "find /sdcard/ -name 'Bob*'" | tr -d '\r' | tr '\n' ' ')"
adb shell input keyevent KEYCODE_HOME; sleep 1
adb shell "am start -W -a android.intent.action.OPEN_DOCUMENT -c android.intent.category.OPENABLE -t '*/*' --ez android.intent.extra.ALLOW_MULTIPLE true" >/dev/null
wait_text 'sample.zip' 25 && say "picker shows the pushed file"; keep_ui picker
tap_text 'sample.zip' 5; sleep 3; keep_ui after-pick
adb shell input keyevent KEYCODE_HOME; sleep 1
adb shell pm list packages -f 2>/dev/null | grep -iE 'webview|chrome|documentsui' | tee -a "$REPORT"
files_share sample.zip; say "after files_share: $(adb shell dumpsys activity activities | grep -m1 -i topResumed | tr -d '\r')"
adb shell cmd overlay enable com.android.internal.systemui.navbar.threebutton 2>&1 | tee -a "$REPORT"; sleep 4; shot three-buttons
adb shell cmd overlay enable com.android.internal.systemui.navbar.gestural 2>&1 | tee -a "$REPORT"
say done
