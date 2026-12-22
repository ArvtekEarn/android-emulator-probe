#!/usr/bin/env bash
# Rehearses the screen helpers of ui.sh on Android's own screens (no app is installed): the save dialog, the file picker,
# a WebView page, the status bar in demo mode, a share sent to a component. Everything goes to $OUT.
set -u
OUT=${OUT:-ci-out}; mkdir -p out "$OUT"; REPORT=out/action-report.txt; : > "$REPORT"
say() { echo "$(date -u +%T) $*" | tee -a "$REPORT"; }
. probe/ui.sh
say "script reached: API $(adb shell getprop ro.build.version.sdk | tr -d '\r')"
clean_bar
adb shell am start -W -a android.settings.SETTINGS >/dev/null; sleep 3; shot settings-demo-bar
echo hello > sample.zip; adb push sample.zip /sdcard/Download/sample.zip >/dev/null
adb shell "am start -W -a android.intent.action.CREATE_DOCUMENT -c android.intent.category.OPENABLE -t application/pdf --es android.intent.extra.TITLE 'Bob - chat record.pdf'" >/dev/null
if wait_text 'SAVE|Save' 40; then keep_ui save-dialog; tap_text 'SAVE|Save'; sleep 4; keep_ui after-save; fi
say "after save: $(adb shell "find /sdcard/ -name 'Bob*'" | tr -d '\r' | tr '\n' ' ')"
adb shell input keyevent KEYCODE_HOME; sleep 1
adb shell "am start -W -a android.intent.action.OPEN_DOCUMENT -c android.intent.category.OPENABLE -t '*/*' --ez android.intent.extra.ALLOW_MULTIPLE true" >/dev/null
wait_text 'sample.zip' 25 && say "picker shows the pushed file"; keep_ui picker
tap_text 'sample.zip' 5; sleep 3; keep_ui after-pick
adb shell input keyevent KEYCODE_HOME; sleep 1
cat > t.html <<'H'
<meta name=viewport content="width=device-width"><h1>Hello page</h1><button onclick="this.textContent='Pressed ok'">Save</button><p>PDF ready: 3 pages</p>
H
adb push t.html /data/local/tmp/t.html >/dev/null; adb shell chmod 644 /data/local/tmp/t.html
B64=$(base64 -w0 t.html)
adb shell "am start -W -n org.chromium.webview_shell/.WebViewBrowserActivity -a android.intent.action.VIEW -d 'data:text/html;base64,$B64'" 2>&1 | tee -a "$REPORT"
sleep 5; wait_text 'PDF ready: [0-9]+ pages' 20 && say "text of a WebView page found"; tap_text Save 5 && wait_text 'Pressed ok' 10 && say "button in a WebView page tapped"
keep_ui webview
adb shell cmd overlay enable com.android.internal.systemui.navbar.threebutton 2>&1 | tee -a "$REPORT"; sleep 4; shot three-buttons
adb shell cmd overlay enable com.android.internal.systemui.navbar.gestural 2>&1 | tee -a "$REPORT"
say done
