#!/bin/bash
# Buscar en los repositorios (1.60.11): «nexum github buscar» encuentra los plugins de WordPress (carpetas de
# wp-content/plugins y plugins de un solo fichero) y los módulos de PrestaShop (modules/x/x.php, no node_modules) con su
# versión, y los ficheros por su nombre o su ruta (con * y ?), mirando el árbol de cada repositorio en GitHub (aquí, uno
# inventado: no se conecta a nada). Y la ventana: su botón en Repositorios, la lista y «Exportar CSV…».
# Uso: buscar-repositorios.sh <script>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
W=$(mktemp -d "$TMPBASE/w-buscar.XXXX") || exit 1
trap 'rm -rf "$W"' EXIT
grep -q "^REPOS_SEARCH_PY='" "$SRC" || { echo "  ok    (sin buscar en los repositorios)"; exit 0; }
python3 -I - "$SRC" > "$W/o" 2>&1 << 'PY'
import sys, urllib.parse
s = open(sys.argv[1], encoding="utf-8").read()
code = s[s.index("REPOS_SEARCH_PY='") + 17:]
code = code[:code.index("\n'\n")]
head = code[:code.index("\ndef hour(")]
tree = {"tree": [{"path": p, "type": t} for p, t in [
    ("wp-content/plugins/wp-rocket", "tree"), ("wp-content/plugins/wp-rocket/wp-rocket.php", "blob"),
    ("public_html/wp-content/plugins/WP-Rocket-Old", "tree"), ("public_html/wp-content/plugins/WP-Rocket-Old/main.php", "blob"),
    ("wp-content/plugins/hello.php", "blob"), ("wp-content/plugins/index.php", "blob"),
    ("classes", "tree"), ("controllers", "tree"),
    ("modules/ps_rocket", "tree"), ("modules/ps_rocket/ps_rocket.php", "blob"), ("modules/ps_rocket/config.xml", "blob"),
    ("wp-content/plugins/contact-form-7/modules/rocketx", "tree"), ("wp-content/plugins/contact-form-7/modules/rocketx/rocketx.php", "blob"),
    ("modules/sin_principal", "tree"), ("modules/sin_principal/otro.php", "blob"),
    ("node_modules/rocket", "tree"), ("node_modules/rocket/rocket.php", "blob"),
    ("wp-content/uploads/2024/x.php", "blob"), ("wp-content/themes/t/rocket.ico", "blob")]]}
files = {"wp-content/plugins/wp-rocket/wp-rocket.php": "<?php\n/**\n * Plugin Name: WP Rocket\n * Version: 3.15.4\n */",
         "public_html/wp-content/plugins/WP-Rocket-Old/main.php": "<?php\n/*\nPlugin Name: Viejo\nVersion: 2.1\n*/",
         "modules/ps_rocket/config.xml": "<module><version><![CDATA[1.0.7]]></version></module>"}
def run(q, mode):
    g = {}
    src = head.replace("query, mode, out_path, csv_path = sys.argv[1:5]", "query, mode, out_path, csv_path = %r, %r, \"\", \"\"" % (q, mode))
    src = src.replace("token = sys.stdin.readline().strip()", "token = \"x\"")
    src = src.replace("repos = [l.rstrip(\"\\n\").split(\"\\t\") for l in sys.stdin if \"\\t\" in l]", "repos = []")
    exec(src, g)
    def request(path, raw=False, limit=0):
        if "/git/trees/" in path:
            return tree
        p = urllib.parse.unquote(path.split("/contents/")[1].split("?")[0])
        if p not in files:
            raise OSError("no")
        return files[p].encode()
    g["request"] = request
    return ",".join("%s:%s:%s" % (r[0], r[1], r[2]) for r in g["search"]("ana/web", "main")[0])
print("ROCKET=" + run("rocket", "plugins"))
print("HELLO=" + run("hello", "plugins"))
print("COMODIN=" + run("wp-rock?t", "plugins"))
print("ESTRELLA=" + run("wp-rocket*", "plugins"))
print("PHP_UPLOADS=" + run("*/uploads/*.php", "ficheros"))
print("ICO=" + run("*.ico", "ficheros"))
# (más de 100.000 ficheros: la lista llega cortada y se piden aparte la raíz, wp-content/plugins, modules y la carpeta
# del que casa)
tree = {"tree": [{"path": "wp-content", "type": "tree"}], "truncated": True}
listings = {"": [("wp-content", "dir")], "wp-content/plugins": [("wp-content/plugins/wp-rocket", "dir"), ("wp-content/plugins/akismet", "dir")],
            "wp-content/plugins/wp-rocket": [("wp-content/plugins/wp-rocket/wp-rocket.php", "file")]}
def run_cut(q):
    g = {}
    src = head.replace("query, mode, out_path, csv_path = sys.argv[1:5]", "query, mode, out_path, csv_path = %r, \"plugins\", \"\", \"\"" % q)
    src = src.replace("token = sys.stdin.readline().strip()", "token = \"x\"")
    src = src.replace("repos = [l.rstrip(\"\\n\").split(\"\\t\") for l in sys.stdin if \"\\t\" in l]", "repos = []")
    exec(src, g)
    def request(path, raw=False, limit=None):
        if "/git/trees/" in path:
            return tree
        p = urllib.parse.unquote(path.split("/contents/")[1].split("?")[0])
        if raw:
            return files.get(p, "").encode()
        if p not in listings:
            raise g["urllib"].error.HTTPError(path, 404, "no", {}, None)
        return [{"path": x, "type": t} for x, t in listings[p]]
    g["request"] = request
    found, note = g["search"]("ana/grande", "main")
    return ",".join("%s:%s:%s" % (r[0], r[1], r[2]) for r in found) + "|" + note
