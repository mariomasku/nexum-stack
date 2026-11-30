# github [estado]: G|conectado (1/0)|usuario|origen|cuenta|prefijos
# github cuenta <organizacion o cuenta> | prefijos "<p1> <p2>..."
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
        *) echo "Uso: nexum github [estado] | cuenta <nombre> | prefijos \"<p1> <p2>\""; return 1 ;;
    esac
}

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
    # (sin terminal, sin preguntar nada y solo con servidores conocidos, como repo_clone)
    if ! GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=/bin/false SSH_ASKPASS=/bin/false GIT_LFS_SKIP_SMUDGE=1 \
            GIT_SSH_COMMAND="ssh -o BatchMode=yes -o StrictHostKeyChecking=yes -o 'UserKnownHostsFile=~/.ssh/known_hosts $known'" \
            no_tty git -C "$dir" -c core.hooksPath=/dev/null -c credential.helper= -c protocol.allow=never \
            -c protocol.ssh.allow=always -c protocol.https.allow=always pull --no-rebase --no-edit "${from[@]}"; then
        [ -f "$dir/.git/MERGE_HEAD" ] && git -C "$dir" merge --abort 2> /dev/null
        echo "No se han podido traer los cambios: choca con lo que tienes sin subir o sin guardar en $dir, o no hay conexión."
        echo "No se ha tocado nada. Guarda o sube tus cambios (git status) y vuelve a probar."
        return 1
    fi
    repo_pull_summary "$dir" "$before"
}

