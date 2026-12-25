import PCM.Agent
namespace PCM.Agent

theorem uses_append (c : Config) (k : Kind) (h : History) (x : Result) :
    uses c k (h ++ [x]) = uses c k h + (if kind c x.tool x.target == some k && x.outcome == .ok then 1 else 0) := by
  simp [uses, List.countP_append]

theorem get_bump (s : State) (k : Kind) : (s.bump k).get k = s.get k + 1 := by
  cases k <;> rfl

theorem get_bump_le (s : State) (k j : Kind) : s.get j ≤ (s.bump k).get j := by
  cases k <;> cases j <;> simp [State.bump, State.get]

theorem onRequest_get (c : Config) (s : State) (win led : History) (k : Kind) :
    (onRequest c s win led).get k = max (uses c k win) (uses c k led) := by
  cases k <;> rfl

/-- The tools that can use a budget. -/
def mayUse (t : Tool) : Kind → Bool
  | .shell => t == .shell
  | .run => t == .shell
  | .change => isChange t

theorem mayUse_of_kind {c : Config} {t : Tool} {x : String} {k : Kind} (h : kind c t x = some k) :
    mayUse t k = true := by
  unfold kind at h
  cases t <;> cases k <;> simp_all [mayUse, counted, isChange] <;> split at h <;> simp_all

theorem kind_change (c : Config) (t : Tool) (x : String) : (kind c t x == some .change) = counted c t x := by
  unfold kind counted isChange
  cases t <;> cases Scope.inScratch c.root c.scratch x <;> simp <;> split <;> first | rfl | decide | simp

/-- A check that is not denied had budget left and used one unit. -/
theorem permit {c : Config} {s : State} {t : Tool} {x : String} {e : Effect} {k : Kind}
    (hk : kind c t x = some k) (h : (onPermission c s t x e).2 ≠ .deny) :
    s.get k < limit c k ∧ (onPermission c s t x e).1 = s.bump k := by
  revert h; simp only [onPermission, hk]; repeat' split
  all_goals simp_all <;> omega

/-- Checks only ever increase the counts. -/
theorem counts_mono (c : Config) (s : State) (t : Tool) (x : String) (e : Effect) (j : Kind) :
    s.get j ≤ (onPermission c s t x e).1.get j := by
  simp only [onPermission]; repeat' split
  all_goals first | exact Nat.le_refl _ | exact get_bump_le _ _ _

/-- The invariant: within the budget, the ledger has every call that ran, and the memory counts
them or the tool that could use the budget is not offered. -/
def Inv (c : Config) (w : World) : Prop :=
  ∀ k, uses c k w.history ≤ limit c k ∧ uses c k w.history ≤ uses c k w.ledger ∧
    (uses c k w.history ≤ w.state.get k ∨ ∀ t ∈ w.offer, mayUse t k = false)

theorem uses_error (c : Config) (k : Kind) (h : History) (t : Tool) (x : String) :
    uses c k (h ++ [⟨t, x, .error⟩]) = uses c k h := by
  simp [uses_append]

