# ===========================================================================
# Que el navegador acepte el certificado propio de cada proyecto
# ===========================================================================
# Con el aviso de certificado (La conexion no es privada) el navegador no deja entrar a las
# herramientas que lo manejan (Claude in Chrome y parecidas): no pueden aceptar el aviso. Se confia en
# el certificado de cada proyecto, no en una CA, y solo en uno que no le valga a nadie para otra web.
TRUST_PY='# Certificados propios de los proyectos https y si el navegador ya confia en ellos. Imprime:
#   T|dominio|crt|sha1|1 o 0|real   se puede confiar en el (1: el navegador ya confia; real: 1 si
#                                   es el dominio real de una tienda, falseado en hosts)
#   X|dominio|motivo                no se confia en el
#   U|dominio (Linux)               el navegador acepta uno nuestro con ese nombre en el que ya no
#   U|dominio|copia|sha1|1 o 0 (Mac)  se puede confiar: hay que quitarlo (Mac: 0, ya no lo acepta)
# Solo vale uno autofirmado que no es de CA, solo para su dominio y su alias (www), de root en la
# carpeta de certificados del gestor y con la clave solo para root: confiar en el no deja falsificar
# ninguna otra web. El de un dominio real (una tienda), solo mientras el y su alias esten falseados en
# hosts: Apache corre con tu usuario y tiene la clave en memoria, donde la puede leer el PHP de
# cualquier web, y con ella se podria suplantar la web de verdad; mientras esta falseado, el navegador
# no va a la web de verdad, y al dejar de falsearlo sale con U (se quita)
# TRUST_PY <linux|mac> <puerto https> <carpeta de certificados> [dominio]; los vhosts en LVM_INFO,
# hosts en LVM_HOSTS_FILE y (Mac) las copias de los que se han confiado en LVM_TRUST_DIR
import base64, glob, hashlib, os, plistlib, re, stat, subprocess, sys, tempfile
osname, https, ssldir = sys.argv[1], sys.argv[2], os.path.realpath(sys.argv[3])
only = sys.argv[4] if len(sys.argv) > 4 else ""
HOME = os.path.expanduser("~")
# (LVM_PRUEBA_DUENO: el usuario que hace de root, solo para las pruebas)
ROOT = int(os.environ.get("LVM_PRUEBA_DUENO", "") or 0)
def run(args, data=None):
    kw = {"input": data} if data is not None else {"stdin": subprocess.DEVNULL}
    try:
        r = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=20,
                           start_new_session=True, **kw)
        return r.stdout.decode("utf-8", "replace") if r.returncode == 0 else ""
    except (OSError, subprocess.SubprocessError):
        return ""
def pems(text):
    return re.findall(r"-----BEGIN CERTIFICATE-----[A-Za-z0-9+/=\s]+?-----END CERTIFICATE-----", text)
def sha1(pem):
    der = base64.b64decode("".join(l for l in pem.splitlines() if not l.startswith("-----")))
    return hashlib.sha1(der).hexdigest().upper()
# En los que ya confia el navegador. Linux: los de confianza P (la de un servidor) del almacen de
# Chrome y Chromium. Mac: los de tus ajustes de confianza (los que pone add-trusted-cert)
trusted = set()
if osname == "linux":
    db = os.path.join(HOME, ".pki/nssdb")
    if os.path.isfile(os.path.join(db, "cert9.db")):
        for line in run(["certutil", "-L", "-d", "sql:" + db]).splitlines()[4:]:
            m = re.match(r"^(.*?)\s+([CcTtPpu]*,[CcTtPpu]*,[CcTtPpu]*)\s*$", line)
            if m and "P" in m.group(2).split(",")[0] and "|" not in m.group(1):
                for p in pems(run(["certutil", "-L", "-d", "sql:" + db, "-n", m.group(1), "-a"])):
                    trusted.add(sha1(p))
else:
    with tempfile.TemporaryDirectory() as t:
        run(["security", "trust-settings-export", os.path.join(t, "ajustes.plist")])
        try:
            with open(os.path.join(t, "ajustes.plist"), "rb") as f:
                trusted = {k.upper() for k in plistlib.load(f).get("trustList", {})}
        except Exception:
            pass
def own(path, bad_bits):
    # De root, fichero normal (no enlace) directamente en la carpeta de certificados del gestor
    try:
        st = os.lstat(path)
    except OSError:
        return False
    return stat.S_ISREG(st.st_mode) and st.st_uid == ROOT and not st.st_mode & bad_bits \
        and os.path.dirname(os.path.realpath(path)) == ssldir
try:
    sd = os.stat(ssldir)
    dir_ok = sd.st_uid == ROOT and not sd.st_mode & 0o022
except OSError:
    dir_ok = False
# Falseado: todas las lineas sin comentar de hosts que lo llevan, a este equipo (127.x o ::1)
where = {}
try:
    for line in open(os.environ.get("LVM_HOSTS_FILE") or "/etc/hosts", errors="replace"):
        w = line.split("#")[0].split()
        for n in w[1:]:
            where.setdefault(n.lower(), set()).add(w[0])
except OSError:
    pass
def faked(name):
    ips = where.get(name)
    return bool(ips) and all(ip.startswith("127.") or ip == "::1" for ip in ips)
seen, good = set(), {}
for row in os.environ.get("LVM_INFO", "").splitlines():
    f = row.split("|")
    if len(f) < 6 or f[0] != https or not re.fullmatch(r"[a-z0-9.-]+", f[2]) or not f[4]:
        continue
    dom, crt, key = f[2], f[4], f[5]
    if only and dom != only or dom in seen:
        continue
    seen.add(dom)
    alias = dom[4:] if dom.startswith("www.") else "www." + dom
    real = dom.rsplit(".", 1)[-1] not in ("local", "test", "localhost", "example", "invalid", "internal",
                                          "lan", "localdomain") and not dom.endswith(".home.arpa")
    if real and not (faked(dom) and faked(alias)):
        print("X|%s|es un dominio real y no esta falseado en hosts: con su clave (Apache la tiene en memoria) se podria suplantar la web de verdad; se confia en el solo mientras este falseado (pestaña Hosts)" % dom)
        continue
    if not dir_ok or not own(crt, 0o022) or not own(key, 0o077) or ROOT == 0 and os.access(key, os.R_OK):
        print("X|%s|no usa un certificado propio del gestor (pulsa Arreglarlos en el aviso de certificados)" % dom)
        continue
    try:
        with open(crt, errors="replace") as fh:
            p = pems(fh.read(1 << 16))
    except OSError:
        continue
    out = run(["openssl", "x509", "-noout", "-subject_hash", "-issuer_hash", "-text"], p[0].encode()) \
        if len(p) == 1 else ""
    lines = out.splitlines()
    san = re.search(r"Subject Alternative Name:.*\n\s*(.+)", out)
    names = {n.strip() for n in san.group(1).split(",")} if san else set()
    if len(lines) < 3 or lines[0].strip() != lines[1].strip() or "CA:TRUE" in out \
            or not re.search(r"Basic Constraints:.*\n\s*CA:FALSE", out) \
            or not names or not names <= {"DNS:" + dom, "DNS:" + alias}:
        print("X|%s|su certificado no es uno autofirmado solo para %s (pulsa Arreglarlos en el aviso de certificados)" % (dom, dom))
        continue
    s = sha1(p[0])
    good[dom] = s
    print("T|%s|%s|%s|%d|%d" % (dom, crt, s, s in trusted, real))
