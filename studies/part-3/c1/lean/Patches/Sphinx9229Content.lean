import PyDiff
open PyDiff
namespace Sphinx9229Content

/-! sphinx-doc__sphinx-9229, `sphinx/ext/autodoc/__init__.py:ClassDocumenter.add_content`

Condition: `self.doc_as_attr` -/

/- site 0
old:
if self.doc_as_attr:
    try:
        more_content = StringList([_('alias of %s') % restify(self.object)], source='')
    except AttributeError:
        pass
new:
if self.doc_as_attr and (not self.get_variable_comment()):
    try:
        more_content = StringList([_('alias of %s') % restify(self.object)], source='')
    except AttributeError:
        pass
-/
def old0 : S :=
 (.ite (.op "attr:doc_as_attr" (.cons (.loc "self") .nil))
 (.tryExcept (.assign "more_content" (.op "call(_,source=)" (.cons (.op "global:StringList" .nil) (.cons (.op "list:_" (.cons (.op "bin:Mod" (.cons (.op "call(_)" (.cons (.op "global:_" .nil) (.cons (.const (.str "alias of %s")) .nil))) (.cons (.op "call(_)" (.cons (.op "global:restify" .nil) (.cons (.op "attr:object" (.cons (.loc "self") .nil)) .nil))) .nil))) .nil)) (.cons (.const (.str "")) .nil))))) "%1"
 (.ite (.op "excmatch" (.cons (.loc "%1") (.cons (.op "global:AttributeError" .nil) .nil)))
 .skip
 (.raise (.loc "%1")))
 .skip)
 .skip)
def new0 : S :=
 (.ite (.and (.op "attr:doc_as_attr" (.cons (.loc "self") .nil)) (.not (.op "call()" (.cons (.op "attr:get_variable_comment" (.cons (.loc "self") .nil)) .nil))))
 (.tryExcept (.assign "more_content" (.op "call(_,source=)" (.cons (.op "global:StringList" .nil) (.cons (.op "list:_" (.cons (.op "bin:Mod" (.cons (.op "call(_)" (.cons (.op "global:_" .nil) (.cons (.const (.str "alias of %s")) .nil))) (.cons (.op "call(_)" (.cons (.op "global:restify" .nil) (.cons (.op "attr:object" (.cons (.loc "self") .nil)) .nil))) .nil))) .nil)) (.cons (.const (.str "")) .nil))))) "%1"
 (.ite (.op "excmatch" (.cons (.loc "%1") (.cons (.op "global:AttributeError" .nil) .nil)))
 .skip
 (.raise (.loc "%1")))
 .skip)
 .skip)

def prog : S :=
 (.seq (.site 0 old0 new0)
 (.expr (.op "call(_)" (.cons (.op "attr:add_content" (.cons (.op "super" (.cons (.loc "self") .nil)) .nil)) (.cons (.loc "more_content") .nil)))))

def cond : Nat → E
  | 0 => (.op "attr:doc_as_attr" (.cons (.loc "self") .nil))
  | _ => .const .none

theorem sites (I : Interp) (_ : True) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨⟨rfl, rfl, fun n r s h => ?_⟩, by simp [S.sites]⟩
  have h := Classical.not_not.mp h
  exact (ite_clean h).trans (ite_clean (test_and h)).symm

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained (fun _ => True) _root_.Sphinx9229Content.cond _root_.Sphinx9229Content.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Sphinx9229Content
#print axioms Sphinx9229Content.claim
