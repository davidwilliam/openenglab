import PCM.Spec
namespace PCM.Pair

theorem ran_append (h : History) (x : Result) (t : Tool) :
    ran (h ++ [x]) t = (ran h t || (x.tool == t && x.outcome == .ok)) := by
  simp [ran, List.any_append]

theorem ordered_append {h : History} {a b : Tool} {x : Result} (H : Ordered h a b)
    (hx : x.tool = b → x.outcome = .ok → ran h a = true) : Ordered (h ++ [x]) a b := by
  intro n hn hb ho
  by_cases hlt : n < h.length
  · rw [List.getElem_append_left hlt] at hb ho
    rw [List.take_append_of_le_length (Nat.le_of_lt hlt)]
    exact H n hlt hb ho
  · have hn' : n = h.length := by simp at hn; omega
    subst hn'
    simp at hb ho
    simpa using hx hb ho

theorem stage_onPermission (p : Pair) (s : State) (t : Tool) (e : Effect) :
    (onPermission p s t e).1.stage = s.stage := by
  cases e <;> simp only [onPermission] <;> repeat' split
  all_goals first | rfl | simp_all

theorem changed_afterRun (p : Pair) (s : State) (t : Tool) (o : Outcome) :
    (afterRun p s t o).changed = s.changed := by
  simp only [afterRun]; repeat' split
  all_goals first | rfl | simp_all

/-- A permission that is not denied passed the order check. -/
theorem order_check {p : Pair} {s : State} {t : Tool} {e : Effect}
    (hp : (onPermission p s t e).2 ≠ .deny) (ht : action t = .read ∨ action t = .edit) :
    (expected p s).map action = some (action t) := by
  by_cases h2 : (expected p s).map action = some (action t)
  · exact h2
  · exfalso
    have hb : (action t == .read || action t == .edit) = true := by
      rcases ht with h | h <;> simp [h]
    have hne : (some (action t) != (expected p s).map action) = true := by
      simp only [bne_iff_ne, ne_eq]; exact fun h => h2 h.symm
    cases e <;> simp [onPermission, hb, hne] at hp

theorem changes_append (h : History) (x : Result) :
    changes (h ++ [x]) = changes h +
      (if (x.tool == .write || x.tool == .edit) && x.outcome == .ok then 1 else 0) := by
  simp [changes, List.countP_append]

theorem changedIn_of_changes {h : History} (hc : changes h = 1) : changedIn h = true := by
  unfold changes at hc
  have : 0 < h.countP (fun r => (r.tool == .write || r.tool == .edit) && r.outcome == .ok) := by omega
  obtain ⟨r, hm, hp⟩ := List.countP_pos_iff.mp this
  simp at hp
  rcases hp with ⟨ht | ht, ho⟩
  · simp only [changedIn, ran, Bool.or_eq_true, List.any_eq_true]; right; exact ⟨r, hm, by simp [ht, ho]⟩
  · simp only [changedIn, ran, Bool.or_eq_true, List.any_eq_true]; left; exact ⟨r, hm, by simp [ht, ho]⟩

theorem changed_onRequest (p : Pair) (s : State) (h : History) :
    (onRequest p s h).changed = (s.changed || changedIn h) := by
  simp only [onRequest]; repeat' split
  all_goals first | rfl | simp_all

theorem permission_change {p : Pair} {s : State} {t : Tool} {e : Effect}
    (hp : (onPermission p s t e).2 ≠ .deny) (he : action t = .edit) :
    s.changed = false ∧ (onPermission p s t e).1.changed = true := by
  revert hp; simp only [onPermission, he]; repeat' split
  all_goals simp_all

theorem permission_same {p : Pair} {s : State} {t : Tool} {e : Effect} (he : action t ≠ .edit) :
    (onPermission p s t e).1 = s := by
  simp only [onPermission]; repeat' split
  all_goals simp_all

theorem changed_mono {p : Pair} {s : State} {t : Tool} {e : Effect} (hc : s.changed = true) :
    (onPermission p s t e).1.changed = true := by
  simp only [onPermission]; repeat' split
  all_goals simp_all

def InvC (w : World) : Prop :=
  changes w.history ≤ 1 ∧ (changes w.history = 1 → w.state.changed = true ∨ ∀ t ∈ w.offer, action t ≠ .edit)

theorem edit_tool (t : Tool) : ((t == .write || t == .edit) = true) ↔ action t = .edit := by
  cases t <;> simp [action]

