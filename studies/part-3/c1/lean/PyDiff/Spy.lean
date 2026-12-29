import PyDiff.Core
/-! A concrete interpretation used only to compare the semantics with CPython: every object is a spy that
logs the operations on it, and results are drawn from a generator seeded per run. -/
namespace PyDiff.Spy
inductive V where
  | c (k : Const) | spy (id : Nat) | glob (x : String) | cls (x : String) | exc (id : Nat) (cls : String) | native (why : String)
  deriving DecidableEq, Repr
structure St where
  seed : Nat
  n : Nat := 0
  log : Array String := #[]
  /-- Answer of the latest truth test. -/
  last : Option Bool := none
def V.show : V → String
  | .c .none => "None" | .c (.bool true) => "True" | .c (.bool false) => "False" | .c (.int i) => toString i
  | .c (.str s) => "'" ++ s ++ "'" | .c (.other s) => s | .spy i => s!"s{i}" | .glob x => "g:" ++ x | .cls x => "c:" ++ x
  | .exc i k => if i = 0 then "x:" ++ k else s!"x{i}:{k}" | .native w => "NATIVE " ++ w
def draw (seed n : Nat) : Nat := ((seed * 1000003 + n * 7919 + 12345) * 2654435761 % 4294967296) / 256
def classes (cs : Array String) (h : Nat) : String := cs[h / 100 % cs.size]!
variable (cs : Array String)
/-- Log an event and draw its outcome: an exception, or `f` of the draw. -/
def ev (s : St) (e : String) (f : Nat → Nat → V) : Except V V × St :=
  let n := s.n + 1; let h := draw s.seed n; let s' := { s with n, log := s.log.push e, last := none }
  if s.seed % 4 ≠ 0 ∧ h % 100 < 4 then (.error (.exc n (classes cs h)), s') else (.ok (f n (h / 100)), s')
def isSpy : V → Bool | .spy _ | .glob _ => true | _ => false
def args (l : List V) : String := "(" ++ ",".intercalate (l.map V.show) ++ ")"
def refl : String → String
  | "cmp:Lt" => "cmp:Gt" | "cmp:Gt" => "cmp:Lt" | "cmp:LtE" => "cmp:GtE" | "cmp:GtE" => "cmp:LtE" | o => o
def nat (s : St) (w : String) : Except V V × St := (.error (.native w), { s with log := s.log.push "NATIVE" })
def unpackLoop (it : V) (tag : String) : Nat → St → Except V V × St
  | 0, s => match ev cs s s!"next({it.show})" fun _ h => .c (.bool (h % 100 < 60)) with
    | (.ok (.c (.bool false)), s) => (.ok it, s) | (.ok _, s) => nat s "unpack: too many" | r => r
  | k + 1, s => match ev cs s s!"next({it.show})" fun _ h => .c (.bool (h % 100 < 60)) with
    | (.ok (.c (.bool false)), s) => nat s "unpack: too few" | (.ok _, s) => unpackLoop it tag k s | r => r
