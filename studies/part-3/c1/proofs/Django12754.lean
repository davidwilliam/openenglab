def key : E := .op "tuple:__" (.cons (.loc "base_app_label") (.cons (.loc "base_name") .nil))
def look (x : String) : E := .op "call(_)" (.cons (.op "attr:get" (.cons (.op "attr:models" (.cons (.op x (.cons (.loc "self") .nil)) .nil)) .nil)) (.cons key .nil))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false →
  (∃ v b, Gives I (look "attr:from_state") r s v ∧ I.truth v s = (.ok b, s)) ∧
  (∃ v b, Gives I (look "attr:to_state") r s v ∧ I.truth v s = (.ok b, s))
def X : List String := ["old_base_model_state", "new_base_model_state", "removed_base_fields", "removed_base_field"]
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOff I X (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r t s q h => ?_⟩
  have h := Classical.not_not.mp h
  obtain ⟨⟨u, b, h₁, t₁⟩, ⟨v, c, h₂, t₂⟩⟩ := a r s h
  have hbc : (b && c) = false := by
    have k : (E.and (look "attr:from_state") (look "attr:to_state")).test I r s = (.ok false, s) := h
    simp only [E.test.eq_1] at k
    rw [show (look "attr:from_state").test I r s = _ from (op_test h₁).trans t₁] at k
    cases b
    · rfl
    · simp only [] at k; rw [show (look "attr:to_state").test I r s = _ from (op_test h₂).trans t₂] at k; simpa using k
  have q₁ : EqOff X r (t.set "old_base_model_state" u) := q.new (by decide)
  have q₂ : EqOff X r ((t.set "old_base_model_state" u).set "new_base_model_state" v) := q₁.new (by decide)
  have e₁ := assign_gives (p := pickOld I) (n := n) (x := "old_base_model_state") (gives_off q (by decide) h₁)
  have e₂ := assign_gives (p := pickOld I) (n := n) (x := "new_base_model_state") (gives_off q₁ (by decide) h₂)
  have e : new0.sem I (pickOld I) n t s = _ := (seq_normal e₁).trans (seq_normal e₂)
  rw [e]
  simp only [old0, S.sem, E.test, Env.set]
  cases b <;> cases c <;> simp_all [EqO]
theorem main : Contained A cond prog := contained_off X (by decide) fun I a => sites I a
