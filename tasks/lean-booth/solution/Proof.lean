import Std

-- Little-endian two's complement. The final bit has negative weight.
def value : List Int → Int
  | [] => 0
  | [b] => -b
  | b :: c :: bs => b + 2 * value (c :: bs)

-- A cycle adds the recoded digit times the current multiplicand.
def run (m prev acc : Int) : List Int → Int
  | [] => acc
  | b :: bs => run (2*m) b (acc + (prev-b)*m) bs

theorem digit (m prev b rest : Int) :
    (prev-b)*m + (b+rest)*(2*m) = (prev+(b+2*rest))*m := by
-- BEGIN
  rw [Int.sub_mul, Int.add_mul, Int.add_mul prev, Int.add_mul b (2*rest), ← Int.mul_assoc b, ← Int.mul_assoc rest, Int.mul_comm b 2, Int.mul_comm rest 2, Int.mul_assoc 2 b, Int.mul_assoc 2 rest]
  omega
-- END

theorem invariant (m prev acc b : Int) (bs : List Int) :
    run m prev acc (b :: bs) = acc + (prev + value (b :: bs))*m := by
-- BEGIN
  induction bs generalizing m prev acc b with
  | nil => simp [run, value, Int.sub_eq_add_neg]
  | cons c cs ih =>
    rw [run, ih, value, Int.add_assoc, digit]
-- END

theorem multiply (m : Int) (bits : List Int) :
    run m 0 0 bits = value bits * m := by
-- BEGIN
  cases bits with
  | nil => simp [run, value]
  | cons b bs => simp [invariant]
-- END
