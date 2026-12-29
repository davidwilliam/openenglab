/-!
# A Python core whose primitive operations are arbitrary

A program is syntax. Its meaning is taken over an arbitrary interpretation `I`: any set of values,
any program state, and any behaviour for attribute access, calls, operators, truth tests and so on,
including changing the state and raising exceptions. A statement proved for every `I` therefore holds
whatever the unchanged code of the repository does, as long as it is deterministic in its state.
-/
namespace PyDiff

inductive Const where
  | none | bool (b : Bool) | int (i : Int) | str (s : String) | other (repr : String)
  deriving DecidableEq, Repr

/-- Expressions and argument lists. An expression evaluates to one value, a list to several. -/
inductive E where
  | nil
  | cons (head tail : E)
  | const (c : Const)
  | loc (x : String)
  | op (tag : String) (args : E)
  | and (a b : E)
  | or (a b : E)
  | not (a : E)
  | ite (c a b : E)
  deriving DecidableEq, Repr

inductive S where
  | skip
  | seq (a b : S)
  | expr (e : E)
  | assign (x : String) (e : E)
  | del (x : String)
  | ite (c : E) (a b : S)
  | loop (c : E) (body orelse : S)
  | forIn (x : String) (iter : E) (body orelse : S)
  | ret (e : E)
  | raise (e : E)
  | brk
  | cont
  | tryExcept (body : S) (x : String) (handler orelse : S)
  | tryFinally (body final : S)
  | withAs (e : E) (x : String) (body : S)
  /-- A change site: the old and the new version of one statement. -/
  | site (id : Nat) (old new : S)
  deriving DecidableEq, Repr

structure Interp where
  V : Type
  St : Type
  const : Const → V
  /-- Any strict operation: result or exception, and the new state. -/
  prim : String → List V → St → Except V V × St
  /-- Truth of a value, which may run code and raise. -/
  truth : V → St → Except V Bool × St
  /-- One step of an iterator: a value, the end, or an exception. -/
  next : V → St → Except V (Option V) × St

variable (I : Interp)

abbrev Env := String → Option I.V
def Env.set {I : Interp} (r : Env I) (x : String) (v : I.V) : Env I := fun y => if y = x then some v else r y
def Env.unset {I : Interp} (r : Env I) (x : String) : Env I := fun y => if y = x then none else r y

@[simp] theorem Env.set_same (r : Env I) (x v) : (r.set x v) x = some v := by simp [Env.set]
@[simp] theorem Env.set_ne (r : Env I) {x y : String} (v) (h : y ≠ x) : (r.set x v) y = r y := by simp [Env.set, h]

/-- How an expression ends. -/
abbrev ER := Except I.V (List I.V) × I.St

mutual
/-- The value of an expression. -/
def E.eval : E → Env I → I.St → ER I
  | .nil, _, s => (.ok [], s)
  | .cons a b, r, s => match a.eval r s with
    | (.error x, s) => (.error x, s)
    | (.ok u, s) => match b.eval r s with
      | (.error x, s) => (.error x, s)
      | (.ok v, s) => (.ok (u ++ v), s)
  | .const c, _, s => (.ok [I.const c], s)
  | .loc x, r, s => match r x with
    | some v => (.ok [v], s)
    | none => match I.prim ("unbound:" ++ x) [] s with
      | (.ok v, s) => (.error v, s)
      | (.error v, s) => (.error v, s)
  | .op t a, r, s => match a.eval r s with
    | (.error x, s) => (.error x, s)
    | (.ok u, s) => match I.prim t u s with
      | (.error x, s) => (.error x, s)
      | (.ok v, s) => (.ok [v], s)
  | .and a b, r, s => match a.eval r s with
    | (.error x, s) => (.error x, s)
    | (.ok u, s) => match I.truth (u.headD (I.const .none)) s with
      | (.error x, s) => (.error x, s)
      | (.ok true, s) => b.eval r s
      | (.ok false, s) => (.ok u, s)
  | .or a b, r, s => match a.eval r s with
    | (.error x, s) => (.error x, s)
    | (.ok u, s) => match I.truth (u.headD (I.const .none)) s with
      | (.error x, s) => (.error x, s)
      | (.ok true, s) => (.ok u, s)
      | (.ok false, s) => b.eval r s
  | .not a, r, s => match a.test r s with
    | (.error x, s) => (.error x, s)
    | (.ok t, s) => (.ok [I.const (.bool !t)], s)
  | .ite c a b, r, s => match c.test r s with
    | (.error x, s) => (.error x, s)
    | (.ok true, s) => a.eval r s
    | (.ok false, s) => b.eval r s
