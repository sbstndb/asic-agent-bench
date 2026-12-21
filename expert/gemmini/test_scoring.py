"""Small tests of the development controller, without Docker or model calls."""
import contextlib
import io
import json
from pathlib import Path
import tempfile
import unittest

import pilot
import scoring


def latency(*pairs):
    hist = dict(pairs)
    return dict(hist=hist, p99=scoring.quantile(hist))


class Rules(unittest.TestCase):
    def test_plan_is_write_once(self):
        with tempfile.TemporaryDirectory() as d, contextlib.redirect_stdout(io.StringIO()):
            path = Path(d)/"plan"
            pilot.create_plan(path)
            values = scoring.validate_plan(json.loads(path.read_text()))
            self.assertEqual(len(set(values)), 21)
            self.assertEqual(len({n%9 for n in values[1:]}), 9)
            with self.assertRaises(FileExistsError):
                pilot.create_plan(path)
            for bad in (values[:3], values[:-1]+values[1:2], values[::-1]):
                with self.assertRaises(ValueError):
                    scoring.validate_plan(bad)

    def test_pool_counts_transactions(self):
        normal = latency((6,100))
        outlier = latency((6,98),(9,2))
        self.assertEqual(scoring.pooled([normal]*19+[outlier])[0],6)
        self.assertEqual(scoring.quantile({1:99,2:1}),1)
        self.assertEqual(scoring.quantile({1:98,2:2}),2)

    def test_single_cycle_tolerance_is_bounded(self):
        base = latency((2,97),(6,3))
        mild = latency((2,97),(7,3))
        self.assertTrue(scoring.latency_ok([base],[mild])[2])
        self.assertFalse(scoring.latency_ok([base],[latency((2,97),(8,3))])[2])
        self.assertFalse(scoring.latency_ok([latency((1,100))],[latency((2,100))])[2])
        self.assertFalse(scoring.latency_ok([base]*20,[base]*19+[latency((2,97),(9,3))])[2])

    def test_reject_bad_evidence(self):
        lines = [f"DMA profile={i} cycles=500 bytes=100 beats=256 rows=256 blocked=0 p99=2 hist=2:256,"
                 for i in range(5)]
        text = "\n".join(lines)
        self.assertEqual(len(scoring.parse("dma",1,text)),5)
        for bad in (text.replace("p99=2 ",""),text.replace("2:256","2:255"),
                    text.replace("p99=2","p99=3"),text+"\n"+lines[0]):
            with self.assertRaises(ValueError):
                scoring.parse("dma",1,bad)

    def test_equal_weight_and_protected_profiles(self):
        def row(p,c):
            return dict(n=16,profile=p,cycles=c)
        base = {"16-0":row(0,100),"16-6":row(6,100)}
        def compare(a,b):
            with contextlib.redirect_stdout(io.StringIO()):
                return scoring.compare("batch",[base],[{"16-0":row(0,a),"16-6":row(6,b)}])
        self.assertEqual(compare(100,100),(True,False))
        self.assertEqual(compare(90,103),(True,True))
        self.assertEqual(compare(90,104),(False,False))
        self.assertEqual(compare(101,90),(True,False))


if __name__=="__main__":
    unittest.main()
