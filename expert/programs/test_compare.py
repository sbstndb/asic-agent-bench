import tempfile
import unittest
from pathlib import Path
from compare import compare, load

KEY = ("benchmarks-median", 1)
PASS = "PASS cycles=120 requests=120\n- /suite/system.sv:55: Verilog $finish\n"


class ProgramAudit(unittest.TestCase):
    def read(self, text):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "probe.log"
            path.write_text(text)
            return load(path, {KEY})

    def test_require_complete(self):
        for log in ("", "RUN benchmarks-median.hex 1\n" * 2):
            with self.assertRaises(ValueError):
                self.read(log)

    def test_failed_or_partial_never_contributes_speedup(self):
        for ending in ("", "KERNEL cycles=3 requests=3\n", PASS):
            row = self.read("RUN benchmarks-median.hex 1\n" + ending)
            report = compare(row, row)
            self.assertIsNone(report["kernel_speedup"])
            self.assertEqual(report["passed"], 0)

    def test_measure_kernel_only(self):
        def result(requests):
            return self.read(f"RUN benchmarks-median.hex 1\nKERNEL cycles=90 requests={requests}\n" + PASS)
        self.assertEqual(compare(result(100), result(110))["traffic_violations"], 0)
        self.assertEqual(compare(result(100), result(111))["traffic_violations"], 1)


if __name__ == "__main__":
    unittest.main()
