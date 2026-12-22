#!/usr/bin/env bash
# Boots an Android emulator on a CI runner and keeps the evidence.
# Usage: boot.sh <api-level> <out-dir>
# Env: EMU_OPTS (emulator options), BOOT_TIMEOUT (seconds a try may take, default 600), TRIES (default 2),
#      CPUS (e.g. "0,1": pin the emulator to these cores), TARGET (default google_apis), PROFILE (default pixel_2).
# Leaves the emulator running on port 5554 when it booted (exit 0); exit 1 when no try booted.
set -u
API=$1; OUT=$2; mkdir -p "$OUT"
EMU_OPTS=${EMU_OPTS:--no-window -gpu swiftshader_indirect -noaudio -no-boot-anim -camera-back none}
BOOT_TIMEOUT=${BOOT_TIMEOUT:-600}; TRIES=${TRIES:-2}; CPUS=${CPUS:-}; TARGET=${TARGET:-google_apis}; PROFILE=${PROFILE:-pixel_2}
SDK=${ANDROID_HOME:?ANDROID_HOME is not set}
export PATH="$SDK/cmdline-tools/latest/bin:$SDK/platform-tools:$SDK/emulator:$PATH"
export ANDROID_AVD_HOME="$HOME/.android/avd"; mkdir -p "$ANDROID_AVD_HOME"
IMG="system-images;android-$API;$TARGET;x86_64"
note() { echo "$*" | tee -a "$OUT/boot-report.txt"; }

{
  echo "date: $(date -u +%FT%TZ)"
  echo "runner image: ${ImageOS:-?} ${ImageVersion:-?}  runner: ${RUNNER_NAME:-?} ${RUNNER_ARCH:-?}"
  echo "cpu: $(nproc) x $(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2)"
  echo "virtualisation flags (vmx/svm) in cpuinfo: $(grep -c -E 'vmx|svm' /proc/cpuinfo)"
  echo "memory: $(free -m | awk '/Mem:/{print $2" MB total, "$7" MB available"}')"
  echo "disk: $(df -h / | awk 'NR==2{print $4" free of "$2}')"
  echo "/dev/kvm: $(ls -l /dev/kvm 2>&1)"
  echo "kvm readable+writable by this user: $([ -r /dev/kvm ] && [ -w /dev/kvm ] && echo yes || echo NO)"
  echo "kernel: $(uname -r)"
} > "$OUT/preflight.txt" 2>&1
cat "$OUT/preflight.txt"

yes | sdkmanager --licenses > /dev/null 2>&1
T0=$(date +%s)
if ! sdkmanager --install platform-tools emulator "$IMG" > "$OUT/sdkmanager.txt" 2>&1; then
  note "sdkmanager failed: $(tail -3 "$OUT/sdkmanager.txt" | tr '\n' ' ')"; exit 1
fi
note "sdk install: $(( $(date +%s) - T0 )) s; emulator $(grep -m1 Pkg.Revision "$SDK/emulator/source.properties" | cut -d= -f2); image $IMG rev $(grep -m1 Pkg.Revision "$SDK/system-images/android-$API/$TARGET/x86_64/source.properties" | cut -d= -f2)"
emulator -accel-check > "$OUT/accel-check.txt" 2>&1; note "accel-check: $(tail -1 "$OUT/accel-check.txt")"

echo no | avdmanager create avd --force -n test --package "$IMG" --device "$PROFILE" > "$OUT/avdmanager.txt" 2>&1 \
  || { note "avdmanager failed: $(tail -3 "$OUT/avdmanager.txt" | tr '\n' ' ')"; exit 1; }
printf 'hw.cpu.ncore=2\n' >> "$ANDROID_AVD_HOME/test.avd/config.ini"

for try in $(seq 1 "$TRIES"); do
  T0=$(date +%s)
  # shellcheck disable=SC2086
  if [ -n "$CPUS" ]; then taskset -c "$CPUS" emulator -port 5554 -avd test $EMU_OPTS > "$OUT/emulator-$try.log" 2>&1 &
  else emulator -port 5554 -avd test $EMU_OPTS > "$OUT/emulator-$try.log" 2>&1 &
  fi
  EMU_PID=$!
  booted=0; seen=0
  while [ $(( $(date +%s) - T0 )) -lt "$BOOT_TIMEOUT" ]; do
    if ! kill -0 $EMU_PID 2>/dev/null; then note "try $try: the emulator process ended after $(( $(date +%s) - T0 )) s"; break; fi
    if [ $seen = 0 ] && adb devices | grep -q '^emulator-5554'; then seen=1; note "try $try: adb sees the device after $(( $(date +%s) - T0 )) s"; fi
    if [ "$(adb -s emulator-5554 shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; then booted=1; break; fi
    sleep 2
  done
  S=$(( $(date +%s) - T0 ))
  if [ $booted = 1 ]; then
    note "try $try: booted in $S s (API $(adb -s emulator-5554 shell getprop ro.build.version.sdk | tr -d '\r'))"
    echo "::notice title=emulator boot::API $API try $try: booted in $S s"
    adb -s emulator-5554 shell input keyevent 82
    for k in window_animation_scale transition_animation_scale animator_duration_scale; do adb -s emulator-5554 shell settings put global $k 0.0; done
    exit 0
  fi
  note "try $try: NOT booted after $S s; adb devices: $(adb devices | tail -n +2 | tr '\n' ' '); last emulator lines: $(tail -5 "$OUT/emulator-$try.log" | tr '\n' '|' | cut -c1-600)"
  echo "::warning title=emulator boot::API $API try $try: not booted after $S s"
  adb -s emulator-5554 emu kill > /dev/null 2>&1; sleep 5; kill -9 $EMU_PID 2>/dev/null; pkill -9 -f qemu-system 2>/dev/null; adb kill-server > /dev/null 2>&1; sleep 3
done
echo "::error title=emulator boot::API $API: no boot in $TRIES tries of $BOOT_TIMEOUT s"
exit 1
