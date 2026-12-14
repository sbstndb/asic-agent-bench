"""Track each flit on every hop of the 16-router network."""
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
    end = len(bits)-width*i
    return int(bits[end-width:end], 2)


def xy(node, dest):
    x, y = node%4, node//4
    if x != dest%4:
        return 2 if x < dest%4 else 4
    if y != dest//4:
        return 3 if y < dest//4 else 1
    return 0


def exercise(mode, seed, length=1024, abort=False):
    rng = random.Random(seed)
    cycle(1,0,0,0)
    pending = [None]*16
    active, held, born = {}, {}, {}
    delivered, latencies = [0]*16, []
    sources = (1,4,6,9) if mode=="hotspot" else range(16)
    for t in range(length+512):
        for i in sources:
            if pending[i] is not None or t>=length:
                continue
            if mode=="mixed" and rng.randrange(8):
                continue
            dest = {"mixed":rng.randrange(16), "hotspot":5, "transpose":(i%4)*4+i//4,
                    "opposite":15-i}[mode]
            packet = (i<<36) | (dest<<32) | rng.getrandbits(32)
            assert packet not in born
            pending[i] = packet
            born[packet] = t
        sink = rng.getrandbits(16) if mode=="mixed" and t<length else 65535
        ir, ov, ready, data = cycle(0,valid(pending),packed(pending,40),sink)
        ir, ov, ready = [int(x,2) for x in (ir,ov,ready)]
        seen = set()
        for port in range(80):
            packet = lane(data,40,port) if ov>>port&1 else None
            if port in held:
                assert held[port]==packet, ("changed stalled flit", t, port)
            if packet is None:
                continue
            node, direction = divmod(port,5)
            assert packet not in seen and active.get(packet)==node, ("unexpected flit", t, port)
            seen.add(packet)
            assert xy(node,(packet>>32)&15)==direction, ("illegal hop", t, port)
            if not (ready>>port&1):
                held[port] = packet
                continue
            held.pop(port,None)
            if direction:
                active[packet] += (0,-4,1,4,-1)[direction]
            else:
                del active[packet]
                delivered[packet>>36] += int(t<length)
                latencies.append(t-born.pop(packet)+1)
        for i in sources:
            if pending[i] is not None and ir>>(i*5)&1:
                active[pending[i]] = i
                pending[i] = None
        if born:
            assert t-min(born.values())<512, ("starvation", t)
        if abort and t==17:
            return
    assert not (active or held or born), "incomplete drain"
    count = [delivered[i] for i in sources]
    assert min(count)>0
    assert max(latencies) <= 512, "maximum packet latency exceeded"
    p99 = sorted(latencies)[(99*len(latencies)-1)//100]
    rate = sum(count)/length
    skew = (max(count)-min(count))*len(count)/sum(count)
    result = dict(mode=mode, seed=seed, cycles=length, delivered=delivered, p99=p99,
                  throughput=rate, spread=skew, maximum=max(latencies))
    print(result, flush=True)
    if mode=="hotspot":
        assert skew<=.05 and rate>=.4 and p99<=40
    elif mode=="mixed":
        assert rate>=.9 and p99<=128
    else:
        assert rate>=1.2 and p99<=128
    return result


exercise("opposite", 131, abort=True)
report = [exercise(mode,seed) for mode in ("opposite","transpose","hotspot","mixed") for seed in ((71,208) if mode=="mixed" else (71,))]
Path("/logs/verifier/network.json").write_text(json.dumps(report,indent=2)+"\n")
sim.stdin.close()
assert sim.wait(timeout=5)==0