# Los nuestros que acepta el navegador y en los que ya no se puede confiar (una tienda que ya no esta
# falseada, un vhost que ya no esta...). Linux: por su nombre (lvm-instalador <dominio>) en cada
# almacen. Mac: por las copias que se guardan al confiar (<dominio>.<sha1>.crt). El de Docker
# (lvm-instalador docker.local, el de *.docker.local y *.docker.test) no es de ningun vhost de LAMPP:
# lo pone y lo cambia docker_web_trust, y aqui no se toca (se quitaba al cargar cualquier proyecto)
if osname == "linux":
    gone = set()
    for db in [os.path.join(HOME, ".pki/nssdb"), os.path.join(HOME, "snap/chromium/current/.pki/nssdb")] \
            + glob.glob(HOME + "/.mozilla/firefox/*/") + glob.glob(HOME + "/snap/firefox/common/.mozilla/firefox/*/"):
        if not os.path.isfile(os.path.join(db, "cert9.db")):
            continue
        for line in run(["certutil", "-L", "-d", "sql:" + db]).splitlines()[4:]:
            m = re.match(r"^lvm-instalador ([a-z0-9.-]+)\s+[CcTtPpu]*,[CcTtPpu]*,[CcTtPpu]*\s*$", line)
            if m and m.group(1) not in good and m.group(1) != "docker.local" and (not only or m.group(1) == only):
                gone.add(m.group(1))
    for d in sorted(gone):
        print("U|" + d)
else:
    rec = os.environ.get("LVM_TRUST_DIR", "")
    for name in sorted(os.listdir(rec)) if rec and os.path.isdir(rec) else []:
        m = re.fullmatch(r"([a-z0-9.-]+)\.([0-9A-F]{40})\.crt", name)
        if m and (not only or m.group(1) == only) and good.get(m.group(1)) != m.group(2):
            print("U|%s|%s|%s|%d" % (m.group(1), os.path.join(rec, name), m.group(2), m.group(2) in trusted))
'

# confiar-certificados [dominio|--hosts|--quitar]: Chrome, Chromium y Firefox aceptan sin aviso el
# certificado propio de cada proyecto https (o solo el de ese dominio). Va a sus almacenes
# (~/.pki/nssdb, el del Chromium snap y los perfiles de Firefox) con confianza P, la de un servidor y
# no la de una CA: no vale para ninguna otra web. Solo los que da por buenos TRUST_PY (los de una
# tienda con dominio real, mientras este falseada en hosts), y los que ya no (U|) se quitan.
# --hosts (al cambiar hosts): solo las tiendas falseadas y las que ya no lo estan. --quitar: solo quita
function browser_trust() {
    local only=$1 mode=todo out t dom crt sha1 ok real cur d db dbs=() nick added n=0 failed=0 i
    case "$only" in
        --hosts) mode=hosts only="" ;;
        --quitar) mode=quitar only="" ;;
    esac
    if [ -n "$only" ] && ! valid_domain "$only"; then
        echo "Dominio no valido: $only"
        return 1
    fi
    if ! command -v certutil > /dev/null; then
        # (sin certutil no se ha podido añadir ninguno: no hay nada que quitar)
        [ $mode == todo ] || return 0
        echo "Falta certutil (el programa que añade certificados a Chrome y Firefox). Instalalo con:"
        echo "  sudo apt install libnss3-tools"
        echo "y vuelve a pulsar Confiar."
        return 1
    fi
    out=$(LVM_INFO=$(vhosts_info) LVM_HOSTS_FILE=$HOSTS_FILE python3 -I -c "$TRUST_PY" linux "$PORT_HTTPS" "$OWN_SSL_DIR" "$only")
    [ $mode == todo ] && grep '^X|' <<< "$out" | cut -d'|' -f2- | sed 's/|/: no se confia en el: /'
    db=$HOME/.pki/nssdb
    for d in "$db" "$HOME"/snap/chromium/current/.pki/nssdb "$HOME"/.mozilla/firefox/*/ "$HOME"/snap/firefox/common/.mozilla/firefox/*/; do
        d=${d%/}
        [ -f "$d/cert9.db" ] && dbs+=("$d")
    done
    # Los que el navegador acepta y ya no se puede confiar en ellos (una tienda que ya no esta
    # falseada: el navegador va a la web de verdad, y con su clave se la podria suplantar)
    while IFS='|' read -r t dom; do
        [ "$t" == U ] || continue
        nick="lvm-instalador $dom"
        for d in "${dbs[@]}"; do
            # (puede haber mas de uno con ese nombre)
            for i in 1 2 3 4 5; do
                no_tty certutil -L -d "sql:$d" -n "$nick" > /dev/null || break
                if ! run no_tty certutil -D -d "sql:$d" -n "$nick"; then
                    echo "$dom: no se ha podido quitar su certificado de $d"
                    failed=$((failed + 1))
                    break
                fi
                [ "$DRY" -eq 0 ] || break
            done
        done
        echo "$dom: el navegador ya no acepta su certificado (ya no esta falseado, o su certificado o su vhost han cambiado)"
        n=$((n + 1))
    done <<< "$out"
    # --hosts: de los que se pueden confiar, solo las tiendas con dominio real
    [ $mode == hosts ] && out=$(grep '^T|.*|1$' <<< "$out")
    if [ $mode != quitar ] && grep -q '^T|' <<< "$out"; then
        if [ ! -f "$db/cert9.db" ]; then
            echo "Creando el almacen de certificados de Chrome ($db)..."
            run mkdir -p -m 700 "$db" && run no_tty certutil -N -d "sql:$db" --empty-password || return 1
            dbs=("$db" "${dbs[@]}")
        fi
        while IFS='|' read -r t dom crt sha1 ok real; do
            [ "$t" == T ] || continue
            nick="lvm-instalador $dom" added=0
            for d in "${dbs[@]}"; do
                # El que ya tenga ese nombre: si es otro (el certificado se ha vuelto a crear), se cambia
                cur=$(no_tty certutil -L -d "sql:$d" -n "$nick" -a | openssl x509 -noout -fingerprint -sha1 2> /dev/null)
                cur=${cur##*=}
                [ "${cur//:/}" == "$sha1" ] && continue
                [ -n "$cur" ] && run no_tty certutil -D -d "sql:$d" -n "$nick" > /dev/null
                if run no_tty certutil -A -d "sql:$d" -n "$nick" -t "P,," -i "$crt"; then
                    added=1
                else
                    echo "$dom: no se ha podido añadir su certificado a $d"
                    failed=$((failed + 1))
                fi
            done
            if [ $added -eq 1 ]; then
                echo "$dom: el navegador ya acepta su certificado$([ "$real" == 1 ] && echo " (mientras este falseado en hosts)")"
                n=$((n + 1))
            elif [ $mode == todo ]; then
                echo "$dom: el navegador ya lo aceptaba"
            fi
        done <<< "$out"
    elif [ $mode == todo ] && ! grep -q '^U|' <<< "$out"; then
        echo "No hay ningun proyecto https${only:+ $only} con un certificado propio en el que confiar."
        [ -z "$only" ] || return 1
    fi
    rm -f "$LOG_DIR/certificados"
    [ $failed -eq 0 ] || return 1
    [ $n -gt 0 ] || return 0
    echo
    echo "Si Chrome o Firefox estaban abiertos y aun avisan en algun proyecto (o aun aceptan uno que ya no"
    echo "esta falseado), cierralos del todo y vuelve a abrirlos."
    return 0
}

