import PyDiff
open PyDiff
namespace Requests2931Encode

/-! psf__requests-2931, `requests/models.py:RequestEncodingMixin._encode_params`

Condition: `isinstance(data, bytes)` -/

/- site 0
old:
return to_native_string(data)
new:
return data
-/
def old0 : S :=
 (.ret (.op "call(_)" (.cons (.op "global:to_native_string" .nil) (.cons (.loc "data") .nil))))
def new0 : S :=
 (.ret (.loc "data"))

def prog : S :=
 (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "data") (.cons (.op "tuple:__" (.cons (.op "global:str" .nil) (.cons (.op "global:bytes" .nil) .nil))) .nil))))
 (.site 0 old0 new0)
 (.ite (.op "call(_,_)" (.cons (.op "global:hasattr" .nil) (.cons (.loc "data") (.cons (.const (.str "read")) .nil))))
 (.ret (.loc "data"))
 (.ite (.op "call(_,_)" (.cons (.op "global:hasattr" .nil) (.cons (.loc "data") (.cons (.const (.str "__iter__")) .nil))))
 (.seq (.assign "result" (.op "list:" .nil))
 (.seq (.forIn "%1" (.op "call(_)" (.cons (.op "global:to_key_val_list" .nil) (.cons (.loc "data") .nil)))
 (.seq (.assign "%2" (.op "unpack:2" (.cons (.loc "%1") .nil)))
 (.seq (.assign "k" (.op "proj:0" (.cons (.loc "%2") .nil)))
 (.seq (.assign "vs" (.op "proj:1" (.cons (.loc "%2") .nil)))
 (.seq (.ite (.or (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "vs") (.cons (.op "global:basestring" .nil) .nil)))) (.not (.op "call(_,_)" (.cons (.op "global:hasattr" .nil) (.cons (.loc "vs") (.cons (.const (.str "__iter__")) .nil))))))
 (.assign "vs" (.op "list:_" (.cons (.loc "vs") .nil)))
 .skip)
 (.forIn "v" (.loc "vs")
 (.ite (.op "cmp:IsNot" (.cons (.loc "v") (.cons (.const .none) .nil)))
 (.expr (.op "call(_)" (.cons (.op "attr:append" (.cons (.loc "result") .nil)) (.cons (.op "tuple:__" (.cons (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "k") (.cons (.op "global:str" .nil) .nil)))) (.op "call(_)" (.cons (.op "attr:encode" (.cons (.loc "k") .nil)) (.cons (.const (.str "utf-8")) .nil))) (.loc "k")) (.cons (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "v") (.cons (.op "global:str" .nil) .nil)))) (.op "call(_)" (.cons (.op "attr:encode" (.cons (.loc "v") .nil)) (.cons (.const (.str "utf-8")) .nil))) (.loc "v")) .nil))) .nil))))
 .skip)
 .skip)))))
 .skip)
 (.ret (.op "call(_,doseq=)" (.cons (.op "global:urlencode" .nil) (.cons (.loc "result") (.cons (.const (.bool true)) .nil)))))))
 (.ret (.loc "data")))))

def cond : Nat → E
  | 0 => (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "data") (.cons (.op "global:bytes" .nil) .nil))))
  | _ => .const .none

def native : E := .op "call(_)" (.cons (.op "global:to_native_string" .nil) (.cons (.loc "data") .nil))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → ∃ v, Gives I native r s v ∧ Gives I (.loc "data") r s v
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  obtain ⟨v, h₁, h₂⟩ := a r s (Classical.not_not.mp h)
  exact (ret_gives h₁).trans (ret_gives h₂).symm

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Requests2931Encode.cond _root_.Requests2931Encode.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Requests2931Encode
#print axioms Requests2931Encode.claim
