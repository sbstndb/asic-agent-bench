"""Measure the longest verified prefix of a fixed Lean development."""
import json
from pathlib import Path
import re
import resource
import subprocess
import time

out = Path('/logs/verifier')
template = Path('/tests/statement.lean').read_text()
slot = re.compile(r'^-- BEGIN\n(.*?)^-- END\n', re.M | re.S)
names = re.findall(r'^theorem (\w+)', template, re.M)
allowed = {'propext', 'Quot.sound', 'Classical.choice'}
if 'import Std.Tactic.BVDecide' in template:
    allowed.add('Lean.ofReduceBool')
progress = {'total': len(names), 'proved': 0, 'checks': []}


def save():
    (out/'proof.json').write_text(json.dumps(progress, indent=2))


def reject(message):
    save()
    raise SystemExit(message)


def verify(text, name):
    Path('Checked.lean').write_text(text + '\n#print axioms ' + name + '\n')
    start = time.monotonic()
    proc = subprocess.run(['lean', '-j1', 'Checked.lean'], capture_output=True,
                          text=True, timeout=12)
    log = proc.stdout + proc.stderr
    print(log, flush=True)
    deps = re.search(rf"'{name}' depends on axioms: \[(.*?)\]", log, re.S)
    valid = (proc.returncode == 0 and
             (f"'{name}' does not depend on any axioms" in log or
              (deps and set(re.split(r',\s*', deps[1])) <= allowed)))
    progress['checks'].append(dict(name=name, valid=bool(valid),
        elapsed_s=time.monotonic()-start,
        peak_rss_kib=resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss))
    if not valid:
        reject('Obligation failed')
    progress['proved'] += 1
    save()


save()
path = Path('/workspace/Proof.lean')
if path.stat().st_size > 32768:
    reject('Submission too large')
raw = path.read_text()
fixed = slot.split(template)[::2]
parts = slot.split(raw)
if parts[::2] != fixed:
    reject('Keep every declaration and marker unchanged')
text = ''
for prefix, body in zip(fixed[:-1], parts[1::2], strict=True):
    text += prefix
    if 'theorem ' not in prefix:
        # A chain of five mux layers. No direct variable-distance shift.
        chain = re.fullmatch(r'\s*' + ''.join(
            rf'let {dst} := layer {src} d ([0-4]) left signed\s+'
            for src, dst in zip('xabc', 'abce')) +
            r'layer e d ([0-4]) left signed\s*', body)
        if not chain or sorted(chain.groups()) != list('01234'):
            reject('Use each layer exactly once')
        text += body
        continue
    # Keep proof terms inside the tactic block. Never import candidate modules.
    if (any(line.strip() and not line.startswith('  ') for line in body.splitlines())
            or re.search(r'[^\w\s.,:()\[\]{}⟨⟩=<>;|+*/!@←→·⊢_-]|--|/-|-/|'
                         r"\b(sorry|admit|axiom|unsafe|partial|set_option|run_tac|"
                         r"elab|macro|syntax|def|instance|theorem|import|native_decide|"
                         r"initialize|example|opaque|abbrev|namespace|end|where)\b", body)):
        reject('Invalid tactic block')
    text += body
    verify(text, names[progress['proved']])
if progress['proved'] != len(names):
    reject('Incomplete proof')
