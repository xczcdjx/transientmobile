"""Portable checks for extracting packaging tools without executing AppImages."""
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from package_linux import appimage_offset, run_appimagetool


def fixture_appimage(path):
    content = bytearray(1024)
    content[:6] = b"\x7fELF\x02\x01"
    content[8:11] = b"AI\x02"
    struct.pack_into("<Q", content, 40, 512)
    struct.pack_into("<HH", content, 58, 64, 2)
    # A magic string inside the ELF must not be confused with the payload.
    content[128:132] = b"hsqs"
    content[640:644] = b"hsqs"
    struct.pack_into("<HH", content, 640 + 28, 4, 0)
    path.write_bytes(content)
    return content


class PackagingToolTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix="packaging paths with spaces ")
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.tool = self.root / "appimagetool.AppImage"
        self.content = fixture_appimage(self.tool)

    def test_offset_uses_the_elf_section_table_not_a_magic_string_search(self):
        self.assertEqual(appimage_offset(self.tool), 640)

    def test_rejects_a_truncated_elf(self):
        self.tool.write_bytes(self.content[:32])
        with self.assertRaises(ValueError):
            appimage_offset(self.tool)

    def test_rejects_an_invalid_payload(self):
        self.content[640:644] = b"fake"
        self.tool.write_bytes(self.content)
        with self.assertRaises(ValueError):
            appimage_offset(self.tool)

    def test_runs_extracted_launcher_and_preserves_the_verified_download(self):
        commands = []
        staging = self.root / "music AppDir"
        output = self.root / "Transient Music.AppImage"
        runtime = self.root / "runtime-x86_64"
        env = {"ARCH": "x86_64", "VERSION": "1.0.0+1"}

        def external(command, **kwargs):
            commands.append(command)
            # Executing the original AppImage would reproduce ENOEXEC.
            if command[0] == str(self.tool):
                raise OSError(8, "Exec format error")
            if command[0] == "unsquashfs":
                self.assertEqual(command[command.index("-o") + 1], "640")
                extracted = Path(command[command.index("-d") + 1])
                extracted.mkdir()
                (extracted / "AppRun").write_text("launcher fixture")
            else:
                self.assertEqual(Path(command[0]).name, "AppRun")
                self.assertEqual(command[-3:], [str(runtime.resolve()), str(staging), str(output)])
                self.assertEqual(command[command.index("--comp") + 1], "zstd")
                self.assertEqual(kwargs["env"], env)
                output.write_bytes(b"packaged fixture")
            return subprocess.CompletedProcess(command, 0)

        with patch("package_linux.subprocess.run", side_effect=external):
            run_appimagetool(self.tool, runtime, staging, output, env)
        self.assertEqual(output.read_bytes(), b"packaged fixture")
        self.assertEqual(self.tool.read_bytes(), self.content)
        self.assertFalse(Path(commands[1][0]).exists())  # Temporary extraction cleaned.

    def test_extraction_failure_stops_before_launching(self):
        with patch("package_linux.subprocess.run", side_effect=subprocess.CalledProcessError(1, "unsquashfs")) as run:
            with self.assertRaises(subprocess.CalledProcessError):
                run_appimagetool(self.tool, self.root / "runtime", self.root / "stage",
                                self.root / "output", {})
            self.assertEqual(run.call_count, 1)
        self.assertEqual(self.tool.read_bytes(), self.content)


if __name__ == "__main__":
    unittest.main()
