# ===========================================================================
# phpMyAdmin: actualizar el de una version
# ===========================================================================
#@incluir comun/phpmyadmin/pma_for_php.sh

#@incluir comun/phpmyadmin/pma_sum.sh
#@incluir comun/phpmyadmin/update_pma.sh

# Proyectos de Node (Astro, Next, Nuxt, SvelteKit, Vite...): carpetas de htdocs con su package.json, cada
# una con su propio servidor en 127.0.0.1, siempre con tu usuario (nunca root ni sudo). En Desarrollo, con
# el servidor del proyecto; Compilado, como en produccion: es el unico que se comparte por el tunel, porque
# el proxy no deja pasar ficheros ocultos (/node_modules/.vite) y asi el codigo fuente no sale del equipo.
NODE_DIR=$LOG_DIR/node
NODE_RUN_DIR=$NODE_DIR/proyectos
NODE_DEFAULT_MAJOR=26
NODE_PORT_FROM=4321
NODE_PORT_TO=4399

# P|carpeta|tipo|parado o marcha|modo|direccion|Node que pide (26, o 24+ si vale de ahi en adelante)|
# dependencias instaladas (1/0)|scripts (d de dev, b de build, s de start). Con una carpeta, solo esa.
# No son de Node las webs de PHP que usan npm para sus estilos (wp-config.php, index.php, artisan)
NODE_LIST_PY='
import json, os, re, subprocess, sys
htdocs, run = sys.argv[1:3]
only = sys.argv[3] if len(sys.argv) > 3 else None
KINDS = (("astro", "Astro"), ("next", "Next"), ("nuxt", "Nuxt"), ("@sveltejs/kit", "SvelteKit"), ("vite", "Vite"))


def need(d, pkg):
    for name in (".nvmrc", ".node-version"):
        try:
            with open(os.path.join(d, name), encoding="utf-8") as f:
                m = re.match(r"v?(\d+)", f.read(40).strip())
        except (OSError, UnicodeError):
            m = None
        if m:
            return m.group(1)
    engines = pkg.get("engines")
    text = str(engines.get("node") or "") if isinstance(engines, dict) else ""
    m = re.search(r"\d+", text)
    if not m:
        return ""
    return m.group(0) + ("+" if text.strip().startswith(">") else "")


def running(name):
    conf = {}
    try:
        with open(os.path.join(run, name + ".conf"), encoding="utf-8") as f:
            for line in f:
                k, _, v = line.rstrip("\n").partition("=")
                conf[k] = v
        out = subprocess.run(["ps", "-o", "lstart=", "-p", conf["PID"]], capture_output=True, text=True,
                             env={"LC_ALL": "C", "PATH": "/usr/bin:/bin"}, timeout=5).stdout.strip()
    except (OSError, KeyError, ValueError, subprocess.SubprocessError):
        return None
    return conf if out and out == conf.get("LSTART") else None


try:
    names = [only] if only else sorted(os.listdir(htdocs), key=str.lower)
except OSError:
    names = []
for name in names:
    d = os.path.join(htdocs, name)
    if not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9 ._-]*", name) or os.path.islink(d):
        continue
    if any(os.path.exists(os.path.join(d, f)) for f in ("wp-config.php", "index.php", "artisan")):
        continue
    try:
        with open(os.path.join(d, "package.json"), encoding="utf-8") as f:
            pkg = json.load(f)
    except (OSError, ValueError):
        continue
    if not isinstance(pkg, dict):
        continue
    deps = {}
    for key in ("dependencies", "devDependencies"):
        if isinstance(pkg.get(key), dict):
            deps.update(pkg[key])
    scripts = pkg.get("scripts") if isinstance(pkg.get("scripts"), dict) else {}
    kind = next((label for dep, label in KINDS if dep in deps), "")
    if not kind and not ("dev" in scripts or "start" in scripts):
        continue
    conf = running(name)
    print("|".join(("P", name, kind or "Node", "marcha" if conf else "parado", conf.get("MODE", "") if conf else "",
                    "http://127.0.0.1:%s" % conf["PORT"] if conf and conf.get("PORT", "").isdigit() else "",
                    need(d, pkg), "1" if os.path.isdir(os.path.join(d, "node_modules")) else "0",
                    ("d" if "dev" in scripts else "") + ("b" if "build" in scripts else "") + ("s" if "start" in scripts else ""))))
'

#@incluir comun/phpmyadmin/node_lines.sh
#@incluir comun/phpmyadmin/node_log.sh

# Nginx (pestaña Nginx): lo de Linux. El PHP-FPM de la versión activa (/opt/lampp), lo que hace falta
# para compilarlo (paquetes de apt: con sudo, solo si falta alguno) y la confianza del navegador
NGINX_PHP_SOCK=$LAMPP_LINK/var/run/php-fpm.sock
NGINX_BUILD_DEPS="gcc make libpcre2-dev libssl-dev zlib1g-dev"

# ¿Falta algún paquete para compilar Nginx? (entonces nginx-instalar pide la contraseña)
function nginx_deps_missing() {
    local p
    for p in $NGINX_BUILD_DEPS; do
        dpkg-query -W -f='${Status}' "$p" 2> /dev/null | grep -q "install ok installed" || return 0
    done
    return 1
}

function nginx_build_deps() {
    echo "Lo que hace falta para compilar Nginx ($NGINX_BUILD_DEPS)"
    [ "$DRY" -eq 1 ] && { echo "  [simulacion] apt-get install de los que falten"; return 0; }
    nginx_deps_missing || { echo "  Ya estan todas instaladas"; return 0; }
    # shellcheck disable=SC2086
    apt_install $NGINX_BUILD_DEPS
}

# (en Linux, con las librerías del sistema)
function nginx_build_flags() {
    return 0
}

# Chrome, Chromium y Firefox aceptan sin aviso el certificado de <nombre>.localhost: va a sus almacenes
# con confianza P (la de un servidor, no la de una CA), como el de *.docker.local
function nginx_trust() {
    local host=$1 crt=$NGINX_DIR/certs/$1.crt nick="lvm-instalador nginx $1" d i n=0
    # (en las pruebas, nunca en los navegadores de verdad)
    [ -n "$TEST_DIR" ] && return 0
    [ -f "$crt" ] || [ "$DRY" -eq 1 ] || return 0
    if ! command -v certutil > /dev/null; then
        echo "Para que Chrome y Firefox acepten $host sin aviso falta certutil: sudo apt install libnss3-tools"
        return 0
    fi
    for d in "$HOME/.pki/nssdb" "$HOME"/snap/chromium/current/.pki/nssdb "$HOME"/.mozilla/firefox/*/ \
             "$HOME"/snap/firefox/common/.mozilla/firefox/*/; do
        d=${d%/}
        [ -f "$d/cert9.db" ] || continue
        for i in 1 2 3 4 5; do
            no_tty certutil -L -d "sql:$d" -n "$nick" > /dev/null 2>&1 || break
            run no_tty certutil -D -d "sql:$d" -n "$nick" || break
            [ "$DRY" -eq 0 ] || break
        done
        run no_tty certutil -A -d "sql:$d" -n "$nick" -t "P,," -i "$crt" && n=$((n + 1))
    done
    [ $n -gt 0 ] && echo "El navegador acepta el certificado de $host (si Chrome estaba abierto, cierralo y vuelve a abrirlo)"
    return 0
}
#@incluir comun/phpmyadmin/nginx_get.sh