#@incluir comun/navegador-acepte-certificado-propio/domain_alias.sh
# Correo del ServerAdmin de los vhosts que se crean: el de git del usuario (user.email) o usuario@localhost
function server_admin() {
    local user=${SUDO_USER:-$USER} mail
    mail=$(sudo_user_git_email "$user")
    # (va como root en los vhosts: sin \ al final, que uniria la linea con la siguiente, ni comillas)
    [[ "$user" =~ ^[A-Za-z0-9._-]+$ ]] || user=webmaster
    [[ "$mail" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+$ ]] && echo "$mail" || echo "$user@localhost"
}

function sudo_user_git_email() {
    local home
    home=$(getent passwd "$1" | cut -d: -f6)
    HOME=${home:-$HOME} git config --global user.email 2> /dev/null
}

# Comprueba que el dominio tiene vhost http y https apuntando a la carpeta y certificado. Lo que
# falte se crea como en el manual: certificado <dominio>-selfsigned en /etc/ssl y bloques al final
# de VHOSTS_FILE (con copia en ~/nexum-backups si esta el ajuste copias-ficheros). Deja PS_RELOAD=1
# si ha cambiado algo.
function ps_vhost() {
    local folder=$1 domain=$2 alias info http https crt key other s="" block=""
    # El dominio va en el vhost, en /etc/hosts y en el nombre del certificado: solo uno valido
    valid_domain "$domain" || { echo "Dominio no valido: $domain"; return 1; }
    alias=$(domain_alias "$domain")
    info=$(vhosts_info)
    http=$(awk -F'|' -v p="$PORT_HTTP" -v d="$domain" '$1 == p && $3 == d' <<< "$info" | head -1)
    https=$(awk -F'|' -v p="$PORT_HTTPS" -v d="$domain" '$1 == p && $3 == d' <<< "$info" | head -1)

    other=$(printf '%s\n%s\n' "$http" "$https" | awk -F'|' -v f="$folder" '$0 != "" && $2 != f { print $2; exit }')
    if [ -n "$other" ]; then
        echo "Aviso: el vhost de $domain apunta a $HTDOCS_DIR/$other, no a $folder. No se cambia:"
        echo "revisalo en Editar vhosts si no es lo que quieres."
    fi

    crt=$(cut -d'|' -f5 <<< "$https") key=$(cut -d'|' -f6 <<< "$https")
    if [ -z "$https" ]; then
        crt="$SSL_CERTS_DIR/$domain-selfsigned.crt" key="$SSL_KEYS_DIR/$domain-selfsigned.key"
    fi
    if [ -n "$crt" ] && [ -n "$key" ] && [ ! -f "$crt" ]; then
        echo "Creando el certificado autofirmado de $domain ($crt)..."
        make_selfsigned "$domain" "$alias" "$crt" "$key" || return 1
        PS_RELOAD=1
    fi

    if [ -z "$http" ]; then
        block+="
<VirtualHost *:$PORT_HTTP>
    ServerAdmin $(server_admin)
    DocumentRoot \"/opt/lampp/htdocs/$folder\"
    ServerName $domain
    ServerAlias $alias
    ErrorLog \"logs/$domain-error_log\"
</VirtualHost>
"
    fi
    if [ -z "$https" ]; then
        block+="
<VirtualHost *:$PORT_HTTPS>
    ServerAdmin $(server_admin)
    DocumentRoot \"/opt/lampp/htdocs/$folder\"
    ServerName $domain
    ServerAlias $alias

    SSLEngine on
    SSLCertificateFile $crt
    SSLCertificateKeyFile $key
</VirtualHost>
"
    fi
    [ -z "$block" ] && return 0

    block="

######################### URL $(tr 'a-z' 'A-Z' <<< "$domain") (lvm-instalador) #########################
$block"
    echo "Añadiendo el vhost de $domain ($([ -z "$http" ] && echo -n "http ")$([ -z "$https" ] && echo -n "https")) a $VHOSTS_FILE..."
    s=""
    [ -w "$VHOSTS_FILE" ] || s=sudo
    if [ -f "$VHOSTS_FILE" ] && [ -f "$COPIES_FILES_FLAG" ]; then
        local saved_dir
        saved_dir=$(copies_in sistema/vhosts) || return 1
        run cp "$VHOSTS_FILE" "$saved_dir/httpd-vhosts.conf-$(date +%Y%m%d-%H%M%S)" || return 1
    fi
    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] añadir a $VHOSTS_FILE:$block"
    else
        printf '%s' "$block" | $s tee -a "$VHOSTS_FILE" > /dev/null || return 1
    fi
    PS_RELOAD=1
    browser_trust "$domain" || true
}

