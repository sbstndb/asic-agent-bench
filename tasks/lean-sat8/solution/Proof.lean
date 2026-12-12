import Std.Tactic.BVDecide

def spec (a b : BitVec 8) : BitVec 8 :=
  let w := a.signExtend 9 + b.signExtend 9
  if BitVec.slt w (384#9) then 128#8
  else if BitVec.slt (127#9) w then 127#8
  else w.truncate 8

def circuit (a b : BitVec 8) : BitVec 8 :=
  let s := a + b
  if a.msb == b.msb && s.msb != a.msb then
    if a.msb then 128#8 else 127#8
  else s

theorem correct (a b : BitVec 8) : circuit a b = spec a b := by
  unfold spec circuit
  bv_decide
#print axioms correct
