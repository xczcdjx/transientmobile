#!/bin/sh
# Build both the release .app and a compressed drag-to-install .dmg.
set -eu

project_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_dir"

skip_build=0
universal=0
for option in "$@"; do
  case "$option" in
    --skip-build) skip_build=1 ;;
    --universal) universal=1 ;;
    *)
      echo "Usage: $0 [--skip-build] [--universal]" >&2
      exit 1
      ;;
  esac
done

if [ "$skip_build" -eq 0 ]; then
  if [ "$universal" -eq 1 ]; then
    FLUTTER_XCODE_ARCHS="x86_64 arm64" FLUTTER_XCODE_ONLY_ACTIVE_ARCH=NO \
      ./flutterw build macos --release --tree-shake-icons \
      --split-debug-info=build/symbols/macos
  else
    ./flutterw build macos --release --tree-shake-icons \
      --split-debug-info=build/symbols/macos
  fi
fi

app_path="$project_dir/build/macos/Build/Products/Release/Transient Music.app"
dmg_dir="$project_dir/build/macos/dmg"
dmg_path="$dmg_dir/Transient Music.dmg"

if [ ! -d "$app_path" ]; then
  echo "Release app not found: $app_path" >&2
  exit 1
fi

if [ "$universal" -eq 1 ]; then
  echo "校验 Universal 架构（Intel x86_64 + Apple Silicon arm64）…"
  # Check every embedded native binary, including Dart AOT, Flutter and plugins.
  # A universal launcher alone cannot make a single-architecture plugin work.
  find "$app_path" -type f | while IFS= read -r binary; do
    case "$(/usr/bin/file -b "$binary")" in
      *Mach-O*)
        if ! /usr/bin/lipo "$binary" -verify_arch x86_64 arm64; then
          echo "缺少 Universal 架构：$binary" >&2
          exit 1
        fi
        ;;
    esac
  done
  echo "Universal 架构校验通过。"
fi

mkdir -p "$dmg_dir"
staging_dir=$(mktemp -d "${TMPDIR:-/tmp}/transient-music-dmg.XXXXXX")
trap 'rm -rf "$staging_dir"' EXIT
trap 'exit 1' HUP INT TERM

run_with_progress() {
  progress_label=$1
  shift
  progress_log="$staging_dir/progress.log"
  progress_status="$staging_dir/progress.status"
  rm -f "$progress_status"
  progress_terminal=0
  if [ -t 1 ]; then progress_terminal=1; fi

  # Keep hdiutil's exit status: a plain pipeline would only return awk's status.
  (
    set +e
    "$@" -puppetstrings 2>&1
    command_result=$?
    printf '%s\n' "$command_result" > "$progress_status"
  ) | LC_ALL=C awk -v label="$progress_label" -v terminal="$progress_terminal" \
      -v logfile="$progress_log" -v statusfile="$progress_status" '
    function draw(percent, filled, bar, i) {
      filled = int(percent * 30 / 100)
      bar = ""
      for (i = 0; i < 30; i++) bar = bar (i < filled ? "#" : "-")
      if (terminal) printf "\r%s [%s] %3d%%", label, bar, percent
      else printf "%s [%s] %3d%%\n", label, bar, percent
      fflush()
    }
    BEGIN { last = 0; draw(0) }
    {
      print $0 > logfile
      if ($0 ~ /^PERCENT:[0-9]/) {
        percent = int(substr($0, 9) + 0)
        if (percent > 100) percent = 100
        if (percent != last && (terminal || percent == 100 ||
            int(percent / 10) != int(last / 10))) {
          draw(percent)
          last = percent
        }
      }
    }
    END {
      if ((getline status < statusfile) > 0 && status == 0 && last != 100)
        draw(100)
      if (terminal) printf "\n"
    }
  '

  command_result=1
  if [ -f "$progress_status" ]; then command_result=$(cat "$progress_status"); fi
  if [ "$command_result" -ne 0 ]; then
    printf '%s失败：\n' "$progress_label" >&2
    cat "$progress_log" >&2
    return "$command_result"
  fi
  printf '%s完成。\n' "$progress_label"
}

echo "准备安装文件…"
ditto "$app_path" "$staging_dir/Transient Music.app"
ln -s /Applications "$staging_dir/Applications"
run_with_progress "制作 DMG" hdiutil create \
  -volname "Transient Music" -srcfolder "$staging_dir" \
  -format UDZO -imagekey zlib-level=9 -ov "$dmg_path"
run_with_progress "校验 DMG" hdiutil verify "$dmg_path"

echo "APP: $app_path"
echo "DMG: $dmg_path"