theorem inv_step (c : Config) (w : World) (st : Step) (hw : Inv c w) : Inv c (step c w st) := by
  cases st with
  | request =>
      intro k
      refine ⟨(hw k).1, (hw k).2.1, Or.inl ?_⟩
      simp only [step, onRequest_get]; exact Nat.le_trans (hw k).2.1 (Nat.le_max_right _ _)
  | idle => intro k; exact ⟨(hw k).1, (hw k).2.1, Or.inr (by simp [step])⟩
  | restart => intro k; exact ⟨(hw k).1, (hw k).2.1, Or.inr (by simp [step])⟩
  | compact win => exact hw
  | call t x e a o =>
      by_cases hoff : t ∈ w.offer
      · by_cases hb : blocks c t x = true
        · simp only [step, hoff, not_true_eq_false, ite_false, hb, ite_true, assumeBlocked]
          intro k; rw [uses_error]; exact hw k
        · have hb' : blocks c t x = false := by simpa using hb
          rcases hperm : onPermission c w.state t x e with ⟨s', e'⟩
          have hst : (onPermission c w.state t x e).1 = s' := by rw [hperm]
          have hef : (onPermission c w.state t x e).2 = e' := by rw [hperm]
          simp only [step, hoff, not_true_eq_false, ite_false, hb', Bool.false_eq_true, assumeResource, hperm, assumeDeniedIsError, assumeRecorded]
          generalize hr : (e' == .allow || (e' == .ask && a)) = r
          have hnd : r = true → e' ≠ .deny := by intro h1 h2; subst h2; rw [← hr] at h1; simp at h1
          intro k
          have mono := counts_mono c w.state t x e k
          rw [hst] at mono
          rw [uses_append, uses_append]
          by_cases hk : kind c t x = some k ∧ (if r = true then o else Outcome.error) = .ok
          · obtain ⟨hkind, ho⟩ := hk
            have hrt : r = true := by cases r <;> simp_all
            obtain ⟨hlt, hs'⟩ := permit hkind (hef ▸ hnd hrt)
            rw [hst] at hs'
            have hle := (hw k).2.2.resolve_right (fun h => by have := mayUse_of_kind hkind; simp [h t hoff] at this)
            simp only [hkind, ho, beq_self_eq_true, Bool.and_self, ite_true]
            refine ⟨by omega, by have := (hw k).2.1; omega, Or.inl ?_⟩
            rw [hs', get_bump]; omega
          · have : (kind c t x == some k && (if r = true then o else Outcome.error) == .ok) = false := by
              cases h1 : (kind c t x == some k && (if r = true then o else Outcome.error) == .ok)
              · rfl
              · simp at h1; exact absurd ⟨h1.1, h1.2⟩ hk
            simp only [this, Bool.false_eq_true, ite_false, Nat.add_zero]
            refine ⟨(hw k).1, (hw k).2.1, ?_⟩
            rcases (hw k).2.2 with h | h
            · left; omega
            · right; exact h
      · simp only [step, hoff, not_false_eq_true, ite_true, assumeRefused]
        intro k; rw [uses_error]; exact hw k

theorem inv_run (c : Config) (steps : List Step) : ∀ w, Inv c w → Inv c (steps.foldl (step c) w) := by
  induction steps with
  | nil => intro w hw; exact hw
  | cons s rest ih => intro w hw; exact ih _ (inv_step c w s hw)

/-- G8 holds for every configuration. -/
theorem withinBudget (c : Config) : WithinBudget c := by
  intro steps
  have := inv_run c steps {} (fun k => ⟨by simp [uses], by simp [uses], Or.inl (by simp [uses])⟩)
  exact ⟨(this .shell).1, (this .run).1, (this .change).1⟩

/-- Every result that ran passed `tool.execute.before`. -/
def Passed (c : Config) (h : History) : Prop := ∀ r ∈ h, r.outcome = .ok → blocks c r.tool r.target = false

theorem passed_step (c : Config) (w : World) (st : Step) (hw : Passed c w.history) :
    Passed c (step c w st).history := by
  cases st with
  | request => exact hw
  | idle => exact hw
  | restart => exact hw
  | compact win => exact hw
  | call t x e a o =>
      intro r hr ho
      by_cases hoff : t ∈ w.offer
      · by_cases hb : blocks c t x = true
        · simp only [step, hoff, not_true_eq_false, ite_false, hb, ite_true, assumeBlocked,
            List.mem_append, List.mem_singleton] at hr
          rcases hr with hr | hr
          · exact hw r hr ho
          · subst hr; simp at ho
        · have hb' : blocks c t x = false := by simpa using hb
          simp only [step, hoff, not_true_eq_false, ite_false, hb', Bool.false_eq_true, assumeResource] at hr
          rcases hperm : onPermission c w.state t x e with ⟨s', e'⟩
          simp only [hperm, List.mem_append, List.mem_singleton] at hr
          rcases hr with hr | hr
          · exact hw r hr ho
          · subst hr; exact hb'
      · simp only [step, hoff, not_false_eq_true, ite_true, assumeRefused,
          List.mem_append, List.mem_singleton] at hr
        rcases hr with hr | hr
        · exact hw r hr ho
        · subst hr; simp at ho

theorem passed_run (c : Config) (steps : List Step) : ∀ w : World, Passed c w.history →
    Passed c (steps.foldl (step c) w).history := by
  induction steps with
  | nil => intro w hw; exact hw
  | cons s rest ih => intro w hw; exact ih _ (passed_step c w s hw)

theorem passed (c : Config) (steps : List Step) : Passed c (run c steps).history :=
  passed_run c steps {} (by simp [Passed])

/-- G9 holds for every configuration. -/
theorem protectedUnchanged (c : Config) : ProtectedUnchanged c := by
  intro steps r hr ht ho
  have := passed c steps r hr ho
  simp only [blocks, ht, Bool.true_and, Bool.or_eq_false_iff] at this
  exact this.2

/-- G12 holds for every configuration. -/
theorem commandsInScope (c : Config) : CommandsInScope c := by
  intro steps r hr ht ho
  have := passed c steps r hr ho
  simp only [blocks, ht, beq_self_eq_true, Bool.true_and, Bool.or_eq_false_iff, Bool.not_eq_false'] at this
  exact this.1

/-- G1 for this mode holds for every configuration. -/
theorem onlyConfiguredOffered (c : Config) : OnlyConfiguredOffered c := by
  intro steps
  suffices ∀ w : World, (∀ t ∈ w.offer, t ∈ c.tools) → ∀ t ∈ (steps.foldl (step c) w).offer, t ∈ c.tools from
    this {} (by simp)
  induction steps with
  | nil => intro w hw; exact hw
  | cons st rest ih =>
      intro w hw
      apply ih
      cases st with
      | request => intro t ht; simp only [step, offered, List.mem_filter] at ht; exact ht.1
      | idle => simp [step]
      | restart => simp [step]
      | compact win => exact hw
      | call t x e a o =>
          simp only [step]; split
          · exact hw
          · split
            · exact hw
            · rcases onPermission c w.state t (assumeResource x) e with ⟨s', e'⟩; exact hw

theorem changedOutside_length (c : Config) (r : Result) :
    (changedOutside c r).length = if counted c r.tool r.target && r.outcome == .ok then 1 else 0 := by
  unfold changedOutside; split
  · simp_all
  · split <;> simp_all

theorem flatMap_changedOutside (c : Config) (h : History) :
    (h.flatMap (changedOutside c)).length = changes c h := by
  induction h with
  | nil => simp [changes, uses]
  | cons r t ih =>
      rw [List.flatMap_cons, List.length_append, ih, changedOutside_length]
      simp only [changes, uses, List.countP_cons, kind_change]
      omega

/-- G13 holds for every configuration, under A7. -/
theorem outsideScratch (c : Config) : OutsideScratch c := by
  intro steps
  refine ⟨?_, ?_⟩
  · rw [flatMap_changedOutside]; exact (withinBudget c steps).2.2
  · intro p hp
    obtain ⟨r, hr, hpr⟩ := List.mem_flatMap.mp hp
    unfold changedOutside at hpr
    split at hpr
    · rename_i hk
      simp only [Bool.and_eq_true, beq_iff_eq] at hk
      simp only [List.mem_singleton] at hpr
      subst hpr
      exact protectedUnchanged c steps r hr (by simp [counted] at hk; exact hk.1.1) hk.2
    · split at hpr <;> simp at hpr

end PCM.Agent
