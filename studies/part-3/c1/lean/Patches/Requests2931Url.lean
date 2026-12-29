import PyDiff
open PyDiff
namespace Requests2931Url

/-! psf__requests-2931, `requests/models.py:PreparedRequest.prepare_url`

Condition: `isinstance(params, bytes)` -/

/- site 0
old:

new:
if isinstance(params, (str, bytes)):
    params = to_native_string(params)
-/
def old0 : S :=
 .skip
def new0 : S :=
 (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "params") (.cons (.op "tuple:__" (.cons (.op "global:str" .nil) (.cons (.op "global:bytes" .nil) .nil))) .nil))))
 (.assign "params" (.op "call(_)" (.cons (.op "global:to_native_string" .nil) (.cons (.loc "params") .nil))))
 .skip)

def prog : S :=
 (.seq (.seq (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "url") (.cons (.op "global:bytes" .nil) .nil))))
 (.assign "url" (.op "call(_)" (.cons (.op "attr:decode" (.cons (.loc "url") .nil)) (.cons (.const (.str "utf8")) .nil))))
 (.assign "url" (.ite (.op "global:is_py2" .nil) (.op "call(_)" (.cons (.op "global:unicode" .nil) (.cons (.loc "url") .nil))) (.op "call(_)" (.cons (.op "global:str" .nil) (.cons (.loc "url") .nil))))))
 (.seq (.ite (.and (.op "cmp:In" (.cons (.const (.str ":")) (.cons (.loc "url") .nil))) (.not (.op "call(_)" (.cons (.op "attr:startswith" (.cons (.op "call()" (.cons (.op "attr:lower" (.cons (.loc "url") .nil)) .nil)) .nil)) (.cons (.const (.str "http")) .nil)))))
 (.seq (.expr (.op "setattr:url" (.cons (.loc "url") (.cons (.loc "self") .nil))))
 (.ret (.const .none)))
 .skip)
 (.seq (.tryExcept (.seq (.assign "%1" (.op "unpack:7" (.cons (.op "call(_)" (.cons (.op "global:parse_url" .nil) (.cons (.loc "url") .nil))) .nil)))
 (.seq (.assign "scheme" (.op "proj:0" (.cons (.loc "%1") .nil)))
 (.seq (.assign "auth" (.op "proj:1" (.cons (.loc "%1") .nil)))
 (.seq (.assign "host" (.op "proj:2" (.cons (.loc "%1") .nil)))
 (.seq (.assign "port" (.op "proj:3" (.cons (.loc "%1") .nil)))
 (.seq (.assign "path" (.op "proj:4" (.cons (.loc "%1") .nil)))
 (.seq (.assign "query" (.op "proj:5" (.cons (.loc "%1") .nil)))
 (.assign "fragment" (.op "proj:6" (.cons (.loc "%1") .nil)))))))))) "%2"
 (.ite (.op "excmatch" (.cons (.loc "%2") (.cons (.op "global:LocationParseError" .nil) .nil)))
 (.seq (.assign "e" (.loc "%2"))
 (.tryFinally (.raise (.op "raise" (.cons (.op "call(*)" (.cons (.op "global:InvalidURL" .nil) (.cons (.op "attr:args" (.cons (.loc "e") .nil)) .nil))) .nil))) (.seq (.assign "e" (.const .none)) (.del "e"))))
 (.raise (.loc "%2")))
 .skip)
 (.seq (.ite (.not (.loc "scheme"))
 (.seq (.assign "error" (.const (.str "Invalid URL {0!r}: No schema supplied. Perhaps you meant http://{0}?")))
 (.seq (.assign "error" (.op "call(_)" (.cons (.op "attr:format" (.cons (.loc "error") .nil)) (.cons (.op "call(_,_)" (.cons (.op "global:to_native_string" .nil) (.cons (.loc "url") (.cons (.const (.str "utf8")) .nil)))) .nil))))
 (.raise (.op "raise" (.cons (.op "call(_)" (.cons (.op "global:MissingSchema" .nil) (.cons (.loc "error") .nil))) .nil)))))
 .skip)
 (.seq (.ite (.not (.loc "host"))
 (.raise (.op "raise" (.cons (.op "call(_)" (.cons (.op "global:InvalidURL" .nil) (.cons (.op "bin:Mod" (.cons (.const (.str "Invalid URL %r: No host supplied")) (.cons (.loc "url") .nil))) .nil))) .nil)))
 .skip)
 (.seq (.tryExcept (.assign "host" (.op "call(_)" (.cons (.op "attr:decode" (.cons (.op "call(_)" (.cons (.op "attr:encode" (.cons (.loc "host") .nil)) (.cons (.const (.str "idna")) .nil))) .nil)) (.cons (.const (.str "utf-8")) .nil)))) "%3"
 (.ite (.op "excmatch" (.cons (.loc "%3") (.cons (.op "global:UnicodeError" .nil) .nil)))
 (.raise (.op "raise" (.cons (.op "call(_)" (.cons (.op "global:InvalidURL" .nil) (.cons (.const (.str "URL has an invalid label.")) .nil))) .nil)))
 (.raise (.loc "%3")))
 .skip)
 (.seq (.assign "netloc" (.or (.loc "auth") (.const (.str ""))))
 (.seq (.ite (.loc "netloc")
 (.assign "netloc" (.op "iop:Add" (.cons (.loc "netloc") (.cons (.const (.str "@")) .nil))))
 .skip)
 (.seq (.assign "netloc" (.op "iop:Add" (.cons (.loc "netloc") (.cons (.loc "host") .nil))))
 (.seq (.ite (.loc "port")
 (.assign "netloc" (.op "iop:Add" (.cons (.loc "netloc") (.cons (.op "bin:Add" (.cons (.const (.str ":")) (.cons (.op "call(_)" (.cons (.op "global:str" .nil) (.cons (.loc "port") .nil))) .nil))) .nil))))
 .skip)
 (.seq (.ite (.not (.loc "path"))
 (.assign "path" (.const (.str "/")))
 .skip)
 (.ite (.op "global:is_py2" .nil)
 (.seq (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "scheme") (.cons (.op "global:str" .nil) .nil))))
 (.assign "scheme" (.op "call(_)" (.cons (.op "attr:encode" (.cons (.loc "scheme") .nil)) (.cons (.const (.str "utf-8")) .nil))))
 .skip)
 (.seq (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "netloc") (.cons (.op "global:str" .nil) .nil))))
 (.assign "netloc" (.op "call(_)" (.cons (.op "attr:encode" (.cons (.loc "netloc") .nil)) (.cons (.const (.str "utf-8")) .nil))))
 .skip)
 (.seq (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "path") (.cons (.op "global:str" .nil) .nil))))
 (.assign "path" (.op "call(_)" (.cons (.op "attr:encode" (.cons (.loc "path") .nil)) (.cons (.const (.str "utf-8")) .nil))))
 .skip)
 (.seq (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "query") (.cons (.op "global:str" .nil) .nil))))
 (.assign "query" (.op "call(_)" (.cons (.op "attr:encode" (.cons (.loc "query") .nil)) (.cons (.const (.str "utf-8")) .nil))))
 .skip)
 (.ite (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "fragment") (.cons (.op "global:str" .nil) .nil))))
 (.assign "fragment" (.op "call(_)" (.cons (.op "attr:encode" (.cons (.loc "fragment") .nil)) (.cons (.const (.str "utf-8")) .nil))))
 .skip)))))
 .skip))))))))))))
 (.seq (.site 0 old0 new0)
 (.seq (.assign "enc_params" (.op "call(_)" (.cons (.op "attr:_encode_params" (.cons (.loc "self") .nil)) (.cons (.loc "params") .nil))))
 (.seq (.ite (.loc "enc_params")
 (.ite (.loc "query")
 (.assign "query" (.op "bin:Mod" (.cons (.const (.str "%s&%s")) (.cons (.op "tuple:__" (.cons (.loc "query") (.cons (.loc "enc_params") .nil))) .nil))))
 (.assign "query" (.loc "enc_params")))
 .skip)
 (.seq (.assign "url" (.op "call(_)" (.cons (.op "global:requote_uri" .nil) (.cons (.op "call(_)" (.cons (.op "global:urlunparse" .nil) (.cons (.op "list:______" (.cons (.loc "scheme") (.cons (.loc "netloc") (.cons (.loc "path") (.cons (.const .none) (.cons (.loc "query") (.cons (.loc "fragment") .nil))))))) .nil))) .nil))))
 (.expr (.op "setattr:url" (.cons (.loc "url") (.cons (.loc "self") .nil)))))))))

