# Stage C1: passed, 2026-12-25

17 of 40 patches count under `CRITERIA-lean.md`; the pass mark is 16. Without matplotlib-23412, whose condition was widened after its first records were seen, 16 count. No planted bug was accepted.

| Patch | Function | Unchanged unless | Assumptions | Recorded inputs outside the condition | Counts |
|---|---|---|---:|---:|---|
| astropy-13236 | `Table._convert_data_to_col` | `not isinstance(data, Column) and not data_is_mixin and isinstance(data, np.ndarray) and len(data.dtype) > 1` | 0 | 5118 of 5121 | yes |
| django-11299 | `Query._add_q` | `simple_col` | 1 | 287 of 287 | yes |
| django-12663 | `Query.output_field` | `getattr(self.select[0], 'target', None)` | 1 | 0 of 12 | no |
| django-12754 | `MigrationAutodetector.generate_created_models` | `self.from_state.models.get((base_app_label, base_name)) and self.to_state.models.get((base_app_label, base_name))` | 1 | 9 of 13 | yes |
| django-14855 | `AdminReadonlyField.get_admin_url` | `self.model_admin.admin_site.name != 'admin'` | 1 | 9 of 11 | yes |
| django-15252 | `MigrationExecutor.migrate` | `plan == []` | 0 | 112 of 117 | yes |
| django-15278 | `DatabaseSchemaEditor.add_field` | `field.primary_key or field.unique` | 0 | 89 of 90 | yes |
| matplotlib-23412 | `Patch.draw` | `type(self._dash_pattern[0]) is not int or self._dash_pattern[0] != 0` | 2 | 199 of 248 | yes |
| matplotlib-24570 | `_get_aligned_offsets` | `align in ['top', 'bottom']` | 2 | 105 of 105 | yes |
| requests-2931 | `RequestEncodingMixin._encode_params` | `isinstance(data, bytes)` | 1 | 2 of 3 | yes |
| requests-2931 | `PreparedRequest.prepare_url` | `isinstance(params, bytes)` | 1 | 17 of 18 | yes |
| xarray-4075 | `Weighted._sum_of_weights` | `self.weights.dtype == bool` | 0 | 652 of 652 | yes |
| xarray-6599 | `_ensure_numeric` | `x.dtype.kind == 'm'` | 1 | 22 of 22 | yes |
| pylint-7080 | `_is_ignored_file` | `os.path.normpath(element) != element` | 1 | 11 of 118 | yes |
| scikit-learn-13328 | `HuberRegressor.fit` | `getattr(X, 'dtype', None) not in (np.float64, np.float32)` | 1 | 66 of 76 | yes |
| sphinx-9229 | `ClassDocumenter.add_content` | `self.doc_as_attr` | 0 | 222 of 230 | yes |
| sphinx-9229 | `ClassDocumenter.get_doc` | `self.doc_as_attr` | 0 | 453 of 461 | yes |
| sphinx-9367 | `_UnparseVisitor.visit_Tuple` | `len(node.elts) == 1` | 1 | 3 of 3 | yes |
| sympy-11618 | `Point.distance` | `type(p) is not type(self)` | 0 | 790 of 791 | yes |
| sympy-15017 | `ImmutableDenseNDimArray._new` | `not shape` | 1 | 232 of 233 | yes |

18 patches are proved in Lean. django-12663 does not count, because every recorded input is inside its condition. The other 22 have no proof: they change behaviour for every input, change signatures or code outside functions, only add methods, or would need an assumption close to the claim itself.

In every stable existing test wholly outside the condition, the patched version behaved as the original.

## Limits

- The result covers reference patches written by the maintainers. It shows that such proofs are possible, not that the local model can write them; that is stage C2.
- A proof says that the patch changes nothing else. It does not say that the patch fixes the issue.
- The margin is one patch, or none without matplotlib-23412.
- Planted bugs that no existing test saw were replaced in two rounds (amendments 4 and 5). Every planted bug, including the replaced ones, was rejected by the proof check.
- Some evidence is thin: 3 tests for sphinx-9367 and django-12754, 2 inputs for one of the two functions of requests-2931.
- "Changes nothing" in an assumption is tested only by repeated evaluation and attribute rebinding, or not at all for simple tests on built-in values.
- django-11299 calls itself: the assumption covers the inner call, so the claim is per call.
- For the original nested function of xarray-6599, 940 of 1,000 comparison runs with CPython end early, at a test on a constant string. No run differs.
- Trusted parts are listed in `CRITERIA-lean.md`.

Pods: about $0.16 calculated, all deleted. History: `../AMENDMENTS.md` 2 to 5, `inputs/first`, `inputs/second`.
