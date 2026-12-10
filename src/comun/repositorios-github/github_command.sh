# github [estado]: G|conectado (1/0)|usuario|origen|cuenta|prefijos
# github cuenta <organizacion o cuenta> | prefijos "<p1> <p2>..."
# github buscar <texto> [--ficheros] [--todos] [--salida <fichero>] [--csv <fichero>]: repos_search
function github_command() {
    local login=""
    case $1 in
        ""|estado)
            [ -n "$(github_token)" ] && login=$(github_api /user 2> /dev/null | python3 -I -c 'import json, sys; print(json.load(sys.stdin)["login"])' 2> /dev/null)
            echo "G|$([ -n "$login" ] && echo 1 || echo 0)|$login|$(github_conf ORIGEN)|$(github_conf CUENTA)|$(github_conf PREFIJOS)" ;;
        cuenta)
            # (tambien su direccion de GitHub o con @: https://github.com/mi-empresa, @mi-empresa)
            local a kind
            a=$(printf "%s" "$2" | sed "s/^[[:space:]]*//; s/[[:space:]]*$//")
            a=${a#http://} a=${a#https://} a=${a#www.} a=${a#github.com/} a=${a#@} a=${a%%/*}
            [[ "$a" =~ ^[A-Za-z0-9]([A-Za-z0-9-]{0,38})$ ]] || { echo "«$2» no es un nombre de organización o cuenta de GitHub (letras, números y -, como mi-empresa)"; return 1; }
            # (con la conexion hecha, que exista)
            if [ -n "$(github_token)" ]; then
                kind=$(github_api "/users/$a" 2> /dev/null | python3 -I -c 'import json, sys; print(json.load(sys.stdin)["type"])' 2> /dev/null)
                [ -n "$kind" ] || { echo "En GitHub no hay ninguna organización ni cuenta $a (o el token no la ve)"; return 1; }
            fi
            github_conf_set CUENTA "$a" && echo "Repositorios de $a" ;;
        prefijos)
            local p ok=""
            for p in $2; do
                [[ "$p" =~ ^[A-Za-z0-9._-]{1,50}$ ]] || { echo "Prefijo no válido: $p (letras sin acentos, números, punto, _ y -)"; return 1; }
                ok+=" $p"
            done
            github_conf_set PREFIJOS "${ok# }" && echo "Prefijos: ${ok# }" ;;
        buscar) shift; repos_search "$@" ;;
        *) echo "Uso: nexum github [estado] | cuenta <nombre> | prefijos \"<p1> <p2>\" | buscar <texto> [--ficheros] [--todos] [--csv <fichero>]"; return 1 ;;
    esac
}

