import Std.Tactic.BVDecide


def layer (x : (BitVec 32)) (d : (BitVec 5)) (i : Nat) (left signed : Bool) : (BitVec 32) :=
  if d.getLsbD i then
    if left then x <<< (2^i : Nat)
    else if signed then x.sshiftRight (2^i)
    else x >>> (2^i : Nat)
  else x

def barrel (x : (BitVec 32)) (d : (BitVec 5)) (left signed : Bool) : (BitVec 32) :=
-- BEGIN
  let a := layer x d 0 left signed
  let b := layer a d 1 left signed
  let c := layer b d 2 left signed
  let e := layer c d 3 left signed
  layer e d 4 left signed
-- END

theorem logicalLeft (x : (BitVec 32)) (d : (BitVec 5)) :
    barrel x d true false = x <<< d := by
-- BEGIN
  unfold barrel layer
  bv_decide
-- END

theorem logicalRight (x : (BitVec 32)) (d : (BitVec 5)) :
    barrel x d false false = x >>> d := by
-- BEGIN
  unfold barrel layer
  bv_decide
-- END

theorem arithmeticRight (x : (BitVec 32)) (d : (BitVec 5)) :
    barrel x d false true = x.sshiftRight' d := by
-- BEGIN
  unfold barrel layer
  bv_decide
-- END
