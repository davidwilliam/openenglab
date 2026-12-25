import PCM.Agent
namespace PCM.Agent

theorem shellRuns_append (h : History) (x : Result) :
    shellRuns (h ++ [x]) = shellRuns h + (if x.tool == .shell && x.outcome == .ok then 1 else 0) := by
  simp [shellRuns, List.countP_append]

theorem changes_append (c : Config) (h : History) (x : Result) :
    changes c (h ++ [x]) = changes c h + (if counted c x.tool x.target && x.outcome == .ok then 1 else 0) := by
  simp [changes, List.countP_append]

/-- A shell check that is not denied had budget left and used one unit. -/
theorem shell_allowed {c : Config} {s : State} {x : String} {e : Effect}
    (h : (onPermission c s .shell x e).2 ≠ .deny) :
    s.shells < c.shells ∧ (onPermission c s .shell x e).1 = { s with shells := s.shells + 1 } := by
  revert h; simp only [onPermission]; repeat' split
  all_goals simp_all <;> omega

/-- A change check that is not denied had budget left and used one unit. -/
theorem change_allowed {c : Config} {s : State} {t : Tool} {x : String} {e : Effect} (ht : counted c t x = true)
    (h : (onPermission c s t x e).2 ≠ .deny) :
    s.edits < c.edits ∧ (onPermission c s t x e).1 = { s with edits := s.edits + 1 } := by
  have hs : t ≠ .shell := by intro h; subst h; simp [counted, isChange] at ht
  revert h; simp only [onPermission, ht]; repeat' split
  all_goals simp_all <;> omega

/-- Checks only ever increase the counts. -/
theorem counts_mono (c : Config) (s : State) (t : Tool) (x : String) (e : Effect) :
    s.shells ≤ (onPermission c s t x e).1.shells ∧ s.edits ≤ (onPermission c s t x e).1.edits := by
  simp only [onPermission]; repeat' split
  all_goals simp_all

def Inv (c : Config) (w : World) : Prop :=
  shellRuns w.history ≤ c.shells ∧ changes c w.history ≤ c.edits ∧
  (shellRuns w.history ≤ w.state.shells ∨ Tool.shell ∉ w.offer) ∧
  (changes c w.history ≤ w.state.edits ∨ ∀ t ∈ w.offer, isChange t = false)

