/-!
# What the session record of pcm-record accounts for (G14)

`plugins/pcm-record` keeps a list of the tool calls that completed. When a request no longer
carries the results of some of them, it adds a text that lists those calls. This file models
`hidden` and `render` of `record.ts`. A command's line is taken as given, and text is
measured by a function `width`, which the plugin instantiates with JavaScript's string length.
-/
namespace PCM.Record

inductive Kind
  | change (text : String)
  | read (first last : Nat)
  | command (line : String)
  deriving DecidableEq, Repr

structure Entry where
  call : String
  path : String
  kind : Kind
  deriving DecidableEq, Repr

def Entry.isChange (e : Entry) : Bool := match e.kind with | .change _ => true | _ => false
def Entry.isRead (e : Entry) : Bool := match e.kind with | .read .. => true | _ => false

/-! ## Which entries the history no longer carries -/

/-- One result of the call ID `c` is used up. -/
def spend (v : String → Nat) (c : String) : String → Nat := fun d => if d = c then v d - 1 else v d

/-- Goes through the entries from the newest to the oldest; `v` counts the results left per ID. -/
def scan : List Entry → (String → Nat) → List Entry
  | [], _ => []
  | e :: es, v => if 0 < v e.call then scan es (spend v e.call) else e :: scan es v

/-- `visible` holds the call IDs of the results in the history. -/
def hidden (entries : List Entry) (visible : List String) : List Entry :=
  (scan entries.reverse (fun c => visible.count c)).reverse

theorem scan_filter (c : String) : ∀ (es : List Entry) (v : String → Nat),
    (scan es v).filter (·.call == c) = (es.filter (·.call == c)).drop (v c)
  | [], _ => by simp [scan]
  | e :: es, v => by
    unfold scan
    by_cases hc : e.call = c
    · subst hc
      split
      · rename_i h
        rw [scan_filter e.call es]
        obtain ⟨k, hk⟩ : ∃ k, v e.call = k + 1 := ⟨v e.call - 1, by omega⟩
        simp [spend, hk]
      · rename_i h
        have h0 : v e.call = 0 := by omega
        simp [scan_filter e.call es, h0]
    · split
      · rw [scan_filter c es]
        have : ¬ c = e.call := fun h => hc h.symm
        simp [spend, this, hc]
      · simp [scan_filter c es, hc]

theorem scan_sublist : ∀ (es : List Entry) (v : String → Nat), (scan es v).Sublist es
  | [], _ => by simp [scan]
  | e :: es, v => by
    unfold scan
    split
    · exact (scan_sublist es _).cons _
    · exact (scan_sublist es v).cons_cons _

/-- With `k` results of an ID in the history, the hidden entries with that ID are all but its last
`k`, in their order. -/
theorem hidden_spec (es : List Entry) (vis : List String) (c : String) :
    (hidden es vis).filter (·.call == c) =
      (es.filter (·.call == c)).take ((es.filter (·.call == c)).length - vis.count c) := by
  simp [hidden, List.filter_reverse, scan_filter, List.drop_reverse]

/-- The record never contains an entry that is not in the list, nor changes their order. -/
theorem hidden_sublist (es : List Entry) (vis : List String) : (hidden es vis).Sublist es := by
  have h := (scan_sublist es.reverse (fun c => vis.count c)).reverse
  simpa [hidden] using h

theorem scan_mem {e : Entry} : ∀ (es : List Entry) (v : String → Nat), e ∈ es → e ∈ scan es v ∨ 0 < v e.call
  | x :: es, v, h => by
    unfold scan
    rcases List.mem_cons.mp h with rfl | h
    · split
      · rename_i h; exact .inr h
      · exact .inl (List.mem_cons_self ..)
    · split
      · rcases scan_mem es (spend v x.call) h with h | h
        · exact .inl h
        · right; unfold spend at h; split at h <;> omega
      · rcases scan_mem es v h with h | h
        · exact .inl (List.mem_cons_of_mem _ h)
        · exact .inr h

/-- Every entry is hidden, or the history has a result with its ID. -/
theorem hidden_or_visible {es : List Entry} {e : Entry} (vis : List String) (h : e ∈ es) :
    e ∈ hidden es vis ∨ e.call ∈ vis := by
  rcases scan_mem es.reverse (fun c => vis.count c) (List.mem_reverse.mpr h) with h | h
  · exact .inl (List.mem_reverse.mpr h)
  · exact .inr (List.count_pos_iff.mp h)

