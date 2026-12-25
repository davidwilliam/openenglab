/-!
# What pcm-filter does (G7)

The filter reads the instruction sources recorded on the system part that carries them. Sources
are abstracted to a few kinds; texts are short distinct strings. `filter` returns the new text,
or `none` to leave the part unchanged.
-/
namespace PCM.Filter

inductive Source
  | codemode | skills | keep | emptyKey | emptyText | notObject | missingText
  deriving DecidableEq, Repr

def key : Source → Option String
  | .codemode => some "core/codemode"
  | .skills => some "core/skill-guidance"
  | .keep | .emptyText | .missingText => some "keep"
  | .emptyKey => some ""
  | .notObject => none

def text : Source → Option String
  | .codemode => some "x"
  | .skills => some "y"
  | .keep | .emptyKey => some "z"
  | .emptyText => some ""
  | .notObject | .missingText => none

/-- Texts joined by a blank line, as JavaScript's `join("\n\n")`. -/
def sep : List String → String
  | [] => ""
  | [a] => a
  | a :: rest => a ++ "\n\n" ++ sep rest

/-- Every source is an object with a non-empty key and a non-empty text. -/
def wellFormed (srcs : List Source) : Bool :=
  srcs.all fun s => match key s, text s with
    | some k, some t => !k.isEmpty && !t.isEmpty
    | _, _ => false

def texts (srcs : List Source) : List String := srcs.filterMap text

/-- G7. The filter edits the text only when there are at least three well-formed sources, the
first two are Code Mode and skill guidance in that order and neither appears again, and the text
is exactly the sources joined by blank lines. It then removes the first two texts and the blank
line between them and keeps the rest unchanged. -/
def filter (prompt : String) (srcs : List Source) : Option String :=
  match srcs with
  | .codemode :: .skills :: rest@(_ :: _) =>
      if wellFormed srcs && !rest.contains .codemode && !rest.contains .skills && prompt == sep (texts srcs)
      then some ("\n\n" ++ sep (texts rest)) else none
  | _ => none

theorem sep_cons {a : String} {L : List String} (h : L ≠ []) : sep (a :: L) = a ++ "\n\n" ++ sep L := by
  cases L with
  | nil => contradiction
  | cons b L' => rfl

theorem texts_length : ∀ srcs : List Source, wellFormed srcs = true → (texts srcs).length = srcs.length
  | [], _ => rfl
  | s :: rest, h => by
    simp only [wellFormed, List.all_cons, Bool.and_eq_true] at h
    have ih := texts_length rest (by simpa [wellFormed] using h.2)
    cases s <;> simp_all [texts, key, text]

/-- When the filter edits, the original text is the removed part followed by the new text. -/
theorem filter_removes_prefix {prompt : String} {srcs : List Source} {r : String}
    (h : filter prompt srcs = some r) :
    ∃ a b, srcs.take 2 = [.codemode, .skills] ∧ prompt = a ++ "\n\n" ++ b ++ r ∧
      a = "x" ∧ b = "y" := by
  unfold filter at h
  split at h
  · rename_i rest x xs
    split at h
    · rename_i hc
      simp only [Bool.and_eq_true, beq_iff_eq] at hc
      obtain ⟨⟨⟨hwf, _⟩, _⟩, hp⟩ := hc
      simp only [Option.some.injEq] at h
      subst h
      refine ⟨"x", "y", rfl, ?_, rfl, rfl⟩
      have hne : texts (x :: xs) ≠ [] := by
        intro he
        have := texts_length (x :: xs) (by
          simp only [wellFormed, List.all_cons, Bool.and_eq_true] at hwf ⊢; exact hwf.2.2)
        simp [he] at this
      rw [hp]
      show sep ("x" :: "y" :: texts (x :: xs)) = "x" ++ "\n\n" ++ "y" ++ ("\n\n" ++ sep (texts (x :: xs)))
      rw [sep_cons (by simp), sep_cons hne]
      simp only [String.append_assoc]
    · exact absurd h (by simp)
  · exact absurd h (by simp)

end PCM.Filter
