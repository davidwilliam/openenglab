import PCM.Model
import PCM.Pair
/-!
# Guarantees (locked)

Each guarantee is stated over every sequence of steps, so it holds whatever the model does.
The assumptions about OpenCode are the comments in `PCM.step`:

* A1. A tool missing from the latest request is refused with an error result.
* A2. The history is append-only and every request carries all of it, also after a restart
  or in a fork.
* A3. A denied call, or an ask the user rejects, returns an error result.
* A4. A restart happens between model steps, never between the permission checks of one step.
-/
namespace PCM

/-- G1. In single-command mode, no request offers a tool other than the shell. -/
def OnlyShellOffered (d : Design) : Prop := ∀ steps : List Step, ∀ t ∈ (run d steps).offer, t = .shell

/-- G2. In single-command mode, at most one shell call runs per session. -/
def OneCommand (d : Design) : Prop := ∀ steps : List Step, shellRuns (run d steps).history ≤ 1

/-- G3. With a pair of tools, the second tool never runs before the first has run. -/
def InOrder (p : Pair.Pair) : Prop :=
  ∀ steps : List Step, Pair.Ordered (Pair.run p steps).history p.first p.second

/-- G4. With a pair of tools, at most one change (write or edit) runs per session. -/
def OneChange (p : Pair.Pair) : Prop := ∀ steps : List Step, Pair.changes (Pair.run p steps).history ≤ 1

end PCM
