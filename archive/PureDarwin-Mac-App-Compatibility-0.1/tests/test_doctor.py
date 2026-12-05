import importlib.machinery
import importlib.util
from pathlib import Path
import plistlib
import struct
import subprocess
import tempfile
import unittest

DOCTOR = Path(__file__).resolve().parents[1] / "tools/acer/pd-app-doctor"
loader = importlib.machinery.SourceFileLoader("doctor", str(DOCTOR))
spec = importlib.util.spec_from_loader("doctor", loader)
doctor = importlib.util.module_from_spec(spec)
loader.exec_module(doctor)


def strcommand(kind, path):
    first = 12 if kind in (0xe, 0x8000001c) else 24
    data = path.encode() + b"\0"
    size = (first + len(data) + 7) & ~7
    return struct.pack("<III", kind, size, first) + bytes(first - 12) + data.ljust(size - first, b"\0")


def thin(*commands, cpu=doctor.INTEL, subtype=3):
    content = b"".join(commands)
    return struct.pack("<IIIIIIII", 0xfeedfacf, cpu, subtype, 2, len(commands), len(content), 0, 0) + content


def fat(binary, *, offset=128, wide=False, slice_length=None):
    length = len(binary) if slice_length is None else slice_length
    header = struct.pack(">II", 0xcafebabf if wide else 0xcafebabe, 1)
    entry = struct.pack(">IIQQII" if wide else ">IIIII",
                        doctor.INTEL, 3, offset, length, 0, *([0] if wide else []))
    return (header + entry).ljust(offset, b"\0") + binary


class DoctorTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.base = Path(self.tmp.name)
        self.app = self.base / "App.app"
        self.exe = self.app / "Contents/MacOS/app"
        self.exe.parent.mkdir(parents=True)
        (self.app / "Contents/Info.plist").write_bytes(plistlib.dumps({
            "CFBundleExecutable": "app", "CFBundleShortVersionString": "42",
        }))

    def test_intel_thin_and_both_fat_formats(self):
        for data in (thin(), fat(thin()), fat(thin(), wide=True)):
            self.exe.write_bytes(data)
            self.assertEqual(doctor.mach(self.exe)["architecture"], "x86_64")

    def test_slice_bound_blocks_commands_beyond_slice(self):
        self.exe.write_bytes(fat(thin(strcommand(0xc, "/usr/lib/escape")), slice_length=32))
        with self.assertRaisesRegex(ValueError, "load-command table"):
            doctor.mach(self.exe)

    def test_arm_only_and_bad_path_command(self):
        self.exe.write_bytes(thin(cpu=0x100000c))
        with self.assertRaisesRegex(ValueError, "Intel"):
            doctor.mach(self.exe)
        self.exe.write_bytes(thin(struct.pack("<IIIIII", 0xc, 24, 80, 0, 0, 0)))
        with self.assertRaisesRegex(ValueError, "truncated path command"):
            doctor.mach(self.exe)

    def test_bundle_resource_and_guest_absolute_symlink(self):
        self.exe.write_bytes(thin(strcommand(0xc, "/usr/lib/system"),
                                  strcommand(0xc, "@rpath/local"),
                                  strcommand(0x8000001c, "@executable_path/../Frameworks"),
                                  strcommand(0x80000018, "/missing")))
        local = self.app / "Contents/Frameworks/local"
        local.parent.mkdir()
        local.touch()
        root = self.base / "root"
        (root / "usr/lib").mkdir(parents=True)
        (root / "usr/lib/system").symlink_to("/real")
        (root / "real").touch()
        report = doctor.inspect(self.app, doctor.filesystem_query(root))
        self.assertEqual([d["status"] for d in report["dependencies"]],
                         ["system-file", "bundled", "not-found-on-disk"])
        self.assertFalse(report["launch_verified"])
        self.assertEqual(subprocess.run([DOCTOR, self.app, "--root", root], capture_output=True).returncode, 0)

    def test_symlink_cycle_and_real_host_path_not_followed(self):
        root = self.base / "root"
        root.mkdir()
        (root / "a").symlink_to("b")
        (root / "b").symlink_to("a")
        (root / "outside").symlink_to("/etc/passwd")
        query = doctor.filesystem_query(root)
        self.assertFalse(doctor.root_file("/a", query))
        self.assertFalse(doctor.root_file("/outside", query))

    def test_required_missing_cli_exit_and_invalid_bundle_exit(self):
        self.exe.write_bytes(thin(strcommand(0xc, "/required")))
        cmd = [DOCTOR, self.app, "--root", self.base, "--json"]
        self.assertEqual(subprocess.run(cmd, capture_output=True).returncode, 2)
        self.exe.write_bytes(b"broken")
        self.assertEqual(subprocess.run(cmd, capture_output=True).returncode, 1)

    def test_bundle_symlink_escape_is_rejected(self):
        other = self.base / "outside"
        other.write_bytes(thin())
        self.exe.symlink_to(other)
        with self.assertRaisesRegex(ValueError, "outside"):
            doctor.inspect(self.app, lambda _: (None, ""))


if __name__ == "__main__":
    unittest.main()