# Busca en los repositorios de GitHub de la cuenta (los de la pestaña Repositorios: los de sus prefijos o, con --todos,
# todos), en GitHub, sin clonarlos: por defecto, los plugins de WordPress (wp-content/plugins/<nombre>) y los modulos
# de PrestaShop (modules/<nombre>/<nombre>.php) cuyo nombre lleva el texto, cada uno con su version; con --ficheros,
# los ficheros cuyo nombre (o su ruta, si el texto lleva /) lleva el texto. Con * y ?, como en la terminal. Solo lee.
#   repos_search <texto> [--ficheros] [--todos] [--salida <fichero>] [--csv <fichero>]
# --salida: los resultados para la ventana, una linea cada uno:
#   T|texto|plugins o ficheros|repositorios mirados|fecha
#   B|dueño/repo|rama|tipo (plugin, plugin-fichero, modulo o fichero)|nombre|version|ruta|enlace
#   N|dueño/repo|lo que no se ha podido mirar
# --csv: lo mismo en una hoja de calculo (separada por ;, para Excel y LibreOffice)
function repos_search() {
    local query="" files=0 all="" out="" csv="" a token list
    while [ $# -gt 0 ]; do
        case $1 in
            --ficheros) files=1 ;;
            --todos) all=--todos ;;
            --salida) out=$2; shift ;;
            --csv) csv=$2; shift ;;
            -*) echo "Opción desconocida: $1"; return 1 ;;
            *) query=$1 ;;
        esac
        shift
    done
    a=$(printf "%s" "$query" | sed "s/^[[:space:]]*//; s/[[:space:]]*$//")
    [ -n "$a" ] || { echo "Uso: nexum github buscar <texto> [--ficheros] [--todos] [--csv <fichero>]"; return 1; }
    [ ${#a} -le 200 ] || { echo "El texto es demasiado largo"; return 1; }
    token=$(github_token)
    [ -n "$token" ] || { echo "GitHub no está conectado (Ajustes, GitHub)"; return 1; }
    echo "Leyendo la lista de repositorios de GitHub..."
    list=$(repos_list $all) || { echo "${list#E|}"; return 1; }
    list=$(printf '%s\n' "$list" | awk -F'|' '$1 == "R" { print $2 "\t" $6 }')
    [ -n "$list" ] || { echo "No hay ningún repositorio que mirar"; return 1; }
    { printf '%s\n' "$token"; printf '%s\n' "$list"; } | python3 -I -c "$REPOS_SEARCH_PY" "$a" "$([ $files -eq 1 ] && echo ficheros || echo plugins)" "$out" "$csv"
}

REPOS_SEARCH_PY='
import concurrent.futures, csv, fnmatch, http.client, json, os, re, sys, threading, time, urllib.error, urllib.parse, urllib.request

query, mode, out_path, csv_path = sys.argv[1:5]
sys.stdout.reconfigure(errors="replace", line_buffering=True)
token = sys.stdin.readline().strip()
repos = [l.rstrip("\n").split("\t") for l in sys.stdin if "\t" in l]
API = "https://api.github.com"
MAX_RESULTS = 5000
q = query.lower()
wild = any(c in q for c in "*?[")
lock = threading.Lock()
results, notes, done = [], [], [0]
# (al llegar al límite de peticiones de GitHub a medias: la hora a la que se renueva; lo que quede ya no se mira)
stopped = []


class RateLimited(Exception):
    pass

PLUGIN_DIR = re.compile(r"(?:^|/)wp-content/plugins/([^/]+)$")
MODULE_DIR = re.compile(r"(?:^|/)modules/([^/]+)$")


def matches(text):
    t = text.lower()
    return fnmatch.fnmatchcase(t, q) if wild else q in t


def request(path, raw=False, limit=None):
    """GET a la API de GitHub (solo https: urllib sigue las redirecciones, tambien https). La respuesta, entera (la
    lista de ficheros de un WordPress grande pasa de 8 MB); si llega cortada o no se entiende, otra vez (3 veces)."""
    url = path if path.startswith("https://") else API + path
    req = urllib.request.Request(url, headers={"Authorization": "Bearer " + token, "User-Agent": "nexum-dev-stack",
                                               "Accept": "application/vnd.github.raw" if raw else "application/vnd.github+json",
                                               "X-GitHub-Api-Version": "2022-11-28"})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                data = r.read() if limit is None else r.read(limit)
            return data if raw else json.loads(data.decode("utf-8", "replace"))
        except (ValueError, http.client.IncompleteRead, ConnectionError, TimeoutError) as exc:
            # (cortada a medias o sin respuesta: se vuelve a pedir; a la tercera, se dice)
            if attempt == 2:
                raise
            time.sleep(2 + attempt * 3)
        except urllib.error.HTTPError as exc:
            # (el limite de peticiones: se espera a que GitHub deje seguir, como mucho 2 minutos; si es mas, se para
            # todo: seguir pidiendo no sirve y gasta el de la hora siguiente)
            if exc.code in (403, 429) and exc.headers.get("x-ratelimit-remaining") == "0":
                reset = int(exc.headers.get("x-ratelimit-reset", "0") or 0)
                wait = reset - int(time.time())
                if 0 < wait <= 120 and attempt < 2:
                    print("  GitHub pide esperar %d s (límite de peticiones)..." % wait)
                    time.sleep(wait + 1)
                    continue
                with lock:
                    if not stopped:
                        stopped.append(reset)
                raise RateLimited()
            raise


def contents(full, branch, path):
    return request("/repos/%s/contents/%s?ref=%s" % (full, urllib.parse.quote(path), urllib.parse.quote(branch)), raw=True,
                   limit=65536).decode("utf-8", "replace")


def version_of(full, branch, kind, path, name, blobs):
    """La version de un plugin (su cabecera Version: o, si no, el Stable tag de su readme.txt) o de un modulo (su
    config.xml o el $this->version de su fichero principal). "" si no se sabe."""
    if kind == "plugin-fichero":
        tries = [path]
    elif kind == "plugin":
        own = path + "/" + name + ".php"
        tries = [own] if own in blobs else []
        tries += sorted(b for b in blobs if b.startswith(path + "/") and b.endswith(".php") and b.count("/") == path.count("/") + 1
                        and b != own)[:2]
        tries += [b for b in (path + "/readme.txt",) if b in blobs]
    else:
        tries = [b for b in (path + "/config.xml", path + "/" + name + ".php") if b in blobs]
    for f in tries:
        try:
            text = contents(full, branch, f)
        except RateLimited:
            raise
        except Exception:
            continue
        if f.endswith("readme.txt"):
            m = re.search(r"(?im)^\s*Stable tag:\s*([^\s]+)", text)
        elif f.endswith(".xml"):
            m = re.search(r"<version>\s*(?:<!\[CDATA\[)?\s*([^<\]\s]+)", text)
        elif kind == "modulo":
            m = re.search(r"\$this->version\s*=\s*[\x27\x22]([^\x27\x22]+)", text)
        else:
            m = re.search(r"(?im)^[\s/*#@]*Version:\s*([^\s*]+)", text)
            if m and "Plugin Name:" not in text[:8000] and kind == "plugin":
                m = None
        if m:
            return m.group(1).strip()[:40]
    return ""


def clean(v):
    return re.sub(r"[|\r\n\t]", " ", v or "")


def listing(full, branch, path):
    """Lo que hay en una carpeta del repositorio (contents: hasta 1000 entradas, sin pasar por la lista entera):
    [(ruta, tree o blob)]."""
    data = request("/repos/%s/contents/%s?ref=%s" % (full, urllib.parse.quote(path), urllib.parse.quote(branch)))
    if not isinstance(data, list):
        return []
    return [(e["path"], "tree" if e.get("type") == "dir" else "blob") for e in data if e.get("path")]


def search(full, branch):
    found, note = [], ""
    try:
        tree = request("/repos/%s/git/trees/%s?recursive=1" % (full, urllib.parse.quote(branch)))
    except RateLimited:
        raise
    except urllib.error.HTTPError as exc:
        return [], "vacío" if exc.code == 409 else "GitHub no ha dado sus ficheros (%d)" % exc.code
    except Exception as exc:
        return [], "no se ha podido mirar: %s" % exc
    entries = tree.get("tree") or []
    if tree.get("truncated"):
        note = "tiene más de 100.000 ficheros: GitHub no los da todos y puede faltar algo"
    blobs = {e["path"] for e in entries if e.get("type") == "blob"}
    dirs = {e["path"] for e in entries if e.get("type") == "tree"}
    listed = set()

    def add(path):
        """(con la lista cortada) lo de esa carpeta, pedido aparte; False si no se ha podido"""
        if path in listed:
            return True
        listed.add(path)
        try:
            got = listing(full, branch, path)
        except RateLimited:
            raise
        except urllib.error.HTTPError as exc:
            return exc.code == 404
        except Exception:
            return False
        for p, t in got:
            (dirs if t == "tree" else blobs).add(p)
        return True
    # (más de 100.000 ficheros: GitHub da la lista cortada. Para plugins y módulos basta con unas carpetas: la raíz,
    # wp-content/plugins y modules, y luego la de cada uno que case; se miran una a una y no falta nada)
    if tree.get("truncated") and mode != "ficheros":
        ok = add("")
        roots = {d for d in dirs if re.search(r"(?:^|/)wp-content/plugins$", d)} | {"wp-content/plugins"}
        roots |= {d for d in dirs if re.search(r"(?:^|/)modules$", d)} | {"modules"}
        for r in sorted(roots):
            if not add(r):
                ok = False
        for d in sorted(dirs):
            m = PLUGIN_DIR.search(d) or MODULE_DIR.search(d)
            if m and matches(m.group(1)) and not add(d):
                ok = False
        if ok:
            note = ""
    base = "https://github.com/%s/%%s/%s/%%s" % (full, urllib.parse.quote(branch))
    if mode == "ficheros":
        slash = "/" in q
        for p in sorted(blobs):
            if matches(p if slash else p.rsplit("/", 1)[-1]):
                found.append(("fichero", p.rsplit("/", 1)[-1], "", p, base % ("blob", urllib.parse.quote(p))))
        return found, note
    hits = []
    for d in sorted(dirs):
        m = PLUGIN_DIR.search(d)
        if m and matches(m.group(1)):
            hits.append(("plugin", m.group(1), d))
            continue
        m = MODULE_DIR.search(d)
        # (un modulo de PrestaShop: modules/<nombre>/<nombre>.php en la raiz de la tienda, al lado de classes y
        # controllers; los modules de dentro de un plugin, como los de contact-form-7, no)
        root = d[:m.start(0) + (1 if m and d[m.start(0)] == "/" else 0)] if m else ""
        if m and d + "/" + m.group(1) + ".php" in blobs and root + "classes" in dirs and root + "controllers" in dirs \
                and matches(m.group(1)):
            hits.append(("modulo", m.group(1), d))
    for b in sorted(blobs):
        m = re.search(r"(?:^|/)wp-content/plugins/([^/]+)\.php$", b)
        if m and m.group(1) != "index" and matches(m.group(1)):
            hits.append(("plugin-fichero", m.group(1), b))
    for kind, name, path in hits:
        ver = version_of(full, branch, kind, path, name, blobs)
        found.append((kind, name, ver, path, base % ("tree" if kind != "plugin-fichero" else "blob", urllib.parse.quote(path))))
    return found, note


def one(item):
    full, branch = item[0], item[1] or "main"
    if stopped:
        return
    try:
        found, note = search(full, branch)
    except RateLimited:
        return
    with lock:
        done[0] += 1
        for f in found:
            if len(results) < MAX_RESULTS:
                results.append((full, branch) + f)
        if note:
            notes.append((full, note))
        pct = done[0] * 100 // len(repos)
        print("  %3d %% · %d de %d · %s%s" % (pct, done[0], len(repos), full,
                                            (": %d" % len(found)) if found else "") + ("  (%s)" % note if note else ""))


def hour(t):
    return time.strftime("%H:%M", time.localtime(t))


# (antes de empezar, las peticiones que quedan esta hora (preguntarlo no gasta): con menos que repositorios, no se
# empieza, que se quedaria a medias)
try:
    left = request("/rate_limit").get("resources", {}).get("core", {})
except Exception:
    left = {}
if left and left.get("remaining", 0) < len(repos) + 20:
    print("GitHub solo deja %d peticiones más hasta las %s (5.000 por hora para tu usuario, con todos sus tokens juntos),"
          " y esta búsqueda necesita al menos %d. Busca a partir de esa hora." % (left.get("remaining", 0),
                                                                               hour(left.get("reset", time.time())),
                                                                               len(repos) + 20))
    raise SystemExit(1)
print("Buscando «%s» en %d repositorios (%s)..." % (query, len(repos), "ficheros" if mode == "ficheros" else
                                                   "plugins de WordPress y módulos de PrestaShop"))
with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
    list(pool.map(one, repos))
if stopped:
    notes.append(("(todos)", "GitHub ha llegado al límite de peticiones de esta hora: se han mirado %d de %d repositorios"
                  " y lo demás no. Se renueva a las %s: busca otra vez a partir de entonces" % (done[0], len(repos), hour(stopped[0]))))
    print()
    print("Parada: GitHub ha llegado al límite de peticiones de esta hora (se renueva a las %s). Se han mirado %d de %d"
          " repositorios: lo de abajo es solo de esos." % (hour(stopped[0]), done[0], len(repos)))
results.sort(key=lambda r: (r[0].lower(), r[5]))
print()
names = {"plugin": "plugin", "plugin-fichero": "plugin", "modulo": "módulo", "fichero": "fichero"}
last = None
for full, branch, kind, name, ver, path, url in results:
    if full != last:
        print("%s (%s)" % (full, branch))
        last = full
    print("    %-7s %s%s  ·  %s" % (names[kind], name, ("  " + ver) if ver else "", path))
projects = len({r[0] for r in results})
print()
print("%d resultado%s en %d proyecto%s de %d repositorios mirados" % (len(results), "" if len(results) == 1 else "s", projects,
                                                                     "" if projects == 1 else "s", done[0]))
try:
    left = request("/rate_limit").get("resources", {}).get("core", {})
    print("Peticiones a GitHub que quedan esta hora: %d (se renuevan a las %s)" % (left.get("remaining", 0),
                                                                                hour(left.get("reset", time.time()))))
except Exception:
    pass
if len(results) >= MAX_RESULTS:
    print("Hay más: solo se dan los %d primeros. Afina la búsqueda." % MAX_RESULTS)
for full, note in sorted(notes):
    print("  %s: %s" % (full, note))
if out_path:
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("T|%s|%s|%d|%s\n" % (clean(query), mode, done[0], time.strftime("%d/%m/%Y %H:%M")))
        for r in results:
            f.write("B|" + "|".join(clean(x) for x in r) + "\n")
        for full, note in notes:
            f.write("N|%s|%s\n" % (full, clean(note)))
if csv_path:
    with open(csv_path, "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f, delimiter=";")
        w.writerow(["Proyecto", "Repositorio", "Rama", "Tipo", "Nombre", "Versión", "Ruta", "Enlace"])
        for full, branch, kind, name, ver, path, url in results:
            w.writerow([full.split("/", 1)[-1], full, branch, names[kind], name, ver, path, url])
    print("Hoja de cálculo: %s" % csv_path)
'

# Proyectos de htdocs que son un clon de un repositorio de GitHub: "dueño/repositorio carpeta" (en
# minusculas el nombre, que GitHub no distingue). Su origin, por https o por SSH
function repo_clones() {
    python3 -I - "$HTDOCS_DIR" << 'EOF'
import os, re, sys
base = sys.argv[1]
for name in sorted(os.listdir(base)):
    cfg = os.path.join(base, name, ".git", "config")
    if os.path.islink(os.path.join(base, name)) or not os.path.isfile(cfg):
        continue
    try:
        text = open(cfg, encoding="utf-8", errors="replace").read(200000)
    except OSError:
        continue
    m = re.search(r'\[remote "origin"\][^\[]*?\burl\s*=\s*(\S+)', text)
    if not m:
        continue
    r = re.match(r"(?:https://(?:[^@/]+@)?github\.com/|git@github\.com:|ssh://git@github\.com/)([A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9._][A-Za-z0-9._-]*?)(?:\.git)?/?$", m.group(1))
    if r:
        print(r.group(1).lower(), name)
EOF
}

# repos [--todos] [--cache]: los repositorios de la cuenta (sin los archivados; sin --todos, solo los de
# los prefijos), los mas recientes primero. Lo que da GitHub se guarda en REPOS_CACHE_FILE (solo tuyo):
# con --cache, la lista de la ultima vez, sin preguntar a GitHub (al abrir la pestaña, al momento):
#   C|usuario conectado|cuenta|Organization o User|cuantos|cuantos se ven
#   R|dueño/repo|nombre|privado (1/0)|ultimo cambio (AAAA-MM-DD)|rama|prefijo|web|descripcion|estado|carpeta
#     estado: clonado (en la carpeta), ocupado (hay una carpeta con su nombre que no es ese repositorio) o nuevo
#   E|lo que ha fallado
REPOS_CACHE_FILE=$LOG_DIR/repos-github
function repos_list() {
    local account kind login path all="" hdr page=1 url next clones show_all=0 cached=0 a
    for a in "$@"; do
        case $a in --todos) show_all=1 ;; --cache) cached=1 ;; esac
    done
    account=$(github_conf CUENTA)
    # (la lista de la ultima vez no necesita el token: con el llavero bloqueado se quedaria esperandolo)
    if [ $cached -eq 1 ]; then
        [ -n "$(github_conf ORIGEN)" ] || { echo "E|GitHub no está conectado (Configuración, GitHub)"; return 1; }
    elif [ -z "$(github_token)" ]; then
        echo "E|GitHub no está conectado (Configuración, GitHub)"
        return 1
    fi
    [ -n "$account" ] || { echo "E|Falta la organización o cuenta (Configuración, GitHub)"; return 1; }
    # (la primera linea de la cache: usuario, cuenta y tipo; si es de otra cuenta, no vale)
    if [ $cached -eq 1 ]; then
        IFS='|' read -r login a kind < "$REPOS_CACHE_FILE" 2> /dev/null
        [ -n "$login" ] && [ "${a,,}" == "${account,,}" ] || return 0
        all=$(tail -n +2 "$REPOS_CACHE_FILE")
        clones=$(repo_clones)
        repos_rows "$login" "$account" "$kind" "$show_all" "$clones" <<< "$all"
        return
    fi
    login=$(github_api /user 2> /dev/null | python3 -I -c 'import json, sys; print(json.load(sys.stdin)["login"])' 2> /dev/null)
    [ -n "$login" ] || { echo "E|GitHub no acepta el token (¿caducado?): conéctalo de nuevo en Configuración"; return 1; }
    kind=$(github_api "/users/$account" 2> /dev/null | python3 -I -c 'import json, sys; print(json.load(sys.stdin)["type"])' 2> /dev/null)
    [ -n "$kind" ] || { echo "E|No existe en GitHub la organización o cuenta $account"; return 1; }
    if [ "$kind" == Organization ]; then
        path="/orgs/$account/repos?type=all&sort=pushed&per_page=100"
    elif [ "${login,,}" == "${account,,}" ]; then
        # (la tuya: tambien los privados)
        path="/user/repos?affiliation=owner&sort=pushed&per_page=100"
    else
        path="/users/$account/repos?sort=pushed&per_page=100"
    fi
    hdr=$(mktemp "${TMPDIR:-/tmp}/lvm-github.XXXXXX") || return 1
    url=$path
    while [ -n "$url" ] && [ $page -le 30 ]; do
        all+=$(github_api "$url" "$hdr") || { rm -f "$hdr"; echo "E|GitHub no ha dado la lista de $account"; return 1; }
        all+=$'\n'
        next=$(tr -d '\r' < "$hdr" | sed -n 's/^[Ll]ink: .*<\([^>]*\)>; rel="next".*/\1/p' | head -1)
        url=$next page=$((page + 1))
    done
    rm -f "$hdr"
    # (con el numero del proceso: la lista se puede estar pidiendo a la vez al abrir y en la pestaña)
    ( umask 077; mkdir -p "$(dirname "$REPOS_CACHE_FILE")"; { echo "$login|$account|$kind"; printf '%s' "$all"; } > "$REPOS_CACHE_FILE.$$" \
        && mv -f "$REPOS_CACHE_FILE.$$" "$REPOS_CACHE_FILE" )
    clones=$(repo_clones)
    repos_rows "$login" "$account" "$kind" "$show_all" "$clones" <<< "$all"
}

