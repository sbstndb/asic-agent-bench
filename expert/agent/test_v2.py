"""Small offline V2 checks. No simulator or API access."""
from pathlib import Path
import tempfile
import unittest

from check import issues
from freeze import digest, freeze, generate
from compare import load, valid


class Pilot(unittest.TestCase):
    def test_wiring(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            src, dst = root / "clean", root / "candidate"
            src.mkdir()
            dst.mkdir()
            text = "module ibex_core(); stage #(.BranchPredictor(BranchPredictor)) u(); endmodule"
            (src / "ibex_core.sv").write_text(text)
            file = dst / "ibex_core.sv"
            file.write_text("// changed comment\n" + text)
            self.assertFalse(list(issues(src, dst)))
            file.write_text(text.replace("(BranchPredictor)", "(1'b1)"))
            self.assertTrue(list(issues(src, dst)))

    def test_freeze(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work) / "cases"
            original = freeze(root)
            self.assertEqual(len(list(root.glob("*.hex"))), 16)
            self.assertEqual(len((root / "stalls").read_text().splitlines()), 4)
            self.assertEqual(digest(root), original)
            with self.assertRaises(FileExistsError):
                freeze(root)
            (root / "stalls").write_text("")
            self.assertNotEqual(digest(root), original)

    def test_reference(self):
        programs = Path(__file__).resolve().parents[1] / "programs"
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            generate(root, 42, 4)
            import json
            names = list(json.loads((programs / "sha256.json").read_text()))
            names.extend(p.stem for p in root.glob("*.hex"))
            rows = load(programs / "reference.log.txt", {(n, d) for n in names for d in (1, 3, 5)})
            self.assertEqual(len(rows), 174)
            self.assertTrue(all(valid(key, row) for key, row in rows.items()))
            self.assertEqual(sum("p99" in row for row in rows.values()), 18)


if __name__ == "__main__":
    unittest.main()
