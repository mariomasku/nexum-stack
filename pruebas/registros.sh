#!/bin/bash
# Registros (1.63.0): los campos de las líneas que el script da a las ventanas tienen nombre, en
# src/comun/ordenes/registros.txt, y las dos ventanas los leen por su nombre (rec() en Python, Rec en Swift).
# Que cada nombre que usan las ventanas está en el esquema, que lo que escribe el script de cada sistema
# cabe en él (y las ramas, igual en Linux y en el Mac) y que se lee lo que se escribe. Uso: registros.sh
HERE=$(cd "$(dirname "$0")" && pwd) ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$HERE/comun.sh"
L=$ROOT/lvm-instalador.sh M=$ROOT/macos/lvm-instalador.sh
W=$(mktemp -d "$TMPBASE/registros.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
"$ROOT/construir.sh" --ventana "$W/v.py" && "$ROOT/construir.sh" --ventana-mac "$W/v.swift" || exit 1

out=$(python3 -I - "$ROOT/src/comun/ordenes/registros.txt" "$W/v.py" "$W/v.swift" "$L" "$M" << 'PY'
import re, sys
schema_file, py, swift, lin, mac = sys.argv[1:6]
schema = {}
for line in open(schema_file, encoding="utf-8"):
    if line.strip() and not line.startswith("#"):
        cmd, letter, *fields = line.split()
        schema.setdefault(cmd, {})[letter] = fields
camel = lambda s, up: "".join(w.capitalize() if (k or up) else w for k, w in enumerate(re.split(r"[-_]", s)))
problems = []

# Python: rec(f, "orden", "campo") y los rec(x, "orden", k) for k in (...)
src = open(py, encoding="utf-8").read()
uses = re.findall(r'rec\(\w+, "([a-z-]+)", "([a-z_]+)"\)', src)
for cmd, names in re.findall(r'rec\(\w+, "([a-z-]+)", \w+\) for \w+ in\s*\(([^)]*)\)', src):
    uses += [(cmd, n) for n in re.findall(r'"([a-z_]+)"', names)]
uses += [("gui-docker", n) for n in re.findall(r'\bg\("([a-z_]+)"\)', src)]
for cmd, name in uses:
    if not any(name in fl for fl in schema.get(cmd, {}).values()):
        problems.append("python: %s %s no está en el esquema" % (cmd, name))
print("python", len(uses))

# Swift: Rec.<Orden>.<Letra>.<campo>, también por sus typealias
src = open(swift, encoding="utf-8").read()
ok = {"Rec.%s.%s.%s" % (camel(c, True), l, camel(f, False)) for c, ls in schema.items() for l, fs in ls.items() for f in fs}
paths = re.findall(r"\bRec(?:\.\w+){3}\b", src.split("enum Rec {")[0] + src.split("enum Rec {")[1].split("\n}\n", 1)[1])
# (cada typealias vale desde donde está hasta el siguiente con el mismo nombre)
found = [(m.start(), m.group(1), m.group(2)) for m in re.finditer(r"typealias (\w+) = (Rec(?:\.\w+)+)", src)]
for k, (at, a, target) in enumerate(found):
    end = next((b for b, a2, _ in found[k + 1:] if a2 == a), len(src))
    depth = 3 - target.count(".")
    paths += [target + p for p in re.findall(r"\b%s((?:\.\w+){%d})\b" % (a, depth), src[at:end])]
for p in paths:
    if p not in ok:
        problems.append("swift: %s no está en el esquema" % p)
print("swift", len(paths))

# Bash: lo que escriben gui-docker y gui-ramas, campo a campo (sin contar lo de dentro de $(...))
def body(text, fn):
    m = re.search(r"^function %s\(\) \{\n(.*?)^\}" % fn, text, re.S | re.M)
    return m.group(1) if m else ""
def count(s):
    out, depth, i = "", 0, 0
    while i < len(s):
        if s.startswith("$(", i): depth += 1; i += 2; continue
        if s[i] == ")" and depth: depth -= 1; i += 1; continue
        if not depth: out += s[i]
        i += 1
    return out.count("|")
for so, path in (("linux", lin), ("mac", mac)):
    text = open(path, encoding="utf-8").read()
    for cmd, fn in (("gui-docker", "gui_docker"),):
        for letter, line in re.findall(r'echo "([A-Z])\|(.*?)"\s*(?:\\|$|\|)', body(text, fn), re.M):
            if letter not in schema[cmd]:
                continue
            n, want = count(line) + 1, len(schema[cmd][letter])
            if n > want or (cmd == "gui-ramas" and n != want):
                problems.append("%s: %s %s escribe %d campos (el esquema tiene %d)" % (so, cmd, letter, n, want))
print("\n".join(problems) or "bien")
PY
)
check "Python: cada campo que lee por su nombre está en el esquema" 'grep -qE "^python [1-9]" <<< "$out" && ! grep -q "^python:" <<< "$out"'
check "Swift: cada Rec que usa (también por sus typealias) está en el esquema" 'grep -qE "^swift [1-9]" <<< "$out" && ! grep -q "^swift:" <<< "$out"'
check "lo que escribe gui-docker cabe en el esquema, en los dos sistemas" '! grep -qE "^(linux|mac):" <<< "$out"'
grep -E "^(python|swift|linux|mac):" <<< "$out"

# gui-ramas de verdad, con php.net y lo instalado simulados: en los dos, cada campo en el sitio del esquema
n=$(grep -E "^gui-ramas +B " "$ROOT/src/comun/ordenes/registros.txt" | wc -w)
lin=$(
    extract "$L" gui_branches || exit 1
    php_releases() { echo "8.4 8.4.15"; }; php_supported() { echo 8.4; }
    php_branch_states() { echo "8.4|security|2026-12-31|2028-12-31"; }; php_all_releases() { echo "8.4.15 2026-11-20 seguridad"; }
    stack_branches() { echo "x 11.4.9 y 5.40.2"; }; php_installed_in() { :; }; php_item() { echo "$2"; }
    item_folder() { echo "$1"; }; native_binaries() { return 1; }
    gui_branches
)
mac=$(
    extract "$M" gui_branches || exit 1
    php_releases() { echo "8.4 8.4.15 x 2026-11-20 seguridad"; }; php_supported() { echo 8.4; }
    php_branch_states() { echo "8.4|security|2026-12-31|2028-12-31"; }
    stack_branches() { echo "x 11.4.9 y 5.40.2"; }; php_installed_in() { return 1; }; BASE_DIR=$W
    gui_branches
)
check "gui-ramas: Linux y Mac, con los campos del esquema ($((n - 2)))" '[ "$(awk -F"|" "{print NF - 1}" <<< "$lin")" = $((n - 2)) ] && [ "$(awk -F"|" "{print NF - 1}" <<< "$mac")" = $((n - 2)) ]' || printf '%s\n%s\n' "$lin" "$mac"
check "gui-ramas: lo mismo en el mismo sitio (salvo la carpeta, que en el Mac no hay)" '[ "$(cut -d"|" -f1-7,9- <<< "$lin")" = "$(cut -d"|" -f1-7,9- <<< "$mac")" ] && [ "$(cut -d"|" -f9 <<< "$mac")" = security ]' || printf '%s\n%s\n' "$lin" "$mac"

# Se lee lo que se escribe: rec() de la ventana con una línea de cada sistema
out=$(python3 -I - "$W/v.py" << 'PY'
import re, sys
src = open(sys.argv[1], encoding="utf-8").read()
g = {}
exec(re.search(r"^REC = \{.*?^\}\n", src, re.S | re.M).group(0), g)
exec(re.search(r"^def rec\(.*?(?=^\S)", src, re.S | re.M).group(0), g)
rec = g["rec"]
linux = "B|8.4|8.4.15|1|11.4.9|5.40.2|instalada|8.4.15|security|2026-12-31|2028-12-31|2026-11-20|1".split("|")
mac = "B|8.4|8.4.15|1|11.4.9|5.40.2|instalada||security|2026-12-31|2028-12-31|2026-11-20|1".split("|")
for f in (linux, mac):
    print(rec(f, "gui-ramas", "php_state"), rec(f, "gui-ramas", "security_end"), rec(f, "gui-ramas", "date"),
          rec(f, "gui-ramas", "security"), repr(rec(f[:3], "gui-ramas", "security")))
PY
)
check "la misma rama, leída igual de Linux que del Mac (y «» si la línea no trae el campo)" '[ "$out" = "security 2028-12-31 2026-11-20 1 '"''"'
security 2028-12-31 2026-11-20 1 '"''"'" ]' || echo "$out"

exit $fail
