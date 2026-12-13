"""Create Debian packages and AppImages from an existing Flutter release bundle."""
import hashlib
import os
from pathlib import Path
import platform
import re
import shutil
import struct
import subprocess
import tempfile
import time
import urllib.request


# Fixed upstream releases and SHA256 digests; never fetch a moving runtime.
APPIMAGETOOL_VERSION = "1.9.1"
RUNTIME_VERSION = "20251108"
TOOLS = {
    "x64": ("x86_64", "amd64",
            "ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0",
            "2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d"),
    "arm64": ("aarch64", "arm64",
              "f0837e7448a0c1e4e650a93bb3e85802546e60654ef287576f46c71c126a9158",
              "00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444"),
}
DESKTOP = """[Desktop Entry]
Type=Application
Name=Transient Music
Comment=Transient Music player
Exec=transient-music
Icon=transient-music
Terminal=false
Categories=AudioVideo;Audio;Music;Player;
StartupWMClass=com.example.transientmobile
"""


def write(path, content, mode=0o644):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    path.chmod(mode)


def download(url, destination, digest):
    """Reuse verified downloads, with retries and atomic cache replacement."""
    def valid(path):
        return path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest() == digest

    if valid(destination):
        return destination
    destination.parent.mkdir(parents=True, exist_ok=True)
    temporary = destination.with_suffix(destination.suffix + ".download")
    for attempt in range(3):
        try:
            request = urllib.request.Request(url, headers={"User-Agent": "Transient-Music-packaging"})
            with urllib.request.urlopen(request, timeout=120) as source, temporary.open("wb") as target:
                shutil.copyfileobj(source, target)
            if not valid(temporary):
                raise RuntimeError(f"SHA256 mismatch: {url}")
            temporary.replace(destination)
            destination.chmod(0o755)
            return destination
        except (OSError, RuntimeError):
            temporary.unlink(missing_ok=True)
            if attempt == 2:
                raise
            time.sleep(5 * (attempt + 1))


def prepare_layout(root, bundle, staging):
    """Both formats share the installed layout; the Flutter bundle stays intact."""
    if staging.exists():
        shutil.rmtree(staging)
    shutil.copytree(bundle, staging / "usr/lib/transient-music", symlinks=True)
    binaries = staging / "usr/bin"
    binaries.mkdir(parents=True)
    (binaries / "transient-music").symlink_to("../lib/transient-music/transientmobile")
    desktop = staging / "usr/share/applications/transient-music.desktop"
    write(desktop, DESKTOP)
    icon = staging / "usr/share/icons/hicolor/1024x1024/apps/transient-music.png"
    icon.parent.mkdir(parents=True)
    shutil.copy2(root / "assets/images/icon.png", icon)
    icon.chmod(0o644)
    subprocess.run(["desktop-file-validate", str(desktop)], check=True)


def appimage_offset(path):
    """Locate the type-2 payload without executing the foreign AppImage runtime."""
    with path.open("rb") as source:
        header = source.read(64)
        if (len(header) != 64 or header[:6] != b"\x7fELF\x02\x01" or
                header[8:11] != b"AI\x02"):
            raise ValueError(f"Expected a 64-bit little-endian type-2 AppImage: {path}")
        section_offset = struct.unpack_from("<Q", header, 40)[0]
        section_size, section_count = struct.unpack_from("<HH", header, 58)
        offset = section_offset + section_size * section_count
        if not section_count or section_size < 64 or offset < 64:
            raise ValueError(f"Invalid ELF section table in {path}")
        source.seek(offset)
        superblock = source.read(96)
        if (len(superblock) != 96 or superblock[:4] != b"hsqs" or
                struct.unpack_from("<HH", superblock, 28) != (4, 0)):
            raise ValueError(f"SquashFS payload missing at ELF offset {offset}: {path}")
        return offset


def run_appimagetool(tool, runtime, staging, destination, env):
    # AppImages put AI\x02 in ELF padding bytes used by some binfmt/QEMU rules.
    # The outer runtime may fail with ENOEXEC in an amd64 container on an ARM
    # host even though ordinary amd64 executables work. Extract with a regular
    # distro tool, then use AppRun to select the bundled mksquashfs via PATH.
    offset = appimage_offset(tool)
    with tempfile.TemporaryDirectory(prefix="appimagetool-", dir=tool.parent) as temporary:
        extracted = Path(temporary) / "AppDir"
        subprocess.run(["unsquashfs", "-no-progress", "-o", str(offset),
                        "-d", str(extracted), str(tool.resolve())], check=True)
        launcher = extracted / "AppRun"
        if not launcher.is_file():
            raise RuntimeError(f"AppRun missing from extracted tool: {tool}")
        subprocess.run([str(launcher), "--no-appstream", "--comp", "zstd",
                        "--runtime-file", str(runtime.resolve()), str(staging), str(destination)],
                       check=True, env=env)