/-- A new call whose result is in the history does not change the hidden entries, so the record
stays the same between two summaries. -/
theorem hidden_stable (es : List Entry) (vis : List String) (e : Entry) :
    hidden (es ++ [e]) (vis ++ [e.call]) = hidden es vis := by
  have : spend (fun c => (vis ++ [e.call]).count c) e.call = fun c => vis.count c := by
    funext d
    by_cases h : d = e.call
    · subst h; simp [spend]
    · have h' : ¬ e.call = d := fun x => h x.symm
      simp [spend, h, h']
  simp only [hidden, List.reverse_append, List.reverse_cons, List.reverse_nil, List.nil_append, List.singleton_append, scan]
  rw [ite_eq_left (by simp), this]

/-! ## Line ranges -/

abbrev Span := Nat × Nat

def covers (l : List Span) (n : Nat) : Prop := ∃ s ∈ l, s.1 ≤ n ∧ n ≤ s.2

def le (x y : Span) : Bool := x.1 < y.1 || (x.1 == y.1 && x.2 ≤ y.2)

def merge (top : Span) : List Span → List Span
  | [] => [top]
  | s :: ss => if s.1 ≤ top.2 + 1 then merge (top.1, max top.2 s.2) ss else top :: merge s ss

def ranges (l : List Span) : List Span :=
  match l.mergeSort le with
  | [] => []
  | s :: ss => merge s ss

theorem merge_covers (n : Nat) : ∀ (l : List Span) (top : Span),
    (top :: l).Pairwise (fun x y => x.1 ≤ y.1) → (covers (merge top l) n ↔ covers (top :: l) n)
  | [], top, _ => by simp [merge]
  | s :: ss, top, h => by
    obtain ⟨h1, h2⟩ := List.pairwise_cons.mp h
    obtain ⟨h3, h4⟩ := List.pairwise_cons.mp h2
    have hs := h1 s (List.mem_cons_self ..)
    unfold merge
    split
    · rename_i hc
      rw [merge_covers n ss (top.1, max top.2 s.2) (List.pairwise_cons.mpr ⟨fun x hx => h1 x (List.mem_cons_of_mem _ hx), h4⟩)]
      simp only [covers, List.mem_cons, exists_eq_or_imp]
      constructor
      · rintro (⟨a, b⟩ | h)
        · by_cases hn : n ≤ top.2
          · exact .inl ⟨a, hn⟩
          · right; left
            omega
        · exact .inr (.inr h)
      · rintro (⟨a, b⟩ | ⟨a, b⟩ | h)
        · left; omega
        · left; omega
        · exact .inr h
    · have ih := merge_covers n ss s h2
      simp only [covers, List.mem_cons, exists_eq_or_imp] at ih ⊢
      rw [ih]

/-- The merged ranges contain exactly the lines of the reads. -/
theorem ranges_covers (l : List Span) (n : Nat) : covers (ranges l) n ↔ covers l n := by
  have hp : (l.mergeSort le).Pairwise (fun x y => x.1 ≤ y.1) := by
    have := List.pairwise_mergeSort (le := le)
      (by intro a b c; simp only [le, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq]; omega)
      (by intro a b; simp only [le, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq]; omega) l
    refine this.imp ?_
    intro a b; simp only [le, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, beq_iff_eq]; omega
  have hm : covers (l.mergeSort le) n ↔ covers l n := by simp [covers]
  rw [← hm]
  unfold ranges
  split
  · rename_i h; rw [h]
  · rename_i s ss h; rw [h] at hp ⊢; exact merge_covers n ss s hp

/-! ## The lines of the record -/

def changesOf (es : List Entry) (p : String) : List Entry := es.filter fun e => e.isChange && e.path == p

def spansOf (es : List Entry) (p : String) : List Span :=
  es.filterMap fun e => match e.kind with
    | .read a b => if e.path = p then some (a, b) else none
    | _ => none

def changedPaths (es : List Entry) : List String := ((es.filter (·.isChange)).map (·.path)).eraseDups
def readPaths (es : List Entry) : List String := ((es.reverse.filter (·.isRead)).map (·.path)).eraseDups

/-- The newest read or change of `p` is a change. -/
def changedAfter (es : List Entry) (p : String) : Bool :=
  match es.reverse.find? (fun e => (e.isRead || e.isChange) && e.path == p) with
  | some e => e.isChange
  | none => false

def changeLine (es : List Entry) (p : String) : String :=
  let n := (changesOf es p).length
  s!"- {p}: {n} change{if n > 1 then "s" else ""}"

def showRanges (l : List Span) : String := ", ".intercalate (l.map fun s => s!"{s.1}-{s.2}")

def readLine (es : List Entry) (p : String) : String :=
  s!"- {p}: lines {showRanges (ranges (spansOf es p))}{if changedAfter es p then " (changed after this read)" else ""}"

def textLine (es : List Entry) (p : String) : Option String :=
  match (changesOf es p).getLast? with
  | some ⟨_, _, .change t⟩ => if t.isEmpty then none else some s!"- {p}, new text of the last change:\n{t}"
  | _ => none

def commandLine (e : Entry) : Option String := match e.kind with | .command l => some s!"- {l}" | _ => none

def changeLines (es : List Entry) : List String := (changedPaths es).map (changeLine es)
def textLines (es : List Entry) : List String := (changedPaths es).reverse.filterMap (textLine es)
def commandLines (es : List Entry) : List String := es.reverse.filterMap commandLine
def readLines (es : List Entry) : List String := (readPaths es).map (readLine es)

/-! ## Leaving out what does not fit -/

/-- Splits the lines into those listed and those left out. -/
def split (width : String → Nat) (room : Nat) : Nat → List String → List String × List String
  | _, [] => ([], [])
  | used, l :: ls =>
    if used + width l + 1 ≤ room then
      let r := split width room (used + width l + 1) ls
      (l :: r.1, r.2)
    else ([], l :: ls)

theorem split_append (width : String → Nat) (room : Nat) : ∀ (ls : List String) (used : Nat),
    (split width room used ls).1 ++ (split width room used ls).2 = ls
  | [], _ => by simp [split]
  | l :: ls, used => by
    unfold split
    split
    · simp [split_append width room ls]
    · simp

def note (n : Nat) (what : String) : String := s!"({n} more {what} not shown)"

def fit (width : String → Nat) (title : String) (lines : List String) (room : Nat) (what : String) : List String :=
  if lines = [] then [] else
    let r := split width room (width title) lines
    title :: r.1 ++ (if r.2 = [] then [] else [note r.2.length what])

/-- Every line is listed, or belongs to a group whose exact size the section states. -/
theorem fit_accounts (width : String → Nat) (title : String) {lines : List String} (room : Nat) (what : String)
    {l : String} (h : l ∈ lines) :
    l ∈ fit width title lines room what ∨
      ∃ shown out, lines = shown ++ out ∧ l ∈ out ∧ (∀ s ∈ shown, s ∈ fit width title lines room what) ∧
        note out.length what ∈ fit width title lines room what := by
  have hne : lines ≠ [] := List.ne_nil_of_mem h
  have ha := split_append width room lines (width title)
  have hl := h
  rw [← ha, List.mem_append] at hl
  unfold fit
  rw [ite_eq_right hne]
  rcases hl with hl | hl
  · left; simp [hl]
  · right
    refine ⟨_, _, ha.symm, hl, ?_, ?_⟩
    · intro s hs; simp [hs]
    · simp [List.ne_nil_of_mem hl]

/-- A section contains its title, lines it was given and at most one note, and nothing else. -/
theorem fit_sound (width : String → Nat) (title : String) {lines : List String} (room : Nat) (what : String)
    {l : String} (h : l ∈ fit width title lines room what) :
    l = title ∨ l ∈ lines ∨ ∃ n, 0 < n ∧ n ≤ lines.length ∧ l = note n what := by
  have ha := split_append width room lines (width title)
  unfold fit at h
  split at h
  · simp at h
  · simp only [List.cons_append, List.mem_cons, List.mem_append] at h
    rcases h with h | h | h
    · exact .inl h
    · right; left; rw [← ha]; exact List.mem_append_left _ h
    · right; right
      split at h
      · simp at h
      · rename_i hr
        have hlen := congrArg List.length ha
        simp only [List.length_append] at hlen
        exact ⟨_, List.length_pos_iff.mpr hr, by omega, by simpa using h⟩

/-! ## The record -/

def intro : String := "The history above was summarized. This record lists the tool calls that are no longer visible. It was taken from the calls themselves, so trust it where the summary disagrees. It does not track file changes made by shell commands."

def changeSection (w : String → Nat) (es : List Entry) (max : Nat) := fit w "Files changed with edit or write:" (changeLines es) (max * 2 / 10) "files"
def textSection (w : String → Nat) (es : List Entry) (max : Nat) := fit w "Latest changes:" (textLines es) (max * 3 / 10) "changes"
def commandSection (w : String → Nat) (es : List Entry) (max : Nat) := fit w "Commands run, newest first:" (commandLines es) (max * 3 / 10) "commands"
def readSection (w : String → Nat) (es : List Entry) (max : Nat) := fit w "Files read, newest first:" (readLines es) (max * 2 / 10) "files"

def render (w : String → Nat) (es : List Entry) (max : Nat) (time : Option String) : List String :=
  if es = [] then [] else
    ["<session-record>", intro] ++ time.toList ++ changeSection w es max ++ textSection w es max ++
      commandSection w es max ++ readSection w es max ++ ["</session-record>"]

/-- `line` states the call `e`: for a change, the number of hidden changes of its file, which
is at least one; for a read, the file with ranges that contain exactly the lines of its hidden
reads, among them those of `e`; for a command, its line. -/
def States (es : List Entry) (e : Entry) (line : String) : Prop :=
  match e.kind with
  | .change _ => line = changeLine es e.path ∧ 0 < (changesOf es e.path).length
  | .read a b => line = readLine es e.path ∧
      (∀ n, a ≤ n → n ≤ b → covers (ranges (spansOf es e.path)) n) ∧
      (∀ n, covers (ranges (spansOf es e.path)) n → ∃ x ∈ es, ∃ c d, x.path = e.path ∧ x.kind = .read c d ∧ c ≤ n ∧ n ≤ d)
  | .command l => line = s!"- {l}"

/-- The lines and the unit of the section for `e`. -/
def linesFor (es : List Entry) (e : Entry) : List String × String :=
  match e.kind with
  | .change _ => (changeLines es, "files")
  | .read .. => (readLines es, "files")
  | .command _ => (commandLines es, "commands")

/-- The call `e` is stated in the text, or its line is one of a group left out of its section, and
the text gives the size of that group. -/
def Accounted (es : List Entry) (e : Entry) (text : List String) : Prop :=
  ∃ line, States es e line ∧ (line ∈ text ∨
    ∃ shown out, (linesFor es e).1 = shown ++ out ∧ line ∈ out ∧ (∀ s ∈ shown, s ∈ text) ∧
      note out.length (linesFor es e).2 ∈ text)

theorem lift {line : String} {lines sec text : List String} {what : String} (hs : ∀ x ∈ sec, x ∈ text)
    (h : line ∈ sec ∨ ∃ shown out, lines = shown ++ out ∧ line ∈ out ∧ (∀ s ∈ shown, s ∈ sec) ∧ note out.length what ∈ sec) :
    line ∈ text ∨ ∃ shown out, lines = shown ++ out ∧ line ∈ out ∧ (∀ s ∈ shown, s ∈ text) ∧ note out.length what ∈ text := by
  rcases h with h | ⟨a, b, h1, h2, h3, h4⟩
  · exact .inl (hs _ h)
  · exact .inr ⟨a, b, h1, h2, fun s h => hs _ (h3 s h), hs _ h4⟩

theorem render_accounts (w : String → Nat) {es : List Entry} (max : Nat) (time : Option String) {e : Entry} (h : e ∈ es) :
    Accounted es e (render w es max time) := by
  have hne : es ≠ [] := List.ne_nil_of_mem h
  obtain ⟨c, p, k⟩ := e
  cases k with
  | change t =>
    refine ⟨changeLine es p, ⟨rfl, List.length_pos_iff.mpr (List.ne_nil_of_mem (a := ⟨c, p, .change t⟩) ?_)⟩, ?_⟩
    · simp [changesOf, h, Entry.isChange]
    · refine lift (sec := changeSection w es max) (by intro x hx; simp [render, hne, hx]) (fit_accounts _ _ _ _ ?_)
      simp only [changeLines, changedPaths, List.mem_map, List.mem_eraseDups, List.mem_filter]
      exact ⟨p, ⟨_, ⟨h, rfl⟩, rfl⟩, rfl⟩
  | read a b =>
    refine ⟨readLine es p, ⟨rfl, ?_, ?_⟩, ?_⟩
    · intro n h1 h2
      rw [ranges_covers]
      exact ⟨(a, b), List.mem_filterMap.mpr ⟨_, h, by simp⟩, h1, h2⟩
    · intro n hn
      rw [ranges_covers] at hn
      obtain ⟨s, hs, h1, h2⟩ := hn
      obtain ⟨x, hx, hx'⟩ := List.mem_filterMap.mp hs
      split at hx'
      · rename_i c d hk
        split at hx'
        · rename_i hp
          simp only [Option.some.injEq] at hx'
          subst hx'
          exact ⟨x, hx, c, d, hp, hk, h1, h2⟩
        · simp at hx'
      · simp at hx'
    · refine lift (sec := readSection w es max) (by intro x hx; simp [render, hne, hx]) (fit_accounts _ _ _ _ ?_)
      simp only [readLines, readPaths, List.mem_map, List.mem_eraseDups, List.mem_filter, List.mem_reverse]
      exact ⟨p, ⟨_, ⟨h, rfl⟩, rfl⟩, rfl⟩
  | command l =>
    refine ⟨s!"- {l}", rfl, ?_⟩
    refine lift (sec := commandSection w es max) (by intro x hx; simp [render, hne, hx]) (fit_accounts _ _ _ _ ?_)
    simp only [commandLines, List.mem_filterMap, List.mem_reverse]
    exact ⟨_, h, rfl⟩

/-- G14. Whatever the history lost, every recorded call still has a result with its ID in the
history, or is accounted for in the record. -/
theorem nothing_lost (w : String → Nat) (es : List Entry) (vis : List String) (max : Nat) (time : Option String)
    {e : Entry} (h : e ∈ es) :
    e.call ∈ vis ∨ Accounted (hidden es vis) e (render w (hidden es vis) max time) := by
  rcases hidden_or_visible vis h with h | h
  · exact .inr (render_accounts w max time h)
  · exact .inl h

/-- G14, the other direction. Every line the sections list states a call that is in the list. -/
theorem nothing_invented {es : List Entry} {line : String}
    (h : line ∈ changeLines es ∨ line ∈ readLines es ∨ line ∈ commandLines es) : ∃ e ∈ es, States es e line := by
  have key : ∀ e ∈ es, ∀ l, (∀ x, States es e x → x = l) → States es e l := by
    intro e he l hl
    obtain ⟨x, hx, _⟩ := render_accounts (fun _ => 0) (es := es) 0 none he
    exact hl x hx ▸ hx
  rcases h with h | h | h
  · simp only [changeLines, changedPaths, List.mem_map, List.mem_eraseDups, List.mem_filter] at h
    obtain ⟨p, ⟨⟨c, q, k⟩, ⟨he, hk⟩, rfl⟩, rfl⟩ := h
    cases k with
    | change t => exact ⟨_, he, key _ he _ fun x hx => hx.1⟩
    | read a b => simp [Entry.isChange] at hk
    | command l => simp [Entry.isChange] at hk
  · simp only [readLines, readPaths, List.mem_map, List.mem_eraseDups, List.mem_filter, List.mem_reverse] at h
    obtain ⟨p, ⟨⟨c, q, k⟩, ⟨he, hk⟩, rfl⟩, rfl⟩ := h
    cases k with
    | change t => simp [Entry.isRead] at hk
    | read a b => exact ⟨_, he, key _ he _ fun x hx => hx.1⟩
    | command l => simp [Entry.isRead] at hk
  · simp only [commandLines, List.mem_filterMap, List.mem_reverse] at h
    obtain ⟨⟨c, q, k⟩, he, hk⟩ := h
    cases k with
    | change t => simp [commandLine] at hk
    | read a b => simp [commandLine] at hk
    | command l => exact ⟨_, he, by simpa [commandLine, States] using hk.symm⟩

/-- While the history carries a result for every call, there is no record. -/
theorem quiet (w : String → Nat) (es : List Entry) (vis : List String) (max : Nat) (time : Option String)
    (h : ∀ c, (es.filter (·.call == c)).length ≤ vis.count c) : render w (hidden es vis) max time = [] := by
  have : hidden es vis = [] := by
    apply List.eq_nil_iff_forall_not_mem.mpr
    intro e he
    have hf : e ∈ (hidden es vis).filter (·.call == e.call) := by simp [he]
    rw [hidden_spec, Nat.sub_eq_zero_of_le (h e.call)] at hf
    simp at hf
  simp [this, render]

end PCM.Record