# Falsea dominios en /etc/hosts. Modo carga: falsea los indicados (puede no haber ninguno) y deja de
# falsear el resto de dominios de los vhosts. Modo si/no: solo falsea o deja de falsear uno.
# Solo toca lineas 127.0.0.1 cuyos nombres sean todos dominios de vhosts de proyectos (nunca
# localhost, web.local ni el nombre del equipo): las comenta (con # o con ;, el que use la mayoría de las
# comentadas del fichero) o les quita el comentario (y añade la linea
# si no existia). Se escribe con edit_hosts --aplicar (copia del anterior en ~/nexum-backups si esta
# el ajuste copias-ficheros).
function hosts_fake() {
    local mode=$1 copy rc out ips
    shift
    copy=$(mktemp "${TMPDIR:-/tmp}/lvm-hosts.XXXXXX") || return 1
    out=$(LVM_INFO=$(vhosts_info) LVM_LOCAL_OFF="$(cat "$LOCAL_OFF_FILE" 2> /dev/null) $LOCAL_OFF_DRY" \
        python3 -I - "$HOSTS_FILE" "$copy" "$mode" "$PROJECT_VHOST $(project_link)" "$@" <<'EOF'
import os, re, sys
src, dst, mode, links = sys.argv[1:5]
wanted = [d.lower() for d in sys.argv[5:]]
skip = {"localhost"}
for l in links.lower().split():
    skip |= {l, "www." + l}
managed = set()
for row in os.environ.get("LVM_INFO", "").splitlines():
    f = row.split("|")
    if len(f) >= 4:
        managed |= {n.lower() for n in [f[2]] + f[3].split() if n}
managed -= skip
# Los .local no existen fuera: se quedan siempre en hosts (al cargar otro proyecto no se comentan) y
# se añaden si les falta la linea. Sin ella, el equipo los pregunta a la red (mDNS) y cualquiera de
# la misma wifi podria contestar con su IP y servir su web con ese nombre. Salvo los que se han
# apagado a mano en la pestaña Hosts (LOCAL_OFF_FILE): esos se tratan como un dominio mas
off = {n.lower() for n in os.environ.get("LVM_LOCAL_OFF", "").split()}
always = {n.lower() for n in managed if n.lower().endswith(".local")} - off
managed -= always
target = set()
for d in wanted:
    target |= {d, d[4:] if d.startswith("www.") else "www." + d}
# localhost y el vhost de los proyectos (web.local) no se tocan nunca
wanted = [d for d in wanted if d not in skip]
target -= skip
# (un .local no se apaga: no hay ninguna web «real» a la que devolverlo, y sin su linea se
# preguntaria a la red)
if mode == "no":
    managed |= target - always
lines = open(src).read().splitlines()
# (comentadas con # o con ;: no todos los ficheros de hosts usan #. Al comentar una, el de la mayoría de las
# direcciones comentadas del fichero; sin ninguna, o con empate, #)
rx = re.compile(r"^(\s*)([#;]+\s*)?(127\.0\.0\.1)(\s+)(.*?)\s*$")
marks = [mm.group(1) for mm in (re.match(r"^\s*([#;])[#;]*\s*(?:\d{1,3}(?:\.\d{1,3}){3}|[0-9A-Fa-f]*:[0-9A-Fa-f:.]+)\s", l)
                               for l in lines) if mm]
mark = ";" if marks.count(";") > marks.count("#") else "#"
done, changes, out = set(), [], []
for line in lines:
    m = rx.match(line)
    names = m.group(5).split("#")[0].split() if m else []
    lnames = {n.lower() for n in names}
    # (una linea con un .local y un dominio de verdad, de un vhost con los dos, tambien es nuestra)
    ours = bool(names) and lnames <= (managed | always | target) and bool(lnames - always)
    if not ours:
        out.append(line)
        continue
    active = not m.group(2)
    if lnames & target:
        # Se falsea (sin quitar el # a una segunda linea repetida) o se deja de falsear
        on = mode != "no" and (active or not lnames <= done)
    else:
        # Al cargar un proyecto, el resto de dominios vuelve a la web real
        on = active and mode != "cargar"
    if on and not active:
        line = m.group(1) + m.group(3) + m.group(4) + m.group(5)
        changes.append("Falseado en %s: %s" % (src, " ".join(names)))
    elif not on and active:
        line = m.group(1) + mark + m.group(3) + m.group(4) + m.group(5)
        # Los .local de esa linea no se comentan: se quedan activos en otra
        keep = [n for n in names if n.lower() in always]
        if keep:
            line = m.group(1) + mark + m.group(3) + m.group(4) + " ".join(n for n in names if n.lower() not in always)
            out.append(m.group(1) + m.group(3) + m.group(4) + " ".join(keep))
        if all(n.lower().endswith(".local") for n in names):
            changes.append("Apagado en %s: %s" % (src, " ".join(names)))
        else:
            changes.append("Ya no esta falseado (lleva a la web real): " + " ".join(names))
    if on:
        done |= lnames
    out.append(line)
active_names, off_names = set(), set()
for l in out:
    mm = rx.match(l)
    if mm and not mm.group(2):
        active_names |= {n.lower() for n in mm.group(5).split("#")[0].split()}
    elif mm:
        off_names |= {n.lower() for n in mm.group(5).split("#")[0].split()}
# (tambien los que esten comentados: se vuelven a añadir)
for d in sorted(always - active_names):
    last = max([i for i, l in enumerate(out) if rx.match(l)] or [len(out) - 1])
    out.insert(last + 1, "127.0.0.1 %s" % d)
    changes.append("En %s, para que no se pregunte a la red: %s" % (src, d))
if mode in ("cargar", "si"):
    for d in wanted:
        if d not in done:
            alias = d[4:] if d.startswith("www.") else "www." + d
            new = "127.0.0.1 %s %s" % (d, alias)
            last = max([i for i, l in enumerate(out) if rx.match(l)] or [len(out) - 1])
            out.insert(last + 1, new)
            done |= {d, alias}
            changes.append("Falseado en %s: %s %s" % (src, d, alias))
open(dst, "w").write("\n".join(out) + "\n")
for c in changes:
    print(c)
EOF
)
    rc=$?
    [ -n "$out" ] && echo "$out"
    if [ $rc -ne 0 ]; then
        rm -f "$copy"
        echo "No se ha podido preparar el nuevo $HOSTS_FILE"
        return 1
    fi
    if ! cmp -s "$copy" "$HOSTS_FILE"; then
        # (las direcciones de la web real de los que se van a falsear: despues, hosts ya no las da)
        # shellcheck disable=SC2046  # (un dominio por palabra)
        ips=$(hosts_real_ips $(sed -n 's/^Falseado en [^:]*: //p' <<< "$out"))
        edit_hosts --aplicar "$copy" || { rm -f "$copy"; return 1; }
        # shellcheck disable=SC2086  # (una direccion por palabra)
        browser_reconnect $ips || true
    fi
    # Los WordPress con dominio propio, a la direccion que toca: la del dominio si esta falseado y la
    # de web.local si no (en simulacion, con el hosts que quedaria)
    if [ "$DRY" -eq 1 ]; then
        HOSTS_FILE=$copy wp_urls_sync_all
    else
        wp_urls_sync_all
    fi
    rm -f "$copy"
}

# Las direcciones de la web real de unos dominios (las que da ahora el sistema; solo las de fuera de
# este equipo), para browser_reconnect. Como mucho 3 s por dominio
function hosts_real_ips() {
    local d
    for d in "$@"; do
        valid_domain "$d" || continue
        timeout 3 getent ahosts "$d" 2> /dev/null | awk '{ print $1 }'
    done | grep -vE '^(127\.|::1$|::ffff:127\.|0\.0\.0\.0$|::$)' | sort -u | tr '\n' ' '
}

