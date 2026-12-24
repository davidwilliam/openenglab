import PCM.Spec
namespace PCM

/-- The memory-only design breaks G2: a restart lets a second command run. -/
def restartTrace : List Step :=
  [.request, .call .shell .allow false .ok, .restart, .request, .call .shell .allow false .ok]

theorem memoryOnly_two_runs : shellRuns (run memoryOnly restartTrace).history = 2 := by decide

theorem memoryOnly_breaks_OneCommand : ¬ OneCommand memoryOnly := by
  intro h
  have := h restartTrace
  rw [memoryOnly_two_runs] at this
  omega

end PCM

namespace PCM

/-- The invariant behind G2: at most one run, and once a run happened the plugin either
remembers it or the latest request no longer offers the shell. -/
def Inv (w : World) : Prop :=
  shellRuns w.history ≤ 1 ∧ (shellRuns w.history = 1 → w.state.used = true ∨ Tool.shell ∉ w.offer)

theorem shellRuns_append (h : History) (r : Result) :
    shellRuns (h ++ [r]) = shellRuns h + (if r.tool == .shell && r.outcome == .ok then 1 else 0) := by
  simp [shellRuns, List.countP_append]

theorem ranShell_of_runs {h : History} (hr : shellRuns h = 1) : ranShell h = true := by
  unfold shellRuns at hr
  unfold ranShell
  have : 0 < h.countP (fun r => r.tool == .shell && r.outcome == .ok) := by omega
  obtain ⟨r, hm, hp⟩ := List.countP_pos_iff.mp this
  exact List.any_eq_true.mpr ⟨r, hm, by simpa using hp⟩

theorem inv_step (w : World) (s : Step) (hw : Inv w) : Inv (step fromHistory w s) := by
  obtain ⟨hle, hone⟩ := hw
  cases s with
  | request =>
      refine ⟨hle, fun h1 => Or.inl ?_⟩
      have h1' : shellRuns w.history = 1 := by simpa [step] using h1
      simp [step, fromHistory, ranShell_of_runs h1']
  | idle => exact ⟨hle, fun _ => Or.inr (by simp [step])⟩
  | restart => exact ⟨hle, fun _ => Or.inr (by simp [step])⟩
  | call t e approved o =>
      by_cases hoff : t ∈ w.offer
      · cases t with
        | shell =>
            cases hu : w.state.used with
            | true =>
                -- The slot is used: every shell permission is denied and an error is recorded.
                cases e <;> simp_all [step, fromHistory, decide, shellRuns_append, Inv]
            | false =>
                have h0 : shellRuns w.history = 0 := by
                  rcases Nat.lt_or_ge (shellRuns w.history) 1 with h | h
                  · omega
                  · have := hone (by omega); simp_all
                cases e <;> cases approved <;> cases o <;>
                  simp_all [step, fromHistory, decide, shellRuns_append, Inv]
        | read | write | edit =>
            simp_all [step, fromHistory, decide, shellRuns_append, Inv]
      · simp_all [step, shellRuns_append, Inv]

theorem inv_run (steps : List Step) : ∀ w, Inv w → Inv (steps.foldl (step fromHistory) w) := by
  induction steps with
  | nil => intro w hw; exact hw
  | cons s rest ih => intro w hw; exact ih _ (inv_step w s hw)

/-- G2 holds for the history-based design, over every sequence of steps. -/
theorem fromHistory_OneCommand : OneCommand fromHistory := by
  intro steps
  exact (inv_run steps {} ⟨by simp [shellRuns], fun h => by simp [shellRuns] at h⟩).1

end PCM

namespace PCM

theorem offer_step (d : Design) (w : World) (s : Step) (hw : ∀ t ∈ w.offer, t = .shell) :
    ∀ t ∈ (step d w s).offer, t = .shell := by
  cases s with
  | request => intro t ht; simp only [step, offered] at ht; split at ht <;> simp_all
  | idle => simp [step]
  | restart => simp [step]
  | call t e a o =>
      intro x hx
      by_cases h : t ∈ w.offer
      · simp only [step, h] at hx; simp at hx; exact hw x hx
      · simp only [step, h] at hx; simp at hx; exact hw x hx

/-- G1 holds for both designs. -/
theorem OnlyShellOffered_all (d : Design) : OnlyShellOffered d := by
  intro steps
  suffices ∀ w : World, (∀ t ∈ w.offer, t = .shell) →
      ∀ t ∈ (steps.foldl (step d) w).offer, t = .shell from this {} (by simp)
  induction steps with
  | nil => intro w hw; exact hw
  | cons s rest ih => intro w hw; exact ih _ (offer_step d w s hw)

end PCM
