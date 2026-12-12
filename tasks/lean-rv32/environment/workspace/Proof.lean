import Std

abbrev W := BitVec 32
abbrev R := BitVec 5
abbrev Regs := R → W
inductive Op where
  | add (rd a b : R)
  | lw (rd base : R) (off : W)
  | beq (a b : R) (off : W)
abbrev ROM := W → Op
abbrev RAM := W → W
structure Arch where
  pc : W
  rf : Regs
structure Effect where
  npc : W
  rd : R
  val : W

def readReg (r : Regs) (a : R) : W := if a = 0 then 0 else r a

def decode (mem : RAM) (pc : W) (get : Regs) : Op → Effect
  | .add d a b => ⟨pc+4, d, get a + get b⟩
  | .lw d a k => ⟨pc+4, d, mem (get a + k)⟩
  | .beq a b k => ⟨if get a = get b then pc+k else pc+4, 0, 0⟩

def issue (p : ROM) (m : RAM) (s : Arch) : Effect :=
  decode m s.pc (readReg s.rf) (p s.pc)

def commit (s : Arch) : Option Effect → Arch
  | none => s
  | some e => ⟨e.npc, fun a => if e.rd != 0 && a == e.rd then e.val else s.rf a⟩

def forward (s : Arch) (w : Option Effect) (a : R) : W :=
  if a = 0 then 0 else
    match w with
    | none => s.rf a
    | some e => if a = e.rd then e.val else s.rf a

structure Pipe where
  arch : Arch
  fetch : W
  ex : Option W
  wb : Option Effect

def reset (s : Arch) : Pipe := ⟨s, s.pc, none, none⟩

-- Ready gates all stages. A redirect squashes the younger fetch.
def tick (p : ROM) (m : RAM) (q : Pipe) (ready : Bool) : Pipe :=
  if !ready then q else
  let s := commit q.arch q.wb
  match q.ex with
  | none => ⟨s, q.fetch+4, some q.fetch, none⟩
  | some pc =>
    let e := decode m pc (forward q.arch q.wb) (p pc)
    if e.npc = q.fetch then ⟨s, q.fetch+4, some q.fetch, some e⟩
    else ⟨s, e.npc, none, some e⟩

def coherent (p : ROM) (m : RAM) (q : Pipe) : Prop :=
  (q.wb = none ∨ q.wb = some (issue p m q.arch)) ∧
  match q.ex with
  | none => q.fetch = (commit q.arch q.wb).pc
  | some pc => pc = (commit q.arch q.wb).pc ∧ q.fetch = pc+4

def retire (p : ROM) (m : RAM) (s : Arch) (fire : Bool) : Arch :=
  if fire then commit s (some (issue p m s)) else s

def simulate (p : ROM) (m : RAM) (q : Pipe) (s : Arch) : List Bool → Pipe × Arch
  | [] => (q, s)
  | r :: rs => simulate p m (tick p m q r) (retire p m s (r && q.wb.isSome)) rs

theorem bypass (s : Arch) (w : Option Effect) :
    forward s w = readReg (commit s w).rf := by
-- BEGIN
  rfl
-- END

theorem preserve (p : ROM) (m : RAM) (q : Pipe) (r : Bool)
    (h : coherent p m q) : coherent p m (tick p m q r) := by
-- BEGIN
  cases r <;> simp [tick, coherent] at *
-- END

theorem retirement (p : ROM) (m : RAM) (q : Pipe) (r : Bool)
    (h : coherent p m q) :
    (tick p m q r).arch = retire p m q.arch (r && q.wb.isSome) := by
-- BEGIN
  sorry
-- END

theorem trace (p : ROM) (m : RAM) (rs : List Bool) (q : Pipe)
    (h : coherent p m q) :
    (simulate p m q q.arch rs).1.arch = (simulate p m q q.arch rs).2 := by
-- BEGIN
  sorry
-- END

theorem refinement (p : ROM) (m : RAM) (rs : List Bool) (s : Arch) :
    (simulate p m (reset s) s rs).1.arch = (simulate p m (reset s) s rs).2 := by
-- BEGIN
  sorry
-- END
