"""Check bank commands and independently mirror the 2,048 SRAM words."""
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


memory = [None]*2048


def reset():
    _, ce, *_ = cycle(1,0,0,0)
    assert int(ce,2)==0, "SRAM command during reset"


def exercise(mode, seed, length=2048):
    rng = random.Random(seed)
    # Per initiator, commands wait for their bank and replies wait for their sink.
    pending = [None]*8
    commands = [[] for _ in range(8)]
    replies = [[] for _ in range(8)]
    held = {}
    born, count, latencies = [0]*8, [0]*8, []
    sweep = mode in ("fill","verify")
    peak = mode in ("parallel","rotate","read","write")
    warmup = 32 if peak or mode=="hotspot" else 0
    issued = [0]*8
    end = warmup+length
    for t in range(end+256):
        active = t < end
        scoring = warmup <= t < end
        sinks = rng.getrandbits(8) if mode=="mixed" and active else 255
        if mode=="isolation" and t<128:
            sinks = 254
        for i in range(8):
            if not active or pending[i] is not None or len(commands[i])+len(replies[i])>=4:
                continue
            if mode=="collision":
                if issued[i]:
                    continue
                # Seven distinct stores and one load, serialized by actual bank order.
                word, write = seed, i!=seed%8
            elif sweep:
                if issued[i] == 256:
                    continue
                word = issued[i]*8 + ((i + seed)%8)
                write = mode=="fill"
            else:
                bank = (i+seed)%8 if peak else seed%8
                if mode=="rotate":
                    bank = (bank+issued[i])%8
                if mode=="mixed":
                    bank = rng.randrange(8)
                # Avoid ambiguous untagged reads at different initiators.
                reserved = {v>>67 & 2047 for v in pending if v is not None}
                reserved.update(v>>67 & 2047 for q in commands for v,_ in q)
                word = 8*rng.randrange(256)+bank
                while word in reserved:
                    word = (word+8)%2048
                write = rng.getrandbits(1) if mode!="isolation" else 0
                if mode in ("read","write"):
                    write = int(mode=="write")
            pending[i] = (write<<96) | (word<<67) | rng.getrandbits(64)
            born[i] = t
            issued[i] += 1
        iv = valid(pending)
        ir, ce, we, rows, wd, rv, rsp = cycle(0,iv,packed(pending,97),sinks)
        ir, ce, rv = int(ir,2), int(ce,2), int(rv,2)
        if peak and scoring:
            assert (iv & ir)==ce==(rv & sinks)==255, ("bubble in peak window",mode,t)
        if mode=="hotspot" and scoring:
            assert ce==1<<(seed%8) and (rv & sinks).bit_count()==1, ("idle hotspot",t)
        for i in range(8):
            # A retiring reply and a new request can share the same edge.
            answer = lane(rsp,66,i) if rv>>i&1 else None
            if i in held:
                assert answer==held[i], ("response changed while stalled",t,i)
            if answer is not None:
                assert replies[i] and answer==replies[i][0][0], ("bad SRAM response",t,i)
                if sinks>>i&1:
                    held.pop(i,None)
                    _, start = replies[i].pop(0)
                    count[i] += int(scoring)
                    latencies.append(t-start+1)
                else:
                    held[i] = answer
            if pending[i] is not None and ir>>i&1:
                commands[i].append((pending[i],born[i]))
                pending[i] = None
        # Snapshot queue heads so bank enumeration cannot issue a second
        # operation from the same initiator on this edge.
        heads = {i:q[0][0] for i,q in enumerate(commands) if q}
        for bank in range(8):
            if not (ce>>bank&1):
                continue
            word = 8*lane(rows,8,bank)+bank
            write = lane(we,1,bank)
            data = lane(wd,64,bank) if write else None
            owners = [i for i,v in heads.items()
                      if (v>>67)&2047==word and write==v>>96
                      and (not write or data==v&0xffffffffffffffff)]
            assert len(owners)==1, ("unexpected SRAM access", t, bank, word)
            i = owners[0]
            del heads[i]
            _, start = commands[i].pop(0)
            if write:
                memory[word] = data
            assert memory[word] is not None
            replies[i].append((0 if write else memory[word],start))
        for i in range(8):
            for q in (commands[i],replies[i]):
                assert not q or t-q[0][1]<256, ("starvation",t,i)
            assert pending[i] is None or t-born[i]<256, ("stalled offer",t,i)
        if mode=="isolation" and t==127:
            assert 0 in held and min(count[1:])>=16, "stalled client blocks shared bank"
            return  # Reset with live replies. SRAM contents must survive.
        if mode=="collision" and len(latencies)==8:
            break
        if sweep and len(latencies)==2048:
            break
    assert not (valid(pending) or any(commands) or any(replies) or held)
    assert max(latencies)<=256
    if sweep or mode=="collision":
        assert len(latencies)==(2048 if sweep else 8)
        return
    assert min(count)>0
    p99 = sorted(latencies)[(99*len(latencies)-1)//100]
    rate = sum(count)/length
    skew = (max(count)-min(count))*8/sum(count)
    result = dict(mode=mode, seed=seed, cycles=length, warmup=warmup, delivered=count, p99=p99,
                  throughput=rate, spread=skew, maximum=max(latencies))
    print(result, flush=True)
    if mode=="hotspot":
        assert skew<=.05 and rate==1 and p99<=16
    elif peak:
        assert rate==8 and p99<=5
    else:
        assert rate>=3.0 and p99<=48
    return result


reset()
exercise("fill", 0)
exercise("verify", 1)
for address in (0, 257, 514, 771, 1028, 1285, 1542, 2047):
    exercise("collision", address)
exercise("isolation", 2)
reset()
exercise("verify", 3)
report = [exercise(mode,seed) for mode in ("parallel","rotate","read","write","hotspot","mixed") for seed in (71,208)]
exercise("verify", 2)
Path("/logs/verifier/network.json").write_text(json.dumps(report,indent=2)+"\n")
sim.stdin.close()
assert sim.wait(timeout=5)==0
