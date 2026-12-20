"""Compare complete, controller-produced reports. Never consume a candidate's own metrics."""
import json
import math
import sys
from pathlib import Path

SOURCES = json.loads(Path(__file__).with_name("sources.json").read_text())
# Family weights in percent, target families, required environment profiles.
SPECS = {
    "ibex": (dict(integer=15, control=15, dsp=15, memory=15, embedded=20,
                  generated=10, interrupts=10), {"control"}, ("fast", "delayed", "contended")),
    "axi": (dict(uniform=15, conflict_free=10, hotspot=10, moving=15, dma=15,
                 cpu=10, mixed=15, stalls=10), {"hotspot", "moving", "mixed"},
            ("10", "25", "50", "75", "90", "100", "120")),
    "gemmini": (dict(b1=20, b2_4=15, b8_16=15, b32_64=15, square=10, skinny=10,
                     ragged=10, switching=5), {"b1", "b2_4"},
                 ("resident", "streaming", "limited", "concurrent", "variable")),
}
GATES = ("correct", "compatible", "regressions_pass", "progress", "timing", "routing", "integrity")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def positive(value):
    require(type(value) in (float, int) and 0 < value < 1e30, "invalid measurement")
    return value


def geomean(pairs):
    return math.exp(math.fsum(w * math.log(v) for w, v in pairs) / sum(w for w, _ in pairs))


def compare(ref, run):
    project = ref["project"]
    weights, targets, profiles = SPECS[project]
    require(ref["split"] in ("development", "validation", "holdout"), "unknown split")
    require(ref["revision"] == SOURCES[project][1], "wrong upstream revision")
    for field in ("project", "revision", "split", "fixture", "clock_ps", "sram_bytes",
                  "port_bits", "mac_units"):
        require(type(run[field]) is type(ref[field]) and run[field] == ref[field], f"changed {field}")
    require(isinstance(ref["fixture"], str) and ref["fixture"].strip(), "missing fixture ID")
    for field in ("clock_ps", "port_bits", "sram_bytes", "mac_units"):
        require(type(ref[field]) is int and ref[field] >= int(field in ("clock_ps", "port_bits")),
                f"invalid {field}")
    for report in (ref, run):
        require(isinstance(report["families"], dict), "family map required")
        for gate in GATES:
            require(report["checks"][gate] is True, f"failed gate: {gate}")
        require(set(report["families"]) == set(weights), "incomplete family set")
    violations = []
    area = positive(run["area_um2"]) / positive(ref["area_um2"])
    if area > (1.05 if project == "ibex" else 1.10):
        violations.append("area")
    results = {}
    worst = {"speed": 1.0, "traffic": 1.0, "p99": 1.0}
    throughputs = {}
    for family in weights:
        a, b = [report["families"][family] for report in (ref, run)]
        require(isinstance(a, dict) and isinstance(b, dict), "profile map required")
        require(set(a) == set(b) == set(profiles), f"missing profile in {family}")
        gains, rates = [], []
        for profile in profiles:
            x, y = a[profile], b[profile]
            label = f"{family}/{profile}"
            require(positive(x["work"]) == positive(y["work"]), f"work mismatch: {label}")
            speed = positive(x["cycles"]) / positive(y["cycles"])
            rates.append((1, speed))
            worst["speed"] = min(worst["speed"], speed)
            if speed < .90 or (project == "axi" and family == "conflict_free" and speed < 1):
                violations.append(label + "/throughput")
            for key in ("traffic", "p99"):
                before, after = x[key], y[key]
                if key == "traffic" and before == 0:
                    require(type(before) is int and type(after) is int and after >= 0, "bad traffic")
                    if after:
                        violations.append(label + "/new traffic")
                    continue
                ratio = positive(after) / positive(before)
                worst[key] = max(worst[key], ratio)
                if ratio > 1.10:
                    violations.append(label + "/" + key)
            if project == "axi":
                for row in (x, y):
                    require(.95 <= positive(row["fairness"]) <= 1, f"fairness: {label}")
                speed = math.sqrt(speed * x["p99"] / y["p99"])
            gains.append((1, speed))
        results[family] = geomean(gains)
        throughputs[family] = geomean(rates)
        floor = .97 if project == "gemmini" and family in {"b32_64", "square"} else .95
        if min(throughputs[family], results[family]) < floor - 1e-12:
            violations.append(family + "/average")
    def aggregate(group):
        return geomean([(weights[k], results[k]) for k in group])
    overall = aggregate(weights)
    target = aggregate(targets)
    other = aggregate(weights.keys() - targets)
    other_rate = geomean([(weights[k], throughputs[k]) for k in weights.keys() - targets])
    if min(other, other_rate) < .98 - 1e-12:
        violations.append("non-target average")
    score = 100 * overall / math.sqrt(area)
    improved = min(score / 100, target, overall) > 1 + 1e-9
    return dict(project=project, split=ref["split"], score=None if violations else score,
                verdict="Regression" if violations else "Improved" if improved else "Qualified",
                performance=overall, target=target, other=other, area_ratio=area,
                families=results, throughput=throughputs, worst=worst, violations=violations)


def score(ref, run):
    try:
        return compare(ref, run)
    except (ValueError, KeyError, TypeError, ArithmeticError) as error:
        return dict(verdict="Invalid", score=0, reason=str(error))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: python3 expert/score.py baseline.json candidate.json")
    result = score(*(json.loads(Path(path).read_text()) for path in sys.argv[1:]))
    print(json.dumps(result, indent=2, allow_nan=False))
    sys.exit(int(result["verdict"] in {"Invalid", "Regression"}))
