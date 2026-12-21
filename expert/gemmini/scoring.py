"""Gemmini V3. Compare matched workloads and combine transaction histograms."""
import math
import re

PUBLIC = 137
PRIVATE = 20
FIELDS = {
    "dma": "profile cycles bytes beats rows blocked p99",
    "bank": "profile operations reads cycles conflicts blocked p99",
    "batch": "n profile batch jobs cycles useful input_stalls packets",
}
TARGETS = {"dma": {1,2,3,4}, "bank": {2,3,4}, "batch": {0,1,2,8}}


def validate_plan(plan):
    if (not isinstance(plan, list) or len(plan) != PRIVATE + 1 or plan[0] != PUBLIC
            or any(type(s) is not int or not 1000 <= s < 100000 for s in plan[1:])
            or len(set(plan)) != len(plan)):
        raise ValueError("Expected public seed followed by 20 distinct private seeds")
    return plan


def quantile(hist):
    total = sum(hist.values())
    seen = 0
    for latency in sorted(hist):
        seen += hist[latency]
        if seen * 100 >= 99 * total:
            return latency
    raise ValueError("No observations")


def parse(kind, dim, text):
    fields = FIELDS[kind].split()
    count = {"dma":5, "bank":6, "batch":9}[kind]
    prefix = kind.upper()+" "
    rows = [s for s in text.splitlines() if s.startswith(prefix)]
    if len(rows) != count:
        raise ValueError("Missing or repeated profile")
    result = {}
    for i, line in enumerate(rows):
        tokens = line[len(prefix):].split()
        if len(tokens) != len(fields) + int(kind != "batch"):
            raise ValueError("Unexpected metrics")
        row = {}
        for name, token in zip(fields, tokens):
            if not re.fullmatch(name+r"=[0-9]+", token):
                raise ValueError("Malformed field "+name)
            row[name] = int(token.split("=")[1])
        if row["profile"] != i or row["cycles"] <= 0 or row.get("n",1) != dim:
            raise ValueError("Invalid profile")
        if kind != "batch":
            if not re.fullmatch(r"hist=(?:[1-9][0-9]*:[1-9][0-9]*,)+", tokens[-1]):
                raise ValueError("Invalid histogram")
            pairs = tokens[-1][5:-1].split(",")
            hist = {int(k):int(v) for k,v in (p.split(":") for p in pairs)}
            expected = 256 if kind == "dma" else (16384 if i in (0,5) else 2048)
            if (len(hist)!=len(pairs) or sum(hist.values())!=expected or max(hist)>row["cycles"]
                    or row["p99"]!=quantile(hist) or row.get("operations",256)!=expected):
                raise ValueError("Invalid latency sample")
            row["hist"] = hist
        result[f"{dim}-{i}"] = row
    return result


def pooled(rows):
    hist = {}
    for row in rows:
        for t,n in row["hist"].items():
            hist[int(t)] = hist.get(int(t),0) + n
    return quantile(hist), sum(t*n for t,n in hist.items())


def latency_ok(refs, rows):
    before, base_sum = pooled(refs)
    after, total = pooled(rows)
    # A one-cycle allowance at short latencies cannot excuse sustained slowdowns.
    ok = (after <= before + max(1,before//10) and 10*total <= 11*base_sum
          and all(b["p99"] <= a["p99"] + max(2,a["p99"]//4)
                  for a,b in zip(refs, rows, strict=True)))
    return before, after, ok


def compare(kind, bases, candidates):
    if len(bases) not in (1,PRIVATE) or len(bases)!=len(candidates):
        raise ValueError("Incomplete paired run")
    keys = bases[0].keys()
    if any(r.keys()!=keys for r in bases+candidates):
        raise ValueError("Mismatched profiles")
    target, overall = [], []
    good = True
    for key in keys:
        refs, rows = ([s[key] for s in group] for group in (bases,candidates))
        for ref,row in zip(refs,rows,strict=True):
            if row.keys()!=ref.keys() or any(ref[k]!=row[k] for k in ref if k not in
                    ("cycles","hist","p99","input_stalls","conflicts","blocked")):
                raise ValueError(key+" changed work or traffic")
        p = refs[0]["profile"]
        a,b = (sum(r["cycles"] for r in group) for group in (refs,rows))
        gain = a/b
        minimum = 100 if kind=="bank" and p in (0,1,5) else (
            97 if kind=="batch" and p in (5,6) else 90)
        worst = min(x["cycles"]/y["cycles"] for x,y in zip(refs,rows))
        ok = 100*a >= minimum*b and worst >= minimum/100
        before,after = "-","-"
        if kind!="batch":
            before,after,tail_ok = latency_ok(refs,rows)
            ok &= tail_ok
        good &= ok
        if kind!="batch" or refs[0]["n"]==16:
            if p in TARGETS[kind]:
                target.append(gain)
            overall.append(gain)
        print(key,"cycles",a,"->",b,"p99",before,"->",after,"worst ratio",round(worst,4),
              "OK" if ok else "REGRESSION")
    factors = [math.prod(g)**(1/len(g)) for g in (target,overall)]
    for label,ratio in zip(("target","overall"),factors):
        print(label,"factor",round(ratio,6))
    # Compare integer products exactly, including ties.
    def improves(keys_to_score):
        return math.prod(sum(s[k]["cycles"] for s in bases) for k in keys_to_score) > math.prod(
            sum(s[k]["cycles"] for s in candidates) for k in keys_to_score)
    scored = [k for k in keys if kind!="batch" or bases[0][k]["n"]==16]
    return good, good and improves(scored) and improves([k for k in scored if bases[0][k]["profile"] in TARGETS[kind]])
