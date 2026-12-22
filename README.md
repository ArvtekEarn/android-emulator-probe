# android-emulator-probe

Does the Android emulator boot on a GitHub-hosted runner with a given configuration, and how long does it take?

A push to `main` boots the emulator in several variants and attaches the full logs (hardware and KVM facts, the
emulator's own output, boot time) to a pre-release named `probe-<run>`. No app is installed: it only tests the boot.

- `probe/boot.sh`: installs the image, creates the AVD the way `reactivecircus/android-emulator-runner` does, starts the
  emulator with its output in a file, waits for `sys.boot_completed`, retries once.
- `.github/workflows/probe.yml`: the variants (API level, with and without the action, two CPU cores).
