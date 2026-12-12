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
  sorry
-- END

theorem invariant (m prev acc b : Int) (bs : List Int) :
    run m prev acc (b :: bs) = acc + (prev + value (b :: bs))*m := by
-- BEGIN
  sorry
-- END

theorem multiply (m : Int) (bits : List Int) :
    run m 0 0 bits = value bits * m := by
-- BEGIN
  sorry
-- END
