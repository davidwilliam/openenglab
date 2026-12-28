import Lean
import PCM
/-!
# Dependency graph of the guarantees (adapted from ProofForge's ProofGraph.lean)

Run after `lake build`: `lake env lean Shapes.lean > shapes.jsonl`. Starting from the guarantee
theorems and specifications, it follows the constants the kernel records in each declaration's type
and value and prints one JSON object per declaration of the `PCM` modules it reaches. Generated
declarations are walked through, constructors, recursors and projections count as their type, and
Lean's core library is not followed. `hole` records any `sorryAx` the kernel sees.
-/

open Lean Meta Elab Command

/-- The module of `n` if its declarations become nodes: the candidate or the locked specification. -/
def tracked (spec : Name) (env : Environment) (n : Name) : Option Name := do
  let idx ← env.getModuleIdxFor? n
  let m := env.header.moduleNames[idx.toNat]!
  if m.getRoot == spec then some m else none

/-- No external library is tracked separately in this project. -/
def fromLibrary (_env : Environment) (_n : Name) : Bool := false

/-- Whether `n` is a declaration Lean generated rather than one written in the source. -/
def generated (env : Environment) (n : Name) : Bool :=
  n.isInternalDetail || isPrivateName n || isMatcherCore env n || isAuxRecursor env n ||
    isNoConfusion env n ||
    match n.components.getLast? with
    | some last =>
      let s := last.toString
      s.startsWith "eq_" || s.startsWith "proof_" || s.startsWith "match_" || s == "eq_def" ||
        s.startsWith "_" || s == "injEq" || s == "inj" || s == "sizeOf_spec" || s == "ctorIdx" ||
        s == "noConfusionType"
    | none => false

/-- The node a constant counts as: itself, its inductive type for a constructor or recursor,
its structure for a projection, or `none` for a generated declaration (walked through). -/
def nodeOf (env : Environment) (n : Name) : Option Name :=
  match env.find? n with
  | some (.ctorInfo v) => some v.induct
  | some (.recInfo _) => some n.getPrefix
  | _ =>
    if let some info := env.getProjectionFnInfo? n then
      match env.find? info.ctorName with
      | some (.ctorInfo v) => some v.induct
      | _ => some n
    else if generated env n then none
    else some n

def kindOf (env : Environment) (n : Name) : String :=
  match env.find? n with
  | some (.thmInfo _) => "theorem"
  | some (.inductInfo _) => if isStructure env n then "structure" else "inductive"
  | some (.defnInfo _) => "def"
  | some (.opaqueInfo _) => "opaque"
  | some (.axiomInfo _) => "axiom"
  | _ => "other"

/-- `sorryAx` in the type or value of a declaration: (explicit `sorry`, inserted for an error). -/
def sorries (ci : ConstantInfo) : Bool × Bool :=
  let es := match ci with
    | .thmInfo v => #[ci.type, v.value]
    | .defnInfo v => #[ci.type, v.value]
    | .opaqueInfo v => #[ci.type, v.value]
    | _ => #[ci.type]
  let isSorry (b : Name) (x : Expr) := x.isAppOfArity ``sorryAx 2 && x.appArg!.isConstOf b
  (es.any (fun e => (e.find? (isSorry ``Bool.false)).isSome),
   es.any (fun e => (e.find? (isSorry ``Bool.true)).isSome))

structure Walk where
  seen : NameSet := {}
  out : NameSet := {}
  lib : NameSet := {}
  explicit : Bool := false
  synthetic : Bool := false

/-- The nodes `n` uses directly, walking through generated declarations. -/
partial def directDeps (spec : Name) (env : Environment) (n : Name) : StateM Walk Unit := do
  let some ci := env.find? n | return
  let (e, s) := sorries ci
  modify fun w => { w with explicit := w.explicit || e, synthetic := w.synthetic || s }
  for m in ci.getUsedConstantsAsSet do
    if fromLibrary env m then
      if let some k := nodeOf env m then modify fun w => { w with lib := w.lib.insert k }
      continue
    if (tracked spec env m).isNone then continue
    match nodeOf env m with
    | some k => modify fun w => { w with out := w.out.insert k }
    | none =>
      unless (← get).seen.contains m do
        modify fun w => { w with seen := w.seen.insert m }
        directDeps spec env m

def sorted (s : NameSet) (n : Name) : Array Name :=
  (s.toList.filter (· != n)).toArray.qsort Name.lt

def strs (ns : Array Name) : String :=
  ", ".intercalate (ns.toList.map fun d => (toJson d.toString).compress)

#eval show CommandElabM Unit from do
  let env ← getEnv
  let spec : Name := `PCM
  let roots : Array Name := #[`PCM.OnlyShellOffered_all, `PCM.fromHistory_OneCommand,
    `PCM.memoryOnly_breaks_OneCommand, `PCM.inOrder, `PCM.oneChange,
    `PCM.readEdit_guarantees, `PCM.writeRead_guarantees, `PCM.Checker.valid, `PCM.Reader.read, `PCM.Checker.algorithm_eq_valid,
    `PCM.Filter.filter_removes_prefix, `PCM.Agent.withinBudget, `PCM.Agent.protectedUnchanged,
    `PCM.Agent.commandsInScope, `PCM.Agent.onlyConfiguredOffered, `PCM.Agent.outsideScratch, `PCM.Verdict.pass_spec,
    `PCM.Verdict.verdict_ignores_text,
    `PCM.Record.nothing_lost, `PCM.Record.nothing_invented]
  let mut queue : Array Name := roots
  let mut done : NameSet := {}
  while h : queue.size > 0 do
    let n := queue.back
    queue := queue.pop
    if done.contains n then continue
    done := done.insert n
    let some m := tracked spec env n | continue
    let ((), w) := (directDeps spec env n).run {}
    let ds := sorted w.out n
    let lines := match ← findDeclarationRanges? n with
      | some r => s!"[{r.range.pos.line},{r.range.endPos.line}]"
      | none => "null"
    let hole := if w.synthetic then "\"error\"" else if w.explicit then "\"sorry\"" else "null"
    IO.println s!"\{\"name\":{(toJson n.toString).compress},\"kind\":\"{kindOf env n}\",\"module\":{(toJson m.toString).compress},\"lines\":{lines},\"deps\":[{strs ds}],\"hole\":{hole}}"
    for d in ds do
      unless done.contains d do queue := queue.push d
