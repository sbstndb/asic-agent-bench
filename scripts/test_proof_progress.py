import unittest

from proof_progress import summarize


class ProofProgressTest(unittest.TestCase):
    def test_partial_regression_and_failed_final(self):
        points = [dict(proved=n, wall_seconds=i, cpu_seconds=i/2, qualified=n == 3)
                  for i, n in enumerate([0, 2, 0, 3])]
        report = summarize(points, {"proved": 2})["proof_progress"]
        self.assertEqual([p["best_proved"] for p in points], [0, 2, 2, 3])
        self.assertEqual([p["wall_seconds"] for p in report["first_observations"]], [1, 3])
        self.assertEqual(report["regressions"], 2)
        self.assertFalse(points[1]["qualified"])

    def test_missing_is_unknown(self):
        self.assertEqual(summarize([{}], {}), {})
        points = [dict(proved=2, wall_seconds=1, cpu_seconds=1), {}]
        self.assertEqual(summarize(points, {"proved": 1})["proof_progress"]["regressions"], 0)


if __name__ == "__main__":
    unittest.main()