/-- An expression used as a test. As in CPython, each operand of `and`, `or` and `not` is tested once. -/
def E.test : E → Env I → I.St → Except I.V Bool × I.St
  | .and a b, r, s => match a.test r s with
    | (.error x, s) => (.error x, s)
    | (.ok true, s) => b.test r s
    | (.ok false, s) => (.ok false, s)
  | .or a b, r, s => match a.test r s with
    | (.error x, s) => (.error x, s)
    | (.ok true, s) => (.ok true, s)
    | (.ok false, s) => b.test r s
  | .not a, r, s => match a.test r s with
    | (.error x, s) => (.error x, s)
    | (.ok t, s) => (.ok !t, s)
  | .nil, _, s => I.truth (I.const .none) s
  | .cons a b, r, s => match a.eval r s with
    | (.error x, s) => (.error x, s)
    | (.ok u, s) => match b.eval r s with
      | (.error x, s) => (.error x, s)
      | (.ok v, s) => I.truth ((u ++ v).headD (I.const .none)) s
  | .const c, _, s => I.truth (I.const c) s
  | .loc x, r, s => match r x with
    | some v => I.truth v s
    | none => match I.prim ("unbound:" ++ x) [] s with
      | (.ok v, s) => (.error v, s)
      | (.error v, s) => (.error v, s)
  | .op t a, r, s => match a.eval r s with
    | (.error x, s) => (.error x, s)
    | (.ok u, s) => match I.prim t u s with
      | (.error x, s) => (.error x, s)
      | (.ok v, s) => I.truth v s
  | .ite c a b, r, s => match c.test r s with
    | (.error x, s) => (.error x, s)
    | (.ok true, s) => a.test r s
    | (.ok false, s) => b.test r s
end

/-- How a statement ends. `timeout` means the step bound was reached; `flagged` that a change site was
reached inside its condition. -/
inductive Out where
  | normal (r : Env I) (s : I.St)
  | ret (v : I.V) (r : Env I) (s : I.St)
  | exc (v : I.V) (r : Env I) (s : I.St)
  | brk (r : Env I) (s : I.St)
  | cont (r : Env I) (s : I.St)
  | timeout
  | flagged

abbrev Sem := Env I → I.St → Out I

def Out.bind {I : Interp} (o : Out I) (f : Sem I) : Out I := match o with
  | .normal r s => f r s
  | o => o

def loopSem (test : Env I → I.St → Except I.V Bool × I.St) (body orelse : Sem I) : Nat → Sem I
  | 0, _, _ => .timeout
  | n + 1, r, s => match test r s with
    | (.error x, s) => .exc x r s
    | (.ok false, s) => orelse r s
    | (.ok true, s) => match body r s with
      | .normal r s => loopSem test body orelse n r s
      | .cont r s => loopSem test body orelse n r s
      | .brk r s => .normal r s
      | o => o

def forSem (it : I.V) (x : String) (body orelse : Sem I) : Nat → Sem I
  | 0, _, _ => .timeout
  | n + 1, r, s => match I.next it s with
    | (.error e, s) => .exc e r s
    | (.ok none, s) => orelse r s
    | (.ok (some v), s) => match body (r.set x v) s with
      | .normal r s => forSem it x body orelse n r s
      | .cont r s => forSem it x body orelse n r s
      | .brk r s => .normal r s
      | o => o

/-- Leaving a `with` block: call `__exit__`, then continue as `k` unless it raises. -/
def exitWith (m e : I.V) (r : Env I) (s : I.St) (k : I.V → I.St → Out I) : Out I :=
  match I.prim "with.exit" [m, e] s with
  | (.error x, s) => .exc x r s
  | (.ok v, s) => k v s

def ofE (r : Env I) (e : ER I) (k : I.V → I.St → Out I) : Out I := match e with
  | (.error x, s) => .exc x r s
  | (.ok u, s) => k (u.headD (I.const .none)) s

/-- What to run at a change site. -/
abbrev Pick := Nat → Sem I → Sem I → Sem I

