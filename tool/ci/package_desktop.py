"""Package complete desktop bundles without losing Unix permissions/symlinks."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tarfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("platform", choices=["windows", "linux", "macos"])
parser.add_argument("--arch", choices=["x64", "arm64"], required=True)
args = parser.parse_args()
root = Path(__file__).resolve().parents[2]
output = root / "build/dist"
output.mkdir(parents=True, exist_ok=True)
name = f"Transient-Music-{args.platform}-{args.arch}"
if args.platform == "windows":
    bundle = root / f"build/windows/{args.arch}/runner/Release"
    if not (bundle / "transientmobile.exe").is_file():
        raise SystemExit(f"Missing Windows release executable in {bundle}")
    subprocess.run(["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                    str(root / "tool/package_windows.ps1"), "-Arch", args.arch], check=True)
elif args.platform == "linux":
    bundle = root / f"build/linux/{args.arch}/release/bundle"
    if not (bundle / "transientmobile").is_file():
        raise SystemExit(f"Missing Linux release executable in {bundle}")
    if not (bundle / "lib/libmedia_kit_libs_linux_plugin.so").is_file():
        raise SystemExit("Linux playback backend missing. Run flutter pub get and rebuild the Linux release before packaging.")
    with tarfile.open(output / f"{name}.tar.gz", "w:gz", compresslevel=9) as archive:
        archive.add(bundle, arcname="Transient Music")
    from package_linux import package_linux
    package_linux(root, bundle, output, args.arch)
else:
    app = root / "build/macos/Build/Products/Release/Transient Music.app"
    if not app.is_dir():
        raise SystemExit(f"Missing macOS release app: {app}")
    subprocess.run(["ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", str(app), str(output / f"{name}.app.zip")], check=True)
    subprocess.run(["sh", str(root / "tool/build_macos_dmg.sh"), "--skip-build"], check=True, cwd=root)
    shutil.copy2(root / "build/macos/dmg/Transient Music.dmg", output / f"{name}.dmg")
print(f"Packaged {name} in {output}")
