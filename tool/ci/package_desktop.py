"""Package complete desktop bundles without losing Unix permissions/symlinks."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tarfile
import zipfile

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
    symbols = root / "build/symbols/windows/native"
    with zipfile.ZipFile(output / f"{name}.zip", "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for file in sorted(bundle.rglob("*")):
            if not file.is_file():
                continue
            relative = file.relative_to(bundle)
            if file.suffix.lower() == ".pdb":
                destination = symbols / relative
                destination.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(file, destination)
            else:
                archive.write(file, Path("Transient Music") / relative)
elif args.platform == "linux":
    bundle = root / f"build/linux/{args.arch}/release/bundle"
    if not (bundle / "transientmobile").is_file():
        raise SystemExit(f"Missing Linux release executable in {bundle}")
    with tarfile.open(output / f"{name}.tar.gz", "w:gz", compresslevel=9) as archive:
        archive.add(bundle, arcname="Transient Music")
else:
    app = root / "build/macos/Build/Products/Release/Transient Music.app"
    if not app.is_dir():
        raise SystemExit(f"Missing macOS release app: {app}")
    subprocess.run(["ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", str(app), str(output / f"{name}.app.zip")], check=True)
    subprocess.run(["sh", str(root / "tool/build_macos_dmg.sh"), "--skip-build"], check=True, cwd=root)
    shutil.copy2(root / "build/macos/dmg/Transient Music.dmg", output / f"{name}.dmg")
print(f"Packaged {name} in {output}")
