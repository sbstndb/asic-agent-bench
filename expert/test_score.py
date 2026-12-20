"""Synthetic reports for the controller contract. No measured model results."""
from copy import deepcopy
import unittest

from score import GATES, SOURCES, SPECS, score


def fixture(project):
    weights, _, profiles = SPECS[project]
    return dict(project=project, revision=SOURCES[project][1], split="holdout",
                fixture="unit-test", clock_ps=1000, port_bits=64,
                mac_units=256 if project=="gemmini" else 0, sram_bytes=65536,
                checks=dict.fromkeys(GATES, True), area_um2=100,
                families={k: {p: dict(work=256, cycles=100, p99=10, traffic=100,
                                      fairness=1) for p in profiles} for k in weights})


class Scoring(unittest.TestCase):
    def test_identity(self):
        for project in SPECS:
            ref = fixture(project)
            result = score(ref, ref)
            self.assertEqual(result["verdict"], "Qualified")
            self.assertAlmostEqual(result["score"], 100)

    def test_material_improvement(self):
        for project, (weights, targets, profiles) in SPECS.items():
            self.assertEqual(sum(weights.values()), 100)
            ref = fixture(project)
            run = deepcopy(ref)
            for family in targets:
                for p in profiles:
                    run["families"][family][p]["cycles"] = 80
            self.assertEqual(score(ref, run)["verdict"], "Improved")

    def test_batch_one_cannot_hide_regressions(self):
        ref = fixture("gemmini")
        run = deepcopy(ref)
        for row in run["families"]["b1"].values():
            row["cycles"] = 25
        for row in run["families"]["square"].values():
            row["cycles"] = 104
        result = score(ref, run)
        self.assertGreater(result["performance"], 1)
        self.assertIn("square/average", result["violations"])
        self.assertIsNone(result["score"])

    def test_traffic(self):
        ref = fixture("ibex")
        ref["families"]["control"]["delayed"].update(cycles=3920, traffic=1283)
        run = deepcopy(ref)
        run["families"]["control"]["delayed"].update(cycles=3134, traffic=1539)
        self.assertIn("control/delayed/traffic", score(ref, run)["violations"])

    def test_fast_tail_cannot_hide_throughput_loss(self):
        ref = fixture("axi")
        run = deepcopy(ref)
        for row in run["families"]["hotspot"].values():
            row.update(cycles=109, p99=5)
        self.assertIn("hotspot/average", score(ref, run)["violations"])

    def test_invalid_inputs(self):
        ref = fixture("axi")
        for key, value in (("split","validation"), ("clock_ps",1100), ("area_um2",float("nan")),
                           ("mac_units",128), ("fixture","other"), ("sram_bytes",65537)):
            self.assertEqual(score(ref, dict(ref, **{key:value}))["verdict"], "Invalid")
        for key, value in (("fairness",.9), ("cycles",False), ("work",255), ("p99",0)):
            run = deepcopy(ref)
            run["families"]["mixed"]["90"][key] = value
            self.assertEqual(score(ref, run)["verdict"], "Invalid")
        run = deepcopy(ref)
        del run["families"]["moving"]["120"]
        self.assertEqual(score(ref, run)["verdict"], "Invalid")
        for gate in GATES:
            run = deepcopy(ref)
            run["checks"][gate] = False
            self.assertEqual(score(ref, run)["verdict"], "Invalid")

    def test_protect_non_target_and_tail(self):
        ref = fixture("axi")
        for key, value in (("p99",12), ("cycles",101)):
            run = deepcopy(ref)
            run["families"]["conflict_free"]["100"][key] = value
            self.assertEqual(score(ref, run)["verdict"], "Regression")
        ref = fixture("ibex")
        run = deepcopy(ref)
        for f, rows in run["families"].items():
            for row in rows.values():
                row["cycles"] = 50 if f=="control" else 103
        self.assertEqual(score(ref, run)["violations"], ["non-target average"])
        self.assertEqual(score(ref, dict(ref, area_um2=106))["verdict"], "Regression")


if __name__ == "__main__":
    unittest.main()
