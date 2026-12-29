"""Per proof: where the condition is evaluated in the original function (`at`: line before which, or `after`: line after
which the recorder is called), and one executable check per listed assumption. Per task: the existing tests to run."""
DJ = 'cd /testbed/tests && P3MODE=django python runtests.py --settings=test_sqlite --parallel 1 '
PT = 'cd /testbed && python -m pytest -p p3rec -q -x --maxfail=100000 '
SY = 'cd /testbed && python /p3/p3rec.py '
TESTS = {
 'django__django-15278': DJ + 'schema migrations',
 'django__django-15252': DJ + 'migrations backends.base',
 'django__django-11299': DJ + 'queries constraints expressions_case lookup',
 'django__django-12754': DJ + 'migrations',
 'django__django-14855': DJ + 'admin_views admin_utils',
 'django__django-12663': DJ + 'queries expressions annotations lookup',
 'pydata__xarray-6599': PT + 'xarray/tests/test_computation.py',
 'pydata__xarray-4075': PT + 'xarray/tests/test_weighted.py',
 'sphinx-doc__sphinx-9229': PT + 'tests/test_ext_autodoc.py tests/test_ext_autodoc_autoclass.py tests/test_ext_autodoc_configs.py tests/test_ext_autosummary.py',
 'sphinx-doc__sphinx-9367': PT + 'tests/test_pycode_ast.py tests/test_pycode_parser.py tests/test_util_inspect.py tests/test_domain_py.py',
 'sympy__sympy-11618': SY + 'sympy/geometry/tests/test_point.py sympy/geometry/tests/test_line.py sympy/geometry/tests/test_polygon.py sympy/geometry/tests/test_ellipse.py sympy/geometry/tests/test_util.py',
 'sympy__sympy-15017': SY + 'sympy/tensor/array/tests/test_immutable_ndim_array.py sympy/tensor/array/tests/test_mutable_ndim_array.py sympy/tensor/array/tests/test_arrayop.py sympy/tensor/array/tests/test_ndim_array_conversions.py',
 'pylint-dev__pylint-7080': PT + 'tests/lint',
 'matplotlib__matplotlib-23412': PT + 'lib/matplotlib/tests/test_patches.py',
 'matplotlib__matplotlib-24570': PT + 'lib/matplotlib/tests/test_offsetbox.py lib/matplotlib/tests/test_legend.py',
 'astropy__astropy-13236': PT + 'astropy/table/tests/test_table.py astropy/table/tests/test_mixin.py astropy/table/tests/test_init_table.py',
 'scikit-learn__scikit-learn-13328': PT + 'sklearn/linear_model/tests/test_huber.py sklearn/tests/test_common.py -k "huber or Huber"',
 'psf__requests-2931': PT + 'test_requests.py',
}
R = '__import__("p3rec").'
SITES = {
 'Django15278': dict(at='if not field.null or self.effective_default(field) is not None:', assume=[]),
 'Django15252': dict(at='self.recorder.ensure_schema()', assume=[]),
 'Sphinx9229Doc': dict(at='if self.doc_as_attr:', assume=[]),
 'Sphinx9229Content': dict(at='if self.doc_as_attr:', assume=[]),
 'Xarray4075': dict(at='sum_of_weights = self._reduce(mask, self.weights, dim=dim, skipna=False)', assume=[]),
 'Xarray6599': dict(at='if x.dtype.kind in "mM":', assume=['(x.dtype.kind in "mM") == (x.dtype.kind == "M")']),
 'Sympy11618': dict(at='return sqrt(sum([(a - b)**2 for a, b in zip(', assume=[]),
 'Astropy13236': dict(at='if (not isinstance(data, Column) and not data_is_mixin', assume=[]),
 'Sphinx9367': dict(at='if node.elts:', assume=['bool(node.elts) == (not len(node.elts) == 0)']),
 'Pylint7080': dict(at='basename = os.path.basename(element)', assume=['type(element) is str and os.path.normpath(element) == element']),
 'Mpl23412': dict(at='with cbook._setattr_cm(', assume=['type(self._dash_pattern) is tuple and repr((0, self._dash_pattern[1])) == repr(self._dash_pattern)', R + 'pure(lambda: cbook._setattr_cm, self)']),
 'Sympy15017': dict(at='self._loop_size = functools.reduce(lambda x,y: x*y, shape) if shape else 0', assume=[R + 'same(lambda: functools.reduce(lambda x,y: x*y, shape), lambda: functools.reduce(lambda x,y: x*y, shape, 1))']),
 'Mpl24570': dict(at='if align == "baseline":', guard='align != "baseline"', assume=['(align in ["left", "top"]) == (align in ["left", "bottom"])', '(align in ["right", "bottom"]) == (align in ["right", "top"])']),
 'Requests2931Encode': dict(at='return to_native_string(data)', assume=['type(data) is str and to_native_string(data) is data']),
 'Requests2931Url': dict(at='enc_params = self._encode_params(params)', assume=['(not isinstance(params, (str, bytes))) or to_native_string(params) is params']),
 'Django11299': dict(at='child_clause, needed_inner = self._add_q(', assume=['__import__("inspect").signature(self._add_q).parameters["simple_col"].default is simple_col']),
 'Sklearn13328': dict(at='X, y = check_X_y(', assume=[R + 'same(lambda: check_X_y(X, y, copy=False, accept_sparse=["csr"], y_numeric=True), lambda: check_X_y(X, y, copy=False, accept_sparse=["csr"], y_numeric=True, dtype=[np.float64, np.float32]), X, y)']),
 'Django14855': dict(at='url = reverse(url_name, args=[quote(remote_obj.pk)])', assume=[R + 'same(lambda: reverse(url_name, args=[quote(remote_obj.pk)]), lambda: reverse(url_name, args=[quote(remote_obj.pk)], current_app=self.model_admin.admin_site.name))']),
 'Django12754': dict(after='dependencies.append((base_app_label, base_name, None, True))', assume=[R + 'pure(lambda: self.from_state.models.get((base_app_label, base_name)), self, self.from_state) and ' + R + 'pure(lambda: self.to_state.models.get((base_app_label, base_name)), self, self.to_state) and bool(self.from_state.models.get((base_app_label, base_name))) in (True, False) and bool(self.to_state.models.get((base_app_label, base_name))) in (True, False)']),
 'Django12663': dict(at='return self.select[0].field', assume=[R + 'pure(lambda: self.select[0], self) and ' + R + 'pure(lambda: getattr(self.select[0], "target", None), self, self.select[0])']),
}
