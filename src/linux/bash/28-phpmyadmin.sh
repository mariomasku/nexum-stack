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

# Tareas de la ventana (LVM_TAREA=1): lo que cambia algo pide la contraseña de administrador antes de
# empezar, no a mitad. Si se cancela, no se ha hecho nada (antes, lo hecho hasta el primer sudo se
# quedaba: el enlace de un proyecto al desmontarlo, por ejemplo). Lo que nunca la necesita, sin pedirla
if [ "${LVM_TAREA:-}" == 1 ]; then
    case "$1" in
        gui-*|node-*|exportar-bd|descargar-bd|exportar-proyecto|docker-registros|construir-pila|version|--version|-v|acerca|about|novedades|procesos|limpieza|copias-ficheros|manual|nginx-usar|nginx-arrancar|nginx-parar|nginx-reiniciar|nginx-anadir|nginx-quitar|nginx-puertos|nginx-registro|nginx-confiar) ;;
        # (el tunel, los repositorios y la rama de un proyecto, solo con tu usuario; borrar una BBDD, solo con el MariaDB en marcha)
        tunel-abrir|tunel-instalar|tunel-cerrar|repo-traer|rama-proyecto|borrar-bd|borrar-bd-marcadas|marcar-bd) ;;
        # (el administrador de pruebas: solo un ajuste de ~/.nexum)
        admin-pruebas) ;;
        # (Nginx: con tu usuario; instalarlo, solo si en Linux falta algun paquete para compilarlo)
        nginx-instalar) nginx_deps_missing && { sudo_first || exit 130; } ;;
        # (WP-CLI en las imagenes de PHP de Docker: un ajuste de ~/.nexum y las imagenes, con Docker sin root)
        docker-wp-cli) ;;
        # (PostgreSQL y Nginx de Docker: Docker sin root y ficheros de ~/.nexum)
        docker-postgres) ;;
        # (la copia de las BBDD de Docker: Docker sin root (o Docker Desktop) y ~/nexum-backups)
        docker-copia) ;;
        docker-nginx) ;;
        # (confiar: solo los almacenes de certificados de tus navegadores)
        docker-web) [ "$2" == confiar ] || { sudo_first || exit 130; } ;;
        # (importar-bd: solo si va a vaciar la cache de una tienda con ficheros de Apache)
        importar-bd) import_need_root "${@:4}" && { sudo_first || exit 130; } ;;
        # (copias: solo vaciar, y solo si hay copias de root que tu usuario no puede borrar)
        copias) [ "$2" == vaciar ] && copies_need_root && { sudo_first || exit 130; } ;;
        # (limpiar y limpiar-proyecto: solo si algo de lo que se va a limpiar es de root)
        limpiar) clean_need_root "${@:2}" && { sudo_first || exit 130; } ;;
        limpiar-proyecto) clean_project_need_root "${@:2}" && { sudo_first || exit 130; } ;;
        # (vhosts-sin-carpeta: solo quitar los cambia)
        vhosts-sin-carpeta) [ "$2" == quitar ] && { sudo_first || exit 130; } ;;
        *) sudo_first || exit 130 ;;
    esac
fi

