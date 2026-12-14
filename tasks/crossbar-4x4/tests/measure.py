"""Drive independent target responses and account for every transfer at both interfaces."""
import json
import random
import subprocess
import sys
from pathlib import Path

sim = subprocess.Popen(["vvp", sys.argv[1]], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)


def cycle(*values):
    print(*(format(v, "x") for v in values), file=sim.stdin, flush=True)
    return sim.stdout.readline().split()


def packed(items, width):
    return sum((v or 0) << (width*i) for i, v in enumerate(items))


def valid(items):
    return sum((v is not None) << i for i, v in enumerate(items))


def lane(bits, width, i):
    return int(bits[::-1][width*i:width*(i+1)][::-1], 2)


def exercise(mode, seed, length=2048, abort=False):
    rng = random.Random(seed)
    cycle(1, 0, 0, 0, 0, 0, 0)
    pending = [None]*4
    accepted, replies, expected, held = {}, {}, {}, {}
    born, count, latencies = [0]*4, [0]*4, []
    for t in range(length+256):
        jitter = mode == "mixed" and t < length
        for i in range(4):
            if t < length and pending[i] is None and i not in accepted:
                dst = rng.randrange(4) if jitter else (seed%4 if mode == "hotspot" else (i+seed)%4)
                pending[i] = (rng.getrandbits(1)<<64) | (dst<<62) | rng.getrandbits(62)
                born[i] = t
        ready = rng.getrandbits(4) if jitter else 15
        sinks = rng.getrandbits(4) if jitter else 15
        returns = [None]*4
        for j, (i, due, value) in replies.items():
            ready &= ~(1<<j)
            if t >= due:
                returns[j] = value
        ir, ov, data, rr, rv, rsp = cycle(0, valid(pending), packed(pending,65), ready,
                                          valid(returns), packed(returns,34), sinks)
        ir, ov, rr, rv = [int(x,2) for x in (ir, ov, rr, rv)]
        for i in range(4):
            if pending[i] is not None and ir>>i&1:
                accepted[i], pending[i] = pending[i], None
        for j in range(4):
            req = lane(data,65,j) if ov>>j&1 else None
            if j in held:
                assert held[j] == req, ("unstable request", t, j)
            if req is not None:
                owners = [i for i, v in accepted.items() if v == req]
                if not (ready>>j&1):
                    owners.extend(i for i, v in enumerate(pending) if v == req)
                assert len(owners)==1 and (req>>62)&3 == j, ("wrong request", t, j)
                if ready>>j&1:
                    held.pop(j,None)
                    i = owners[0]
                    accepted[i] = None
                    replies[j] = (i, t+(rng.randint(1,7) if jitter else 1), rng.getrandbits(34))
                else:
                    held[j] = req
            if returns[j] is not None and rr>>j&1:
                i, _, value = replies.pop(j)
                expected[i] = value
        for i in range(4):
            answer = lane(rsp,34,i) if rv>>i&1 else None
            if 4+i in held:
                assert held[4+i] == answer, ("unstable response", t, i)
            if answer is not None:
                forwarded = any(owner==i and returns[j]==answer for j,(owner,_,_) in replies.items())
                assert expected.get(i)==answer or (forwarded and not (sinks>>i&1)), ("misdelivered response", t, i)
                if sinks>>i&1:
                    held.pop(4+i,None)
                    del expected[i], accepted[i]
                    count[i] += int(t < length)
                    latencies.append(t-born[i]+1)
                else:
                    held[4+i] = answer
            if pending[i] is not None or i in accepted:
                assert t-born[i]<256, ("starvation", t, i)
        if abort and t==17:
            return
    assert not (any(v is not None for v in pending) or accepted or replies or expected or held)
    assert min(count)>0
    assert max(latencies) <= 256, "maximum response latency exceeded"
    p99 = sorted(latencies)[(99*len(latencies)-1)//100]
    rate = sum(count)/length
    skew = (max(count)-min(count))*4/sum(count)
    result = dict(mode=mode, seed=seed, cycles=length, delivered=count, p99=p99,
                  throughput=rate, spread=skew, maximum=max(latencies))
    print(result, flush=True)
    if mode=="hotspot":
        assert skew<=.05 and rate>=.25 and p99<=24
    elif mode=="parallel":
        assert rate>=1 and p99<=6
    else:
        assert rate>=.12 and p99<=96
    return result


exercise("mixed", 313, abort=True)
report = [exercise(mode,seed) for mode in ("parallel","hotspot","mixed") for seed in (71,208)]
Path("/logs/verifier/network.json").write_text(json.dumps(report,indent=2)+"\n")
sim.stdin.close()
assert sim.wait(timeout=5)==0
