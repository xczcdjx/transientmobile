#!/usr/bin/env bash
set -euo pipefail

target=${1:?Usage: prepare_desktop.sh windows|linux|macos}
case "$target" in
  windows|linux|macos) ;;
  *) echo "Unsupported desktop target: $target" >&2; exit 1 ;;
esac

flutter --version
# Harmony defaults to enabled in this SDK. Without this, pub get updates the
# ohos project after resolving dependencies and exits for missing HOS_SDK_HOME.
flutter config --no-analytics --no-enable-ohos "--enable-${target}-desktop"
flutter config --list
flutter precache "--${target}"