# Lo que ha traido un git pull (de <commit de antes> a HEAD), para el registro de la tarea: la lista de los
# ficheros que ya no trae (borrados en GitHub, que alli ya no se ven) y un recuadro con las cuentas. Los
# nuevos y modificados se ven en GitHub: solo se cuentan. Con mas de 25 borrados, cuantos hay en cada
# carpeta y la lista entera en ~/.nexum/listas (no es una copia: es un registro). repo_pull_summary <carpeta> <commit de antes>
function repo_pull_summary() {
    local dir=$1 before=$2 after changes total gone n list
    after=$(git -C "$dir" rev-parse -q --verify HEAD 2> /dev/null)
    if [ -z "$before" ] || [ -z "$after" ]; then
        return 0
    fi
    if [ "$before" == "$after" ]; then
        echo "git pull: ya estaba al día, no ha traído ningún fichero"
        return 0
    fi
    changes=$(git -C "$dir" -c core.quotePath=false diff --no-renames --name-status "$before" "$after" 2> /dev/null)
    total=$(git -C "$dir" ls-files 2> /dev/null | wc -l)
    echo "git pull: de ${before:0:9} a ${after:0:9} ($(git -C "$dir" rev-list --count "$before..$after" 2> /dev/null) commits)"
    gone=$(awk -F'\t' 'substr($1, 1, 1) == "D" { print $2 }' <<< "$changes")
    n=$(grep -c . <<< "$gone")
    if [ "$n" -gt 0 ]; then
        echo
        echo "Ya no los trae (borrados en GitHub): $n $([ "$n" -eq 1 ] && echo fichero || echo ficheros)"
        if [ "$n" -le 25 ]; then
            sed 's/^/  - /' <<< "$gone"
        else
            echo "  Son muchos para verlos aquí: por carpetas, las que más tienen"
            awk '{ d = $0; sub(/\/[^\/]*$/, "", d); if (d == $0) d = "(la carpeta del proyecto)"; c[d]++ }
                END { for (d in c) printf "%d\t%s\n", c[d], d }' <<< "$gone" | sort -t$'\t' -k1,1nr -k2 | head -15 \
                | awk -F'\t' '{ printf "  - %s%s (%d %s)\n", $2, ($2 ~ /^\(/) ? "" : "/", $1, ($1 == 1) ? "fichero" : "ficheros" }'
            list="$LOG_DIR/listas/$(basename "$dir")-$(date +%Y%m%d-%H%M%S)-borrados-en-github.txt"
            if mkdir -p -m 700 "$LOG_DIR/listas" && { echo "Ya no los trae el git pull (borrados en GitHub, de ${before:0:9} a ${after:0:9}), en $dir"
                    echo; echo "$gone"; } > "$list"; then
                echo "  La lista entera: $list"
            fi
        fi
    fi
    echo
    summary_box "git pull" "Ficheros del repositorio (total)|$total" \
        "Nuevos|$(grep -c '^A' <<< "$changes")" "Modificados|$(grep -c '^[^AD]' <<< "$changes")" \
        "Sin tocar|$(( total - $(grep -c '^[^D]' <<< "$changes") ))" "Borrados en GitHub (ya no los trae)|$(grep -c '^D' <<< "$changes")"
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
#   python3 -c "$PROJECT_CODE_PY" <carpeta del proyecto> <origen> <fusionar|sobrescribir> <copias> <temporal> <simular 1/0>
#   [<informe>: con mas de LIST_INLINE que ya no estan o que no vienen, su lista entera va a <informe>-<que>.txt]
# Fusionar copia lo que trae y deja lo demas; sobrescribir ademas quita lo que no trae. .git no se toca
# nunca. Lo sustituido o quitado se mueve antes a <copias>, y lo que no cambia no se escribe. De un
# paquete no se saca nada fuera de la carpeta (rutas con .. o absolutas) ni enlaces ni dispositivos: el
# codigo de produccion es de fuera. Si todo va dentro de una carpeta (public_html), se usa lo de dentro.
PROJECT_CODE_PY='
import filecmp, os, shutil, signal, stat, subprocess, sys, tarfile, tempfile, zipfile

target, source, mode, backup, tmp_base, simulate = sys.argv[1:7]
report = sys.argv[7] if len(sys.argv) > 7 else ""
simulate = simulate == "1"
SKIP = {".git", "__MACOSX", ".DS_Store"}
sys.stdout.reconfigure(errors="replace", line_buffering=True)
# copied: nuevos + modificados (para el avance); removed: lo quitado (una carpeta cuenta 1) y gone, sus ficheros
counts = {"copied": 0, "new": 0, "changed": 0, "same": 0, "removed": 0, "gone": 0, "kept": 0, "skipped": 0,
          "old": 0, "packed": 0, "packed_dirs": 0, "packed_bytes": 0}
# (para el registro, las rutas de cada grupo, con sus ficheros. Nuevos y modificados: los LIST_FIRST primeros.
# Lo que no viene: hasta LIST_INLINE, uno a uno; con mas, por carpetas. Si no caben, la lista entera a un fichero)
LIST_FIRST = 5
lists = {"new": [], "changed": [], "gone": [], "kept": []}
LIST_INLINE = 25
errors, seen = [], set()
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


def extract_zip(path, root):
    with zipfile.ZipFile(path) as z:
        members = z.infolist()
        need = sum(m.file_size for m in members)
        free = shutil.disk_usage(root).free
        if need > free:
            fail("No cabe: hacen falta %d MB para abrirlo y hay %d MB libres" % (need >> 20, free >> 20))
        for m in members:
            if m.flag_bits & 1:
                fail("El .zip lleva contraseña: quitasela o descomprimelo y elige la carpeta")
            kind = stat.S_IFMT(m.external_attr >> 16)
            out = safe_path(root, m.filename)
            if out is None or kind not in (0, stat.S_IFREG, stat.S_IFDIR):
                counts["skipped"] += 1
            elif m.is_dir():
                counts["packed_dirs"] += 1
                os.makedirs(out, mode=0o755, exist_ok=True)
            else:
                counts["packed"] += 1
                counts["packed_bytes"] += m.file_size
                with z.open(m) as data:
                    write_member(out, data, (m.external_attr >> 16) & 0o111)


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


def sync(src, dst, rel):
    for e in sorted(entries(src), key=lambda x: x.name):
        sub = os.path.join(rel, e.name)
        out = os.path.join(dst, e.name)
        seen.add(sub)
        try:
            if e.is_symlink():
                counts["skipped"] += 1
                seen.discard(sub)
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
        if e.name == ".git":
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
        if e.name in SKIP or e.name.startswith(".lvm-parte-"):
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


def num(n):
    return "{:,}".format(n).replace(",", ".")


def plural(n):
    return "%s %s" % (num(n), "fichero" if n == 1 else "ficheros")


def entry_text(rel, n, folder):
    return rel + ("/ (%s)" % plural(n) if folder else "")


def show_list(title, group, mark, what):
    """Una lista del registro, con una linea en blanco delante. Hasta LIST_INLINE ficheros, uno a uno; con mas,
    cuantos hay en cada carpeta (las que mas tienen) y la lista entera, fichero a fichero, en
    <informe>-<what>.txt, para mirarla con calma."""
    items = lists[group]
    if not items:
        return
    print()
    print("%s: %s" % (title, plural(counts[group])))
    if counts[group] <= LIST_INLINE and len(items) <= LIST_INLINE:
        for rel, n, folder, _files in items:
            print("  %s %s" % (mark, entry_text(rel, n, folder)))
        return
    groups = {}
    for rel, n, folder, _files in items:
        top = rel if folder else (os.path.dirname(rel) or "(la carpeta del proyecto)")
        groups[top] = groups.get(top, 0) + n
    print("  Son muchos para verlos aquí: por carpetas, las que más tienen")
    for top, n in sorted(groups.items(), key=lambda g: (-g[1], g[0]))[:15]:
        print("  %s %s%s (%s)" % (mark, top, "" if top.startswith("(") else "/", plural(n)))
    if len(groups) > 15:
        print("  ... y %s carpetas más" % num(len(groups) - 15))
    save_full(title, group, what)


def save_full(title, group, what):
    """La lista entera de un grupo, fichero a fichero, en <informe>-<what>.txt (no en simulacion)."""
    if not report or simulate:
        return
    path = "%s-%s.txt" % (report, what)
    try:
        os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
        with open(path, "w", encoding="utf-8", errors="replace") as f:
            f.write("%s: %s\nProyecto: %s\n\n" % (title, plural(counts[group]), target))
            for _rel, _n, _folder, files in lists[group]:
                for rel in files:
                    f.write(rel + "\n")
        print("  La lista entera, fichero a fichero: %s" % path)
    except OSError as exc:
        print("  No se ha podido guardar la lista entera en %s: %s" % (path, exc))


def show_rest(title, group, mark, what, git_files):
    """Lo que esta en la carpeta y no viene en el codigo (se deja o se quita), con una linea en blanco delante: con
    git, los LIST_FIRST primeros de los que le importan a git (los que no ves venir: lo demas suele ser cache o
    node_modules), y sus listas enteras a un fichero; sin git, como show_list."""
    if git_files is None:
        show_list(title, group, mark, what)
        return
    items = lists[group]
    if not items:
        return
    print()
    print("%s: %s, %s en git" % (title, plural(counts[group]), num(len(git_files)))
          + (" (los %d primeros)" % LIST_FIRST if len(git_files) > LIST_FIRST else ""))
    for rel in git_files[:LIST_FIRST]:
        print("  %s %s" % (mark, rel))
    if len(git_files) > LIST_FIRST:
        print("  ... y %s más en git" % num(len(git_files) - LIST_FIRST))
    if not report or simulate:
        return
    for name, files, label in ((what + "-git", git_files, "Solo los de git"), (what, None, "Todos")):
        if name == what + "-git" and not files:
            continue
        path = "%s-%s.txt" % (report, name)
        try:
            os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
            with open(path, "w", encoding="utf-8", errors="replace") as f:
                f.write("%s%s: %s\nProyecto: %s\n\n" % (title, " (solo los de git)" if files is not None else "",
                                                         plural(len(files) if files is not None else counts[group]), target))
                for rel in files if files is not None else [r for _rel, _n, _f, fs in items for r in fs]:
                    f.write(rel + "\n")
            print("  %s: %s" % (label, path))
        except OSError as exc:
            print("  No se ha podido guardar la lista en %s: %s" % (path, exc))


def show_first(title, group, mark, what):
    """Los LIST_FIRST primeros de un grupo (nuevos, modificados), con una linea en blanco delante; si hay mas,
    cuantos faltan y la lista entera a un fichero."""
    items = lists[group]
    if not items:
        return
    print()
    print("%s: %s" % (title, plural(counts[group])) + (" (los %d primeros)" % LIST_FIRST if len(items) > LIST_FIRST else ""))
    for rel, _n, _folder, _files in items[:LIST_FIRST]:
        print("  %s %s" % (mark, rel))
    if len(items) > LIST_FIRST:
        print("  ... y %s más" % num(len(items) - LIST_FIRST))
        save_full(title, group, what)


def git_ignored(paths):
    """De esas rutas del proyecto, las que git no tiene en cuenta (su .gitignore: caches, node_modules, vendor...),
    con git check-ignore, que solo lee. Las que ya estan en el repositorio cuentan aunque casen con el .gitignore.
    None si el proyecto no es un repositorio de git o git no responde: entonces no se separa."""
    if not paths:
        return set()
    cmd = ["git", "-C", target, "-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-c", "safe.directory=*",
           "check-ignore", "--stdin", "-z"]
    try:
        res = subprocess.run(cmd, input="\0".join(paths).encode("utf-8", "surrogateescape"), stdout=subprocess.PIPE,
                             stderr=subprocess.DEVNULL, timeout=300, check=False)
    except (OSError, subprocess.SubprocessError):
        return None
    # (0: alguna ignorada; 1: ninguna; otro: no ha podido)
    if res.returncode not in (0, 1):
        return None
    return set(res.stdout.decode("utf-8", "surrogateescape").split("\0")) - {""}


def group_files(group):
    return [f for _rel, _n, _folder, files in lists[group] for f in files]


def git_counts():
    """Lo mismo que las cuentas del recuadro, pero solo de lo que le importa a git (sin lo de su .gitignore). None
    si no se puede saber (no es un repositorio de git)."""
    only = "gone" if mode == "sobrescribir" else "kept"
    groups = {"new": group_files("new"), "changed": group_files("changed"), "same": same_files, "only": group_files(only)}
    if not os.path.exists(os.path.join(target, ".git")):
        return None, groups
    ignored = git_ignored(sorted({f for fs in groups.values() for f in fs}))
    if ignored is None:
        return None, groups
    return {k: [f for f in fs if f not in ignored] for k, fs in groups.items()}, groups


def save_changed(groups, git):
    """Los ficheros cambiados (nuevos y modificados), todos y, en otro fichero, solo los que le importan a git, en
    <informe>-cambiados(-git).txt: la ruta sale en el registro y en la ventana se puede pulsar."""
    if not report or simulate or not (groups["new"] or groups["changed"]):
        return
    out = [("cambiados", "Ficheros cambiados (nuevos y modificados)", groups)]
    if git is not None:
        out.append(("cambiados-git", "Ficheros cambiados que le importan a git (sin lo de su .gitignore)", git))
    for what, title, g in out:
        path = "%s-%s.txt" % (report, what)
        try:
            os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
            with open(path, "w", encoding="utf-8", errors="replace") as f:
                f.write("%s\nProyecto: %s\n" % (title, target))
                for key, name in (("new", "Nuevos"), ("changed", "Modificados")):
                    f.write("\n%s: %s\n" % (name, plural(len(g[key]))))
                    for rel in g[key]:
                        f.write(rel + "\n")
            print("%s: %s" % ("Todos los cambiados" if what == "cambiados" else "Solo los de git", path))
        except OSError as exc:
            print("No se ha podido guardar la lista en %s: %s" % (path, exc))


def summary(git=None):
    """El recuadro con las cuentas, para el registro de la tarea (que va en letra de ancho fijo). Dos partes que no
    se mezclan: lo que viene en el codigo (y que se hace con ello) y lo que solo esta en la carpeta del proyecto
    (no viene: al fusionar se deja; al sobrescribir se quita)."""
    sim = simulate
    came = counts["new"] + counts["changed"] + counts["same"]
    only = counts["gone"] if mode == "sobrescribir" else counts["kept"]
    # (la segunda columna: lo mismo, solo lo que le importa a git; sin git, una sola)
    g = {k: len(v) for k, v in git.items()} if git is not None else None
    gcol = (lambda k: g[k]) if g is not None else (lambda k: None)
    rows = [("VIENEN EN EL CÓDIGO", came, None if g is None else g["new"] + g["changed"] + g["same"]),
            ("  Nuevos: " + ("se copiarían" if sim else "se copian"), counts["new"], gcol("new")),
            ("  Modificados: " + ("se sustituirían" if sim else "se sustituyen"), counts["changed"], gcol("changed")),
            ("  Iguales: no se tocan", counts["same"], gcol("same")),
            None,
            ("SOLO EN TU CARPETA (no vienen)", only, gcol("only")),
            ((("  Se quitarían" if sim else "  Se quitan") + " (sobrescribir)") if mode == "sobrescribir"
             else "  Se dejan como están (fusionar)", only, gcol("only"))]
    title = "Código de producción" + (" (simulación)" if sim else "")
    c1 = max(len("Todo"), max(len(num(r[1])) for r in rows if r))
    c2 = max(len("En git"), max(len(num(r[2])) for r in rows if r and r[2] is not None)) if g is not None else 0
    label_w = max(len(r[0]) for r in rows if r)
    width = max(len(title), label_w + 2 + c1 + (3 + c2 if g is not None else 0))

    def cells(a, b):
        text = a.rjust(c1) + ("   " + b.rjust(c2) if g is not None else "")
        return text
    line = "\u2500" * (width + 2)
    print("\u250c" + line + "\u2510")
    head = cells("Todo", "En git") if g is not None else ""
    print("\u2502 " + title + " " * (width - len(title) - len(head)) + head + " \u2502")
    print("\u251c" + line + "\u2524")
    for r in rows:
        if r is None:
            print("\u251c" + line + "\u2524")
            continue
        t, n, gn = r
        c = cells(num(n), num(gn) if gn is not None else "")
        print("\u2502 " + t + " " * (width - len(t) - len(c)) + c + " \u2502")
    print("\u2514" + line + "\u2518")
    if g is not None:
        print("En git: sin lo que el .gitignore del proyecto deja fuera (cachés, node_modules, vendor...)")
    else:
        print("El proyecto no es un repositorio de git: no se separa lo que le importa a git")


def main():
    real_target = os.path.realpath(target)
    work = None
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
        if not any(True for _ in entries(root)):
            fail("No trae ningun fichero: no se ha tocado nada")
        print("Comparando con %s..." % target)
        sync(root, target, "")
        if mode == "sobrescribir":
            remove_rest(target, "")
        else:
            count_rest(target, "")
    finally:
        if work:
            shutil.rmtree(work, ignore_errors=True)
    if simulate:
        print("[simulacion] no se cambia nada: esto es lo que se haría")
    # (lo que le importa a git, antes de las listas: lo que no viene se enseña por ahí)
    git, groups = git_counts()
    # (nuevos y modificados, cada uno con sus primeros; lo que no viene, los primeros de git o, sin git, entero o por
    # carpetas)
    show_first("Nuevos, " + ("se copiarían" if simulate else "se copian"), "new", "+", "nuevos")
    show_first("Modificados, " + ("se sustituirían" if simulate else "se sustituyen"), "changed", "~", "modificados")
    # (las dos son lo mismo: lo que esta en la carpeta y no viene en el codigo; cambia lo que se hace con ello)
    rest = git["only"] if git is not None else None
    if mode == "sobrescribir":
        show_rest("Solo en tu carpeta (no vienen en el código), " + ("se quitarían" if simulate else "se quitan"),
                  "gone", "-", "no-vienen-se-quitan", rest)
    else:
        show_rest("Solo en tu carpeta (no vienen en el código), se dejan como están", "kept", "·", "no-vienen-se-dejan", rest)
    print()
    summary(git)
    save_changed(groups, git)
    if counts["skipped"]:
        print("%d no se han copiado (enlaces, dispositivos o rutas fuera de la carpeta)" % counts["skipped"])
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
        if ! python3 -I -c "$PROJECT_CODE_PY" "$dir" "$source" "$mode" "$copies" "$LOG_DIR/temporal" "$DRY" \
                "$LOG_DIR/listas/$folder-$stamp"; then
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

