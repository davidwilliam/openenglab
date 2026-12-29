import PyDiff
open PyDiff
namespace Django14855

/-! django__django-14855, `django/contrib/admin/helpers.py:AdminReadonlyField.get_admin_url`

Condition: `self.model_admin.admin_site.name != 'admin'` -/

/- site 0
old:
url = reverse(url_name, args=[quote(remote_obj.pk)])
new:
url = reverse(url_name, args=[quote(remote_obj.pk)], current_app=self.model_admin.admin_site.name)
-/
def old0 : S :=
 (.assign "url" (.op "call(_,args=)" (.cons (.op "global:reverse" .nil) (.cons (.loc "url_name") (.cons (.op "list:_" (.cons (.op "call(_)" (.cons (.op "global:quote" .nil) (.cons (.op "attr:pk" (.cons (.loc "remote_obj") .nil)) .nil))) .nil)) .nil)))))
def new0 : S :=
 (.assign "url" (.op "call(_,args=,current_app=)" (.cons (.op "global:reverse" .nil) (.cons (.loc "url_name") (.cons (.op "list:_" (.cons (.op "call(_)" (.cons (.op "global:quote" .nil) (.cons (.op "attr:pk" (.cons (.loc "remote_obj") .nil)) .nil))) .nil)) (.cons (.op "attr:name" (.cons (.op "attr:admin_site" (.cons (.op "attr:model_admin" (.cons (.loc "self") .nil)) .nil)) .nil)) .nil))))))

def prog : S :=
 (.seq (.assign "url_name" (.op "bin:Mod" (.cons (.const (.str "admin:%s_%s_change")) (.cons (.op "tuple:__" (.cons (.op "attr:app_label" (.cons (.op "attr:_meta" (.cons (.op "attr:model" (.cons (.loc "remote_field") .nil)) .nil)) .nil)) (.cons (.op "attr:model_name" (.cons (.op "attr:_meta" (.cons (.op "attr:model" (.cons (.loc "remote_field") .nil)) .nil)) .nil)) .nil))) .nil))))
 (.tryExcept (.seq (.site 0 old0 new0)
 (.ret (.op "call(_,_,_)" (.cons (.op "global:format_html" .nil) (.cons (.const (.str "<a href=\"{}\">{}</a>")) (.cons (.loc "url") (.cons (.loc "remote_obj") .nil))))))) "%1"
 (.ite (.op "excmatch" (.cons (.loc "%1") (.cons (.op "global:NoReverseMatch" .nil) .nil)))
 (.ret (.op "call(_)" (.cons (.op "global:str" .nil) (.cons (.loc "remote_obj") .nil))))
 (.raise (.loc "%1")))
 .skip))

def cond : Nat → E
  | 0 => (.op "cmp:NotEq" (.cons (.op "attr:name" (.cons (.op "attr:admin_site" (.cons (.op "attr:model_admin" (.cons (.loc "self") .nil)) .nil)) .nil)) (.cons (.const (.str "admin")) .nil)))
  | _ => .const .none

/-- The call before and after the patch. The called function is not changed by the patch. -/
def callBefore : E := (.op "call(_,args=)" (.cons (.op "global:reverse" .nil) (.cons (.loc "url_name") (.cons (.op "list:_" (.cons (.op "call(_)" (.cons (.op "global:quote" .nil) (.cons (.op "attr:pk" (.cons (.loc "remote_obj") .nil)) .nil))) .nil)) .nil))))
def callAfter : E := (.op "call(_,args=,current_app=)" (.cons (.op "global:reverse" .nil) (.cons (.loc "url_name") (.cons (.op "list:_" (.cons (.op "call(_)" (.cons (.op "global:quote" .nil) (.cons (.op "attr:pk" (.cons (.loc "remote_obj") .nil)) .nil))) .nil)) (.cons (.op "attr:name" (.cons (.op "attr:admin_site" (.cons (.op "attr:model_admin" (.cons (.loc "self") .nil)) .nil)) .nil)) .nil)))))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → callBefore.eval I r s = callAfter.eval I r s
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  have e := a r s (Classical.not_not.mp h)
  exact assign_congr e

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Django14855.cond _root_.Django14855.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Django14855
#print axioms Django14855.claim