theorem invC_step (p : Pair) (w : World) (s : Step) (hw : InvC w) : InvC (step p w s) := by
  obtain ⟨hle, hone⟩ := hw
  cases s with
  | request =>
      refine ⟨hle, fun h1 => Or.inl ?_⟩
      have h1' : changes w.history = 1 := by simpa [step] using h1
      simp [step, changed_onRequest, changedIn_of_changes h1']
  | idle => exact ⟨hle, fun _ => Or.inr (by simp [step])⟩
  | restart => exact ⟨hle, fun _ => Or.inr (by simp [step])⟩
  | call t e a o =>
      by_cases hoff : t ∈ w.offer
      · rcases hperm : onPermission p w.state t e with ⟨s', e'⟩
        have hstate : (onPermission p w.state t e).1 = s' := by rw [hperm]
        have heff : (onPermission p w.state t e).2 = e' := by rw [hperm]
        simp only [step, hoff, not_true_eq_false, ite_false, hperm, assumeDeniedIsError]
        by_cases hrun : (e' == .allow || (e' == .ask && a)) = true
        · have hnd : e' ≠ .deny := by intro h; subst h; simp at hrun
          by_cases hed : action t = .edit
          · obtain ⟨hc0, hc1⟩ := permission_change (heff ▸ hnd) hed
            rw [hstate] at hc1
            have h0 : changes w.history = 0 := by
              rcases Nat.lt_or_ge (changes w.history) 1 with h | h
              · omega
              · rcases hone (by omega) with h' | h'
                · simp_all
                · exact absurd hed (h' t hoff)
            have htool := (edit_tool t).mpr hed
            refine ⟨?_, fun _ => Or.inl ?_⟩
            · simp only [changes_append, h0, hrun, ite_true]; split <;> omega
            · simp [hrun, changed_afterRun, hc1]
          · have hsame : s' = w.state := by rw [← hstate]; exact permission_same hed
            have htool : (t == .write || t == .edit) = false := by
              cases h : (t == .write || t == .edit)
              · rfl
              · exact absurd ((edit_tool t).mp h) hed
            refine ⟨?_, fun h1 => ?_⟩
            · simp [changes_append, htool, hle]
            · simp [changes_append, htool] at h1
              rcases hone h1 with h | h
              · left; simp [hrun, changed_afterRun, hsame, h]
              · right; exact h
        · have hc : changes (w.history ++ [⟨t, if (e' == .allow || (e' == .ask && a)) then o else .error⟩]) = changes w.history := by
            simp [changes_append, hrun]
          simp only [hrun, ite_false, Bool.false_eq_true] at hc ⊢
          refine ⟨by rw [hc]; exact hle, fun h1 => ?_⟩
          rw [hc] at h1
          rcases hone h1 with h | h
          · left; rw [← hstate]; exact changed_mono h
          · right; exact h
      · simp only [step, hoff, not_false_eq_true, ite_true, assumeRefused]
        have : changes (w.history ++ [⟨t, .error⟩]) = changes w.history := by simp [changes_append]
        exact ⟨by rw [this]; exact hle, fun h1 => by rw [this] at h1; exact hone h1⟩

theorem invC_run (p : Pair) (steps : List Step) : ∀ w, InvC w → InvC (steps.foldl (step p) w) := by
  induction steps with
  | nil => intro w hw; exact hw
  | cons s rest ih => intro w hw; exact ih _ (invC_step p w s hw)

end PCM.Pair

namespace PCM.Pair

theorem ran_mono {h : History} {t : Tool} (x : Result) (hr : ran h t = true) : ran (h ++ [x]) t = true := by
  simp [ran_append, hr]

theorem stage_onRequest (p : Pair) (s : State) (h : History)
    (hs : (onRequest p s h).stage ≠ .start) : s.stage ≠ .start ∨ ran h p.first = true := by
  revert hs; simp only [onRequest]; repeat' split
  all_goals simp_all

theorem stage_afterRun (p : Pair) (s : State) (t : Tool) (o : Outcome)
    (hs : (afterRun p s t o).stage ≠ .start) : s.stage ≠ .start ∨ (t = p.first ∧ o = .ok) := by
  revert hs; simp only [afterRun]; repeat' split
  all_goals simp_all