# Las filas de repos (C| y R|) de las paginas de GitHub (por la entrada):
# repos_rows <usuario> <cuenta> <tipo> <todos (1/0)> <clones (repo_clones)>
function repos_rows() {
    python3 -I -c '
import json, os, re, sys
login, account, kind, prefixes, show_all, base, clones = sys.argv[1:8]
sys.stdout.reconfigure(errors="replace")
prefixes = prefixes.split()
have = dict(l.split(" ", 1) for l in clones.splitlines() if " " in l)
dec = json.JSONDecoder()
text, i, repos = sys.stdin.read(), 0, []
while True:
    while i < len(text) and text[i].isspace():
        i += 1
    if i >= len(text):
        break
    page, i = dec.raw_decode(text, i)
    repos += page
clean = lambda v: re.sub(r"\s+", " ", re.sub(r"[|\r\n\t]", " ", v or "")).strip()
rows = []
for r in repos:
    if r.get("archived") or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9._][A-Za-z0-9._-]*", r.get("full_name", "")):
        continue
    if kind != "Organization" and r["owner"]["login"].lower() != account.lower():
        continue
    pre = next((p for p in prefixes if r["name"].startswith(p)), "")
    rows.append((r, pre))
shown = [x for x in rows if show_all == "1" or not prefixes or x[1]]
print("C|%s|%s|%s|%d|%d" % (login, account, kind, len(rows), len(shown)))
for r, pre in shown:
    name, full = r["name"], r["full_name"]
    folder = have.get(full.lower(), "")
    state = "clonado" if folder else ("ocupado" if os.path.lexists(os.path.join(base, name)) else "nuevo")
    print("R|%s|%s|%d|%s|%s|%s|%s|%s|%s|%s" % (full, name, 1 if r.get("private") else 0, (r.get("pushed_at") or "")[:10],
          clean(r.get("default_branch")), pre, clean(r.get("homepage")), clean(r.get("description"))[:300], state, folder or (name if state == "ocupado" else "")))
' "$1" "$2" "$3" "$(github_conf PREFIJOS)" "$4" "$HTDOCS_DIR" "$5"
}