def S.sem (p : Pick I) (n : Nat) : S → Sem I
  | .skip => fun r s => .normal r s
  | .seq a b => fun r s => (a.sem p n r s).bind (b.sem p n)
  | .expr e => fun r s => ofE I r (e.eval I r s) fun _ s => .normal r s
  | .assign x e => fun r s => ofE I r (e.eval I r s) fun v s => .normal (r.set x v) s
  | .del x => fun r s => match r x with
    | some _ => .normal (r.unset x) s
    | none => match I.prim ("unbound:" ++ x) [] s with
      | (.ok v, s) => .exc v r s
      | (.error v, s) => .exc v r s
  | .ite c a b => fun r s => match c.test I r s with
    | (.error x, s) => .exc x r s
    | (.ok true, s) => a.sem p n r s
    | (.ok false, s) => b.sem p n r s
  | .loop c b e => loopSem I (c.test I) (b.sem p n) (e.sem p n) n
  | .forIn x i b e => fun r s => ofE I r (i.eval I r s) fun v s =>
      match I.prim "iter" [v] s with
      | (.error x, s) => .exc x r s
      | (.ok it, s) => forSem I it x (b.sem p n) (e.sem p n) n r s
  | .ret e => fun r s => ofE I r (e.eval I r s) fun v s => .ret v r s
  | .raise e => fun r s => ofE I r (e.eval I r s) fun v s => .exc v r s
  | .brk => fun r s => .brk r s
  | .cont => fun r s => .cont r s
  | .tryExcept b x h e => fun r s => match b.sem p n r s with
    | .exc v r s => h.sem p n (r.set x v) s
    | .normal r s => e.sem p n r s
    | o => o
  | .tryFinally b f => fun r s => match b.sem p n r s with
    | .normal r s => f.sem p n r s
    | .ret v r s => (f.sem p n r s).bind fun r s => .ret v r s
    | .exc v r s => (f.sem p n r s).bind fun r s => .exc v r s
    | .brk r s => (f.sem p n r s).bind .brk
    | .cont r s => (f.sem p n r s).bind .cont
    | o => o
  | .withAs e x b => fun r s => ofE I r (e.eval I r s) fun m s =>
      match I.prim "with.enter" [m] s with
      | (.error x, s) => .exc x r s
      | (.ok v, s) => match b.sem p n (r.set x v) s with
        | .normal r s => exitWith I m (I.const .none) r s fun _ s => .normal r s
        | .ret v r s => exitWith I m (I.const .none) r s fun _ s => .ret v r s
        | .brk r s => exitWith I m (I.const .none) r s fun _ s => .brk r s
        | .cont r s => exitWith I m (I.const .none) r s fun _ s => .cont r s
        | .exc v r s => exitWith I m v r s fun w s => match I.truth w s with
          | (.error x, s) => .exc x r s
          | (.ok true, s) => .normal r s
          | (.ok false, s) => .exc v r s
        | o => o
  | .site i a b => p i (a.sem p n) (b.sem p n)

def pickOld : Pick I := fun _ a _ => a
def pickNew : Pick I := fun _ _ b => b

/-- Run the old code, but stop as soon as a site is reached in a state where its condition holds. -/
noncomputable def pickGuard (c : Nat → Env I → I.St → Prop) : Pick I := fun i a _ r s =>
  open Classical in if c i r s then .flagged else a r s

def S.old : S → S
  | .seq a b => .seq a.old b.old | .ite c a b => .ite c a.old b.old | .loop c a b => .loop c a.old b.old
  | .forIn x i a b => .forIn x i a.old b.old | .tryExcept a x b c => .tryExcept a.old x b.old c.old
  | .tryFinally a b => .tryFinally a.old b.old | .withAs e x b => .withAs e x b.old
  | .site _ a _ => a.old | s => s
def S.new : S → S
  | .seq a b => .seq a.new b.new | .ite c a b => .ite c a.new b.new | .loop c a b => .loop c a.new b.new
  | .forIn x i a b => .forIn x i a.new b.new | .tryExcept a x b c => .tryExcept a.new x b.new c.new
  | .tryFinally a b => .tryFinally a.new b.new | .withAs e x b => .withAs e x b.new
  | .site _ _ b => b.new | s => s

/-- Every site of a program satisfies `P`. -/
def S.sites (P : Nat → S → S → Prop) : S → Prop
  | .seq a b | .ite _ a b | .loop _ a b | .forIn _ _ a b | .tryFinally a b => a.sites P ∧ b.sites P
  | .tryExcept a _ b c => a.sites P ∧ b.sites P ∧ c.sites P
  | .withAs _ _ b => b.sites P
  | .site i a b => P i a b
  | _ => True

/-- What a caller sees of a function body: value or exception, and state. Falling off the end returns None. -/
inductive Result where
  | value (v : I.V) (s : I.St) | error (v : I.V) (s : I.St) | timeout | stuck
def Out.result {I : Interp} : Out I → Result I
  | .normal _ s => .value (I.const .none) s
  | .ret v _ s => .value v s
  | .exc v _ s => .error v s
  | .timeout => .timeout
  | _ => .stuck

end PyDiff
