import importlib.util
import io
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

p=Path(__file__).with_name("apply-update.py")
sp=importlib.util.spec_from_file_location("update",p)
u=importlib.util.module_from_spec(sp)
sp.loader.exec_module(u)

class UpdateSafety(unittest.TestCase):
    def test_sparse_overwrite_clears_old_nonzero(self):
        src=b"x"*u.CHUNK+bytes(u.CHUNK)+b"padding"
        block=io.BytesIO(b"z"*len(src))
        u.exact_transfer(io.BytesIO(src),block,len(src),overwrite=True)
        self.assertEqual(block.getvalue(),src)
    def test_invalid_guest_paths(self):
        for path in ("/etc/local","/pd/urr","/usr/lib/../../../foo","/usr/lib//a","/usr/lib/a\nb","relative"):
            with self.assertRaises(ValueError):
                u.safe_guest_path(path)
    def test_wrong_input_never_creates_output(self):
        with tempfile.TemporaryDirectory() as d:
            f=Path(d)/"source"
            f.write_bytes(b"wrong image")
            out=Path(d)/"out"
            r=subprocess.run([sys.executable,str(p),str(f),str(out),"--debugfs","/bin/true"],
                             text=True,capture_output=True)
            self.assertNotEqual(r.returncode,0)
            self.assertIn("SHA-256 mismatch",r.stderr)
            self.assertFalse(out.exists())
            self.assertEqual(f.read_bytes(),b"wrong image")
    def test_existing_destination_never_touched(self):
        with tempfile.TemporaryDirectory() as d:
            f=Path(d)/"source"
            f.write_bytes(b"unchanged source")
            out=Path(d)/"out"
            out.write_bytes(b"do not overwrite")
            r=subprocess.run([sys.executable,str(p),str(f),str(out),"--debugfs","/bin/true"],
                             text=True,capture_output=True)
            self.assertNotEqual(r.returncode,0)
            self.assertIn("must be a new",r.stderr)
            self.assertEqual(out.read_bytes(),b"do not overwrite")
    def test_device_and_symlink_input_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            f=Path(d)/"source"
            f.symlink_to("/dev/null")
            out=Path(d)/"out"
            r=subprocess.run([sys.executable,str(p),str(f),str(out),"--debugfs","/bin/true"],
                             text=True,capture_output=True)
            self.assertNotEqual(r.returncode,0)
            self.assertIn("regular",r.stderr)
            self.assertFalse(out.exists())

if __name__=="__main__":
    unittest.main()
