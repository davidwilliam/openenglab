import ast
def funcs(src):
    out = {}
    def walk(n, q):
        for c in ast.iter_child_nodes(n):
            if isinstance(c, (ast.FunctionDef, ast.AsyncFunctionDef)): out['.'.join(q + [c.name])] = c
            if isinstance(c, ast.ClassDef): walk(c, q + [c.name])
    t = ast.parse(src); walk(t, []); return t, out