def prim (tag : String) (a : List V) (s : St) : Except V V × St :=
  if a.any (fun v => match v with | .native _ => true | _ => false) then nat s "propagated" else
  let mk := ev cs s (tag ++ args a) fun n _ => V.spy n
  if tag.startsWith "global:" then
    let x := (tag.drop 7).toString; (.ok (if cs.contains x then .cls x else .glob x), s)
  else if tag.startsWith "unbound:" then (.ok (.exc 0 "UnboundLocalError"), s)
  else if tag == "assert" then (.ok (.exc 0 "AssertionError"), s)
  else if tag == "raise" then match a with
    | [.exc i k] => (.ok (.exc i k), s)
    | [.cls k] => let n := s.n + 1; (.ok (.exc n k), { s with n, log := s.log.push s!"call(){args a}" })
    | [.exc i k, .exc _ _] => (.ok (.exc i k), s) | [.exc i k, .c .none] => (.ok (.exc i k), s)
    | _ => nat s "raise of a non-exception"
  else if tag == "excmatch" then match a with
    -- Interpreter errors (number 0) are real CPython exceptions, outside the test's own class `Exception`.
    | [.exc i k, .cls c] => (.ok (.c (.bool (i != 0 && (c == k || c == "Exception" || c == "BaseException")))), s)
    | [.exc _ k, .spy i] => (.ok (.c (.bool ((s.log.toList.any fun l => l == s!"T{i}:{k}") || (s.log.toList.any fun l => l == s!"T{i}:Exception")))), s)
    | _ => nat s "excmatch"
  else if tag == "cmp:Is" || tag == "cmp:IsNot" then match a with
    | [x, y] => match x, y with
      | .c (.str _), _ | _, .c (.str _) | .c (.int _), _ | _, .c (.int _) | .c (.other _), _ | _, .c (.other _) => nat s "identity of a constant"
      | _, _ => (.ok (.c (.bool ((x == y) == (tag == "cmp:Is")))), s)
    | _ => nat s "is"
  else if tag == "cmp:In" || tag == "cmp:NotIn" then match a with
    | [_, y] => if isSpy y then ev cs s ("cmp:In" ++ args a) fun _ h => .c (.bool ((h % 2 == 0) == (tag == "cmp:In"))) else nat s "in constant"
    | _ => nat s "in"
  else if tag.startsWith "cmp:" then match a with
    | [x, y] => if isSpy x then mk else if isSpy y then ev cs s (refl tag ++ args [y, x]) fun n _ => .spy n else nat s "compare constants"
    | _ => nat s "cmp"
  else if tag.startsWith "bin:" || tag.startsWith "iop:" then match a with
    | [x, y] => if isSpy x || isSpy y then (if isSpy x then mk else ev cs s ("bin:" ++ (tag.drop 4).toString ++ args a) fun n _ => .spy n) else nat s "arithmetic on constants"
    | _ => nat s "bin"
  else if tag.startsWith "unpack:" then match a with
    | [x] => if isSpy x then match ev cs s ("iter" ++ args a) fun n _ => .spy n with
        | (.ok it, s') => match unpackLoop cs it tag (tag.drop 7).toString.toNat! s' with
          | (.ok _, s'') => (.ok it, s'') | r => r
        | r => r
      else nat s "unpack constant"
    | _ => nat s "unpack"
  else if tag.startsWith "proj:" then match a with
    | [.spy it] => (.ok (.spy (it + 1 + (tag.drop 5).toString.toNat!)), s) | _ => nat s "proj"
  else if tag.startsWith "call" then match a with
    | .cls k :: _ => let n := s.n + 1; (.ok (.exc n k), { s with n, log := s.log.push (tag ++ args a) })
    | f :: _ => if isSpy f || tag.contains '*' then mk else nat s "call of a constant"
    | _ => nat s "call"
  else if tag.startsWith "attr:" || tag == "item" || tag == "delitem" || tag.startsWith "delattr:" || tag == "iter" || tag == "with.enter" || tag.startsWith "un:" then
    match a with | x :: _ => if isSpy x || (tag.startsWith "attr:" && (match x with | .c (.str _) => true | _ => false)) then mk else nat s ("operation on a constant") | _ => nat s "op"
  else if tag.startsWith "setattr:" || tag == "setitem" then
    match a with | _ :: x :: _ => if isSpy x then mk else nat s "store in a constant" | _ => nat s "op"
  else if tag == "with.exit" then mk
  else mk
def truth (v : V) (s : St) : Except V Bool × St := match v with
  | .c .none => (.ok false, s) | .c (.bool b) => (.ok b, s) | .c (.int i) => (.ok (i != 0), s) | .c (.str t) => (.ok (t != ""), s)
  | .cls _ | .exc _ _ => (.ok true, s)
  | .spy _ | .glob _ =>
    -- Testing the same value again at once gives the same answer and has no effect.
    match (if s.log.back? == some ("truth" ++ args [v]) then s.last else none) with
    | some b => (.ok b, s)
    | none => match ev cs s ("truth" ++ args [v]) fun _ h => .c (.bool (h % 2 == 0)) with
    | (.ok (.c (.bool b)), s) => (.ok b, { s with last := some b }) | (.error x, s) => (.error x, s) | (_, s) => (.ok false, s)
  | _ => (.error (.native "truth"), { s with log := s.log.push "NATIVE" })
def next (v : V) (s : St) : Except V (Option V) × St :=
  match ev cs s ("next" ++ args [v]) fun n h => if h % 100 < 60 then .spy n else .c .none with
  | (.ok (.spy i), s) => (.ok (some (.spy i)), s) | (.error x, s) => (.error x, s) | (_, s) => (.ok none, s)
def interp : Interp := { V := V, St := St, const := .c, prim := prim cs, truth := truth cs, next := next cs }
def hash (l : String) : Nat := l.foldl (fun h c => (h * 1099511 + c.toNat) % 1000000007) 7
def out (ps : List String) (P : S) (seed : Nat) (full : Bool) : String :=
  let r : Env (interp cs) := fun x => match ps.idxOf? x with | some i => some (V.spy (900000 + i)) | none => none
  let fin (k : String) (s : St) := let l := ";".intercalate s.log.toList; if full then s!"{k}|{l}" else s!"{k}|{s.log.size}|{hash l}"
  match P.sem (interp cs) (pickOld _) 60 r { seed } with
  | .normal _ s => fin "ret None" s | .ret v _ s => fin ("ret " ++ v.show) s | .exc v _ s => fin ("exc " ++ v.show) s
  | .timeout => "TIMEOUT" | _ => "STUCK"
end PyDiff.Spy
