import PyDiff
open PyDiff
namespace Sphinx9229Doc

/-! sphinx-doc__sphinx-9229, `sphinx/ext/autodoc/__init__.py:ClassDocumenter.get_doc`

Condition: `self.doc_as_attr` -/

/- site 0
old:
if self.doc_as_attr:
    return None
new:
if self.doc_as_attr:
    comment = self.get_variable_comment()
    if comment:
        return []
    else:
        return None
-/
def old0 : S :=
 (.ite (.op "attr:doc_as_attr" (.cons (.loc "self") .nil))
 (.ret (.const .none))
 .skip)
def new0 : S :=
 (.ite (.op "attr:doc_as_attr" (.cons (.loc "self") .nil))
 (.seq (.assign "comment" (.op "call()" (.cons (.op "attr:get_variable_comment" (.cons (.loc "self") .nil)) .nil)))
 (.ite (.loc "comment")
 (.ret (.op "list:" .nil))
 (.ret (.const .none))))
 .skip)

def prog : S :=
 (.seq (.site 0 old0 new0)
 (.seq (.assign "lines" (.op "call(_,_,_)" (.cons (.op "global:getattr" .nil) (.cons (.loc "self") (.cons (.const (.str "_new_docstrings")) (.cons (.const .none) .nil))))))
 (.seq (.ite (.op "cmp:IsNot" (.cons (.loc "lines") (.cons (.const .none) .nil)))
 (.ret (.loc "lines"))
 .skip)
 (.seq (.assign "classdoc_from" (.op "call(_,_)" (.cons (.op "attr:get" (.cons (.op "attr:options" (.cons (.loc "self") .nil)) .nil)) (.cons (.const (.str "class-doc-from")) (.cons (.op "attr:autoclass_content" (.cons (.op "attr:config" (.cons (.loc "self") .nil)) .nil)) .nil)))))
 (.seq (.assign "docstrings" (.op "list:" .nil))
 (.seq (.assign "attrdocstring" (.op "call(_,_,_)" (.cons (.op "attr:get_attr" (.cons (.loc "self") .nil)) (.cons (.op "attr:object" (.cons (.loc "self") .nil)) (.cons (.const (.str "__doc__")) (.cons (.const .none) .nil))))))
 (.seq (.ite (.loc "attrdocstring")
 (.expr (.op "call(_)" (.cons (.op "attr:append" (.cons (.loc "docstrings") .nil)) (.cons (.loc "attrdocstring") .nil))))
 .skip)
 (.seq (.ite (.op "cmp:In" (.cons (.loc "classdoc_from") (.cons (.op "tuple:__" (.cons (.const (.str "both")) (.cons (.const (.str "init")) .nil))) .nil)))
 (.seq (.assign "__init__" (.op "call(_,_,_)" (.cons (.op "attr:get_attr" (.cons (.loc "self") .nil)) (.cons (.op "attr:object" (.cons (.loc "self") .nil)) (.cons (.const (.str "__init__")) (.cons (.const .none) .nil))))))
 (.seq (.assign "initdocstring" (.op "call(_,_,_,_,_)" (.cons (.op "global:getdoc" .nil) (.cons (.loc "__init__") (.cons (.op "attr:get_attr" (.cons (.loc "self") .nil)) (.cons (.op "attr:autodoc_inherit_docstrings" (.cons (.op "attr:config" (.cons (.loc "self") .nil)) .nil)) (.cons (.op "attr:parent" (.cons (.loc "self") .nil)) (.cons (.op "attr:object_name" (.cons (.loc "self") .nil)) .nil))))))))
 (.seq (.ite (.and (.op "cmp:IsNot" (.cons (.loc "initdocstring") (.cons (.const .none) .nil))) (.or (.op "cmp:Eq" (.cons (.loc "initdocstring") (.cons (.op "attr:__doc__" (.cons (.op "attr:__init__" (.cons (.op "global:object" .nil) .nil)) .nil)) .nil))) (.op "cmp:Eq" (.cons (.op "call()" (.cons (.op "attr:strip" (.cons (.loc "initdocstring") .nil)) .nil)) (.cons (.op "attr:__doc__" (.cons (.op "attr:__init__" (.cons (.op "global:object" .nil) .nil)) .nil)) .nil)))))
 (.assign "initdocstring" (.const .none))
 .skip)
 (.seq (.ite (.not (.loc "initdocstring"))
 (.seq (.assign "__new__" (.op "call(_,_,_)" (.cons (.op "attr:get_attr" (.cons (.loc "self") .nil)) (.cons (.op "attr:object" (.cons (.loc "self") .nil)) (.cons (.const (.str "__new__")) (.cons (.const .none) .nil))))))
 (.seq (.assign "initdocstring" (.op "call(_,_,_,_,_)" (.cons (.op "global:getdoc" .nil) (.cons (.loc "__new__") (.cons (.op "attr:get_attr" (.cons (.loc "self") .nil)) (.cons (.op "attr:autodoc_inherit_docstrings" (.cons (.op "attr:config" (.cons (.loc "self") .nil)) .nil)) (.cons (.op "attr:parent" (.cons (.loc "self") .nil)) (.cons (.op "attr:object_name" (.cons (.loc "self") .nil)) .nil))))))))
 (.ite (.and (.op "cmp:IsNot" (.cons (.loc "initdocstring") (.cons (.const .none) .nil))) (.or (.op "cmp:Eq" (.cons (.loc "initdocstring") (.cons (.op "attr:__doc__" (.cons (.op "attr:__new__" (.cons (.op "global:object" .nil) .nil)) .nil)) .nil))) (.op "cmp:Eq" (.cons (.op "call()" (.cons (.op "attr:strip" (.cons (.loc "initdocstring") .nil)) .nil)) (.cons (.op "attr:__doc__" (.cons (.op "attr:__new__" (.cons (.op "global:object" .nil) .nil)) .nil)) .nil)))))
 (.assign "initdocstring" (.const .none))
 .skip)))
 .skip)
 (.ite (.loc "initdocstring")
 (.ite (.op "cmp:Eq" (.cons (.loc "classdoc_from") (.cons (.const (.str "init")) .nil)))
 (.assign "docstrings" (.op "list:_" (.cons (.loc "initdocstring") .nil)))
 (.expr (.op "call(_)" (.cons (.op "attr:append" (.cons (.loc "docstrings") .nil)) (.cons (.loc "initdocstring") .nil)))))
 .skip)))))
 .skip)
 (.seq (.assign "tab_width" (.op "attr:tab_width" (.cons (.op "attr:settings" (.cons (.op "attr:document" (.cons (.op "attr:state" (.cons (.op "attr:directive" (.cons (.loc "self") .nil)) .nil)) .nil)) .nil)) .nil)))
 (.ret (.op "comp:[prepare_docstring(docstring, ignore, tab_width) for docstring in docstrings]|docstrings,ignore,tab_width" (.cons (.loc "docstrings") (.cons (.loc "ignore") (.cons (.loc "tab_width") .nil))))))))))))))

def cond : Nat → E
  | 0 => (.op "attr:doc_as_attr" (.cons (.loc "self") .nil))
  | _ => .const .none

theorem sites (I : Interp) (_ : True) : prog.sites (SiteOk I (Unless I cond)) := by
  refine ⟨⟨rfl, rfl, fun n r s h => ?_⟩, by simp [S.sites]⟩
  have h := Classical.not_not.mp h
  exact (ite_clean h).trans (ite_clean h).symm

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained (fun _ => True) _root_.Sphinx9229Doc.cond _root_.Sphinx9229Doc.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Sphinx9229Doc
#print axioms Sphinx9229Doc.claim
