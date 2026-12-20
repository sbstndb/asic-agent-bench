"""Public feedback checks with stored probes and exact integer boundaries."""
import contextlib
import io
import json
from pathlib import Path
import runpy
import unittest

here = Path(__file__).resolve().parent
compare = runpy.run_path(str(here / "measure"))["compare"]
data = json.loads((here.parent / "development.json").read_text())["probes"]


class Feedback(unittest.TestCase):
    def setUp(self):
        capture = contextlib.redirect_stdout(io.StringIO())
        capture.__enter__()
        self.addCleanup(capture.__exit__, None, None, None)

    def test_baselines(self):
        for key in ("cpu", "ibex"):
            self.assertTrue(compare(data[key], data[key]))

    def test_traffic_regression(self):
        self.assertFalse(compare(data["cpu"], data["cpu_three_requests"]))

    def test_boundary(self):
        template = "CPU workload=0 latency=3 cycles={} requests={}"
        ref = [template.format(90, 100)]
        self.assertTrue(compare(ref, [template.format(100, 110)]))
        self.assertFalse(compare(ref, [template.format(100, 111)]))
        self.assertFalse(compare(ref, [template.format(101, 100)]))

    def test_incomplete(self):
        for candidate in (data["cpu"][:-1], data["cpu"] * 2):
            with self.assertRaises(ValueError):
                compare(data["cpu"], candidate)


if __name__ == "__main__":
    unittest.main()