# Al falsear o dejar de falsear un dominio, el navegador sigue un rato (a veces minutos) con las
# conexiones que ya tenia abiertas: con la web real o con este equipo, sin volver a mirar hosts. Una
# pestaña que llama sola al servidor (el editor de Elementor, por ejemplo) las mantiene. Se cortan las
# suyas, solo las de los navegadores (Chrome, Chromium, Brave, Edge, Opera, Vivaldi, Firefox) a los
# puertos de las webs, con este equipo y con las direcciones dadas (las de la web real de lo que se
# acaba de falsear): el navegador vuelve a conectar al momento y ya va adonde dice hosts
function browser_reconnect() {
    local list n=0 l
    # (solo con el hosts del sistema: el de las pruebas o uno de otro sitio no lo mira el navegador)
    [ "$HOSTS_FILE" == /etc/hosts ] || return 0
    command -v ss > /dev/null || return 0
    # (la lista de ss, aparte: la entrada del python es su programa)
    list=$(LVM_SS=$(ss -Htnp state established 2> /dev/null) python3 -I - "$PORT_HTTP $PORT_HTTPS 80 443" "$*" <<'EOF'
import ipaddress, os, re, sys
ports, ips = set(sys.argv[1].split()), set()
for a in sys.argv[2].split():
    try:
        ips.add(ipaddress.ip_address(a))
    except ValueError:
        pass
browsers = re.compile(r'\(\("(chrome|chromium|chromium-browse|brave|msedge|opera|vivaldi-bin|firefox|firefox-bin|Socket Process)"')
def split(ep):
    host, _, port = ep.rpartition(":")
    host = host.strip("[]").split("%")[0]
    try:
        ip = ipaddress.ip_address(host)
    except ValueError:
        return None, None, port
    if ip.version == 6 and ip.ipv4_mapped:
        ip = ip.ipv4_mapped
    return ip, host, port
def show(h, p):
    return "[%s]:%s" % (h, p) if ":" in h else "%s:%s" % (h, p)
for line in os.environ.get("LVM_SS", "").splitlines():
    f = line.split(None, 4)
    if len(f) < 5 or not browsers.search(f[4]):
        continue
    lip, lhost, lport = split(f[2])
    pip, phost, pport = split(f[3])
    if lip is None or pip is None or pport not in ports or not (pip.is_loopback or pip in ips):
        continue
    print("%s %s" % (show(lhost, lport), show(phost, pport)))
EOF
)
    [ -n "$list" ] || return 0
    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] se cortan $(wc -l <<< "$list") conexiones del navegador, para que vuelva a conectar adonde dice hosts"
        return 0
    fi
    while read -r l; do
        # shellcheck disable=SC2086  # (origen y destino)
        set -- $l
        sudo -n ss -K src "$1" dst "$2" > /dev/null 2>&1 && n=$((n + 1))
    done <<< "$list"
    if [ $n -gt 0 ]; then
        echo "El navegador vuelve a conectar adonde dice hosts (cortadas $n conexiones que tenia abiertas)"
    else
        echo "Si el navegador aun muestra la otra web, en Mas, «Vaciar la cache de Chrome…» (o cierralo y vuelve a abrirlo)"
    fi
}

# hosts-enlace: el vhost de los proyectos (web.local) pasa a 127.0.0.1 en hosts, que es donde escucha
# Apache. Se quita de las lineas que lo llevaban a otra direccion (la del nombre del equipo se queda
# con sus otros nombres) y se añade su linea. Con copia del anterior en ~/nexum-backups (edit_hosts, si esta el ajuste)
function hosts_fix_link() {
    local link copy
    link=$(project_link)
    link=${link:-$PROJECT_VHOST}
    valid_domain "$link" || { echo "No hay vhost de los proyectos"; return 1; }
    copy=$(mktemp "${TMPDIR:-/tmp}/lvm-hosts.XXXXXX") || return 1
    if ! python3 -I - "$HOSTS_FILE" "$copy" "$link" <<'EOF'
import re, sys
src, dst, name = sys.argv[1], sys.argv[2], sys.argv[3].lower()
out, changes, ok = [], [], False
lines = open(src, errors="surrogateescape").read().splitlines()
# (comentadas con # o con ;, como esté el fichero: al apartar una línea, el de la mayoría; sin ninguna, #)
marks = [mm.group(1) for mm in (re.match(r"^\s*([#;])[#;]*\s*(?:\d{1,3}(?:\.\d{1,3}){3}|[0-9A-Fa-f]*:[0-9A-Fa-f:.]+)\s", l)
                               for l in lines) if mm]
mark = ";" if marks.count(";") > marks.count("#") else "#"
for line in lines:
    # (una comentada con ;, como las comentadas con #: no se toca)
    if line.lstrip().startswith(";"):
        out.append(line)
        continue
    body, sep, comment = line.partition("#")
    w = body.split()
    if len(w) >= 2 and name in [x.lower() for x in w[1:]]:
        if w[0] == "127.0.0.1":
            ok = True
        else:
            rest = [x for x in w[1:] if x.lower() != name]
            changes.append("%s ya no lleva a %s" % (name, w[0]))
            if rest:
                line = " ".join([w[0]] + rest) + ((" " + sep + comment) if sep else "")
            else:
                line = "%s (lvm-instalador: %s pasa a 127.0.0.1) %s" % (mark, name, line)
    out.append(line)
if not ok:
    last = max([i for i, l in enumerate(out) if re.match(r"\s*127\.0\.0\.1\s", l)] or [len(out) - 1])
    out.insert(last + 1, "127.0.0.1 %s" % name)
    changes.append("%s lleva a este equipo (127.0.0.1)" % name)
open(dst, "w", errors="surrogateescape").write("\n".join(out) + "\n")
for c in changes:
    print(c)
EOF
    then
        rm -f "$copy"
        return 1
    fi
    if cmp -s "$copy" "$HOSTS_FILE"; then
        echo "$link ya lleva a este equipo (127.0.0.1)"
    else
        edit_hosts --aplicar "$copy" || { rm -f "$copy"; return 1; }
    fi
    rm -f "$copy"
}

