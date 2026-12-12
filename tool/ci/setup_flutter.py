"""Install the pinned Harmony Flutter SDK without changing the host's PATH."""
import argparse
import json
import os
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[2]
config = json.loads((root / "tool/ci/desktop_build.json").read_text())
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--sdk-dir", type=Path, help="Managed SDK location outside GitHub Actions")
args = parser.parse_args()
if args.sdk_dir:
    sdk = args.sdk_dir.resolve()
elif os.environ.get("RUNNER_TEMP"):
    sdk = Path(os.environ["RUNNER_TEMP"]) / "transient-flutter"
else:
    parser.error("Pass --sdk-dir or set RUNNER_TEMP")
revision = config["flutter_revision"]


def git(*args):
    return subprocess.check_output(["git", "-C", str(sdk), *args], text=True).strip()


sdk.mkdir(parents=True, exist_ok=True)
if not (sdk / ".git").exists():
    git("init")
    git("remote", "add", "origin", config["flutter_repository"])
if git("remote", "get-url", "origin") != config["flutter_repository"]:
    raise SystemExit("Cached Flutter SDK has an unexpected remote")
def commit(ref):
    result = subprocess.run(["git", "-C", str(sdk), "rev-parse", "--verify", ref],
                            capture_output=True, text=True)
    return result.stdout.strip() if result.returncode == 0 else ""


version_tag = config["flutter_version_tag"]
# Flutter derives its package version from Git tags. Fetch enough history plus
# the actual ancestor tag; a depth-one detached checkout reports 0.0.0-unknown.
if (commit("HEAD") != revision or
        commit(f"{version_tag}^{{commit}}") != config["flutter_tag_revision"]):
    git("fetch", "--depth=64", "origin", revision,
        f"refs/tags/{version_tag}:refs/tags/{version_tag}")
    git("checkout", "--detach", revision)
assert commit("HEAD") == revision
assert commit(f"{version_tag}^{{commit}}") == config["flutter_tag_revision"]
print("Flutter version tag: " + git("describe", "--tags", "--long", "HEAD"))

if os.environ.get("GITHUB_PATH"):
    with open(os.environ["GITHUB_PATH"], "a", encoding="utf-8") as stream:
        stream.write(str(sdk / "bin") + "\n")
if os.environ.get("GITHUB_ENV"):
    with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as stream:
        stream.write(f"TRANSIENT_FLUTTER_SDK={sdk}\n")
print(f"Flutter SDK: {revision}")
