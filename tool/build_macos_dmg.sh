#!/bin/sh
# Build both the release .app and a compressed drag-to-install .dmg.
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_dir"

case "${1:-}" in
  '')
    ./flutterw build macos --release --tree-shake-icons \
      --split-debug-info=build/symbols/macos
    ;;
  --skip-build) ;;
  *)
    echo "Usage: $0 [--skip-build]" >&2
    exit 1
    ;;
esac

app_path="$project_dir/build/macos/Build/Products/Release/Transient Music.app"
dmg_dir="$project_dir/build/macos/dmg"
dmg_path="$dmg_dir/Transient Music.dmg"

if [ ! -d "$app_path" ]; then
  echo "Release app not found: $app_path" >&2
  exit 1
fi

mkdir -p "$dmg_dir"
staging_dir=$(mktemp -d "${TMPDIR:-/tmp}/transient-music-dmg.XXXXXX")
trap 'rm -rf "$staging_dir"' EXIT
trap 'exit 1' HUP INT TERM

ditto "$app_path" "$staging_dir/Transient Music.app"
ln -s /Applications "$staging_dir/Applications"
hdiutil create -volname "Transient Music" -srcfolder "$staging_dir" \
  -format UDZO -imagekey zlib-level=9 -ov "$dmg_path"
hdiutil verify "$dmg_path"

echo "APP: $app_path"
echo "DMG: $dmg_path"