print("CORTADA=" + run_cut("rocket"))
# (el límite de peticiones de GitHub, a una hora de renovarse: se para todo, sin seguir pidiendo)
g = {}
src = head.replace("query, mode, out_path, csv_path = sys.argv[1:5]", "query, mode, out_path, csv_path = \"rocket\", \"plugins\", \"\", \"\"")
src = src.replace("token = sys.stdin.readline().strip()", "token = \"x\"")
src = src.replace("repos = [l.rstrip(\"\\n\").split(\"\\t\") for l in sys.stdin if \"\\t\" in l]", "repos = [[\"ana/uno\", \"main\"], [\"ana/dos\", \"main\"]]")
exec(src, g)
calls = []
import time as _t
def opener(req, timeout=0):
    calls.append(req.full_url)
    raise g["urllib"].error.HTTPError(req.full_url, 403, "rate limit", {"x-ratelimit-remaining": "0", "x-ratelimit-reset": str(int(_t.time()) + 3600)}, None)
g["urllib"].request.urlopen = opener
g["one"](["ana/uno", "main"])
g["one"](["ana/dos", "main"])
print("LIMITE=%d,%d,%d" % (len(g["stopped"]), g["done"][0], len(calls)))
PY
check "plugins y módulos por su nombre (sin distinguir mayúsculas), con su versión; ni node_modules, ni módulos sin su fichero, ni los modules de dentro de un plugin" 'grep -qx "ROCKET=modulo:ps_rocket:1.0.7,plugin:WP-Rocket-Old:2.1,plugin:wp-rocket:3.15.4" "$W/o"' || cat "$W/o"
check "plugins de un solo fichero (sin index.php)" 'grep -qx "HELLO=plugin-fichero:hello:" "$W/o"'
check "con * y ?, como en la terminal" 'grep -qx "COMODIN=plugin:wp-rocket:3.15.4" "$W/o" && grep -qx "ESTRELLA=plugin:WP-Rocket-Old:2.1,plugin:wp-rocket:3.15.4" "$W/o"'
check "con más de 100.000 ficheros (lista cortada), los plugins y módulos, carpeta a carpeta y sin aviso" 'grep -qx "CORTADA=plugin:wp-rocket:3.15.4|" "$W/o"' || cat "$W/o"
check "con el límite de peticiones de GitHub, se para todo sin seguir pidiendo (una petición, no una por repositorio)" 'grep -qx "LIMITE=1,0,1" "$W/o"' || cat "$W/o"
check "antes de empezar, si no quedan peticiones para todos, no empieza y dice a qué hora se renueva" 'grep -qF "y esta búsqueda necesita al menos %d. Busca a partir de esa hora." "$SRC"'
check "ficheros por su ruta (con /) o por su nombre" 'grep -qx "PHP_UPLOADS=fichero:x.php:" "$W/o" && grep -qx "ICO=fichero:rocket.ico:" "$W/o"'
pipe='| python3 -I -c "$REPOS_SEARCH_PY" "$a"'
tok=$'printf \'%s\\n\' "$token";'
code=$(sed -n "/^REPOS_SEARCH_PY='/,/^'\$/p" "$SRC")
check "el token, por la entrada (no en la línea de órdenes); solo lee (GET)" 'grep -qF "$pipe" "$SRC" && grep -qF "$tok" "$SRC" && [ -n "$code" ] && ! grep -qE "method=|\"(POST|PUT|DELETE|PATCH)\"" <<< "$code"'
check "la hoja de cálculo: separada por ;, para Excel (utf-8 con su marca)" 'grep -qF "with open(csv_path, \"w\", encoding=\"utf-8-sig\", newline=\"\") as f:" "$SRC" && grep -qF "w = csv.writer(f, delimiter=\";\")" "$SRC"'
if ! grep -q "^let ERROR_LOG = " "$SRC"; then
    check "nexum github buscar, sin texto: cómo se usa" 'out=$(bash "$SRC" github buscar 2>&1); [[ "$out" == Uso:* ]]'
fi
if grep -q "^let ERROR_LOG = " "$SRC"; then
    check "Mac: «Buscar en los repositorios…» en Repositorios, como tarea, con la lista y «Exportar CSV…»" 'grep -qF "Button(action: { model.reposSearchDialog() }) {" "$SRC" && grep -qF "var args: [String] = [\"github\", \"buscar\", q, \"--salida\", out]" "$SRC" && grep -qF "if ok { self.reposSearchResults(out) }" "$SRC" && grep -qF "panel.allowedContentTypes = fileTypes([\"csv\"])" "$SRC"'
else
    check "Linux: «Buscar en los repositorios…» en Repositorios, como tarea (con «Seguir en segundo plano»), con la lista y «Exportar CSV…»" 'grep -qF "lambda *_: self.nv_repos_search_dialog(), \"nv-azul\")" "$SRC" && grep -qF "args = [\"github\", \"buscar\", q, \"--salida\", out]" "$SRC" && grep -qF "self.nv_repos_search_results(out)" "$SRC" && grep -qF "self.run_task(\"Buscando «%s» en los repositorios\" % q, args, on_done=done)" "$SRC" && grep -qF "w = csv.writer(f, delimiter=\";\")" "$SRC" && grep -qx "import csv" "$SRC"'
fi
exit $fail
