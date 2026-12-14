"""Check bank commands and independently mirror the 1,024 SRAM words."""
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


memory = [None]*1024


def reset():
    _, ce, *_ = cycle(1,0,0,0)
    assert int(ce,2)==0, "SRAM command during reset"


def exercise(mode, seed, length=2048):
    rng = random.Random(seed)
    pending = [None]*4
    accepted, expected, held = {}, {}, {}
    born, count, latencies = [0]*4, [0]*4, []
    sweep = mode in ("fill","verify")
    issued = [0]*4
    for t in range(length+256):
        active = t < length
        sinks = rng.getrandbits(4) if mode=="mixed" and active else 15
        if mode=="isolation" and t<128:
            sinks = 14
        for i in range(4):
            if not active or pending[i] is not None or i in accepted:
                continue
            if mode=="collision":
                if issued[i]:
                    continue
                # Three distinct stores and one load, serialized by actual bank order.
                word, write = seed, i!=seed%4
            elif sweep:
                if issued[i] == 256:
                    continue
                word = issued[i]*4 + ((i + seed)%4)
                write = mode=="fill"
            else:
                bank = (i+seed)%4 if mode=="parallel" else seed%4
                if mode=="mixed":
                    bank = rng.randrange(4)
                # Keep command ownership unambiguous without adding a tag to SRAM.
                reserved = {v>>34 & 1023 for v in [*pending,*accepted.values()] if v is not None}
                word = 4*rng.randrange(256)+bank
                while word in reserved:
                    word = (word+4)%1024
                write = rng.getrandbits(1) if mode!="isolation" else 0
            pending[i] = (write<<64) | (word<<34) | rng.getrandbits(32)
            born[i] = t
            issued[i] += 1
        ir, ce, we, rows, wd, rv, rsp = cycle(0,valid(pending),packed(pending,65),sinks)
        ir, ce, rv = int(ir,2), int(ce,2), int(rv,2)
        for i in range(4):
            if pending[i] is not None and ir>>i&1:
                accepted[i], pending[i] = pending[i], None
        for bank in range(4):
            if not (ce>>bank&1):
                continue
            word = 4*lane(rows,8,bank)+bank
            write = lane(we,1,bank)
            data = lane(wd,32,bank) if write else None
            owners = [i for i,v in accepted.items()
                      if i not in expected and (v>>34)&1023==word and write==v>>64
                      and (not write or data==v&0xffffffff)]
            assert len(owners)==1, ("unexpected SRAM access", t, bank, word)
            i = owners[0]
            if write:
                memory[word] = data
            assert memory[word] is not None
            expected[i] = (t,0 if write else memory[word])
        for i in range(4):
            answer = lane(rsp,34,i) if rv>>i&1 else None
            if i in held:
                assert answer==held[i], ("response changed while stalled",t,i)
            if answer is not None:
                assert i in expected and t>expected[i][0] and answer==expected[i][1], ("bad SRAM response",t,i)
                if sinks>>i&1:
                    held.pop(i,None)
                    del expected[i], accepted[i]
                    count[i] += int(active)
                    latencies.append(t-born[i]+1)
                else:
                    held[i] = answer
            if i in accepted or pending[i] is not None:
                assert t-born[i]<256, ("starvation", t, i)
        if mode=="isolation" and t==127:
            assert 0 in held and min(count[1:])>=16, "stalled client blocks shared bank"
            return  # Reset with live replies. SRAM contents must survive.
        if mode=="collision" and len(latencies)==4:
            break
        if sweep and len(latencies)==1024:
            break
    assert not (any(v is not None for v in pending) or accepted or expected or held)
    assert max(latencies)<=256
    if sweep or mode=="collision":
        assert len(latencies)==(1024 if sweep else 4)
        return
    assert min(count)>0
    p99 = sorted(latencies)[(99*len(latencies)-1)//100]
    rate = sum(count)/length
    skew = (max(count)-min(count))*4/sum(count)
    result = dict(mode=mode, seed=seed, cycles=length, delivered=count, p99=p99,
                  throughput=rate, spread=skew, maximum=max(latencies))
    print(result, flush=True)
    if mode=="hotspot":
        assert skew<=.05 and rate>=.6 and p99<=12
    elif mode=="parallel":
        assert rate>=1.2 and p99<=5
    else:
        assert rate>=.5 and p99<=48
    return result


reset()
exercise("fill", 0)
exercise("verify", 1)
for address in (0, 257, 514, 1023):
    exercise("collision", address)
exercise("isolation", 2)
reset()
exercise("verify", 3)
report = [exercise(mode,seed) for mode in ("parallel","hotspot","mixed") for seed in (71,208)]
exercise("verify", 2)
Path("/logs/verifier/network.json").write_text(json.dumps(report,indent=2)+"\n")
sim.stdin.close()
assert sim.wait(timeout=5)==0