# git pull seguro de un clon: repo_pull <carpeta> <direccion SSH o nada> <fichero de servidores conocidos>.
# Si no se puede (sin conexion, o choca con lo que no se ha subido o guardado), no se toca nada
function repo_pull() {
    local dir=$1 ssh_url=$2 known=$3 branch origin from=() up before
    branch=$(git -C "$dir" symbolic-ref --short -q HEAD) || { echo "$dir no está en una rama (HEAD suelto): no se toca"; return 1; }
    origin=$(git -C "$dir" config --get remote.origin.url)
    # (un origin por https de un privado no se puede leer sin preguntar: se trae por SSH, su rama)
    if [[ "$origin" == https://* ]] && [ -n "$ssh_url" ]; then
        up=$(git -C "$dir" config --get "branch.$branch.merge")
        from=("$ssh_url" "${up#refs/heads/}")
        [ -n "${from[1]}" ] || from[1]=$branch
    fi
    before=$(git -C "$dir" rev-parse -q --verify HEAD 2> /dev/null)
    # (sin terminal, sin preguntar nada y solo con servidores conocidos, como repo_clone. Sin la lista de cada fichero
    # cambiado (--no-stat: miles de líneas en un WordPress); lo que ha traído lo resume repo_pull_summary)
    if ! GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=/bin/false SSH_ASKPASS=/bin/false GIT_LFS_SKIP_SMUDGE=1 \
            GIT_SSH_COMMAND="ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o 'UserKnownHostsFile=~/.ssh/known_hosts $known'" \
            no_tty git -C "$dir" -c core.hooksPath=/dev/null -c credential.helper= -c protocol.allow=never \
            -c protocol.ssh.allow=always -c protocol.https.allow=always pull --no-rebase --no-edit --no-stat "${from[@]}"; then
        [ -f "$dir/.git/MERGE_HEAD" ] && git -C "$dir" merge --abort 2> /dev/null
        echo "No se han podido traer los cambios: choca con lo que tienes sin subir o sin guardar en $dir, o no hay conexión."
        echo "No se ha tocado nada. Guarda o sube tus cambios (git status) y vuelve a probar."
        return 1
    fi
    repo_pull_summary "$dir" "$before"
}

# Agrupar muchos ficheros en unas pocas lineas, por la carpeta que comparten (lo usan el resumen del git pull y el
# de copiar el codigo de produccion: va delante de su Python)
GROUP_FILES_PY='
def num(n):
    return "{:,}".format(n).replace(",", ".")


def plural(n):
    return "%s %s" % (num(n), "fichero" if n == 1 else "ficheros")


def common_dir(files):
    """La carpeta mas honda que comparten todos esos ficheros ("" si ninguna); con uno solo, el propio fichero."""
    if len(files) == 1:
        return files[0]
    pre = []
    for segs in zip(*[f.split("/")[:-1] for f in files]):
        if any(x != segs[0] for x in segs):
            break
        pre.append(segs[0])
    return "/".join(pre)


def whole(files):
    """¿Todos dentro de un mismo node_modules o vendor? Son de otros programas: una sola linea, sin abrirla."""
    return any(p in ("node_modules", "vendor") for p in common_dir(files).split("/"))


def split_group(files):
    """Los ficheros de un grupo, partidos por lo que sigue a su carpeta comun."""
    pre = common_dir(files)
    cut = len(pre) + 1 if pre else 0
    parts = {}
    for f in files:
        parts.setdefault(f[cut:].split("/", 1)[0], []).append(f)
    return [parts[k] for k in sorted(parts)]


def group_entries(files, limit):
    """Hasta limit lineas que cubren todos esos ficheros: los que comparten carpeta, juntos («carpeta/... (n)»). Se
    empieza por todos juntos y se abre el grupo con mas ficheros mientras quepan las lineas. (lineas, ficheros que no
    caben: solo si ni siquiera caben las partes de la primera carpeta)"""
    files = sorted(set(files))
    if not files:
        return [], 0
    groups = [files]
    while True:
        best = None
        for i in sorted(range(len(groups)), key=lambda j: -len(groups[j])):
            if len(groups[i]) < 2 or whole(groups[i]):
                continue
            kids = split_group(groups[i])
            if len(kids) > 1 and len(groups) - 1 + len(kids) <= limit:
                best = (i, kids)
                break
        if best is None:
            break
        groups[best[0]:best[0] + 1] = best[1]
    # (si no comparten carpeta y sus partes no caben, las primeras partes y cuantos ficheros quedan)
    if len(groups) == 1 and len(files) > 1 and not common_dir(files):
        groups = split_group(files)
    shown, rest = groups[:limit], sum(len(g) for g in groups[limit:])

    def text(g):
        pre = common_dir(g).split("/")
        for i, p in enumerate(pre):
            if len(g) > 1 and p in ("node_modules", "vendor"):
                pre = pre[:i + 1]
                break
        return g[0] if len(g) == 1 else "%s/... (%s)" % ("/".join(pre) or ".", num(len(g)))
    return sorted(text(g) for g in shown), rest
'

# Lo que un git pull ha quitado de la carpeta, explicado para quien empieza: de lo que ahora deja fuera el
# .gitignore (se dejo de guardar en GitHub) y de lo que no (alguien lo borro o lo movio), por separado:
#   python3 -c "$GROUP_FILES_PY$PULL_GONE_PY" <carpeta> <commit de antes> <el de ahora> <fichero para la lista entera>
PULL_GONE_PY='
import os, subprocess, sys
target, before, after, report = sys.argv[1:5]
sys.stdout.reconfigure(errors="replace")


def git(args, data=None):
    res = subprocess.run(["git", "-C", target, "-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null"] + args, input=data,
                         stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=False)
    ok = res.returncode in ((0, 1) if args[0] == "check-ignore" else (0,))
    return [p for p in res.stdout.decode("utf-8", "surrogateescape").split("\0") if p] if ok else None


gone = sorted(git(["diff", "--no-renames", "--diff-filter=D", "--name-only", "-z", before, after]) or [])
if not gone:
    raise SystemExit(0)
got = git(["check-ignore", "--stdin", "-z"], "\0".join(gone).encode("utf-8", "surrogateescape"))
ignored = set(got or [])
parts = [("que ahora git ignora", [f for f in gone if f in ignored],
          ["Qué significa: antes se guardaban en GitHub y ahora están en la lista de",
           "«no guardar» del proyecto (el fichero .gitignore). Suelen ser ficheros que",
           "crean los programas solos: no es que falte nada en GitHub.",
           "Qué hago: normalmente, nada. Los de node_modules se vuelven a crear con",
           "«npm install», y los de vendor, con «composer install»."]),
         ("que git NO ignora" if got is not None else "quitados", [f for f in gone if f not in ignored],
          ["Qué significa: alguien del equipo los borró o los movió de sitio en el",
           "proyecto, a propósito o sin querer.",
           "Qué hago: si la web los necesita, pregunta a quien hizo el cambio antes de",
           "seguir. No están perdidos: GitHub guarda también las versiones de antes."])]
print()
print("QUITADOS DE TU ORDENADOR: %s" % plural(len(gone)))
print("  Ya no están en GitHub (alguien los quitó de allí) y el git pull deja tu")
print("  carpeta como GitHub. El servidor de producción (la web) no se ha tocado.")
cut = False
for name, files, why in parts:
    if not files:
        continue
    print()
    print("  %s %s" % (plural(len(files)), name))
    lines, rest = group_entries(files, 7)
    for line in lines:
        print("    - " + line)
    if rest:
        print("    ... y %s más" % plural(rest))
    cut = cut or rest or len(lines) < len(files)
    for line in why:
        print("    " + line)
if cut and report:
    try:
        os.makedirs(os.path.dirname(report), mode=0o700, exist_ok=True)
        with open(report, "w", encoding="utf-8", errors="replace") as f:
            f.write("Quitados por el git pull (ya no están en GitHub, de %s a %s), en %s\n" % (before[:9], after[:9], target))
            for name, files, _why in parts:
                if files:
                    f.write("\n%s %s\n" % (plural(len(files)), name) + "".join(x + "\n" for x in files))
        print()
        print("  La lista entera: %s" % report)
    except OSError as exc:
        print("  No se ha podido guardar la lista en %s: %s" % (report, exc))
'

# Lo que ha traido un git pull (de <commit de antes> a HEAD), para el registro de la tarea: un recuadro con las
# cuentas y, debajo, lo que ha quitado de la carpeta, explicado (PULL_GONE_PY), con la lista entera en
# ~/nexum-listas (no es una copia: es un registro). repo_pull_summary <carpeta> <commit de antes>
function repo_pull_summary() {
    local dir=$1 before=$2 after changes total
    after=$(git -C "$dir" rev-parse -q --verify HEAD 2> /dev/null)
    if [ -z "$before" ] || [ -z "$after" ]; then
        return 0
    fi
    if [ "$before" == "$after" ]; then
        echo "git pull: ya estaba al día, no ha traído ningún fichero"
        return 0
    fi
    changes=$(git -C "$dir" -c core.quotePath=false diff --no-renames --name-status "$before" "$after" 2> /dev/null)
    total=$(git -C "$dir" ls-files 2> /dev/null | wc -l | tr -d ' ')
    echo "git pull: los últimos cambios de GitHub, a tu ordenador"
    echo "(de ${before:0:9} a ${after:0:9}, $(git -C "$dir" rev-list --count "$before..$after" 2> /dev/null) commits)"
    echo
    summary_box "git pull" "Ficheros del repositorio (total)|$total" \
        "Nuevos|$(grep -c '^A' <<< "$changes")" "Modificados|$(grep -c '^[^AD]' <<< "$changes")" \
        "Sin tocar|$(( total - $(grep -c '^[^D]' <<< "$changes") ))" "Quitados de tu ordenador|$(grep -c '^D' <<< "$changes")"
    python3 -I -c "$GROUP_FILES_PY$PULL_GONE_PY" "$dir" "$before" "$after" \
        "$LISTS_DIR/$(basename "$dir")-$(date +%Y%m%d-%H%M%S)-borrados-en-github.txt" || true
    echo
}

# Un recuadro con un titulo y sus filas (texto|numero), para el registro de una tarea (que va en letra de
# ancho fijo): summary_box <titulo> <texto|numero>...
function summary_box() {
    local title=$1 row text n width=${#1} line i
    shift
    for row in "$@"; do
        text=${row%|*} n=${row##*|}
        (( ${#text} + 2 + ${#n} > width )) && width=$(( ${#text} + 2 + ${#n} ))
    done
    line=""
    for (( i = 0; i < width + 2; i++ )); do line+="─"; done
    echo "┌$line┐"
    printf '│ %s%*s │\n' "$title" $(( width - ${#title} )) ""
    echo "├$line┤"
    for row in "$@"; do
        text=${row%|*} n=${row##*|}
        printf '│ %s%*s%s │\n' "$text" $(( width - ${#text} - ${#n} )) "" "$n"
    done
    echo "└$line┘"
}

# repo-traer <dueño/repo> [--actualizar]: lo clona por SSH (con tu clave) en htdocs, en una carpeta con
# su nombre. Si ya esta clonado en un proyecto, lo dice (EXISTE|carpeta, y sale con 3) y, con
# --actualizar, trae sus cambios con git pull (si chocan con los tuyos, no se toca nada y se dice)
function repo_fetch() {
    local full=$1 name dir folder known ssh_url branch
    [[ "$full" =~ ^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9._][A-Za-z0-9._-]*$ ]] && [[ "$full" != *..* ]] || { echo "Repositorio no válido: $full (dueño/repositorio)"; return 1; }
    command -v git > /dev/null || { echo "Hace falta git para clonar el repositorio"; return 1; }
    name=${full#*/} ssh_url="git@github.com:$full.git"
    folder=$(repo_clones | awk -v r="${full,,}" '!n && $1 == r { print $2; n = 1 }')
    known=$(mktemp /tmp/lvm-conocidos.XXXXXX) || return 1
    printf '%s\n' "$GIT_KNOWN_HOSTS" > "$known"
    if [ -n "$folder" ]; then
        dir=$HTDOCS_DIR/$folder
        if [ "$2" != --actualizar ]; then
            rm -f "$known"
            echo "EXISTE|$folder"
            echo "$full ya está clonado en $dir"
            return 3
        fi
        echo "$full: se traen sus cambios a $dir (git pull)"
        [ "$DRY" -eq 1 ] && { rm -f "$known"; echo "  [simulacion] git pull en $dir"; return 0; }
        if ! repo_pull "$dir" "$ssh_url" "$known"; then
            rm -f "$known"
            return 1
        fi
        branch=$(git -C "$dir" symbolic-ref --short -q HEAD)
        rm -f "$known"
        echo "$folder, al día con GitHub (rama $branch)"
        return 0
    fi
    dir=$HTDOCS_DIR/$name
    if [ -e "$dir" ] || [ -L "$dir" ]; then
        rm -f "$known"
        echo "Ya hay una carpeta $name en $HTDOCS_DIR que no es un clon de $full: muévela o renómbrala antes"
        return 1
    fi
    [ -w "$HTDOCS_DIR" ] || { rm -f "$known"; echo "No puedes escribir en $HTDOCS_DIR: el proyecto se clona con tu usuario, sin sudo"; return 1; }
    echo "Clonando $full por SSH en $dir..."
    [ "$DRY" -eq 1 ] && { rm -f "$known"; echo "  [simulacion] git clone $ssh_url $dir"; return 0; }
    if ! repo_clone "$ssh_url" "$dir" "$known"; then
        rm -f "$known"
        echo "No se ha podido clonar: hace falta tu clave SSH configurada en GitHub (ssh -T git@github.com lo comprueba)"
        return 1
    fi
    rm -f "$known"
    htdocs_close_world "$dir"
    # (como los de Montar nuevo proyecto: el dominio de su base no se falsea solo)
    mkdir -p "$LOG_DIR" && { grep -qxF -- "$name" "$REPO_PROJECTS_FILE" 2> /dev/null \
        || printf '%s\n' "$name" >> "$REPO_PROJECTS_FILE"; }
    echo "Listo: $name está en Proyectos (cárgalo con su versión de PHP y su BBDD)"
}

# gui-proyecto-git <carpeta>: lo que hay que saber antes de copiar encima el codigo de produccion:
# G|es un repositorio (1/0)|rama|cambios sin commit|commits sin subir|tiene origin (1/0)
function gui_project_git() {
    local dir=$HTDOCS_DIR/${1%/} branch dirty ahead origin=0
    valid_project "${1%/}" > /dev/null || return 1
    if [ -L "$dir" ] || [ ! -e "$dir/.git" ] || ! command -v git > /dev/null; then
        echo "G|0||0|0|0"
        return 0
    fi
    branch=$(git -C "$dir" symbolic-ref --short -q HEAD)
    # (sin los ayudantes que pudiera traer su configuracion: aqui solo se lee)
    dirty=$(git -C "$dir" -c core.fsmonitor=false -c core.hooksPath=/dev/null status --porcelain 2> /dev/null | wc -l | tr -d ' ')
    ahead=$(git -C "$dir" rev-list --count '@{u}..HEAD' 2> /dev/null)
    [ -n "$(git -C "$dir" config --get remote.origin.url)" ] && origin=1
    echo "G|1|${branch//|/_}|${dirty:-0}|${ahead:-0}|$origin"
}

# Copia el codigo de produccion (.zip, .tar.gz o carpeta) en un proyecto:
#   python3 -c "$GROUP_FILES_PY$PROJECT_CODE_PY" <carpeta del proyecto> <origen> <fusionar|sobrescribir> <copias> <temporal> <simular 1/0>
#   [<informe>: las listas enteras de cada numero del recuadro van a <informe>-<que>[-git|-sin-anadir|-ignorados].txt]
# Fusionar copia lo que trae y deja lo demas; sobrescribir ademas quita lo que no trae. .git no se toca
# nunca. Lo sustituido o quitado se mueve antes a <copias>, y lo que no cambia no se escribe. De un
# paquete no se saca nada fuera de la carpeta (rutas con .. o absolutas) ni enlaces ni dispositivos: el
# codigo de produccion es de fuera. Si todo va dentro de una carpeta (public_html), se usa lo de dentro.
PROJECT_CODE_PY='
import filecmp, os, shutil, signal, stat, subprocess, sys, tarfile, tempfile, zipfile, zlib

target, source, mode, backup, tmp_base, simulate = sys.argv[1:7]
report = sys.argv[7] if len(sys.argv) > 7 else ""
simulate = simulate == "1"
SKIP = {".git", "__MACOSX", ".DS_Store"}
sys.stdout.reconfigure(errors="replace", line_buffering=True)
# copied: nuevos + modificados (para el avance); removed: lo quitado (una carpeta cuenta 1) y gone, sus ficheros
counts = {"copied": 0, "new": 0, "changed": 0, "same": 0, "removed": 0, "gone": 0, "kept": 0, "skipped": 0,
          "old": 0, "packed": 0, "packed_dirs": 0, "packed_bytes": 0}
# (para el registro, las rutas de cada grupo, con sus ficheros: de cada uno, hasta LIST_FIRST lineas, con las carpetas
# que comparten varios juntas, y las listas enteras a ficheros)
LIST_FIRST = 7
# (en la ventana (LVM_TAREA=1), cada numero lleva detras la ruta de su lista entre LINK_OPEN y LINK_CLOSE: la ventana
# la esconde y hace del numero un enlace. En la terminal, las rutas van en sus propias lineas)
LINKS = os.environ.get("LVM_TAREA") == "1"
LINK_OPEN, LINK_CLOSE = "\u27e6", "\u27e7"
lists = {"new": [], "changed": [], "gone": [], "kept": []}
errors, seen = [], set()
# (los enlaces simbólicos que trae el código: no se copian, pero si vienen no se pueden dar por «no vienen»: al
# sobrescribir se quitaban los de node_modules/.bin. packed_links: los del paquete, antes de saber su carpeta base)
links, packed_links = set(), []
# (los iguales, uno a uno: solo para contar cuantos le importan a git)
same_files = []


def stop(_sig, _frame):
    raise SystemExit(130)


signal.signal(signal.SIGTERM, stop)
signal.signal(signal.SIGHUP, stop)


def fail(text):
    print(text)
    raise SystemExit(1)


def safe_path(root, name):
    """La ruta de un miembro del paquete dentro de root, o None si se saldria o no es valida."""
    name = name.replace(chr(92), "/")
    parts = [p for p in name.split("/") if p not in ("", ".")]
    if name.startswith("/") or not parts or ".." in parts or any(chr(0) in p or ":" in p[:2] for p in parts):
        return None
    return os.path.join(root, *parts)


def write_member(path, data, executable):
    os.makedirs(os.path.dirname(path), mode=0o755, exist_ok=True)
    with open(path, "wb") as out:
        shutil.copyfileobj(data, out, 1024 * 1024)
    os.chmod(path, 0o755 if executable else 0o644)


# Un .zip no se saca entero a una carpeta temporal: su indice ya dice el tamaño y la huella (CRC32) de cada
# fichero. Lo que ya esta igual en el proyecto se reconoce sin descomprimirlo, y solo lo nuevo y lo modificado se saca,
# directamente a su sitio. (Con un zip de 1,3 GB, de unos 30 s a unos pocos.) Un .tar.gz no tiene indice: se saca
def zip_tree(z):
    """Lo que trae el zip: {ruta: su miembro (un fichero) o None (una carpeta)}. Lo que no se puede sacar (fuera de
    la carpeta, enlaces, dispositivos) cuenta como saltado; lo de SKIP (.git, __MACOSX...), ni eso, como al copiar
    de una carpeta."""
    tree = {}
    for m in z.infolist():
        if m.flag_bits & 1:
            fail("El .zip lleva contraseña: quitasela o descomprimelo y elige la carpeta")
        kind = stat.S_IFMT(m.external_attr >> 16)
        out = safe_path("/", m.filename)
        if out is None or kind not in (0, stat.S_IFREG, stat.S_IFDIR):
            counts["skipped"] += 1
            if out is None or kind != stat.S_IFLNK:
                continue
        parts = out.strip("/").split("/")
        if any(p in SKIP for p in parts):
            continue
        for i in range(1, len(parts)):
            tree.setdefault("/".join(parts[:i]), None)
        if kind == stat.S_IFLNK:
            packed_links.append("/".join(parts))
            continue
        rel = "/".join(parts)
        if m.is_dir():
            counts["packed_dirs"] += 1
            tree.setdefault(rel, None)
        elif tree.get(rel, 0) is None:
            # (una ruta que es a la vez carpeta y fichero: la carpeta)
            counts["skipped"] += 1
        else:
            counts["packed"] += 1
            counts["packed_bytes"] += m.file_size
            tree[rel] = m
    return tree


def zip_children(tree):
    kids = {}
    for rel in tree:
        parent, _s, name = rel.rpartition("/")
        kids.setdefault(parent, []).append(name)
    return kids


def zip_inner(tree, kids):
    """Como inner_root: si todo va dentro de una sola carpeta (public_html), lo de dentro."""
    prefix = ""
    while True:
        found = kids.get(prefix, [])
        if len(found) != 1:
            return prefix
        rel = (prefix + "/" if prefix else "") + found[0]
        if tree.get(rel, 0) is not None or os.path.lexists(os.path.join(target, found[0])):
            return prefix
        print("Se usa lo que hay dentro de %s/" % found[0])
        prefix = rel


def file_crc(path):
    crc = 0
    with open(path, "rb") as f:
        while True:
            block = f.read(1024 * 1024)
            if not block:
                return crc
            crc = zlib.crc32(block, crc)


def sync_zip(z, tree, kids, src, dst, rel):
    """Como sync, desde el indice del zip."""
    for name in sorted(kids.get(src, [])):
        path = (src + "/" if src else "") + name
        sub = os.path.join(rel, name)
        out = os.path.join(dst, name)
        seen.add(sub)
        try:
            m = tree[path]
            if m is None:
                if os.path.lexists(out) and not is_real_dir(out):
                    save_old(out, sub)
                if not simulate and not os.path.lexists(out):
                    os.mkdir(out, 0o755)
                sync_zip(z, tree, kids, path, out, sub)
            else:
                copy_member(z, m, out, sub)
            tick()
        except (OSError, zipfile.BadZipFile, EOFError) as exc:
            errors.append("%s: %s" % (sub, getattr(exc, "strerror", None) or exc))


def copy_member(z, m, out, sub):
    """Como copy_file: igual (mismo tamaño y misma huella que en el zip), nuevo o modificado; solo lo que cambia se
    saca, a su sitio."""
    exists = os.path.lexists(out)
    if exists and not os.path.islink(out) and os.path.isfile(out) \
            and os.path.getsize(out) == m.file_size and file_crc(out) == m.CRC:
        counts["same"] += 1
        same_files.append(sub)
        return
    counts["copied"] += 1
    note("changed" if exists else "new", sub)
    if simulate:
        return
    fd, part = tempfile.mkstemp(prefix=".lvm-parte-", dir=os.path.dirname(out))
    try:
        with os.fdopen(fd, "wb") as dest, z.open(m) as data:
            shutil.copyfileobj(data, dest, 1024 * 1024)
        os.chmod(part, 0o755 if (m.external_attr >> 16) & 0o111 else 0o644)
        if exists:
            save_old(out, sub)
        os.replace(part, out)
    except BaseException:
        if os.path.exists(part):
            os.unlink(part)
        raise


def extract_tar(path, root):
    # (como el .zip, sin pasar del espacio libre: aqui no se sabe el total antes de leerlo entero
    # (.tar.gz), asi que se suma lo de cada fichero antes de escribirlo y se para al pasarse)
    free = shutil.disk_usage(root).free
    need = 0
    with tarfile.open(path, "r:*") as t:
        for m in t:
            if m.isreg():
                need += m.size
                if need > free:
                    fail("No cabe: hacen falta mas de %d MB para abrirlo y hay %d MB libres" % (need >> 20, free >> 20))
            out = safe_path(root, m.name)
            if out is None or not (m.isreg() or m.isdir()):
                counts["skipped"] += 1
                if out is not None and m.issym():
                    packed_links.append(out)
                    os.makedirs(os.path.dirname(out), mode=0o755, exist_ok=True)
            elif m.isdir():
                counts["packed_dirs"] += 1
                os.makedirs(out, mode=0o755, exist_ok=True)
            else:
                counts["packed"] += 1
                counts["packed_bytes"] += m.size
                write_member(out, t.extractfile(m), m.mode & 0o111)


def entries(path):
    return [e for e in os.scandir(path) if e.name not in SKIP]


def inner_root(root):
    """Si todo va dentro de una sola carpeta (public_html), lo de dentro. wp-content solo no: si en el
    proyecto hay una con ese nombre, va en su sitio."""
    while True:
        found = entries(root)
        if len(found) != 1 or not found[0].is_dir(follow_symlinks=False) \
                or os.path.lexists(os.path.join(target, found[0].name)):
            return root
        print("Se usa lo que hay dentro de %s/" % found[0].name)
        root = found[0].path


def save_old(path, rel):
    """Mueve lo que hay en path a las copias (si no se puede copiar, el error lo recoge quien llama).
    Sin carpeta de copias (no se ha pedido --copia), se borra."""
    counts["old"] += 1
    if simulate:
        return
    if not backup:
        if os.path.isdir(path) and not os.path.islink(path):
            shutil.rmtree(path)
        else:
            os.unlink(path)
        return
    dest = os.path.join(backup, rel)
    os.makedirs(os.path.dirname(dest), mode=0o700, exist_ok=True)
    try:
        os.rename(path, dest)
    except OSError:
        if os.path.isdir(path) and not os.path.islink(path):
            shutil.copytree(path, dest, symlinks=True)
            shutil.rmtree(path)
        else:
            shutil.copy2(path, dest, follow_symlinks=False)
            os.unlink(path)


def note(group, rel, count=1, path=None):
    counts[group] += count
    if group in lists:
        lists[group].append((rel, count, path is not None and is_real_dir(path), files_list(path, rel)))


def files_list(path, rel):
    """Los ficheros (rutas del proyecto) de una carpeta que ya no esta o no viene, para la lista entera."""
    if path is None or not is_real_dir(path):
        return [rel]
    found = []
    for r, dirs, files in os.walk(path):
        dirs.sort()
        for f in sorted(files):
            found.append(os.path.join(rel, os.path.relpath(os.path.join(r, f), path)))
    return found


def files_in(path):
    """Los ficheros de lo que se quita (una carpeta: los de dentro; un fichero o un enlace: 1)."""
    if not is_real_dir(path):
        return 1
    return sum(len(files) for _r, _d, files in os.walk(path)) or 0


def tick():
    done = counts["copied"] + counts["same"] + counts["removed"]
    if done and done % 5000 == 0:
        print("  %d ficheros revisados..." % done)


def is_real_dir(path):
    return os.path.isdir(path) and not os.path.islink(path)


def source_files(root):
    """Las rutas (relativas) de los ficheros que trae una carpeta de codigo, sin lo de SKIP (.git, __MACOSX...)."""
    out = []
    for cur, ds, fs in os.walk(root):
        ds[:] = [d for d in ds if d not in SKIP]
        rel = os.path.relpath(cur, root)
        for f in fs:
            if f not in SKIP:
                out.append(f if rel == "." else rel.replace(os.sep, "/") + "/" + f)
    return out


def sync(src, dst, rel):
    for e in sorted(entries(src), key=lambda x: x.name):
        sub = os.path.join(rel, e.name)
        out = os.path.join(dst, e.name)
        seen.add(sub)
        try:
            if e.is_symlink():
                counts["skipped"] += 1
                seen.discard(sub)
                links.add(sub)
            elif e.is_dir(follow_symlinks=False):
                # (un enlace en el proyecto no se sigue: escribiria fuera de la carpeta)
                if os.path.lexists(out) and not is_real_dir(out):
                    save_old(out, sub)
                if not simulate and not os.path.lexists(out):
                    os.mkdir(out, 0o755)
                sync(e.path, out, sub)
            elif e.is_file(follow_symlinks=False):
                copy_file(e, out, sub)
            else:
                counts["skipped"] += 1
                seen.discard(sub)
            tick()
        except OSError as exc:
            errors.append("%s: %s" % (sub, exc.strerror or exc))


def copy_file(e, out, sub):
    exists = os.path.lexists(out)
    if exists and not os.path.islink(out) and os.path.isfile(out) \
            and os.path.getsize(out) == e.stat().st_size and filecmp.cmp(e.path, out, shallow=False):
        counts["same"] += 1
        same_files.append(sub)
        return
    counts["copied"] += 1
    note("changed" if exists else "new", sub)
    if simulate:
        return
    # (primero la copia nueva y luego se aparta la de antes: si no cabe, el proyecto sigue como estaba)
    fd, part = tempfile.mkstemp(prefix=".lvm-parte-", dir=os.path.dirname(out))
    try:
        with os.fdopen(fd, "wb") as dest, open(e.path, "rb") as data:
            shutil.copyfileobj(data, dest, 1024 * 1024)
        os.chmod(part, (e.stat().st_mode & 0o755) | 0o644)
        if exists:
            save_old(out, sub)
        os.replace(part, out)
    except BaseException:
        if os.path.exists(part):
            os.unlink(part)
        raise


def remove_rest(dst, rel):
    for e in sorted(os.scandir(dst), key=lambda x: x.name):
        sub = os.path.join(rel, e.name)
        if e.name == ".git" or sub in links:
            continue
        try:
            if sub not in seen:
                has_git = is_real_dir(e.path) and any(".git" in dirs for _r, dirs, _f in os.walk(e.path))
                if has_git:
                    remove_rest(e.path, sub)
                else:
                    counts["removed"] += 1
                    n = files_in(e.path)
                    note("gone", sub, n, e.path)
                    save_old(e.path, sub)
            elif is_real_dir(e.path):
                remove_rest(e.path, sub)
            tick()
        except OSError as exc:
            errors.append("%s: %s" % (sub, exc.strerror or exc))


def count_rest(dst, rel):
    """Al fusionar: lo que hay en la carpeta y no viene en el codigo (se deja como esta)."""
    try:
        found = sorted(os.scandir(dst), key=lambda x: x.name)
    except OSError:
        return
    for e in found:
        sub = os.path.join(rel, e.name)
        if e.name in SKIP or e.name.startswith(".lvm-parte-") or sub in links:
            continue
        if sub not in seen:
            note("kept", sub, files_in(e.path), e.path)
        elif is_real_dir(e.path):
            count_rest(e.path, sub)


def size_text(n):
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1024 or unit == "GB":
            return ("%d %s" % (n, unit)) if unit == "B" else ("%.1f %s" % (n, unit)).replace(".", ",")
        n /= 1024.0


def linked(text, path):
    """El numero (o el texto) con la ruta de su lista detras, para la ventana; en la terminal, tal cual."""
    return text + (LINK_OPEN + path + LINK_CLOSE if LINKS and path else "")


def write_list(what, title, parts):
    """<informe>-<what>.txt con los ficheros de parts ([(nombre o None, ficheros)]: con nombre, cada parte con su
    titulo); su ruta, o None en simulacion, sin informe o si no hay ninguno."""
    total = sum(len(fs) for _n, fs in parts)
    if not report or simulate or not total:
        return None
    path = "%s-%s.txt" % (report, what)
    try:
        os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
        with open(path, "w", encoding="utf-8", errors="replace") as f:
            f.write("%s: %s\nProyecto: %s\n" % (title, plural(total), target))
            for name, files in parts:
                f.write("\n" if name is None else "\n%s: %s\n" % (name, plural(len(files))))
                for rel in files:
                    f.write(rel + "\n")
        return path
    except OSError as exc:
        print("    No se ha podido guardar la lista en %s: %s" % (path, exc))
        return None


# Lo que es cada fichero para git: (clave, columna del recuadro, su titulo, final del nombre de su lista)
SIDES = (("git", "En git", "Guardados en git", "-git"), ("sin", "Sin añadir", "Sin añadir a git", "-sin-anadir"),
         ("fuera", "Ignorados", "Ignorados por git", "-ignorados"))


def make_lists(what, title, files, git):
    """Las listas enteras de un apartado: una por lo que son para git o, sin git, una con todos. {clave: ruta}"""
    if git is None:
        return {"todo": write_list(what, title, [(None, files)])}
    return {key: write_list(what + end, "%s (%s)" % (title, name.lower()), [(None, git[key])])
            for key, _col, name, end in SIDES}


def list_path(made, key):
    return (made or {}).get(key)


def all_lists(git, groups):
    """Las listas enteras de cada numero del recuadro, antes de escribirlo (cada numero lleva la suya)."""
    sim = simulate
    titles = {"new": ("nuevos", "Nuevos: " + ("se copiarían" if sim else "se copian")),
              "changed": ("modificados", "Modificados: " + ("se sustituirían" if sim else "se sustituyen")),
              "only": ("no-vienen-se-quitan", ("Se quitarían" if sim else "Se quitan") + " (sobrescribir)")
              if mode == "sobrescribir" else ("no-vienen-se-dejan", "Se dejan como están (fusionar)")}
    return {k: make_lists(what, title, groups[k], git[k] if git is not None else None)
            for k, (what, title) in titles.items()}


def explain(title, side, items, why):
    """Un grupo: cuantos son, sus listas, los primeros (los que comparten carpeta, juntos) y, en frases, que significa
    y que hacer. items: [(marca, nombre de su lista, sus ficheros, la ruta de su lista)]. Sin ninguno, nada."""
    total = sum(len(fs) for _m, _s, fs, _p in items)
    if not total:
        return
    print()
    print("  %s · %s%s" % (title, plural(total), "".join("   " + linked(slug, p) for _m, slug, _f, p in items if LINKS and p)))
    for line in why:
        print("    " + line)
    for mark, _slug, files, _p in items:
        lines, rest = group_entries(files, LIST_FIRST)
        for line in lines:
            print("      %s %s" % (mark, line))
        if rest:
            print("      ... y %s más" % plural(rest))
    # (en la terminal, la ruta de cada lista en su linea)
    if not LINKS:
        for _m, _s, files, p in items:
            if p:
                print("    La lista entera (%s): %s" % (num(len(files)), p))


def show_report(git, groups, made):
    """Debajo del recuadro, lo mismo explicado para quien empieza: los sitios donde puede estar un fichero y, de lo que
    cambia y de lo que solo esta en la carpeta, que es cada grupo para git y que hay que hacer con el."""
    sim, over = simulate, mode == "sobrescribir"
    sides = SIDES if git is not None else (("todo", "", "Todos", ""),)

    def pick(group, key):
        return git[group][key] if git is not None else groups[group]
    print()
    print("CÓMO LEERLO")
    print("  Un mismo fichero puede estar en tres sitios, y no tienen por qué coincidir:")
    print("    Servidor      la web que ven los clientes (aquí, la copia que has elegido)")
    print("    Tu ordenador  la carpeta del proyecto, donde trabajas")
    if git is not None:
        print("    Git (GitHub)  el código que comparte el equipo")
        print("  Copiar el servidor cambia tu ordenador. A GitHub no llega nada hasta que")
        print("  tú hagas commit y push.")
    else:
        print("  Copiar el servidor solo cambia tu ordenador.")

    changed = len(groups["new"]) + len(groups["changed"])
    print()
    print("%s EN TU ORDENADOR: %s" % ("CAMBIARÍAN" if sim else "HAN CAMBIADO", plural(changed)))
    if changed:
        print("  (+ no lo tenías y se copia; ~ lo tenías distinto y se sustituye)")
    else:
        print("  Ninguno: lo que viene del servidor es igual que lo que tenías")
    why = {"git": ["Qué significa: el equipo comparte estos ficheros, y los del servidor no son",
                   "iguales que los que tenías. Git te los puede marcar como «modificados».",
                   "Qué hago: mira qué ha cambiado antes de hacer commit. Puede que alguien",
                   "los tocara en el servidor, o que el servidor tenga una versión más vieja."],
           "sin": ["Qué significa: están en el servidor, pero nadie los ha guardado en git:",
                   "tus compañeros no los tienen. Git te los marca como «sin seguimiento».",
                   "Qué hago: si son parte de la web, añádelos (git add y commit). Si no,",
                   "apúntalos en el .gitignore para que git deje de avisar."],
           "fuera": ["Qué significa: el .gitignore, la lista de «no guardar» del proyecto, los deja",
                     "fuera a propósito: cachés, imágenes subidas, node_modules, vendor...",
                     "Qué hago: nada. Es normal que no estén en GitHub."],
           "todo": []}
    for key, _col, title, _end in sides:
        items = [(m, "%s-%s" % (slug, {"fuera": "ignorados", "sin": "sin-anadir", "todo": "todos"}.get(key, key)),
                  pick(g, key), list_path(made[g], key)) for m, slug, g in (("+", "nuevos", "new"), ("~", "modificados", "changed"))]
        more = []
        if key == "git":
            both = len(set(items[0][2] + items[1][2]) & git_before[5])
            if both:
                more = ["Ojo: %s también en el .gitignore, pero ya se %s en git de antes." % (
                        "1 está" if both == 1 else num(both) + " están", "guardaba" if both == 1 else "guardaban"),
                        "El .gitignore solo sirve para lo que git aún no guarda."]
        explain(title, key, items, why[key] + more)

    only = groups["only"]
    print()
    print("SOLO EN TU ORDENADOR (no vienen del servidor): %s" % plural(len(only)))
    if not only:
        print("  Todo lo que tienes en la carpeta viene también del servidor")
        return
    if over:
        print("  Has elegido «Sobrescribir»: %s de tu ordenador." % ("se quitarían" if sim else "se han quitado"))
        saved = "Están en la copia que se ha guardado antes." if backup and not sim else "No se ha pedido copia: no se pueden recuperar."
        why = {"git": ["Qué significa: el equipo los comparte en GitHub, pero en el servidor no están.",
                       "OJO: si ahora haces commit y push, SE BORRARÁN TAMBIÉN DE GITHUB, y al hacer",
                       "git pull se les quitarán a tus compañeros.",
                       "Qué hago: si no querías borrarlos, recupéralos antes del commit con",
                       "git restore <fichero>"],
               "sin": ["Qué significa: no estaban ni en GitHub ni en el servidor, solo en tu ordenador.",
                       "Qué hago: si era trabajo tuyo, míralo bien. " + ("" if sim else saved)],
               "fuera": ["Qué significa: son de los que git deja fuera a propósito (.gitignore).",
                         "Qué hago: normalmente, nada. Lo de node_modules se vuelve a crear con",
                         "«npm install», y lo de vendor, con «composer install»."],
               "todo": []}
        slug, mark = "se_quitan", "-"
    else:
        print("  Has elegido «Fusionar»: no se tocan, se quedan como estaban.")
        why = {"git": ["Qué significa: el equipo los comparte en GitHub, pero en el servidor no están.",
                       "Puede ser algo nuevo sin subir todavía, o algo que allí no hace falta.",
                       "Qué hago: nada para seguir trabajando."],
               "sin": ["Qué significa: no están ni en GitHub ni en el servidor, solo en tu ordenador.",
                       "Qué hago: si es trabajo tuyo, guárdalo (git add y commit) para no perderlo."],
               "fuera": ["Qué significa: son de los que git deja fuera a propósito (.gitignore), como",
                         "cachés o node_modules, y el servidor no los tiene.",
                         "Qué hago: nada."],
               "todo": []}
        slug, mark = "se_quedan", "·"
    for key, _col, title, _end in sides:
        name = "%s-%s" % (slug, {"fuera": "ignorados", "sin": "sin-anadir", "todo": "todos"}.get(key, key))
        explain(title, key, [(mark, name, pick("only", key), list_path(made["only"], key))], [x for x in why[key] if x])


def git_run(args, data=None):
    """Una orden de git en el proyecto, que solo lee; su salida (separada por NUL) o None si no ha podido."""
    cmd = ["git", "-C", target, "-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-c", "safe.directory=*"] + args
    try:
        res = subprocess.run(cmd, input=data, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=300, check=False)
    except (OSError, subprocess.SubprocessError):
        return None
    # (check-ignore: 0, alguna ignorada; 1, ninguna. Las demas: 0)
    if res.returncode not in ((0, 1) if args[0] == "check-ignore" else (0,)):
        return None
    return set(res.stdout.decode("utf-8", "surrogateescape").split("\0")) - {""}


# (1.60.20) Lo de git, mirado ANTES de copiar nada: con las reglas del .gitignore del proyecto tal como estaban. Si el
# codigo de produccion trae su propio .gitignore (u otro en una carpeta), al copiarlo cambiaba las reglas, y despues
# lo de wp-content/cache/* contaba como «en git» aunque el .gitignore del repositorio lo deja fuera.
# (lo que hay en el repositorio, lo ignorado que hay en la carpeta, sus carpetas ignoradas, lo que se ha preguntado y
# lo que de eso esta ignorado); None si no se ha podido mirar
git_before = None


def git_snapshot(news):
    """Antes de copiar: lo que hay en el repositorio y lo ignorado que hay en la carpeta (con las carpetas ignoradas
    enteras), de una sola vez (belloterra, 53.000 ficheros: 0,1 s; ruta a ruta con check-ignore, 27 s); y, de lo
    que trae el codigo (news) y aun no esta en la carpeta, con check-ignore, que mira las reglas aunque no esten."""
    global git_before
    if not os.path.exists(os.path.join(target, ".git")):
        return
    tracked = git_run(["ls-files", "-z"])
    marked = git_run(["ls-files", "-z", "--others", "--ignored", "--exclude-standard", "--directory"])
    if tracked is None or marked is None:
        return
    dirs = [m for m in marked if m.endswith("/")]
    # (--directory da tambien las carpetas que solo tienen ignorados sin estar ellas en el .gitignore: lo nuevo que
    # llegue a una de esas no tiene por que estarlo)
    if dirs:
        real = git_run(["check-ignore", "--stdin", "-z"], "\0".join(dirs).encode("utf-8", "surrogateescape"))
        if real is None:
            return
        dirs = [d for d in dirs if d in real]
    dirs = tuple(dirs)
    ask = [p for p in news if p not in tracked and p not in marked and not p.startswith(dirs)
           and not os.path.lexists(os.path.join(target, p))]
    more = set()
    if ask:
        more = git_run(["check-ignore", "--stdin", "-z"], "\0".join(ask).encode("utf-8", "surrogateescape"))
        if more is None:
            return
    # (y lo que esta en el repositorio aunque lo nombre el .gitignore: se guardo antes de ponerlo alli)
    both = git_run(["ls-files", "-z", "--cached", "--ignored", "--exclude-standard"]) or set()
    git_before = (tracked, marked, dirs, set(ask), more, both)


def git_ignored(paths):
    """De esas rutas del proyecto, las que git no tiene en cuenta (su .gitignore: caches, node_modules, vendor...),
    con lo que se miro antes de copiar (git_snapshot). Las que ya estan en el repositorio cuentan aunque casen con el
    .gitignore.
    None si el proyecto no es un repositorio de git o git no respondio: entonces no se separa."""
    if not paths:
        return set()
    if git_before is None:
        return None
    tracked, marked, dirs, _asked, more, _both = git_before
    ignored = set()
    for p in paths:
        if p not in tracked and (p in marked or p.startswith(dirs) or p in more):
            ignored.add(p)
    return ignored


def group_files(group):
    return [f for _rel, _n, _folder, files in lists[group] for f in files]


def git_counts():
    """(lo de cada cuenta del recuadro, separado: {cuenta: {git, sin, fuera: sus ficheros}} (en el repositorio, sin
    añadir a git e ignorados por el .gitignore), lo mismo sin separar). Lo primero, None si no se puede saber."""
    only = "gone" if mode == "sobrescribir" else "kept"
    groups = {"new": group_files("new"), "changed": group_files("changed"), "only": group_files(only)}
    if not os.path.exists(os.path.join(target, ".git")):
        return None, groups
    ignored = git_ignored(sorted({f for fs in groups.values() for f in fs}))
    if git_before is None or ignored is None:
        return None, groups
    tracked = git_before[0]
    return {k: {"git": [f for f in fs if f in tracked], "sin": [f for f in fs if f not in tracked and f not in ignored],
                "fuera": [f for f in fs if f in ignored]} for k, fs in groups.items()}, groups


def summary(git=None, made=None):
    """El recuadro con las cuentas, para el registro de la tarea (que va en letra de ancho fijo). Dos partes que no
    se mezclan: lo que viene en el codigo (y que se hace con ello) y lo que solo esta en la carpeta del proyecto
    (no viene: al fusionar se deja; al sobrescribir se quita). Con git, cuatro columnas: todo, lo que esta guardado en
    git, lo que aun no se le ha añadido y lo que deja fuera su .gitignore."""
    sim = simulate
    only = counts["gone"] if mode == "sobrescribir" else counts["kept"]
    g = {k: [len(v[side[0]]) for side in SIDES] for k, v in git.items()} if git is not None else None
    gcol = (lambda k: g[k]) if g is not None else (lambda k: None)
    made = made or {}
    # (cada fila, con las listas de sus numeros. Los titulos de cada parte, sin numeros (los de SOLO EN TU CARPETA
    # serian los mismos que los de su fila); los iguales, fuera: no se tocan)
    rows = [("VIENEN EN EL CÓDIGO", None, None, None),
            ("  Nuevos: " + ("se copiarían" if sim else "se copian"), counts["new"], gcol("new"), made.get("new")),
            ("  Modificados: " + ("se sustituirían" if sim else "se sustituyen"), counts["changed"], gcol("changed"),
             made.get("changed")),
            None,
            ("SOLO EN TU CARPETA (no vienen)", None, None, None),
            ((("  Se quitarían" if sim else "  Se quitan") + " (sobrescribir)") if mode == "sobrescribir"
             else "  Se dejan como están (fusionar)", only, gcol("only"), made.get("only"))]
    heads = ["Todo"] + ([side[1] for side in SIDES] if g is not None else [])

    def values(r):
        if r[1] is None:
            return [""] * len(heads)
        return [num(r[1])] + ([num(n) for n in r[2]] if g is not None else [])

    def links(r):
        return [list_path(r[3], k) for k in ("todo", "git", "sin", "fuera")[:len(heads)]]
    widths = [max(len(h), max(len(values(r)[i]) for r in rows if r)) for i, h in enumerate(heads)]
    title = "Código de producción" + (" (simulación)" if sim else "")
    label_w = max(len(r[0]) for r in rows if r)

    def cells(vs, ps=None):
        # (la ruta de cada lista, detras de su numero ya alineado: en la ventana no se ve y no descuadra)
        return "   ".join(linked(v.rjust(w), p) for v, w, p in zip(vs, widths, ps or [None] * len(vs)))
    width = max(len(title) + 2 + len(cells(heads)), label_w + 2 + len(cells(heads)))
    line = "\u2500" * (width + 2)
    print("\u250c" + line + "\u2510")
    head = cells(heads)
    print("\u2502 " + title + " " * (width - len(title) - len(head)) + head + " \u2502")
    print("\u251c" + line + "\u2524")
    for r in rows:
        if r is None:
            print("\u251c" + line + "\u2524")
            continue
        c = cells(values(r))
        print("\u2502 " + r[0] + " " * (width - len(r[0]) - len(c)) + cells(values(r), links(r)) + " \u2502")
    print("\u2514" + line + "\u2518")
    if g is not None:
        print("En git: guardados en git, los comparte el equipo. Sin añadir: git aún no los guarda.")
        print("Ignorados: el .gitignore los deja fuera a propósito (cachés, node_modules, vendor...)")
    else:
        print("El proyecto no es un repositorio de git: no se separa lo que está guardado en git")


def main():
    real_target = os.path.realpath(target)
    work = None
    if not os.path.isdir(source) and zipfile.is_zipfile(source):
        print("Abriendo %s..." % os.path.basename(source))
        try:
            with zipfile.ZipFile(source) as z:
                tree = zip_tree(z)
                kids = zip_children(tree)
                print("Abierto: %s y %s carpetas (%s sin comprimir)"
                      % (plural(counts["packed"]), num(counts["packed_dirs"]), size_text(counts["packed_bytes"])))
                prefix = zip_inner(tree, kids)
                if not kids.get(prefix):
                    fail("No trae ningun fichero: no se ha tocado nada")
                links.update(x[len(prefix) + 1:] if prefix else x for x in packed_links
                             if not prefix or x.startswith(prefix + "/"))
                # (lo de git, antes de copiar: con el .gitignore del proyecto, no con el que traiga el codigo)
                git_snapshot([rel[len(prefix) + 1:] if prefix else rel for rel, m in tree.items()
                              if m is not None and (not prefix or rel.startswith(prefix + "/"))])
                print("Comparando con %s..." % target)
                sync_zip(z, tree, kids, prefix, target, "")
        except (OSError, zipfile.BadZipFile, EOFError) as exc:
            fail("No se ha podido abrir %s: %s" % (os.path.basename(source), exc))
        if mode == "sobrescribir":
            remove_rest(target, "")
        else:
            count_rest(target, "")
        finish()
        return
    if os.path.isdir(source):
        root = os.path.realpath(source)
        if root == real_target or (root + os.sep).startswith(real_target + os.sep) \
                or (real_target + os.sep).startswith(root + os.sep):
            fail("La carpeta elegida y la del proyecto se solapan: elige otra")
    else:
        os.makedirs(tmp_base, mode=0o700, exist_ok=True)
        work = tempfile.mkdtemp(prefix="actualizar-", dir=tmp_base)
        root = work
    try:
        if work:
            print("Abriendo %s..." % os.path.basename(source))
            try:
                if zipfile.is_zipfile(source):
                    extract_zip(source, work)
                elif tarfile.is_tarfile(source):
                    extract_tar(source, work)
                else:
                    fail("%s no es un .zip, un .tar.gz ni una carpeta" % os.path.basename(source))
            except (OSError, zipfile.BadZipFile, tarfile.TarError, EOFError) as exc:
                fail("No se ha podido abrir %s: %s" % (os.path.basename(source), exc))
            print("Abierto: %s y %s carpetas (%s sin comprimir)"
                  % (plural(counts["packed"]), num(counts["packed_dirs"]), size_text(counts["packed_bytes"])))
        else:
            print("Se copia de la carpeta %s" % source)
        root = inner_root(root)
        links.update(os.path.relpath(x, root) for x in packed_links if x.startswith(root + os.sep))
        if not any(True for _ in entries(root)):
            fail("No trae ningun fichero: no se ha tocado nada")
        # (lo de git, antes de copiar: con el .gitignore del proyecto, no con el que traiga el codigo)
        git_snapshot(source_files(root))
        print("Comparando con %s..." % target)
        sync(root, target, "")
        if mode == "sobrescribir":
            remove_rest(target, "")
        else:
            count_rest(target, "")
    finally:
        if work:
            shutil.rmtree(work, ignore_errors=True)
    finish()


def finish():
    """Despues de copiar: el recuadro, lo de cada apartado y lo que no se ha podido hacer."""
    if simulate:
        print("[simulacion] no se cambia nada: esto es lo que se haría")
    # (primero el recuadro y, debajo, lo de cada apartado, con sus primeros y sus listas)
    git, groups = git_counts()
    made = all_lists(git, groups)
    print()
    summary(git, made)
    show_report(git, groups, made)
    print()
    if counts["skipped"]:
        print("No copiados: %d. Son accesos directos a otros ficheros (enlaces), que no se copian, o rutas que no valen."
              % counts["skipped"])
        print("Los accesos directos que ya tenías y vienen también en el código se quedan como estaban.")
    if backup and os.path.isdir(backup):
        print("Lo que se ha sustituido o quitado esta en %s" % backup)
    elif not backup and counts["old"]:
        print("Sin copia: lo sustituido o quitado (%d) no se podra recuperar (con --copia se guarda antes)"
              % counts["old"])
    if errors:
        print("No se han podido copiar o quitar %d:" % len(errors))
        for line in errors[:15]:
            print("  " + line)
        raise SystemExit(1)


main()
'

# La BBDD que usa ahora un proyecto, de su configuracion: hay que leerla antes de copiar encima la de produccion
function project_config_db() {
    local db=""
    if is_prestashop "$1"; then
        db=$(ps_config "$1" | cut -d'|' -f1)
    elif is_wordpress "$1"; then
        db=$(wp_config_read "$HTDOCS_DIR/$1/wp-config.php" | head -1)
    fi
    [[ "$db" =~ ^[A-Za-z0-9_-]+$ ]] && echo "$db"
}

# ¿Ha quedado su configuracion con la BBDD y la direccion locales? (al volver a cargarlo, un aviso no
# para la carga: sin esto, se diria que esta actualizado con el wp-config.php de produccion)
function project_config_local() {
    local folder=$1 db=$2 file=$HTDOCS_DIR/$1/wp-config.php now
    [ -n "$db" ] || { echo "Aviso: no se sabe qué BBDD usa $folder: revisa su configuración"; return 1; }
    if is_prestashop "$folder"; then
        now=$(ps_config "$folder" | cut -d'|' -f1)
        [ "$now" == "$db" ] && return 0
        echo "Aviso: la configuración de $folder usa la BBDD ${now:-(ninguna)} y tendría que usar $db"
        return 1
    fi
    is_wordpress "$folder" || return 0
    now=$(wp_config_read "$file" | head -1)
    if [ "$now" != "$db" ]; then
        echo "Aviso: el wp-config.php de $folder usa la BBDD ${now:-(ninguna)} y tendría que usar $db"
        return 1
    fi
    wp_config_has_url "$file" "$(wp_local_url "$folder")" && return 0
    echo "Aviso: el wp-config.php de $folder no lleva WP_SITEURL y WP_HOME con su dirección local"
    return 1
}

# actualizar-proyecto <carpeta> [--codigo <zip, tar.gz o carpeta>] [--modo fusionar|sobrescribir] [--pull]
#                     [--bd <fichero>] [--base <base>] [--crear-base] [--copia] [--como-root]
# El proyecto con lo de produccion, en este orden: git pull (si se pide), el codigo, la BBDD (con la carga
# de importar-bd, con el usuario de la base; con --como-root, como root: solo volcados de confianza) y
# volver a cargarlo (su configuracion vuelve a la base y al dominio locales),
# comprobando que ha quedado asi. Si un paso falla, los siguientes no se hacen. --base sin --bd: la BBDD
# que usa (si no, la asociada a la carpeta o la de su configuracion antes de copiar). Con --copia, lo
# sustituido o quitado del codigo y la BBDD de antes se guardan en ~/nexum-backups; sin ella, no.
# --crear-base (para un proyecto que no tiene BBDD): si la de --base no existe, se crea (vacia, o con el
# volcado de --bd) y queda como la del proyecto; vale tambien sin codigo ni volcado
function project_update() {
    local folder=${1%/} source="" mode=fusionar pull=0 file="" db="" dir stamp copies="" full ssh_url="" known load_db
    local create=0
    local backup=() as_root=()
    shift
    while [ $# -gt 0 ]; do
        case $1 in
            --codigo) source=$2; shift ;;
            --modo) mode=$2; shift ;;
            --pull) pull=1 ;;
            --bd) file=$2; shift ;;
            --base) db=$2; shift ;;
            --crear-base) create=1 ;;
            --copia) backup=(--copia) ;;
            --como-root) as_root=(--como-root) ;;
            *) folder="" ;;
        esac
        shift
    done
    if [ -z "$folder" ] || { [ -z "$source" ] && [ -z "$file" ] && [ $create -eq 0 ]; } \
            || [[ "$mode" != fusionar && "$mode" != sobrescribir ]] || { [ $create -eq 1 ] && [ -z "$db" ]; }; then
        echo "Uso: nexum actualizar-proyecto <carpeta> [--codigo <zip, tar.gz o carpeta>] [--modo fusionar|sobrescribir] [--pull] [--bd <fichero>] [--base <base>] [--crear-base] [--copia] [--como-root]"
        return 1
    fi
    valid_project "$folder" || return 1
    dir=$HTDOCS_DIR/$folder
    if [ -L "$dir" ] || [ ! -d "$dir" ]; then
        echo "No existe la carpeta $dir"
        return 1
    fi
    [ -z "$source" ] || [ -r "$source" ] || { echo "No se puede leer $source"; return 1; }
    if [ -n "$file" ]; then
        [ -f "$file" ] && [ -r "$file" ] || { echo "No se puede leer el fichero $file"; return 1; }
    fi
    if [ -n "$file" ] || [ $create -eq 1 ]; then
        db_connect || return $?
    fi
    { [ -z "$file" ] && [ -z "$db" ]; } || db_valid_name "$db" || return 1
    # Con la BBDD de ahora: el codigo de produccion trae la configuracion de produccion
    load_db=${db:-$(saved_project_db "$folder")}
    [ -n "$load_db" ] || load_db=$(project_config_db "$folder")
    # La contraseña antes de cambiar nada: cancelarla deja el proyecto como estaba
    if [ "$DRY" -eq 0 ] && [ -n "$SUDO" ] && ! sudo -v; then
        echo "Cancelado: no se ha cambiado nada"
        return 1
    fi

    local steps=()
    [ -n "$source" ] && [ "$pull" -eq 1 ] && steps+=("Traer los cambios con git pull")
    [ -n "$source" ] && steps+=("Copiar el código de producción")
    [ -z "$file" ] && [ $create -eq 1 ] && steps+=("Crear la BBDD $db")
    [ -n "$file" ] && steps+=("Cargar la BBDD $db")
    steps+=("Volver a cargar el proyecto" "Comprobar su configuración")
    task_plan "Actualizando $folder" "${steps[@]}"
    if [ -n "$source" ] && [ "$pull" -eq 1 ]; then
        task_step
        echo "== git pull en $dir"
        if [ "$DRY" -eq 1 ]; then
            echo "  [simulacion] git pull en $dir"
        else
            full=$(repo_clones | awk -v f="$folder" '!n && $2 == f { print $1; n = 1 }')
            [ -n "$full" ] && ssh_url="git@github.com:$full.git"
            known=$(mktemp /tmp/lvm-conocidos.XXXXXX) || return 1
            printf '%s\n' "$GIT_KNOWN_HOSTS" > "$known"
            if ! repo_pull "$dir" "$ssh_url" "$known"; then
                rm -f "$known"
                echo "No se ha copiado el codigo de produccion ni se ha cargado la BBDD."
                return 1
            fi
            rm -f "$known"
        fi
    fi
    if [ -n "$source" ]; then
        task_step
        echo "== Codigo de produccion ($([ "$mode" == sobrescribir ] && echo "sobrescribiendo" || echo "fusionando") en $dir)"
        stamp=$(date +%Y%m%d-%H%M%S)
        if [ ${#backup[@]} -gt 0 ]; then
            copies=$COPIES_DIR/proyectos/$folder/antes-de-actualizar-$stamp
            copies_in "proyectos/$folder" > /dev/null || return 1
        fi
        if ! python3 -I -c "$GROUP_FILES_PY$PROJECT_CODE_PY" "$dir" "$source" "$mode" "$copies" "$LOG_DIR/temporal" "$DRY" \
                "$LISTS_DIR/$folder-$stamp"; then
            echo "No se ha cargado la BBDD: revisa lo anterior."
            return 1
        fi
        htdocs_close_world "$dir"
    fi
    if [ -z "$file" ] && [ $create -eq 1 ]; then
        task_step
        echo "== BBDD del proyecto"
        if db_exists "$db"; then
            echo "Ya hay una base de datos $db: no se crea, se asocia al proyecto"
        else
            echo "$folder no tenía BBDD: se crea $db, vacía"
            create_database "$db" || return 1
        fi
        import_project "$db" "$folder" || return 1
    fi
    if [ -n "$file" ]; then
        task_step
        echo "== BBDD de produccion"
        [ $create -eq 1 ] && ! db_exists "$db" && echo "$folder no tenía BBDD: se crea $db con el volcado"
        import_database "$file" "$db" --crear --proyecto "$folder" "${backup[@]}" "${as_root[@]}" || return 1
    fi
    task_step
    echo "== Volviendo a cargar $folder (su configuracion, a la base y al dominio locales)"
    load_project "$folder" "" "$load_db" || return 1
    task_step
    if [ "$DRY" -eq 0 ] && ! project_config_local "$folder" "$load_db"; then
        echo "El código y la BBDD están actualizados, pero la web puede no abrir en local: revisa lo anterior."
        return 1
    fi
    echo "Proyecto actualizado: $folder"
}

# ¿Direccion de un repositorio que se puede clonar? Solo https:// o ssh (git@servidor:ruta o
# ssh://git@servidor/ruta), con servidor y ruta sin caracteres raros ni un - al principio (git los
# tomaria como opciones). Nada de file://, ext:: ni rutas locales
function git_url_ok() {
    local host='[A-Za-z0-9][A-Za-z0-9.-]*' path='[A-Za-z0-9_~][A-Za-z0-9._~/-]*'
    [[ "$1" =~ ^https://$host(:[0-9]{1,5})?/$path$ ]] || [[ "$1" =~ ^git@$host:$path$ ]] \
        || [[ "$1" =~ ^ssh://git@$host(:[0-9]{1,5})?/$path$ ]]
}

# montar-proyecto <url de git> <carpeta> <version> <base> [volcado]: proyecto nuevo desde un
# repositorio (GitHub u otro). Lo clona en htdocs, lo carga en esa version de PHP, crea su BBDD y,
# si se indica, carga en ella el volcado (con importar-bd, con el usuario de la base). El clon va con tu
# usuario (sin sudo), sin submodulos ni ganchos y solo por https o ssh; sin preguntas: un
# repositorio privado por https falla (se usa la direccion SSH con tu clave)
# Clona un repositorio con tu usuario: repo_clone <direccion> <carpeta> <known_hosts de mas>. Sin
# terminal (git y ssh leen tu configuracion: no pueden usar el permiso de sudo recordado ni quedarse
# leyendola) y sin git-lfs (su .lfsconfig llevaria las descargas a otro servidor)
function repo_clone() {
    local url=$1 dest=$2 known=$3
    GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=/bin/false SSH_ASKPASS=/bin/false GIT_LFS_SKIP_SMUDGE=1 \
        GIT_SSH_COMMAND="ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o 'UserKnownHostsFile=~/.ssh/known_hosts $known'" \
        no_tty git -c protocol.allow=never -c protocol.https.allow=always -c protocol.ssh.allow=always \
            -c core.hooksPath=/dev/null -c credential.helper= \
            -c filter.lfs.process= -c filter.lfs.smudge= -c filter.lfs.required=false \
            clone --no-recurse-submodules -- "$url" "$dest"
}

# La direccion SSH de una https de GitHub, GitLab o Bitbucket (https://github.com/usuario/repo(.git) ->
# git@github.com:usuario/repo.git; en GitLab, tambien con subgrupos). Nada si es de otro servidor
function repo_ssh_url() {
    [[ "$1" =~ ^https://(github\.com|gitlab\.com|bitbucket\.org)/([A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)+)/?$ ]] || return 1
    local host=${BASH_REMATCH[1]} path=${BASH_REMATCH[2]}
    path=${path%.git}
    [[ "$path" == */* ]] && [[ "$path" != *..* ]] || return 1
    echo "git@$host:$path.git"
}