# hosts-falsear <dominio> si|no: el interruptor de la pestaña Hosts
function hosts_fake_one() {
    local domain=$(tr 'A-Z' 'a-z' <<< "$1") state=$2
    if ! valid_domain "$domain" || [[ "$state" != si && "$state" != no ]]; then
        echo "Uso: nexum hosts-falsear <dominio> si|no"

        return 1
    fi
    local link
    for link in localhost "$PROJECT_VHOST" $(project_link); do
        if [ "$domain" == "$link" ] || [ "$domain" == "www.$link" ]; then
            echo "$domain no se falsea ni se deja de falsear desde aqui: es el de los proyectos o el del equipo"

            return 1
        fi
    done
    if ! vhosts_info | awk -F'|' -v d="$domain" '$3 == d || index(" " $4 " ", " " d " ") { f = 1 } END { exit !f }'; then
        echo "$domain no es el dominio de ningun vhost de $VHOSTS_FILE"

        return 1
    fi
    # La contraseña antes de cambiar nada: cancelarla deja el dominio como estaba
    sudo_first || return 1
    # Un .local se queda siempre en hosts (sin su linea, el equipo lo preguntaria a la red y
    # cualquiera de la misma wifi podria contestar), salvo que se apague aqui: se recuerda en
    # LOCAL_OFF_FILE, con su www., y al encenderlo se olvida
    if [[ "$domain" == *.local ]]; then
        local base=${domain#www.}
        local_off "$state" "$base" "www.$base" || return 1
        if ! hosts_fake "$state" "$domain"; then
            local_off "$([ "$state" == no ] && echo si || echo no)" "$base" "www.$base"

            return 1
        fi
        if [ "$state" == si ]; then
            echo "$domain encendido: lleva a este equipo (127.0.0.1) y se vuelve a mantener en $HOSTS_FILE"
        else
            echo "$domain apagado: su linea de $HOSTS_FILE queda comentada y no se vuelve a añadir."
            echo "Mientras este apagado, el equipo lo pregunta a la red (cualquiera de la misma wifi podria contestar)."
        fi

        return 0
    fi
    hosts_fake "$state" "$domain" || return 1
    if [ "$state" == si ]; then
        echo "$domain falseado: lleva a este equipo (127.0.0.1)"
    else
        echo "$domain ya no esta falseado: lleva a la web real"
    fi
}

# La extension de Chrome que avisa de las copias locales (extension-chrome): sus ficheros, de src/comun/extension-chrome
CHROME_EXT_MANIFEST=$(cat <<'JSEOF'
#@incluir comun/extension-chrome/manifest.json
JSEOF
)
CHROME_EXT_BACKGROUND=$(cat <<'JSEOF'
#@incluir comun/extension-chrome/fondo.js
JSEOF
)
CHROME_EXT_PAGE=$(cat <<'JSEOF'
#@incluir comun/extension-chrome/aviso.js
JSEOF
)
CHROME_EXT_PANEL=$(cat <<'JSEOF'
#@incluir comun/extension-chrome/panel.html
JSEOF
)
CHROME_EXT_PANEL_JS=$(cat <<'JSEOF'
#@incluir comun/extension-chrome/panel.js
JSEOF
)
#@incluir comun/navegador-acepte-certificado-propio/chrome_extension.sh

# media-produccion <dominio .local> <dominio de produccion>|quitar: lo que falte en local de
# wp-content/uploads o img (imagenes, videos y pdf; uploads e img no van en git) se pide a la web
# de produccion con una redireccion 302, en los vhosts de ese dominio (http y https). Solo en los
# .local: con el dominio real falseado, la redireccion volveria a este equipo. Y el de produccion no
# puede ser un .local: si se falsea, la peticion cae en su propio vhost, sin la regla (404, sin bucle)
# Solo GET y HEAD, y solo esas extensiones: un .php de uploads no se manda a ningun sitio
MEDIA_EXT="jpe?g|png|gif|webp|avif|svg|ico|bmp|mp4|webm|pdf"
function media_proxy() {
    local domain=$(tr 'A-Z' 'a-z' <<< "$1") prod=$(tr 'A-Z' 'a-z' <<< "$2") copy rc
    if [ -z "$domain" ] || [ -z "$prod" ]; then
        echo "Uso: nexum media-produccion <dominio .local> <dominio de produccion>|quitar"

        return 1
    fi
    domain=${domain#www.}
    if ! valid_domain "$domain" || [[ "$domain" != *.local ]]; then
        echo "$domain no es un dominio .local: el proxy de imagenes solo va en los vhosts .local"
        echo "(con el dominio real falseado, la redireccion volveria a este equipo)"

        return 1
    fi
    if [ "$prod" != quitar ]; then
        prod=${prod#https://}; prod=${prod#http://}; prod=${prod%/}
        if ! valid_domain "$prod" || [[ "$prod" == *.local || "$prod" == localhost || "$prod" == *.localhost ]]; then
            echo "El dominio de produccion no es valido: $prod (solo el dominio, como ejemplo.com)"

            return 1
        fi
    fi
    if ! vhosts_info | awk -F'|' -v d="$domain" '$3 == d || index(" " $4 " ", " " d " ") { f = 1 } END { exit !f }'; then
        echo "$domain no es el dominio de ningun vhost de $VHOSTS_FILE"

        return 1
    fi
    mkdir -p -m 700 "$LOG_DIR" || return 1
    copy=$(mktemp "$LOG_DIR/vhosts-media-XXXXXX") || return 1
    python3 -I - "$(readlink -f "$ACTIVE_VHOSTS")" "$copy" "$domain" "$prod" "$MEDIA_EXT" << 'EOF'
import re, sys
src, dst, domain, prod, ext = sys.argv[1:6]
lines = open(src, encoding="utf-8", errors="surrogateescape", newline="").read().split("\n")
rule = ["    # nexum-media %s: lo que falte aqui de wp-content/uploads o img se pide a produccion (no se edita a mano: lvm-instalador media-produccion)" % prod,
        "    <IfModule rewrite_module>",
        "        RewriteEngine On",
        "        RewriteCond %{REQUEST_METHOD} ^(GET|HEAD)$",
        "        RewriteCond %{DOCUMENT_ROOT}%{REQUEST_URI} !-f",
        "        RewriteRule ^/((wp-content/uploads|img)/.+\\.(%s))$ https://%s/$1 [NC,R=302,L]" % (ext, prod),
        "    </IfModule>",
        "    # /nexum-media"]
found = 0
def fix(block):
    global found
    names = set()
    for l in block:
        w = l.split("#", 1)[0].split()
        if len(w) >= 2 and w[0].lower() in ("servername", "serveralias"):
            names |= {n.lower().split(":")[0] for n in w[1:]}
    if domain not in names and "www." + domain not in names:
        return block
    found += 1
    # (la regla anterior, si la habia, se quita: se pone la nueva o ninguna)
    out, skip = [], False
    for l in block:
        s = l.strip()
        if s.startswith("# nexum-media "):
            skip = True
        elif skip and s == "# /nexum-media":
            skip = False
        elif not skip:
            out.append(l)
    if prod != "quitar":
        out[-1:-1] = rule
    return out
out, block = [], None
for line in lines:
    if block is None:
        if re.match(r"^\s*<VirtualHost\b", line, re.I):
            block = [line]
        else:
            out.append(line)
        continue
    block.append(line)
    if re.match(r"^\s*</VirtualHost>", line, re.I):
        out += fix(block)
        block = None
if block:
    out += block
if not found:
    sys.exit(2)
with open(dst, "w", encoding="utf-8", errors="surrogateescape", newline="") as f:
    f.write("\n".join(out))
sys.exit(0 if out != lines else 3)
EOF
    rc=$?
    if [ $rc -eq 3 ]; then
        rm -f "$copy"
        [ "$prod" == quitar ] && echo "$domain no pedia nada a produccion" || echo "$domain ya pide a $prod lo que falte"

        return 0
    fi
    if [ $rc -ne 0 ]; then
        rm -f "$copy"
        echo "No se encuentra el vhost de $domain en $(readlink -f "$ACTIVE_VHOSTS")"

        return 1
    fi
    if [ "$prod" == quitar ]; then
        echo "$domain: lo que falte de uploads e img ya no se pide a produccion"
    else
        echo "$domain: lo que falte de wp-content/uploads o img se pide a https://$prod"
    fi
    edit_vhosts --aplicar "$copy" || { rm -f "$copy"; return 1; }
    rm -f "$copy"
}

# Dominio de produccion de cada WordPress para sus imagenes (media-proyecto): carpeta|dominio. Se
# aplica al vhost de los proyectos (web.local) mientras ese proyecto este cargado (media_sync)
MEDIA_PROJECTS_FILE="$LOG_DIR/media-produccion"
#@incluir comun/navegador-acepte-certificado-propio/media_saved.sh
#@incluir comun/navegador-acepte-certificado-propio/media_local.sh
# Regla de imagenes del vhost de los proyectos (web.local) segun el proyecto cargado: la de su
# dominio de produccion (media-proyecto) si es un WordPress que lo tiene, si no ninguna. Solo cambia
# los vhosts si hace falta
function media_sync() {
    local rc=0
    media_sync_link || rc=1
    # (y las reglas del intermediario de imagenes, en los vhosts de cada proyecto que las tiene)
    media_local_vhosts || rc=1
    return $rc
}

# La regla de web.local (redireccion de media-produccion) del WordPress cargado
function media_sync_link() {
    local link folder name want="" now
    link=$(project_link) || return 0
    folder=$(readlink "$HTDOCS_DIR/$link" 2> /dev/null | sed 's:/*$::')
    name=$(vhosts_info | awk -F'|' -v l="$link" '$2 == l { print $3; exit }')
    [[ "$name" == *.local ]] || return 0
    if [ -n "$folder" ] && [ "$folder" != "$EMPTY_PROJECT" ] && [ -d "$HTDOCS_DIR/$folder" ] && ! is_prestashop "$folder"; then
        want=$(media_saved "$folder")
    fi
    now=$(awk -v n="$name" '
        /^[ \t]*<VirtualHost/ { hit = 0 }
        tolower($1) == "servername" || tolower($1) == "serveralias" { for (i = 2; i <= NF; i++) if (tolower($i) == n) hit = 1 }
        hit && $1 == "#" && $2 == "nexum-media" { sub(/:$/, "", $3); print $3; exit }' "$(readlink -f "$ACTIVE_VHOSTS")" 2> /dev/null)
    [ "$want" == "$now" ] && return 0
    media_proxy "$name" "${want:-quitar}"
}

#@incluir comun/navegador-acepte-certificado-propio/gui_wp_prod.sh
# Para la pestaña Hosts: F|dominio|alias|carpeta|falseado (1/0)|https (1/0)|certificado (1/0)|PrestaShop (1/0)|personalizado (1/0)
function gui_hosts() {
    local info=$(vhosts_info) link=$(project_link)
    LVM_INFO=$info python3 -I - "$HOSTS_FILE" "$HTDOCS_DIR" "$PROJECT_VHOST $link" "$PORT_HTTPS" "$CUSTOM_DOMAINS_FILE" "$VHOSTS_FILE" <<'EOF'
import os, re, sys
hosts, htdocs, links, https_port, custom_file, vhosts = sys.argv[1:7]
# Dominio de produccion al que se piden las imagenes que faltan (media-produccion), por dominio
media, names = {}, []
try:
    for line in open(vhosts, errors="replace"):
        s = line.strip()
        if re.match(r"(?i)<VirtualHost\b", s):
            names = []
        w = s.split()
        if len(w) >= 2 and w[0].lower() in ("servername", "serveralias"):
            names += [n.lower().split(":")[0] for n in w[1:]]
        m = re.match(r"# nexum-media (\S+):", s)
        if m:
            for n in names:
                media[n] = m.group(1)
except OSError:
    pass
custom = set()
try:
    custom = {l.split("=", 1)[0] for l in open(custom_file) if "=" in l}
except OSError:
    pass
skip = set()
for l in links.split():
    skip |= {l, "www." + l}
active = set()
try:
    for line in open(hosts, errors="replace"):
        m = re.match(r"^\s*127\.0\.0\.1\s+(.*)", line)
        if m:
            active |= set(m.group(1).split("#")[0].lower().split())
except OSError:
    pass
rows = {}
for row in os.environ.get("LVM_INFO", "").splitlines():
    f = row.split("|")
    if len(f) < 6 or f[2] in skip:
        continue
    r = rows.setdefault(f[2], {"alias": "", "folder": "", "https": 0, "crt": 0})
    aliases = f[3].split()
    # El alias www.<dominio> si lo hay (algun vhost http tiene un alias copiado de otro)
    r["alias"] = ("www." + f[2]) if "www." + f[2] in aliases else (r["alias"] or (aliases or [""])[0])
    r["folder"] = r["folder"] or f[1]
    if f[0] == https_port:
        r["https"] = 1
        r["crt"] = int(bool(f[4]) and os.path.isfile(f[4]))
for name in sorted(rows):
    r = rows[name]
    ps = any(os.path.isfile(os.path.join(htdocs, r["folder"], p))
             for p in ("app/config/parameters.php", "config/settings.inc.php")) if r["folder"] else False
    print("F|%s|%s|%s|%d|%d|%d|%d|%d|%s" % (name, r["alias"], r["folder"], name in active,
                                            r["https"], r["crt"], ps, name in custom, media.get(name, "")))
# El vhost de los proyectos (web.local) tiene que llevar a 127.0.0.1, donde escucha Apache: si en
# hosts apunta a otra direccion (127.0.1.1, la del nombre del equipo en Ubuntu) o no esta, el
# navegador da ERR_CONNECTION_REFUSED. L|nombre|direccion a la que apunta ahora (vacio si no esta)
vhost_names = {row.split("|")[2].lower() for row in os.environ.get("LVM_INFO", "").splitlines()
               if len(row.split("|")) >= 3}
for name in dict.fromkeys(links.lower().split()):
    if not name or name not in vhost_names or name in active:
        continue
    now = ""
    try:
        for line in open(hosts, errors="replace"):
            w = line.split("#")[0].split()
            if len(w) >= 2 and name in [x.lower() for x in w[1:]]:
                now = w[0]
                break
    except OSError:
        pass
    print("L|%s|%s" % (name, re.sub(r"[^0-9A-Fa-f.:]", "", now)))
EOF
}

# Ficheros y carpetas de htdocs que puede cambiar cualquier usuario del equipo (plugins y caches que
# los dejan en 777 o 666): otro usuario podria dejar un PHP y ejecutarlo con el tuyo pidiendolo a
# localhost. Se les quita la escritura para los demas (Apache, que corre con tu usuario, sigue
# pudiendo escribir). Solo lo tuyo y con tu usuario (sin sudo: root no cambia permisos dentro de
# htdocs, que es tuyo); de lo de otros solo se avisa. htdocs_close_world <carpeta>
function htdocs_close_world() {
    local dir=$1 me n others
    [ -d "$dir" ] && [ ! -L "$dir" ] || return 0
    me=$(id -un)
    # Una sola pasada (al cargar un proyecto con vendor o node_modules, cuenta): lo tuyo se cambia
    # y se cuenta a la vez. Lo de otros usuarios solo se mira con --otros (Protegerlas)
    if [ "$DRY" -eq 1 ]; then
        n=$(find "$dir" -xdev \( -type f -o -type d \) -perm -0002 -user "$me" -print 2> /dev/null | wc -l | tr -d ' ')
        [ "$n" -gt 0 ] && echo "  [simulacion] $n ficheros y carpetas de $dir dejarian de poder cambiarlos los demas usuarios"
    elif [ "$2" == "--otros" ]; then
        # Una sola pasada tambien aqui: lo tuyo se cambia y se cuenta, y lo de otros solo se cuenta
        local list
        list=$(find "$dir" -xdev \( -type f -o -type d \) -perm -0002 \
            \( -user "$me" -exec chmod o-w {} + -exec echo m \; -o -exec echo o \; \) 2> /dev/null)
        n=$(grep -c '^m$' <<< "$list") others=$(grep -c '^o$' <<< "$list")
        [ "$n" -gt 0 ] && echo "$n ficheros y carpetas de $dir ya no los puede cambiar cualquier usuario"
        [ "$others" -gt 0 ] && echo "Aviso: $others de $dir son de otro usuario y los puede cambiar cualquiera: revisalos (sudo chmod o-w)"
        return 0
    else
        n=$(find "$dir" -xdev \( -type f -o -type d \) -perm -0002 -user "$me" -exec chmod o-w {} + -print 2> /dev/null | wc -l | tr -d ' ')
        [ "$n" -gt 0 ] && echo "$n ficheros y carpetas de $dir ya no los puede cambiar cualquier usuario del equipo"
    fi
    return 0
}

#@incluir comun/navegador-acepte-certificado-propio/web_user_name.sh
# nuevo-dominio <dominio> <carpeta> [base]: proyecto nuevo con el dominio de produccion falseado.
# Crea la carpeta en htdocs, su vhost http y https con certificado (lo mismo que una tienda
# PrestaShop), la base vacia con el nombre de produccion en la version activa (si se indica y no
# existe) y falsea el dominio (los demas dejan de estarlo, como al cargar un proyecto). El dominio
# queda asociado a la carpeta: Cargar proyecto lo vuelve a falsear.
function new_custom_domain() {
    local domain=$(tr 'A-Z' 'a-z' <<< "$1") folder=${2%/} db=$3 link owner s=""

    if ! valid_domain "$domain"; then
        echo "Dominio no valido: $1 (por ejemplo: mitienda.com)"

        return 1
    fi
    for link in localhost "$PROJECT_VHOST" $(project_link); do
        if [ "$domain" == "$link" ] || [ "$domain" == "www.$link" ] || [ "$folder" == "$link" ]; then
            echo "$link es el de los proyectos o el del equipo: elige otro dominio y otra carpeta"

            return 1
        fi
    done
    if ! [[ "$folder" =~ ^[A-Za-z0-9_][A-Za-z0-9._-]*$ ]]; then
        echo "Carpeta no valida: $folder (solo letras sin acentos, numeros, punto, _ y -)"

        return 1
    fi
    if [ -L "$HTDOCS_DIR/$folder" ]; then
        echo "$HTDOCS_DIR/$folder es un enlace, no una carpeta de proyecto"

        return 1
    fi
    # Un vhost del dominio que ya lleva a esa carpeta se usa (se le añade lo que le falte); uno que lleva a
    # otra, no se toca: se para antes de cambiar nada
    owner=$(vhosts_info | awk -F'|' -v d="$domain" -v f="$folder" '($3 == d || index(" " $4 " ", " " d " ")) && $2 != f { print ($2 == "" ? "?" : $2); exit }')
    if [ -n "$owner" ]; then
        echo "Ya hay un vhost para $domain que lleva a $([ "$owner" == "?" ] && echo "una carpeta de fuera de $HTDOCS_DIR" || echo "$HTDOCS_DIR/$owner"), no a $folder."
        echo "No se cambia nada. Para falsearlo usa su interruptor en Dominios y hosts (o: nexum hosts-falsear $domain si)."

        return 1
    fi
    vhost_points_to "$domain" "$folder" && echo "Ya hay un vhost para $domain que lleva a $folder: se usa"
    if [ -n "$db" ]; then
        db_valid_name "$db" || return 1
    fi

    if [ -d "$HTDOCS_DIR/$folder" ]; then
        echo "Se usa la carpeta que ya existe: $HTDOCS_DIR/$folder"
    else
        echo "Creando la carpeta $HTDOCS_DIR/$folder..."
        [ -w "$HTDOCS_DIR" ] || s=sudo
        run $s mkdir -p "$HTDOCS_DIR/$folder" || return 1
        [ -n "$s" ] && run sudo chown "${SUDO_USER:-$USER}:$(id -gn "${SUDO_USER:-$USER}")" "$HTDOCS_DIR/$folder"
    fi

    PS_RELOAD=0
    ps_vhost "$folder" "$domain" || return 1

    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] $domain=$folder en $CUSTOM_DOMAINS_FILE"
    else
        mkdir -p "$(dirname "$CUSTOM_DOMAINS_FILE")"
        { [ -f "$CUSTOM_DOMAINS_FILE" ] && grep -v "^$domain=" "$CUSTOM_DOMAINS_FILE"; echo "$domain=$folder"; } > "$CUSTOM_DOMAINS_FILE.nuevo"
        mv "$CUSTOM_DOMAINS_FILE.nuevo" "$CUSTOM_DOMAINS_FILE"
    fi

    if [ -n "$db" ]; then
        if db_connect > /dev/null 2>&1 && db_exists "$db"; then
            echo "La base de datos $db ya existe en lampp-$DB_FOLDER: se deja como esta"
        else
            create_database "$db" || echo "Aviso: no se ha creado la base $db. Creala despues en la pestaña Bases de datos."
        fi
        # Cargar proyecto desde el buscador de bases encuentra la carpeta aunque aun no haya configuracion
        remember_project "$db" "$folder"
    fi

    hosts_fake cargar "$domain" || return 1
    if [ "$PS_RELOAD" -eq 1 ] && [ -f /opt/lampp/logs/httpd.pid ]; then
        echo "Recargando Apache para aplicar el vhost y el certificado..."
        run sudo /opt/lampp/lampp reloadapache > /dev/null || { echo "No se ha podido recargar Apache. Reinicia la version activa."; return 1; }
    fi
    echo "Proyecto nuevo listo: https://$domain -> $HTDOCS_DIR/$folder$([ -n "$db" ] && echo " (base $db)")"
}

# Usuario con el que se ejecuta Apache en una version: fichero donde añadirlo|User|Group. En XAMPP
# el que manda es el ultimo, el de apache2/conf/httpd.conf (incluido al final de etc/httpd.conf)
function apache_user_conf() {
    python3 -I - "$1" <<'EOF'
import os, re, sys
base = sys.argv[1]
state = {"conf": os.path.join(base, "etc/httpd.conf"), "user": "", "group": ""}
def walk(path, depth=0):
    try:
        lines = open(path, errors="replace").read().splitlines()
    except OSError:
        return
    for line in lines:
        s = line.strip()
        m = re.match(r"(User|Group)\s+(\S+)", s)
        if m:
            state[m.group(1).lower()] = m.group(2)
            continue
        m = re.match(r"Include(?:Optional)?\s+\"?([^\"\s]+)\"?", s)
        if m and depth < 2 and m.group(1).endswith("apache2/conf/httpd.conf"):
            p = m.group(1)
            if p.startswith("/opt/lampp/"):
                p = os.path.join(base, p[len("/opt/lampp/"):])
            elif not p.startswith("/"):
                p = os.path.join(base, p)
            if os.path.isfile(p):
                state["conf"] = p
                walk(p, depth + 1)
walk(state["conf"])
print("%s|%s|%s" % (state["conf"], state["user"], state["group"]))
EOF
}

# Como en el manual: Apache se ejecuta con el usuario de la sesion (User/Group al final de su
# httpd.conf) para que la cache y los ficheros que crean las webs sean tuyos. Solo lo añade si
# hace falta; devuelve 0 si lo ha cambiado (hay que reiniciar Apache).
function ensure_web_user() {
    local dir=$1 conf user group
    local web_user=$(web_user_name) web_group
    [ -n "$web_user" ] && [ "$web_user" != root ] && [ -f "$dir/etc/httpd.conf" ] || return 1
    web_group=$(id -gn "$web_user")
    IFS='|' read -r conf user group <<< "$(apache_user_conf "$dir")"
    [ "$user" == "$web_user" ] && [ "$group" == "$web_group" ] && return 1

    echo "Apache de $(basename "$dir") se ejecuta como ${user:-daemon}:${group:-daemon}: se cambia a $web_user:$web_group en $conf"
    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] User $web_user / Group $web_group al final de $conf"
    else
        printf '\nUser %s\nGroup %s\n' "$web_user" "$web_group" | sudo tee -a "$conf" > /dev/null || return 1
    fi
    return 0
}

