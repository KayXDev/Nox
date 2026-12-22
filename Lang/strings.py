#!/usr/bin/env python3
# Genera en.lproj/Localizable.strings a partir de en.json (texto en español -> texto en inglés).
# Un hueco se escribe %@. SwiftUI busca los textos con huecos con %@ o %lld según el tipo del valor, así que se escriben las dos formas.
import itertools, json, os, re
here = os.path.dirname(os.path.abspath(__file__))
pairs = json.load(open(os.path.join(here, "en.json")))
def esc(s): return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")
def typed(text, kinds, positional):
    """Pone a cada hueco el tipo que le toca: en orden, o por su número si el inglés los cambia de sitio."""
    if positional: return re.sub(r"%(\d)\$@", lambda m: "%" + m.group(1) + "$" + kinds[int(m.group(1)) - 1], text)
    it = iter(kinds); return re.sub(r"%@", lambda m: "%" + next(it), text)
out = {}
for es, en in pairs.items():
    n = es.count("%@")
    if n == 0: out[es.replace("%%", "%")] = en.replace("%%", "%"); continue
    positional = bool(re.search(r"%\d\$@", en))
    for kinds in itertools.product(["@", "lld"], repeat=n) if n <= 3 else [("@",) * n]:
        out[typed(es, kinds, False)] = typed(en, kinds, positional)
os.makedirs(os.path.join(here, "en.lproj"), exist_ok=True)
with open(os.path.join(here, "en.lproj", "Localizable.strings"), "w", encoding="utf-8") as f:
    f.write("/* Generado por Lang/strings.py a partir de Lang/en.json. No lo edites a mano. */\n")
    for k in sorted(out): f.write('"%s" = "%s";\n' % (esc(k), esc(out[k])))
print(len(pairs), "textos,", len(out), "entradas")