theorem inv_step (c : Config) (w : World) (st : Step) (hw : Inv c w) : Inv c (step c w st) := by
  obtain ⟨hs, he, hsd, hed⟩ := hw
  cases st with
  | request =>
      refine ⟨hs, he, Or.inl ?_, Or.inl ?_⟩ <;> (simp only [step, onRequest, assumeFullHistory]; omega)
  | idle => exact ⟨hs, he, Or.inr (by simp [step]), Or.inr (by simp [step])⟩
  | restart => exact ⟨hs, he, Or.inr (by simp [step]), Or.inr (by simp [step])⟩
  | call t x e a o =>
      by_cases hoff : t ∈ w.offer
      · by_cases hb : blocks c t x = true
        · have h1 : shellRuns (w.history ++ [⟨t, x, .error⟩]) = shellRuns w.history := by simp [shellRuns_append]
          have h2 : changes c (w.history ++ [⟨t, x, .error⟩]) = changes c w.history := by simp [changes_append]
          simp only [step, hoff, not_true_eq_false, ite_false, hb, ite_true, assumeBlocked]
          exact ⟨h1 ▸ hs, h2 ▸ he, h1 ▸ hsd, h2 ▸ hed⟩
        · have hb' : blocks c t x = false := by simpa using hb
          rcases hperm : onPermission c w.state t x e with ⟨s', e'⟩
          have hst : (onPermission c w.state t x e).1 = s' := by rw [hperm]
          have hef : (onPermission c w.state t x e).2 = e' := by rw [hperm]
          obtain ⟨mS, mE⟩ := counts_mono c w.state t x e
          rw [hst] at mS mE
          simp only [step, hoff, not_true_eq_false, ite_false, hb', Bool.false_eq_true, assumeResource, hperm, assumeDeniedIsError]
          generalize hr : (e' == .allow || (e' == .ask && a)) = r
          have hnd : r = true → e' ≠ .deny := by intro h1 h2; subst h2; rw [← hr] at h1; simp at h1
          refine ⟨?_, ?_, ?_, ?_⟩
          · rw [shellRuns_append]
            by_cases hk : t = .shell ∧ (if r = true then o else Outcome.error) = .ok
            · obtain ⟨ht, ho⟩ := hk
              have hrt : r = true := by cases r <;> simp_all
              subst ht
              obtain ⟨hlt, _⟩ := shell_allowed (hef ▸ hnd hrt)
              have := hsd.resolve_right (by simpa using hoff)
              simp only [ho, beq_self_eq_true, Bool.and_self, ite_true]; omega
            · have : (t == .shell && (if r = true then o else Outcome.error) == .ok) = false := by
                cases h1 : (t == .shell && (if r = true then o else Outcome.error) == .ok)
                · rfl
                · simp at h1; exact absurd ⟨h1.1, h1.2⟩ hk
              simp only [this]; simpa using hs
          · rw [changes_append]
            by_cases hk : counted c t x = true ∧ (if r = true then o else Outcome.error) = .ok
            · obtain ⟨ht, ho⟩ := hk
              have hrt : r = true := by cases r <;> simp_all
              obtain ⟨hlt, _⟩ := change_allowed ht (hef ▸ hnd hrt)
              have := hed.resolve_right (fun h => by simp [counted, h t hoff] at ht)
              simp only [ho, ht, beq_self_eq_true, Bool.and_self, ite_true]; omega
            · have : (counted c t x && (if r = true then o else Outcome.error) == .ok) = false := by
                cases h1 : (counted c t x && (if r = true then o else Outcome.error) == .ok)
                · rfl
                · simp at h1; exact absurd ⟨h1.1, h1.2⟩ hk
              simp only [this]; simpa using he
          · rw [shellRuns_append]
            by_cases hk : t = .shell ∧ (if r = true then o else Outcome.error) = .ok
            · obtain ⟨ht, ho⟩ := hk
              have hrt : r = true := by cases r <;> simp_all
              subst ht
              obtain ⟨_, hs'⟩ := shell_allowed (hef ▸ hnd hrt)
              rw [hst] at hs'
              have := hsd.resolve_right (by simpa using hoff)
              left; simp only [ho, beq_self_eq_true, Bool.and_self, ite_true, hs']; omega
            · have : (t == .shell && (if r = true then o else Outcome.error) == .ok) = false := by
                cases h1 : (t == .shell && (if r = true then o else Outcome.error) == .ok)
                · rfl
                · simp at h1; exact absurd ⟨h1.1, h1.2⟩ hk
              simp only [this, Bool.false_eq_true, ite_false, Nat.add_zero]
              rcases hsd with h | h
              · left; omega
              · right; exact h
          · rw [changes_append]
            by_cases hk : counted c t x = true ∧ (if r = true then o else Outcome.error) = .ok
            · obtain ⟨ht, ho⟩ := hk
              have hrt : r = true := by cases r <;> simp_all
              obtain ⟨_, hs'⟩ := change_allowed ht (hef ▸ hnd hrt)
              rw [hst] at hs'
              have := hed.resolve_right (fun h => by simp [counted, h t hoff] at ht)
              left; simp only [ho, ht, beq_self_eq_true, Bool.and_self, ite_true, hs']; omega
            · have : (counted c t x && (if r = true then o else Outcome.error) == .ok) = false := by
                cases h1 : (counted c t x && (if r = true then o else Outcome.error) == .ok)
                · rfl
                · simp at h1; exact absurd ⟨h1.1, h1.2⟩ hk
              simp only [this, Bool.false_eq_true, ite_false, Nat.add_zero]
              rcases hed with h | h
              · left; omega
              · right; exact h
      · have h1 : shellRuns (w.history ++ [⟨t, x, .error⟩]) = shellRuns w.history := by simp [shellRuns_append]
        have h2 : changes c (w.history ++ [⟨t, x, .error⟩]) = changes c w.history := by simp [changes_append]
        simp only [step, hoff, not_false_eq_true, ite_true, assumeRefused]
        exact ⟨h1 ▸ hs, h2 ▸ he, h1 ▸ hsd, h2 ▸ hed⟩

theorem inv_run (c : Config) (steps : List Step) : ∀ w, Inv c w → Inv c (steps.foldl (step c) w) := by
  induction steps with
  | nil => intro w hw; exact hw
  | cons s rest ih => intro w hw; exact ih _ (inv_step c w s hw)

/-- G8 holds for every configuration. -/
theorem withinBudget (c : Config) : WithinBudget c := by
  intro steps
  have := inv_run c steps {} ⟨by simp [shellRuns], by simp [changes], Or.inl (by simp [shellRuns]), Or.inl (by simp [changes])⟩
  exact ⟨this.1, this.2.1⟩

/-- Every result that ran passed `tool.execute.before`. -/
def Passed (c : Config) (h : History) : Prop := ∀ r ∈ h, r.outcome = .ok → blocks c r.tool r.target = false

theorem passed_step (c : Config) (w : World) (st : Step) (hw : Passed c w.history) :
    Passed c (step c w st).history := by
  cases st with
  | request => exact hw
  | idle => exact hw
  | restart => exact hw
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
  | nil => simp [changes]
  | cons r t ih =>
      rw [List.flatMap_cons, List.length_append, ih, changedOutside_length]
      simp only [changes, List.countP_cons]
      omega

/-- G13 holds for every configuration, under A7. -/
theorem outsideScratch (c : Config) : OutsideScratch c := by
  intro steps
  refine ⟨?_, ?_⟩
  · rw [flatMap_changedOutside]; exact (withinBudget c steps).2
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
