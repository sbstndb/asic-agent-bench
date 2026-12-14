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
    # Per initiator, commands wait for their bank and replies wait for their sink.
    pending = [None]*4
    commands = [[] for _ in range(4)]
    replies = [[] for _ in range(4)]
    held = {}
    born, count, latencies = [0]*4, [0]*4, []
    sweep = mode in ("fill","verify")
    peak = mode in ("parallel","rotate","read","write")
    warmup = 32 if peak or mode=="hotspot" else 0
    issued = [0]*4
    end = warmup+length
    for t in range(end+256):
        active = t < end
        scoring = warmup <= t < end
        sinks = rng.getrandbits(4) if mode=="mixed" and active else 15
        if mode=="isolation" and t<128:
            sinks = 14
        for i in range(4):
            if not active or pending[i] is not None or len(commands[i])+len(replies[i])>=4:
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
                bank = (i+seed)%4 if peak else seed%4
                if mode=="rotate":
                    bank = (bank+issued[i])%4
                if mode=="mixed":
                    bank = rng.randrange(4)
                # Avoid ambiguous untagged reads at different initiators.
                reserved = {v>>34 & 1023 for v in pending if v is not None}
                reserved.update(v>>34 & 1023 for q in commands for v,_ in q)
                word = 4*rng.randrange(256)+bank
                while word in reserved:
                    word = (word+4)%1024
                write = rng.getrandbits(1) if mode!="isolation" else 0
                if mode in ("read","write"):
                    write = int(mode=="write")
            pending[i] = (write<<64) | (word<<34) | rng.getrandbits(32)
            born[i] = t
            issued[i] += 1
        iv = valid(pending)
        ir, ce, we, rows, wd, rv, rsp = cycle(0,iv,packed(pending,65),sinks)
        ir, ce, rv = int(ir,2), int(ce,2), int(rv,2)
        if peak and scoring:
            assert (iv & ir)==ce==(rv & sinks)==15, ("bubble in peak window",mode,t)
        if mode=="hotspot" and scoring:
            assert ce==1<<(seed%4) and (rv & sinks).bit_count()==1, ("idle hotspot",t)
        for i in range(4):
            # A retiring reply and a new request can share the same edge.
            answer = lane(rsp,34,i) if rv>>i&1 else None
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
        for bank in range(4):
            if not (ce>>bank&1):
                continue
            word = 4*lane(rows,8,bank)+bank
            write = lane(we,1,bank)
            data = lane(wd,32,bank) if write else None
            owners = [i for i,v in heads.items()
                      if (v>>34)&1023==word and write==v>>64
                      and (not write or data==v&0xffffffff)]
            assert len(owners)==1, ("unexpected SRAM access", t, bank, word)
            i = owners[0]
            del heads[i]
            _, start = commands[i].pop(0)
            if write:
                memory[word] = data
            assert memory[word] is not None
            replies[i].append((0 if write else memory[word],start))
        for i in range(4):
            for q in (commands[i],replies[i]):
                assert not q or t-q[0][1]<256, ("starvation",t,i)
            assert pending[i] is None or t-born[i]<256, ("stalled offer",t,i)
        if mode=="isolation" and t==127:
            assert 0 in held and min(count[1:])>=16, "stalled client blocks shared bank"
            return  # Reset with live replies. SRAM contents must survive.
        if mode=="collision" and len(latencies)==4:
            break
        if sweep and len(latencies)==1024:
            break
    assert not (valid(pending) or any(commands) or any(replies) or held)
    assert max(latencies)<=256
    if sweep or mode=="collision":
        assert len(latencies)==(1024 if sweep else 4)
        return
    assert min(count)>0
    p99 = sorted(latencies)[(99*len(latencies)-1)//100]
    rate = sum(count)/length
    skew = (max(count)-min(count))*4/sum(count)
    result = dict(mode=mode, seed=seed, cycles=length, warmup=warmup, delivered=count, p99=p99,
                  throughput=rate, spread=skew, maximum=max(latencies))
    print(result, flush=True)
    if mode=="hotspot":
        assert skew<=.05 and rate==1 and p99<=12
    elif peak:
        assert rate==4 and p99<=5
    else:
        assert rate>=1.5 and p99<=48
    return result


reset()
exercise("fill", 0)
exercise("verify", 1)
for address in (0, 257, 514, 1023):
    exercise("collision", address)
exercise("isolation", 2)
reset()
exercise("verify", 3)
report = [exercise(mode,seed) for mode in ("parallel","rotate","read","write","hotspot","mixed") for seed in (71,208)]
exercise("verify", 2)
Path("/logs/verifier/network.json").write_text(json.dumps(report,indent=2)+"\n")
sim.stdin.close()
assert sim.wait(timeout=5)==0
