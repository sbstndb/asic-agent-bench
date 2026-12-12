"""Reconstruct the theorem and restrict submissions to a finite circuit language."""
import json
from pathlib import Path
import re
import subprocess

out = Path('/logs/verifier')
raw = Path('/workspace/Proof.lean').read_text()
prefix = Path('/tests/statement.lean').read_text()
theorem = 'theorem correct (a b : BitVec 8) : circuit a b = spec a b := by'
if len(raw) > 4096 or not raw.startswith(prefix) or raw.count(theorem) != 1:
    raise SystemExit('Keep the supplied specification and theorem signature')
expr, proof = raw[len(prefix):].split(theorem)
# Allow only the advertised eight-bit circuit grammar. In particular no commands,
# custom tactics, attributes, auxiliary declarations or axiom introductions.
if not re.fullmatch(r'(?:[ a-z0-9\n()+!&|=:^#.;-])+', expr) or '--' in expr:
    raise SystemExit('Unexpected circuit syntax')
if set(re.findall(r'[a-z]+', expr)) - set('a b s let if then else msb true false'.split()):
    raise SystemExit('Unknown identifier in circuit')
steps = [line.strip() for line in proof.splitlines() if line.strip()]
if steps not in (['unfold spec circuit','bv_decide','#print axioms correct'],
                 ['unfold circuit spec','bv_decide','#print axioms correct']):
    raise SystemExit('Expected the complete unfold and bv_decide proof')
text = prefix + expr.strip('\n') + '\n\n' + theorem + '\n  ' + steps[0] + '\n  bv_decide\n#print axioms correct\n'
Path('Checked.lean').write_text(text)
r = subprocess.run(['lean','-j1','Checked.lean'], capture_output=True, text=True, timeout=45)
log = r.stdout + r.stderr
print(log)
(out/'lean.log').write_text(log)
r.check_returncode()
match = re.search(r"'correct' depends on axioms: \[(.*?)\]", log)
allowed = {'propext','Quot.sound','Classical.choice','Lean.ofReduceBool'}
if not match or not set(match[1].split(', ')) <= allowed:
    raise SystemExit('Unexpected axiom dependency')
(out/'functional.json').write_text(json.dumps({'proved': True, 'input_pairs':65536,
    'axioms':match[1].split(', ')}))
