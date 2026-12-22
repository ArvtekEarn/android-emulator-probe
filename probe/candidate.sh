#!/usr/bin/env bash
# Boots an Android emulator on a GitHub runner, then runs the script given as $1. Everything goes to $OUT/emulator-boot.txt and
# emulator-N.log, which the workflow uploads: the agents' token cannot read Actions logs, and on 22 Dec 2026 two boots failed
# (API 36, then API 35, with the same emulator and runner image that booted on 21 Dec) without a trace of why.
# Two tries, 5 minutes each; the second without Vulkan, 2 cores and a cold start.
set -u
API=${API:-35}
OUT=${OUT:-ci-out}; mkdir -p "$OUT"
LOG="$OUT/emulator-boot.txt"; : > "$LOG"
say() { echo "$(date -u +%T) $*" | tee -a "$LOG"; }
SDK=$ANDROID_HOME; PATH="$SDK/platform-tools:$SDK/emulator:$SDK/cmdline-tools/latest/bin:$PATH"
export ANDROID_AVD_HOME="$HOME/.android/avd"; mkdir -p "$ANDROID_AVD_HOME"
say "cpu: $(lscpu | sed -n 's/^Model name: *//p')"; say "kvm: $(ls -l /dev/kvm 2>&1)"; say "$(df -h / | tail -1)"
# The emulator refuses to start or stalls when the disk is short (it takes 6 to 8 GB); a private runner starts with about 14 GB free.
sudo rm -rf /usr/share/dotnet /opt/ghc /usr/local/.ghcup /usr/share/swift "$SDK/ndk" 2>/dev/null; say "after clean-up: $(df -h / | tail -1)"
sudo chown -R "$USER" "$SDK"
IMG="system-images;android-$API;google_apis;x86_64"
yes | sdkmanager --licenses > /dev/null 2>&1
sdkmanager --install platform-tools emulator "$IMG" > "$OUT/sdk.txt" 2>&1 || { say "SDK install failed"; tail -5 "$OUT/sdk.txt" | tee -a "$LOG"; exit 1; }
say "emulator $(emulator -version 2>/dev/null | grep -m1 version)"; emulator -accel-check 2>&1 | tee -a "$LOG"
echo no | avdmanager create avd --force -n test --package "$IMG" --device pixel_2 >> "$LOG" 2>&1 || { say "AVD not created"; exit 1; }
COMMON="-port 5554 -avd test -no-window -gpu swiftshader_indirect -noaudio -no-boot-anim -camera-back none -no-snapshot"
for TRY in 1 2; do
  EXTRA=""; [ $TRY = 2 ] && EXTRA="-wipe-data -cores 2 -feature -Vulkan"
  # shellcheck disable=SC2086
  nohup emulator $COMMON $EXTRA > "$OUT/emulator-$TRY.log" 2>&1 &
  PID=$!; say "try $TRY started; $(free -m | awk '/Mem:/{print $7}') MB memory, $(df -h / | awk 'NR==2{print $4}') disk free"
  END=$((SECONDS + 300))
  while [ $SECONDS -lt $END ] && kill -0 $PID 2>/dev/null; do
    if [ "$(timeout 10 adb -s emulator-5554 shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; then
      say "booted on try $TRY"
      for s in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global $s 0; done
      adb shell input keyevent 82
      bash "$1"; RC=$?
      adb emu kill > /dev/null 2>&1
      exit $RC
    fi
    sleep 3
  done
  if kill -0 $PID 2>/dev/null; then say "try $TRY: not booted after 5 min"; else say "try $TRY: the emulator process stopped"; fi
  adb devices | tee -a "$LOG"; timeout 20 adb logcat -d 2>/dev/null | tail -300 > "$OUT/logcat-$TRY.txt"
  kill -9 $PID 2>/dev/null; pkill -9 qemu-system 2>/dev/null; rm -f "$ANDROID_AVD_HOME"/test.avd/*.lock; sleep 3
done
say "emulator did not boot"; exit 1
