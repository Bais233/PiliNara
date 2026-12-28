#!/usr/bin/env bash
set -euo pipefail
test "$GITHUB_REPOSITORY" = Bais233/PiliNara
test "$GITHUB_REF" = refs/heads/android-prism
test "$GITHUB_ACTIONS" = true
test -e /dev/kvm
sudo chgrp "$(id -gn)" /dev/kvm
sudo chmod g+rw /dev/kvm
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
export ANDROID_SERIAL=emulator-5554
# The AOSP r04 image requests the preview SDK license. The API 28
# Google APIs image uses the stable SDK license on GitHub-hosted runners.
image='system-images;android-28;google_apis;x86_64'
sdkmanager --channel=0 --install "emulator" "$image"
# Current avdmanager and emulator releases can pick different XDG defaults
# on Linux. Keep the generated device and its index in the same scratch dir.
export ANDROID_USER_HOME="$RUNNER_TEMP/android-user"
export ANDROID_EMULATOR_HOME="$ANDROID_USER_HOME"
export ANDROID_AVD_HOME="$ANDROID_USER_HOME/avd"
mkdir -p "$ANDROID_AVD_HOME"
device="$ANDROID_AVD_HOME/prism28.avd"
avdmanager create avd --name prism28 --path "$device" --package "$image" \
  --device pixel_2 --force <<< no
test -s "$device/config.ini"
if [[ ! -s "$ANDROID_AVD_HOME/prism28.ini" ]]; then
  printf 'avd.ini.encoding=UTF-8\npath=%s\ntarget=android-28\n' "$device" \
    > "$ANDROID_AVD_HOME/prism28.ini"
fi
emulator -list-avds | tee "$RUNNER_TEMP/devices.txt"
grep -qx prism28 "$RUNNER_TEMP/devices.txt"
adb start-server
emulator -avd prism28 -port 5554 -no-window -no-audio -no-boot-anim -no-snapshot \
  -no-metrics -accel on -gpu swiftshader_indirect -cores 2 -memory 2048 \
  > "$RUNNER_TEMP/avd.log" 2>&1 &
pid=$!
finish() {
  if ! kill -0 "$pid" 2>/dev/null; then tail -60 "$RUNNER_TEMP/avd.log"; fi
  adb emu kill >/dev/null 2>&1 || true
}
trap finish EXIT
for step in {1..120}; do
  kill -0 "$pid"
  if [[ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]]; then
    break
  fi
  sleep 3
done
test "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
test "$(adb shell getprop ro.build.version.sdk | tr -d '\r')" = 28
adb shell getprop ro.product.cpu.abi
adb shell input keyevent KEYCODE_WAKEUP
adb shell wm dismiss-keyguard
adb shell wm size 720x1440
adb shell wm density 320
adb shell svc wifi disable
adb shell svc data disable
# The Android 9 shell cannot broadcast AIRPLANE_MODE. The two data
# services above can be turned off without any privileged operation.
sleep 2
adb install "$APK"
adb logcat -c
python3 tool/android_prism/touch.py