case "$1" in
    "")
        # Abierto desde un acceso del menu de una version anterior (1.8 o antes abrian el panel en
        # GNOME Terminal, y GNOME puede seguir lanzando esa orden de su cache aunque el acceso ya
        # este al dia): si hay ventana, se abre la ventana y se cierra la terminal
        if [ "$DRY" -eq 0 ] && [ "$(ps -o sid= -p $$ 2> /dev/null | tr -d ' ')" == "$$" ] \
            && { [ -n "$DISPLAY" ] || [ -n "$WAYLAND_DISPLAY" ]; } && gui_available; then
            update_launchers
            setsid "$SELF" ventana < /dev/null > /dev/null 2>&1 &
            exit 0
        fi
        panel
        ;;
    instalar|instalador|install|panel)
        shift
        if [ $# -eq 0 ]; then
            offer_command_install
            panel_install
            [ "$UI" == "whiptail" ] && clear
        else
            cli_install "$@"
        fi
        ;;
    use) use_lampp "$2" ;;
    list) list_lampp ;;
    list-db) list_databases ;;
    status|estado) echo -e "$(status_text)" ;;
    disable) disable_lampp ;;
    remove|desinstalar) cli_remove "$2" "$3" ;;
    # (--al-iniciar: la abre el acceso de inicio de la sesion; con el icono junto al reloj, se queda en el)
    ventana|gui|ventana-nueva) [ "$2" == --al-iniciar ] && export LVM_AL_INICIAR=1; gui_open ;;
    arrancar|start) control_lampp start ;;
    parar|stop) control_lampp stop ;;
    reiniciar|restart) control_lampp restart ;;
    gui-datos) gui_data ;;
    gui-vuelta) gui_round ;;
    gui-bandeja) gui_tray ;;
    gui-paquete) gui_package ;;
    gui-ramas) gui_branches ;;
    gui-fechas) gui_php_dates ;;
    gui-docker) gui_docker ;;
    docker-instalar) docker_install ;;
    docker-crear) shift; docker_create "$@" ;;
    docker-arrancar|docker-parar|docker-registros|docker-borrar) docker_action "${1#docker-}" "$2" "$3" ;;
    docker-nuevo) shift; docker_web_create "$@" ;;
    docker-php-anadir) docker_web_add "$2" "$3" ;;
    docker-php-añadir) docker_web_add "$2" "$3" ;;
    docker-php-quitar) docker_web_remove "$2" "$3" ;;
    docker-php-elegir) docker_web_switch "$2" "$3" ;;
    docker-pasar) docker_pass "$2" "$3" ;;
    docker-parar-todo) docker_stop_all ;;
    docker-web) shift; docker_web_command "$@" ;;
    tunel) tunnel_status ;;
    tunel-instalar) tunnel_install ;;
    tunel-abrir) shift; tunnel_open "$@" ;;
    tunel-cerrar) tunnel_close ;;
    node-arrancar) shift; node_start "$@" ;;
    node-parar) node_stop "$2" ;;
    node-registro) node_log "$2" ;;
    gui-node) gui_node ;;
    gui-nginx) gui_nginx ;;
    nginx-usar|nginx-instalar|nginx-arrancar|nginx-parar|nginx-reiniciar|nginx-anadir|nginx-quitar|nginx-puertos|nginx-registro|nginx-confiar) nginx_command "$@" ;;
    docker-php) docker_set_php "$2" "$3" ;;
    docker-usuario-pruebas) docker_test_admin "$2" ;;
    docker-imagen) docker_update_image "$2" ;;
    docker-wp-cli) docker_wp_cli_command "$2" "$3" ;;
    docker-postgres) shift; docker_pg_command "$@" ;;
    docker-copia) docker_backup_all ;;
    docker-recuperar) shift; docker_recover "$@" ;;
    docker-nginx) shift; docker_nginx_command "$@" ;;
    docker-contenedor) docker_container_action "$2" "$3" ;;
    docker-imagenes) docker_image_action "$2" "$3" ;;
    docker-volumen-borrar) docker_volume_remove "$2" ;;
    gui-docker-estadisticas) gui_docker_stats ;;
    gui-bbdd-tamanos) gui_db_sizes ;;
    gui-proyectos-tamanos) gui_project_sizes "$2" ;;
    gui-parches) gui_patches "$2" ;;
    gui-al-dia) gui_up_to_date "$2" ;;
    gui-crear-acceso) write_launcher ;;
    gui-bd-comprobar) gui_db_check ;;
    importar-bd) import_database "$2" "$3" "${@:4}" ;;
    crear-bd) create_database "$2" ;;
    borrar-bd) drop_database "$2" "$3" ;;
    marcar-bd) db_mark_drop "$2" "$3" "$4" ;;
    borrar-bd-marcadas) drop_marked_databases "$2" ;;
    exportar-bd|descargar-bd) export_database "$2" "$3" "$4" ;;
    copiar-bd) shift; copy_database "$@" ;;
    gui-bd-info) gui_db_info "$2" ;;
    gui-proyectos) gui_projects ;;
    vincular-bd) link_database "$2" "$3" "$4" ;;
    actualizar-proyecto) shift; project_update "$@" ;;
    gui-proyecto-git) gui_project_git "$2" ;;
    exportar-proyecto) shift; project_export "$@" ;;
    gui-exportar-proyecto) gui_project_export "$2" ;;
    cargar-proyecto) load_project "$2" "$3" "$4" ;;
    desmontar-proyecto) unload_project ;;
    borrar-proyecto) shift; delete_project "$@" ;;
    usuario-pruebas) test_admin "$2" "$3" ;;
    admin-pruebas) shift; test_admin_config "$@" ;;
    montar-proyecto) mount_project "$2" "$3" "$4" "$5" "$6" ;;
    rama-proyecto) project_branch "$2" "$3" "$4" ;;
    gui-ramas-proyecto) gui_project_branches "$2" ;;
    vaciar-cache)
        if [ "$2" == "--bd" ]; then ps_clear_cache_db "$3"; else ps_clear_cache "$2"; fi
        ;;
    wp-config) wp_config "$2" "$3" ;;
    gui-hosts) gui_hosts ;;
    gui-servicios) gui_services ;;
    servicio) service_control "$2" "$3" ;;
    asegurar) secure_command "$2" ;;
    construir-pila)
        # (solo lo lanza install_stack, con sudo -u nexum-build: las variables, en un fichero de root)
        if [ "$(id -un)" != "$BUILD_USER" ] || [ ! -f "$2" ] || [ "$(stat -c %u "$2")" != 0 ]; then
            echo "construir-pila solo lo usa install_stack"
            exit 1
        fi
        # shellcheck disable=SC1090  # (el fichero lo pasa quien llama)
        . "$2"
        cd "$build" || exit 1
        function stack_fail() { stack_child_fail; }
        STEP_LOG="" STEP_DESC=""
        stack_build_phase
        ;;
    barrera-web|barrera-webs) cross_site_command "$2" "$3" ;;
    correo) mail_command "$2" "$3" ;;
    reparar-bd-sistema) repair_db_system "$2" ;;
    arreglar-certificados) fix_certs ;;
    confiar-certificados) browser_trust "$2" ;;
    actualizar-phpmyadmin) update_pma "$2" ;;
    cerrar-procesos) close_processes "$2" ;;
    procesos) lampp_processes | awk -F'|' '{ printf "%-8s %-8s %-12s %-10s %s\n", $2, $3, $4, ($5 == "?" ? "anterior" : $5), $7 ($6 == 1 ? "  <- sobra" : "") }' ;;
    hosts-falsear) hosts_fake_one "$2" "$3" ;;
    media-produccion) media_proxy "$2" "$3" ;;
    media-proyecto) media_project "$2" "$3" "$4" ;;
    gui-wp-produccion) gui_wp_prod "$2" ;;
    ps-imagenes) ps_images "$2" "$3" ;;
    hosts-enlace) hosts_fix_link ;;
    nuevo-dominio) new_custom_domain "$2" "$3" "$4" ;;
    vhosts|editar-vhosts) edit_vhosts "$2" ;;
    hosts|editar-hosts) edit_hosts "$2" "$3" ;;
    add) register_lampp "$2" ;;
    add-php) UI=text; install_plan "php:$2" ;;
    rehacer|actualizar) cli_rebuild "$2" "$3" ;;
    github) shift; github_command "$@" ;;
    github-conectar) github_connect "$2" ;;
    github-desconectar) github_disconnect ;;
    github-llavero-instalar) github_keyring_install ;;
    repos) shift; repos_list "$@" ;;
    repo-traer) repo_fetch "$2" "$3" ;;
    docker-bd) docker_db_mode "$2" "$3" "$4" ;;
    docker-reposo) shift; docker_idle_command "$@" ;;
    componentes) components_check "$2" ;;
    piezas-danadas) gui_broken ;;
    componentes-actualizar) components_update "$2" ;;
    actualizar-a) upgrade_to "$2" "$3" "$4" ;;
    descargas) downloads_command "$2" ;;
    add-xampp) ( install_xampp "$2" ) ;;
    version|--version|-v) echo "$APP_NAME $APP_VERSION" ;;
    acerca|about) echo -e "$(about_text)" ;;
    novedades) changes_text ;;
    copias) copies_command "$2" ;;
    copias-ficheros) copies_files_command "$2" ;;
    limpieza) clean_list ;;
    gui-limpieza) clean_measure "${CLEAN_KEYS[@]}" | cut -d'|' -f1-4 ;;
    limpiar) shift; clean_command "$@" ;;
    gui-limpiar-proyecto) gui_clean_project "$2" ;;
    limpiar-proyecto) shift; clean_project_command "$@" ;;
    manual) shift; manual_command "$@" ;;
    vhosts-sin-carpeta) vhosts_orphans "$2" ;;
    -h|--help|--ayuda) sed -n '3,/^$/p' "$SELF" | sed 's/^# \{0,1\}//' ;;
    *) echo "Accion desconocida: $1 (usa --ayuda)"; exit 1 ;;
esac
#@manual linux
