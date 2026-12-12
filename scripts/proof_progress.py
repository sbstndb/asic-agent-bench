"""Public numeric evidence for ordered proof obligations, independent of reward."""
import json
from pathlib import Path


def proof_metrics(directory):
    report = Path(directory) / "proof.json"
    if not report.is_file():
        return {}
    data = json.loads(report.read_text())
    done, total = data["proved"], data["total"]
    if not (type(done) is type(total) is int and 0 <= done <= total <= 100):
        raise ValueError("Invalid proof counts")
    checks = data["checks"]
    if done != sum(c["valid"] is True for c in checks):
        raise ValueError("Inconsistent proof report")
    return dict(proved=done, obligations=total,
                verification_seconds=sum(float(c["elapsed_s"]) for c in checks),
                peak_rss_kib=max((int(c["peak_rss_kib"]) for c in checks), default=None))


def summarize(points, final):
    best = drops = 0
    milestones = []
    previous = None
    for point in points:
        if "proved" not in point:
            previous = None
            continue
        done = point["proved"]
        drops += int(previous is not None and done < previous)
        previous = done
        if done > best:
            milestones.append({k: point[k] for k in ("proved", "wall_seconds", "cpu_seconds")})
        best = max(best, done)
        point["best_proved"] = best
    if "proved" in final and previous is not None:
        drops += int(final["proved"] < previous)
    if not final and not any("proved" in p for p in points):
        return {}
    return {"proof_progress": dict(final=final, first_observations=milestones,
                                   regressions=drops, best_sampled=best)}
