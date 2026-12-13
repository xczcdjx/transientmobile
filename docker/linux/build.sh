#!/usr/bin/env bash
set -euo pipefail

# Source is read-only; never reuse/overwrite a macOS or Windows build tree.
rsync -a --delete \
  --exclude='.git' --exclude='.dart_tool' --exclude='.toolchains' \
  --exclude='build' --exclude='Pods' --exclude='ephemeral' \
  --exclude='.symlinks' --exclude='.flutter-plugins*' \
  --exclude='.gradle' --exclude='.cxx' --exclude='node_modules' \
  --exclude='oh_modules' --exclude='.ohpm' --exclude='.hvigor' \
  --exclude='*.freezed.dart' --exclude='*.g.dart' \
  /source/ /workspace/
cd /workspace
mkdir -p /output
python3 -m unittest discover -s tool/ci/tests -v

python3 tool/ci/setup_flutter.py --sdk-dir /cache/flutter
bash tool/ci/prepare_desktop.sh linux

for attempt in 1 2 3; do
  if flutter pub get; then
    break
  else
    status=$?
  fi
  if ((attempt == 3)); then exit "$status"; fi
  sleep "$((attempt * 15))"
done

dart run build_runner build --delete-conflicting-outputs --build-filter='lib/models/**'
flutter test --no-pub test/desktop_window_frame_test.dart test/frosted_surface_test.dart
flutter test --no-pub test/audio_backend_test.dart test/just_audio_prepare_test.dart test/just_audio_cache_test.dart
flutter build linux --release --no-pub --tree-shake-icons \
  --split-debug-info=build/symbols/linux --dart-define=USE_LOCAL_API=false
python3 tool/ci/package_desktop.py linux --arch x64

# Publish files only after a successful build; leave previous output on failure.
cp build/dist/Transient-Music-linux-x64.tar.gz \
  build/dist/Transient-Music-linux-x64.deb \
  build/dist/Transient-Music-linux-x64.AppImage /output/
tar -czf /output/Transient-Music-linux-x64-symbols.tar.gz -C build/symbols/linux .
printf '\nLinux packages: build/docker/linux/Transient-Music-linux-x64.{tar.gz,deb,AppImage}\n'
printf 'Debug symbols: build/docker/linux/Transient-Music-linux-x64-symbols.tar.gz\n'
