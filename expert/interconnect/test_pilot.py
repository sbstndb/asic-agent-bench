"""Small scoring checks, without VM or compilation."""
from contextlib import redirect_stdout
import copy
import io
import json
from pathlib import Path
import runpy
import unittest

here = Path(__file__).resolve().parent
pilot = runpy.run_path(str(here / "measure"))
ref = json.loads((here / "public.json").read_text())[0]


class Pilot(unittest.TestCase):
    def compare(self, edits):
        trial = copy.deepcopy(ref)
        trial.update(edits)
        with redirect_stdout(io.StringIO()):
            return pilot["compare"](ref, trial)

    def test_public_reference(self):
        self.assertEqual(list(ref), [key for key, _ in pilot["cases"](137, 0)])
        self.assertTrue(self.compare({}))

    def test_conflict_free(self):
        self.assertFalse(self.compare({"separate-100": [132, 4]}))

    def test_tail_each_direction(self):
        self.assertFalse(self.compare({"mixed": [1000, 5, 15]}))
        self.assertFalse(self.compare({"mixed": [1000, 6, 12]}))

    def test_missing_direction(self):
        with self.assertRaises(ValueError):
            self.compare({"mixed": [1000, 5]})


if __name__ == "__main__":
    unittest.main()