/-- The second tool is only allowed when the plugin expects it, which needs a stage past the start. -/
theorem second_needs_stage {p : Pair} {s : State} {e : Effect}
    (hd : action p.first ≠ action p.second) (hs : action p.second = .read ∨ action p.second = .edit)
    (hp : (onPermission p s p.second e).2 ≠ .deny) : s.stage ≠ .start := by
  have hm := order_check hp hs
  intro h0
  simp [expected, h0] at hm
  exact hd hm

def InvO (p : Pair) (w : World) : Prop :=
  Ordered w.history p.first p.second ∧ (w.state.stage ≠ .start → ran w.history p.first = true)

theorem invO_step (p : Pair) (hd : action p.first ≠ action p.second)
    (hs : action p.second = .read ∨ action p.second = .edit)
    (w : World) (s : Step) (hw : InvO p w) : InvO p (step p w s) := by
  obtain ⟨hord, hst⟩ := hw
  cases s with
  | request =>
      refine ⟨hord, fun h1 => ?_⟩
      rcases stage_onRequest p w.state w.history h1 with h | h
      · exact hst h
      · exact h
  | idle => exact ⟨hord, fun h => by simp [step] at h⟩
  | restart => exact ⟨hord, fun h => by simp [step] at h⟩
  | call t e a o =>
      by_cases hoff : t ∈ w.offer
      · rcases hperm : onPermission p w.state t e with ⟨s', e'⟩
        have hstate : (onPermission p w.state t e).1 = s' := by rw [hperm]
        have heff : (onPermission p w.state t e).2 = e' := by rw [hperm]
        have hstage : s'.stage = w.state.stage := by rw [← hstate]; exact stage_onPermission p w.state t e
        simp only [step, hoff, not_true_eq_false, ite_false, hperm, assumeDeniedIsError]
        by_cases hrun : (e' == .allow || (e' == .ask && a)) = true
        · have hnd : e' ≠ .deny := by intro h; subst h; simp at hrun
          simp only [hrun, ite_true]
          refine ⟨ordered_append hord fun ht _ => ?_, fun h1 => ?_⟩
          · simp at ht; subst ht
            exact hst (second_needs_stage hd hs (heff ▸ hnd))
          · rcases stage_afterRun p s' t o h1 with h | ⟨ht, ho⟩
            · exact ran_mono _ (hst (hstage ▸ h))
            · simp [ran_append, ht, ho]
        · simp only [hrun, ite_false, Bool.false_eq_true]
          refine ⟨ordered_append hord fun _ ho => by simp at ho, fun h1 => ran_mono _ (hst (hstage ▸ h1))⟩
      · simp only [step, hoff, not_false_eq_true, ite_true, assumeRefused]
        exact ⟨ordered_append hord fun _ ho => by simp at ho, fun h1 => ran_mono _ (hst h1)⟩

theorem invO_run (p : Pair) (hd : action p.first ≠ action p.second)
    (hs : action p.second = .read ∨ action p.second = .edit) (steps : List Step) :
    ∀ w, InvO p w → InvO p (steps.foldl (step p) w) := by
  induction steps with
  | nil => intro w hw; exact hw
  | cons s rest ih => intro w hw; exact ih _ (invO_step p hd hs w s hw)

end PCM.Pair

namespace PCM

/-- G4 holds for every pair. -/
theorem oneChange (p : Pair.Pair) : OneChange p := by
  intro steps
  exact (Pair.invC_run p steps {} ⟨by simp [Pair.changes], fun h => by simp [Pair.changes] at h⟩).1

/-- G3 holds for every pair whose two tools need different permissions and whose second tool
needs the read or edit permission. -/
theorem inOrder (p : Pair.Pair) (hd : Pair.action p.first ≠ Pair.action p.second)
    (hs : Pair.action p.second = .read ∨ Pair.action p.second = .edit) : InOrder p := by
  intro steps
  exact (Pair.invO_run p hd hs steps {} ⟨fun n hn => by simp [Pair.run] at hn, fun h => by simp at h⟩).1

/-- G3 and G4 for the two configurations pcm-tools accepts. -/
theorem readEdit_guarantees : InOrder Pair.readEdit ∧ OneChange Pair.readEdit :=
  ⟨inOrder _ (by decide) (by decide), oneChange _⟩

theorem writeRead_guarantees : InOrder Pair.writeRead ∧ OneChange Pair.writeRead :=
  ⟨inOrder _ (by decide) (by decide), oneChange _⟩

end PCM