def cond : Nat → E
  | 0 => (.op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "params") (.cons (.op "global:bytes" .nil) .nil))))
  | _ => .const .none

def native : E := .op "call(_)" (.cons (.op "global:to_native_string" .nil) (.cons (.loc "params") .nil))
def isText : E := .op "call(_,_)" (.cons (.op "global:isinstance" .nil) (.cons (.loc "params") (.cons (.op "tuple:__" (.cons (.op "global:str" .nil) (.cons (.op "global:bytes" .nil) .nil))) .nil)))
def A (I : Interp) : Prop := ∀ r s, Clean I (cond 0) r s false → Clean I isText r s false ∨
  (Clean I isText r s true ∧ ∃ v, Gives I native r s v ∧ Gives I (.loc "params") r s v)
theorem sites (I : Interp) (a : A I) : prog.sites (SiteOk I (Unless I cond)) := by
  simp only [prog, S.sites, true_and, and_true]
  refine ⟨rfl, rfl, fun n r s h => ?_⟩
  rcases a r s (Classical.not_not.mp h) with h₁ | ⟨h₁, v, h₂, h₃⟩
  · exact (ite_clean h₁).symm
  · refine Eq.trans ?_ (ite_clean_true h₁).symm
    exact ((assign_gives h₂).trans (by rw [set_self (loc_gives h₃)]; rfl)).symm

/-- The claim, in a fixed form that the proof file cannot change. -/
theorem claim : _root_.PyDiff.Contained A _root_.Requests2931Url.cond _root_.Requests2931Url.prog := _root_.PyDiff.contained_of fun I a => sites I a
end Requests2931Url
#print axioms Requests2931Url.claim
