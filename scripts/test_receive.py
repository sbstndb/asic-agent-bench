"""Regression for guest archives trying to leave their collection directory."""
import io
from pathlib import Path
import subprocess
import sys
import tarfile
import tempfile
import unittest


class ReceiveTest(unittest.TestCase):
    def test_guest_cannot_replace_controller_evidence(self):
        buffer = io.BytesIO()
        with tarfile.open(fileobj=buffer, mode="w") as archive:
            link = tarfile.TarInfo("jobs/evidence")
            link.type = tarfile.SYMTYPE
            link.linkname = "../provenance.json"
            archive.addfile(link)
            for name, data in [
                ("jobs/evidence", b"guest-supplied"),
                ("jobs/source.v", b"module top; endmodule"),
            ]:
                entry = tarfile.TarInfo(name)
                entry.size = len(data)
                archive.addfile(entry, io.BytesIO(data))
        with tempfile.TemporaryDirectory() as work:
            controller = Path(work)
            provenance = controller / "provenance.json"
            provenance.write_text("controller-owned")
            receiver = Path(__file__).with_name("receive.py")
            result = subprocess.run(
                [sys.executable, receiver, controller, "jobs"],
                input=buffer.getvalue(), capture_output=True, check=True,
            )
            self.assertIn(b"outside the destination", result.stderr)
            self.assertEqual(provenance.read_text(), "controller-owned")
            self.assertEqual((controller / "jobs/source.v").read_text(), "module top; endmodule")


if __name__ == "__main__":
    unittest.main()
