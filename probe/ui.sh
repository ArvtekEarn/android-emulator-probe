# Helpers to drive an Android screen over adb: sourced by a test script that defines say() and OUT.
# Rehearsed without the app in the public android-emulator-probe repo (free minutes).
shot() { adb exec-out screencap -p > "$OUT/$1.png" && say "screenshot $1.png"; }
# centre of the first on-screen element whose text or description matches $1 (extended regex, whole text); empty when there is none
find_text() {
  adb shell rm -f /sdcard/ui.xml; timeout 40 adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1
  adb exec-out cat /sdcard/ui.xml 2>/dev/null | tr '>' '\n' | grep -E "(text|content-desc)=\"($1)\"" \
    | sed -E 's/.*bounds="\[([0-9]+),([0-9]+)\]\[([0-9]+),([0-9]+)\]".*/\1 \2 \3 \4/' \
    | awk 'NF==4 && $3>$1 && $4>$2 {print int(($1+$3)/2), int(($2+$4)/2); exit}'
}
wait_text() { # $1 = regex, $2 = seconds (default 30)
  local end=$((SECONDS + ${2:-30}))
  while [ $SECONDS -lt $end ]; do if [ -n "$(find_text "$1")" ]; then return 0; fi; sleep 1; done
  say "not on screen after ${2:-30} s: $1"; keep_ui "missing-$SECONDS"; return 1
}
tap_text() { # $1 = regex, $2 = seconds (default 20)
  local xy end=$((SECONDS + ${2:-20}))
  while [ $SECONDS -lt $end ]; do
    xy=$(find_text "$1"); if [ -n "$xy" ]; then adb shell "input tap $xy"; return 0; fi; sleep 1
  done
  say "not on screen, not tapped: $1"; keep_ui "missing-$SECONDS"; return 1
}
keep_ui() { adb exec-out cat /sdcard/ui.xml > "$OUT/ui-$1.xml" 2>/dev/null; adb exec-out screencap -p > "$OUT/ui-$1.png"; }
# clean status bar for store pictures (Android's own demo mode)
demo() { adb shell "am broadcast -a com.android.systemui.demo -e command $*" >/dev/null; }
clean_bar() {
  adb shell settings put global sysui_demo_allowed 1; adb shell settings put global hide_error_dialogs 1
  sleep 3 # SystemUI must have seen the setting, else it drops the commands
  demo enter; sleep 1; demo clock -e hhmm 1000; demo notifications -e visible false; demo battery -e level 100 -e plugged false
  demo network -e mobile hide; demo network -e satellite hide; demo network -e wifi show -e level 4 -e fully true; sleep 1
}
# Share a file of the Download folder from Android's own Files app: long press on $1, then Share. Ends on the system share sheet.
files_share() {
  adb shell "am start -W -a android.intent.action.VIEW -t vnd.android.document/root -d content://com.android.externalstorage.documents/root/primary" >/dev/null 2>&1
  tap_text 'Download' 20; sleep 2
  local xy end=$((SECONDS + 20))
  while [ $SECONDS -lt $end ]; do xy=$(find_text "$1"); [ -n "$xy" ] && break; sleep 1; done
  if [ -z "$xy" ]; then say "Files app: $1 not found"; keep_ui files-missing; return 1; fi
  adb shell "input swipe $xy $xy 1200"; sleep 2; keep_ui files-selected
  tap_text 'Share' 10; sleep 4; keep_ui files-share-sheet
}
