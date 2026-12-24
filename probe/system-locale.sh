# Sourced by a test script. set_system_locale <tag>: changes the phone's language and waits until Android is up again.
set_system_locale() {
  local i before
  adb root > /dev/null 2>&1; sleep 3; adb wait-for-device
  before=$(adb shell pidof system_server | tr -d '\r')
  adb shell "setprop persist.sys.locale $1; settings put system system_locales $1; setprop sys.boot_completed 0; setprop ctl.restart zygote"
  for i in $(seq 1 60); do
    sleep 3
    if [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && [ "$(adb shell pidof system_server | tr -d '\r')" != "$before" ]; then break; fi
  done
  sleep 10; adb shell input keyevent 82
  echo "system language: $(adb shell am get-config 2>/dev/null | head -1 | tr -d '\r') after $((i * 3)) s"
}