def package_linux(root, bundle, output, arch):
    app_arch, deb_arch, tool_hash, runtime_hash = TOOLS[arch]
    if platform.system() != "Linux" or platform.machine() != app_arch:
        raise SystemExit(f"Linux {arch} packaging must run on a Linux {app_arch} host (or matching Docker container).")
    for command in ("dpkg-deb", "desktop-file-validate", "file", "unsquashfs"):
        if not shutil.which(command):
            raise SystemExit(f"Missing {command}; install dpkg-dev, desktop-file-utils, file and squashfs-tools.")
    version = re.search(r'^version:\s*[\'"]?(\d+\.\d+\.\d+(?:[-+][\w.+-]+)?)',
                        (root / "pubspec.yaml").read_text(), re.MULTILINE)
    if not version:
        raise SystemExit("Cannot read version from pubspec.yaml")
    version = version[1]
    name = f"Transient-Music-linux-{arch}"
    staging = root / f"build/packaging/linux-{arch}"
    prepare_layout(root, bundle, staging)
    installed_size = sum(p.stat().st_size for p in staging.rglob("*") if p.is_file() and not p.is_symlink())
    write(staging / "DEBIAN/control", f"""Package: transient-music
Version: {version}
Section: sound
Priority: optional
Architecture: {deb_arch}
Maintainer: Transient Music contributors <noreply@users.noreply.github.com>
Installed-Size: {(installed_size + 1023) // 1024}
Depends: libc6 (>= 2.35), libgcc-s1, libstdc++6 (>= 12), libgtk-3-0 (>= 3.24), liblzma5, libgstreamer1.0-0, libgstreamer-plugins-base1.0-0, libmpv2 | libmpv1
Recommends: gstreamer1.0-plugins-base, gstreamer1.0-plugins-good, gstreamer1.0-libav
Homepage: https://github.com/xczcdjx/transientmobile
Description: Transient Music player
 Browse your music library, playlists and favorite songs.
""")
    subprocess.run(["dpkg-deb", "--build", "--root-owner-group", "-Zxz", "-z9",
                    str(staging), str(output / f"{name}.deb")], check=True)

    # Convert the same layout to an AppDir. The tool is extracted separately,
    # so neither FUSE nor a privileged container is needed for building.
    shutil.rmtree(staging / "DEBIAN")
    (staging / "transient-music.desktop").symlink_to("usr/share/applications/transient-music.desktop")
    (staging / "transient-music.png").symlink_to("usr/share/icons/hicolor/1024x1024/apps/transient-music.png")
    (staging / ".DirIcon").symlink_to("transient-music.png")
    write(staging / "AppRun", '''#!/bin/sh
set -eu
APPDIR="${APPDIR:-$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)}"
app="$APPDIR/usr/lib/transient-music"
export LD_LIBRARY_PATH="$app/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "$app/transientmobile" "$@"
''', 0o755)
    cache = Path(os.environ.get("TRANSIENT_PACKAGING_CACHE", root / ".toolchains/packaging"))
    tool = download(
        f"https://github.com/AppImage/appimagetool/releases/download/{APPIMAGETOOL_VERSION}/appimagetool-{app_arch}.AppImage",
        cache / f"appimagetool-{APPIMAGETOOL_VERSION}-{app_arch}.AppImage", tool_hash)
    runtime = download(
        f"https://github.com/AppImage/type2-runtime/releases/download/{RUNTIME_VERSION}/runtime-{app_arch}",
        cache / f"runtime-{RUNTIME_VERSION}-{app_arch}", runtime_hash)
    # appimagetool 1.9.1 bundles a zstd-only mksquashfs; dpkg-deb still uses xz.
    run_appimagetool(tool, runtime, staging, output / f"{name}.AppImage",
                    {**os.environ, "ARCH": app_arch, "VERSION": version})
    (output / f"{name}.AppImage").chmod(0o755)
