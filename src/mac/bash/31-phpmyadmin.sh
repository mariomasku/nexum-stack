# ===========================================================================
# phpMyAdmin: actualizar el de una version
# ===========================================================================
#@incluir comun/phpmyadmin/pma_for_php.sh

#@incluir comun/phpmyadmin/pma_sum.sh
#@incluir comun/phpmyadmin/update_pma.sh

# Versiones de antes de la 1.39.3 que siguen en /Applications: el gestor ya no las arranca como root.
# Se avisa (en Terminal; la ventana lo dice en sus avisos) y el panel ofrece pasarlas
if [ -z "$TEST_DIR" ] && [ "$DRY" -eq 0 ] && [[ "$1" != gui-* ]] && [ "$1" != migrar ] && [ "$1" != instalar-gestor ] \
        && [ "$1" != construir-pila ] && [ -t 1 ] && [ -n "$(legacy_dirs)" ]; then
    echo "Aviso: hay versiones en $LEGACY_DIR de antes de la 1.39.3, que el gestor ya no arranca como administrador." >&2
    echo "Pasalas a $BASE_DIR (de root) con: nexum migrar" >&2
    if [ -z "$1" ] && ui_yesno "Las versiones de antes de la 1.39.3 estan en $LEGACY_DIR, donde puede escribir el grupo admin (tu usuario), y ya no se arrancan como administrador.\n\nSe pasan a $BASE_DIR (de root) con sus BBDD, proyectos, vhosts y certificados; en $LEGACY_DIR queda un enlace a cada una. Pide tu contraseña de administrador.\n\n¿Pasarlas ahora?"; then
        gestor_migrate
    fi
fi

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

# Nginx (pestaña Nginx): lo del Mac. El PHP-FPM de la versión activa (/Applications/XAMPP), lo que hace
# falta para compilarlo (las herramientas de Xcode y pcre2 y openssl@3 de Homebrew, con tu usuario) y la
# confianza del navegador
NGINX_PHP_SOCK=$LINK/xamppfiles/var/run/php-fpm.sock

function nginx_deps_missing() {
    return 1
}

function nginx_build_deps() {
    local f missing=()
    echo "Lo que hace falta para compilar Nginx (las herramientas de Xcode; pcre2 y openssl@3 de Homebrew)"
    [ "$DRY" -eq 1 ] && { echo "  [simulacion] brew install de los que falten"; return 0; }
    if ! xcode-select -p > /dev/null 2>&1; then
        echo "  Faltan las herramientas de línea de órdenes de Xcode: xcode-select --install, y vuelve a probar"
        return 1
    fi
    command -v brew > /dev/null || { echo "  Falta Homebrew (brew.sh): instálalo y vuelve a probar"; return 1; }
    for f in pcre2 openssl@3; do
        brew_quiet list --versions "$f" > /dev/null 2>&1 || missing+=("$f")
    done
    [ ${#missing[@]} -eq 0 ] && { echo "  Ya estan todas instaladas"; return 0; }
    echo "  Se instalan con Homebrew: ${missing[*]}"
    { brew_quiet install --quiet "${missing[@]}" 2>&1 > /dev/null; } | brew_filter >&2
    [ "${PIPESTATUS[0]}" -eq 0 ] || { echo "  No se han podido instalar con Homebrew: ${missing[*]}"; return 1; }
}

# (con pcre2 y openssl@3 de Homebrew)
function nginx_build_flags() {
    local pcre ssl
    pcre=$(brew_quiet --prefix pcre2 2> /dev/null) && ssl=$(brew_quiet --prefix openssl@3 2> /dev/null) \
        || { echo "No están pcre2 y openssl@3 de Homebrew"; return 1; }
    NGINX_BUILD_FLAGS=(--with-cc-opt="-I$pcre/include -I$ssl/include" --with-ld-opt="-L$pcre/lib -L$ssl/lib")
}

# Safari y Chrome aceptan sin aviso el certificado de <nombre>.localhost: va a tus ajustes de confianza
# del llavero, solo para servidores (ssl), como el de *.docker.local
function nginx_trust() {
    local host=$1 crt=$NGINX_DIR/certs/$1.crt
    # (en las pruebas, nunca en el llavero de verdad)
    [ -n "$TEST_DIR" ] && return 0
    [ -f "$crt" ] || [ "$DRY" -eq 1 ] || return 0
    if [ "$DRY" -eq 0 ] && security verify-cert -c "$crt" -p ssl -s "$host" > /dev/null 2>&1; then
        return 0
    fi
    echo "El Mac te pide la contraseña para que el navegador acepte el certificado de $host..."
    if ! run security add-trusted-cert -r trustRoot -p ssl -k "$HOME/Library/Keychains/login.keychain-db" "$crt"; then
        echo "No se ha cambiado (¿has cancelado la contraseña?): pulsa «Confiar» en la pestaña Nginx"
        return 0
    fi
    echo "El navegador acepta el certificado de $host (Safari, Chrome; Firefox, si usa los certificados del Mac)"
}
#@incluir comun/phpmyadmin/nginx_get.sh
