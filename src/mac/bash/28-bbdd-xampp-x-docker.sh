# ===========================================================================
# BBDD de XAMPP-X en Docker (en vivo)
# ===========================================================================
# Un WordPress o una tienda PrestaShop de Docker puede usar la BBDD de una version XAMPP-X en vivo: la
# misma que web.local, sin copias. Su MariaDB (si no esta en marcha, solo ella, con tu usuario y en otro puerto de 127.0.0.1: no
# choca con la de la version activa en el 3306) y, en la red de Docker, un puente hasta su puerto en el
# Mac (socat, de la imagen de MariaDB, por host.docker.internal: Docker Desktop no llega a los sockets
# del Mac). Si cambia el puerto (al activar esa version, pasa al 3306), se rehace el puente: la
# configuracion del proyecto no cambia. El proyecto entra con el usuario y la contraseña de su
# wp-config.php (o de su parameters.php o settings.inc.php), los mismos que con web.local. Una tienda
# guarda su dominio en la BBDD, que no se toca: sigue en el suyo de verdad, y el Apache de Docker se lo
# cambia por el de Docker en lo que entra y en lo que sale (docker_web_ps_live)
LAMPP_BD_BRIDGE_IMAGE=mariadb:11.8
LAMPP_BD_MARK_DIR=$DOCKER_DIR/lampp-bd
LAMPP_BD_PORTS="3310 3399"

# (cada version tiene sus BBDD)
function lampp_bd_owner() {
    echo "$1"
}

function lampp_bd_xdir() {
    echo "$BASE_DIR/XAMPP-$1/xamppfiles"
}

function lampp_bd_data() {
    echo "$(lampp_bd_xdir "$1")/var/mysql"
}

function lampp_bd_bridge() {
    echo "nexum-lampp-bd-${1//./-}"
}

# ¿Responde la MariaDB de esa version en su socket?
function lampp_bd_alive() {
    db_socket_alive "$(lampp_bd_data "$1")/mysql.sock"
}

# Su puerto: el apuntado si la arranco Docker; si no, el de siempre
function lampp_bd_port() {
    local p
    p=$(head -c 10 "$LAMPP_BD_MARK_DIR/$1" 2> /dev/null | tr -d ' \n')
    [[ "$p" =~ ^[0-9]{4,5}$ ]] && echo "$p" || echo "$PORT_MYSQL"
}

# Un puerto libre para la MariaDB de una version que arranca Docker (ni de otra apuntada ni ocupado)
function lampp_bd_free_port() {
    local p used
    used=$(cat "$LAMPP_BD_MARK_DIR"/* 2> /dev/null; netstat -an -p tcp 2> /dev/null | awk '$NF == "LISTEN" { n = split($4, a, "."); print a[n] }')
    for p in $(seq $LAMPP_BD_PORTS); do
        grep -qx "$p" <<< "$used" || { echo "$p"; return 0; }
    done
    return 1
}

# La MariaDB de una version, en marcha: si no lo esta, se arranca solo ella, con tu usuario y en otro
# puerto de 127.0.0.1, y se apunta en LAMPP_BD_MARK_DIR (asi no se cierra al arrancar otra version ni al
# parar XAMPP-X)
function lampp_bd_up() {
    local f=$1 x data port i
    x=$(lampp_bd_xdir "$f") data=$(lampp_bd_data "$f")
    lampp_bd_alive "$f" && return 0
    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] MariaDB de XAMPP-$f en otro puerto de 127.0.0.1, para Docker"
        return 0
    fi
    [ -d "$data" ] && [ -x "$x/mysql/bin/mariadbd" ] || { echo "XAMPP-$f no tiene MariaDB ($x)"; return 1; }
    port=$(lampp_bd_free_port) || { echo "No hay ningun puerto libre para la MariaDB de XAMPP-$f"; return 1; }
    echo "Arrancando la MariaDB de XAMPP-$f para Docker (en 127.0.0.1:$port)..."
    mkdir -p -m 700 "$LAMPP_BD_MARK_DIR" && echo "$port" > "$LAMPP_BD_MARK_DIR/$f" || return 1
    # (con tu usuario, como la de XAMPP-X; aparte de esta tarea: sigue al terminar)
    ( cd "$x/mysql" && /usr/bin/nohup ./bin/mariadbd --defaults-file="$x/etc/my.cnf" --port="$port" \
        --bind-address=127.0.0.1 < /dev/null > /dev/null 2>&1 & )
    for i in $(seq 300); do
        lampp_bd_alive "$f" && return 0
        sleep 0.2
    done
    rm -f "$LAMPP_BD_MARK_DIR/$f"
    echo "La MariaDB de XAMPP-$f no ha arrancado (¿la tiene otro programa?). Lo ultimo de su registro:"
    tail -8 "$data/mysqld.err" 2> /dev/null | sed 's/^/  /'
    return 1
}

# El puente de la red de Docker hasta su puerto en el Mac (nexum-lampp-bd-8-4-27, en el 3306). Si el
# puerto ha cambiado, se rehace
function lampp_bd_bridge_up() {
    local f=$1 name port
    name=$(lampp_bd_bridge "$f") port=$(lampp_bd_port "$f")
    [ "$DRY" -eq 1 ] && { echo "  [simulacion] puente $name hasta host.docker.internal:$port"; return 0; }
    [ "$(dk inspect -f '{{.State.Running}} {{index .Config.Labels "nexum.lampp-bd-puerto"}}' "$name" 2> /dev/null)" == "true $port" ] && return 0
    dk rm -f "$name" > /dev/null 2>&1
    docker_net || return 1
    dk run -d --name "$name" --network nexum --restart no --label "nexum.lampp-bd=$f" --label "nexum.lampp-bd-puerto=$port" \
        --entrypoint socat "$LAMPP_BD_BRIDGE_IMAGE" TCP-LISTEN:3306,fork,reuseaddr "TCP:host.docker.internal:$port" > /dev/null
}

# Proyectos de Docker en marcha que usan la BBDD de esa version (menos el segundo argumento)
function lampp_bd_users() {
    local f=$1 skip=$2 p up
    up=$(dk ps --format '{{.Names}}' 2> /dev/null)
    for p in $(docker_web_projects); do
        [ "$p" != "$skip" ] && [ "$(docker_conf "$p" LAMPP_BD)" == "$f" ] && grep -qE "^nexum-$p-php[0-9]{2}\$" <<< "$up" && echo "$p"
    done
}

# La MariaDB que arranco Docker para esa version (solo si de verdad es ella: su .pid y su puerto)
function lampp_bd_stop_own() {
    local f=$1 data pid port
    data=$(lampp_bd_data "$f") port=$(lampp_bd_port "$f")
    pid=$(head -c 20 "$data/mysqld.pid" 2> /dev/null | tr -d ' \n')
    [[ "$pid" =~ ^[0-9]+$ ]] && [ "$pid" -gt 1 ] || return 0
    [[ " $(ps -ww -o command= -p "$pid" 2> /dev/null) " == *" --port=$port "* ]] || return 0
    kill "$pid" 2> /dev/null
    local i
    for i in $(seq 150); do lampp_bd_alive "$f" || break; sleep 0.2; done
    return 0
}

# Cuando ya no la usa ningun proyecto en marcha: fuera su puente y, si la arranco Docker, su MariaDB
# lampp_bd_release <version> [proyecto que se para]
function lampp_bd_release() {
    local f=$1 slug=$2
    [ -n "$f" ] || return 0
    [ -n "$(lampp_bd_users "$f" "$slug")" ] && return 0
    [ "$DRY" -eq 1 ] && { echo "  [simulacion] fuera el puente de XAMPP-$f (y su MariaDB, si la arranco Docker)"; return 0; }
    dk rm -f "$(lampp_bd_bridge "$f")" > /dev/null 2>&1
    [ -f "$LAMPP_BD_MARK_DIR/$f" ] || return 0
    lampp_bd_stop_own "$f"
    rm -f "$LAMPP_BD_MARK_DIR/$f"
    echo "MariaDB de XAMPP-$f parada (ya no la usa ningun proyecto de Docker)"
}

# Antes de arrancar XAMPP-X con esa version: si su MariaDB la tenia Docker (en otro puerto), se para para
# que arranque la normal; despues, lampp_bd_retarget lleva su puente al 3306
function lampp_bd_handover() {
    local f=${1##*/XAMPP-}
    [ -n "$f" ] && [ -f "$LAMPP_BD_MARK_DIR/$f" ] || return 0
    [ "$DRY" -eq 1 ] && { echo "  [simulacion] la MariaDB de XAMPP-$f que tenia Docker pasa a la de XAMPP-X"; return 0; }
    echo "La MariaDB de XAMPP-$f la tenia Docker: pasa a la de XAMPP-X"
    lampp_bd_stop_own "$f"
    rm -f "$LAMPP_BD_MARK_DIR/$f"
}

# Despues de arrancar XAMPP-X: el puente de esa version, a su puerto de siempre (si lo usa Docker)
function lampp_bd_retarget() {
    local f=${1##*/XAMPP-}
    [ -n "$f" ] && [ -n "$(lampp_bd_users "$f")" ] || return 0
    lampp_bd_bridge_up "$f"
}

# Al parar XAMPP-X: si algun proyecto de Docker en marcha usaba la BBDD de esta version, vuelve su MariaDB
# (en otro puerto, para Docker) y su puente
function lampp_bd_keep() {
    local f=${1##*/XAMPP-}
    [ -n "$f" ] && [ -n "$(lampp_bd_users "$f")" ] || return 0
    echo "Algun proyecto de Docker usa la BBDD de XAMPP-$f: su MariaDB sigue para el (en otro puerto)"
    lampp_bd_up "$f" && lampp_bd_bridge_up "$f"
}

#@incluir comun/bbdd-lampp-docker/lampp_bd_creds.sh
# docker-bd <nombre> lampp <version> | docker: la BBDD de un WordPress de Docker, en vivo la de esa
# version XAMPP-X (la misma que web.local) o su copia en la MariaDB comun de Docker (la de antes, que no
# se borra al pasar a LAMPP)
function docker_db_mode() {
    local slug=$1 mode=$2 v=$3 dir creds user db pass owner was shop=""
    docker_web_project "$slug" || { echo "No hay ningun proyecto en Docker (con el Apache de Docker) con el nombre $slug"; return 1; }
    dir=$DOCKER_DIR/$slug
    case $mode in
        lampp)
            [ "$(docker_conf "$slug" TIPO)" == wp ] || [ "$(docker_conf "$slug" TIPO)" == ps ] \
                || { echo "Solo un WordPress o una tienda PrestaShop"; return 1; }
            valid_version_name "$v" && [ -d "$BASE_DIR/XAMPP-$v" ] || { echo "No existe la version XAMPP-$v"; return 1; }
            owner=$(lampp_bd_owner "$v")
            creds=$(lampp_bd_creds "$(docker_conf "$slug" CARPETA)") || { echo "No se puede leer el usuario y la base de la configuracion de $(docker_conf "$slug" CARPETA)"; return 1; }
            user=${creds%%|*} db=$(head -1 <<< "$creds" | cut -d'|' -f2) pass=$(sed -n 2p <<< "$creds")
            echo "$slug: BBDD $db de XAMPP-$owner, en vivo (la misma que web.local; la copia de Docker se queda)"
            [ "$DRY" -eq 1 ] && return 0
            # (una tienda sigue en su dominio de verdad: se lee de su BBDD antes de cambiar nada)
            if [ "$(docker_conf "$slug" TIPO)" == ps ]; then
                lampp_bd_up "$owner" && lampp_bd_bridge_up "$owner" || return 1
                shop=$(lampp_bd_shop_domain "$owner" "$db" "$user" "$pass")
                [ -n "$shop" ] || { echo "No se ha podido leer el dominio de la tienda en $db (tabla shop_url): mira su usuario y su contraseña"; return 1; }
                echo "Tienda en vivo: sigue en $shop en su BBDD (no se toca); el Apache de Docker la enseña en $(docker_web_url "$(docker_conf "$slug" DOMINIO)")"
            fi
            # (los de Docker de antes, para volver: BBDD y usuario de su copia)
            [ -z "$(docker_conf "$slug" LAMPP_BD)" ] && docker_conf_set "$slug" BBDD_DOCKER "$(docker_conf "$slug" BBDD)" \
                && docker_conf_set "$slug" USUARIO_DOCKER "$(docker_conf "$slug" USUARIO)" \
                && { grep -q '^DB_PASS_DOCKER=' "$dir/.env" || ( umask 077; sed -n 's/^DB_PASS=/DB_PASS_DOCKER=/p' "$dir/.env" >> "$dir/.env" ); }
            docker_conf_set "$slug" LAMPP_BD "$owner" && docker_conf_set "$slug" BBDD "$db" && docker_conf_set "$slug" USUARIO "$user" || return 1
            if [ -n "$shop" ]; then
                docker_conf_set "$slug" DOMINIO_TIENDA "$shop" || return 1
                [[ "$shop" != *.local && "$shop" != *.docker.test && "$shop" != *.docker.local ]] && docker_conf_set "$slug" PRODUCCION "${shop#www.}"
            fi
            ( umask 077; { grep -v '^DB_PASS=' "$dir/.env"; printf 'DB_PASS=%s\n' "$pass"; } > "$dir/.env.nuevo" ) && mv -f "$dir/.env.nuevo" "$dir/.env" || return 1 ;;
        docker)
            owner=$(docker_conf "$slug" LAMPP_BD)
            [ -n "$owner" ] || { echo "$slug ya usa su copia de Docker"; return 0; }
            [ -n "$(docker_conf "$slug" BBDD_DOCKER)" ] || { echo "$slug no tiene copia en Docker: crea el proyecto de nuevo copiando la BBDD"; return 1; }
            echo "$slug: vuelve a su copia de Docker ($(docker_conf "$slug" BBDD_DOCKER))"
            [ "$DRY" -eq 1 ] && return 0
            docker_conf_set "$slug" BBDD "$(docker_conf "$slug" BBDD_DOCKER)" && docker_conf_set "$slug" USUARIO "$(docker_conf "$slug" USUARIO_DOCKER)" \
                && docker_conf_set "$slug" LAMPP_BD "" && docker_conf_set "$slug" DOMINIO_TIENDA "" || return 1
            ( umask 077; { grep -v '^DB_PASS=' "$dir/.env"; sed -n 's/^DB_PASS_DOCKER=/DB_PASS=/p' "$dir/.env"; } > "$dir/.env.nuevo" ) && mv -f "$dir/.env.nuevo" "$dir/.env" || return 1 ;;
        *) echo "Uso: nexum docker-bd <nombre> lampp <version> | docker"; return 1 ;;
    esac
    # (su configuracion con la BBDD nueva; si estaba en marcha, se arranca de nuevo con ella)
    was=$(dk ps --format '{{.Names}}' 2> /dev/null | grep -cE "^nexum-$slug-php[0-9]{2}\$")
    for v in $(docker_conf "$slug" PHP); do docker_web_config "$slug" "$v" > /dev/null || return 1; done
    # (una tienda: su vhost del Apache de Docker cambia, con su dominio de verdad o sin el, y su compose.yaml)
    if [ "$(docker_conf "$slug" TIPO)" == ps ]; then
        docker_web_compose "$slug" || return 1
        if [ "$(docker_web_state)" == marcha ]; then docker_web_up > /dev/null || return 1; fi
    fi
    if [ "$was" -gt 0 ]; then
        docker_web_action arrancar "$slug" || return 1
        [ "$mode" == docker ] && lampp_bd_release "$owner" "$slug"
    elif [ "$mode" == lampp ] && [ -n "$shop" ]; then
        # (el puente para leer su dominio: fuera, si no lo usa nadie en marcha)
        lampp_bd_release "$owner" "$slug"
    fi
    echo "Listo"
}

#@incluir comun/bbdd-lampp-docker/docker_shared_warn.sh
# docker-pasar <nombre> [--copia]: un proyecto de antes (con XAMPP-X delante, con su MariaDB y su phpMyAdmin)
# pasa al Apache de Docker. Su BBDD se descarga a un fichero (con --copia, en ~/nexum-backups, y se queda;
# sin ella, uno temporal que se borra al acabar bien; si algo falla, ahi esta) y se carga
# en la MariaDB comun; despues se quitan sus contenedores, su vhost de XAMPP-X, su clave y su linea de hosts. Si la
# carpeta ya esta en el sistema nuevo (otra version de PHP del mismo proyecto), solo se le añade su PHP
function docker_pass() {
    local slug=$1 dir folder php maria db target="" p backup copy=0
    [ "$2" == "--copia" ] && copy=1
    if ! docker_valid_slug "$slug" || [ ! -f "$DOCKER_DIR/$slug/proyecto.conf" ] || docker_web_project "$slug"; then
        echo "No hay ningun proyecto de antes (con XAMPP-X delante) con el nombre $slug"
        return 1
    fi
    dir=$DOCKER_DIR/$slug
    folder=$(docker_conf "$slug" CARPETA) php=$(docker_conf "$slug" PHP) maria=$(docker_conf "$slug" MARIADB) db=$(docker_conf "$slug" BBDD)
    db_valid_name "$db" > /dev/null || { echo "$slug no tiene una BBDD valida en su proyecto.conf"; return 1; }
    for p in $(docker_web_projects); do
        [ "$(docker_conf "$p" CARPETA)" == "$folder" ] && target=$p
    done
    echo "$slug pasa al Apache de Docker${target:+ (como PHP $php de $target)}"
    if [ "$DRY" -eq 1 ]; then
        [ $copy -eq 1 ] && echo "  [simulacion] copia de $db en ~/nexum-backups, fuera sus contenedores, su vhost y su linea de hosts"
        [ $copy -eq 0 ] && echo "  [simulacion] sin copia: $db pasa por un fichero temporal; fuera sus contenedores, su vhost y su linea de hosts"
        return 0
    fi
    docker_ready || { echo "Docker Desktop no esta en marcha"; return 1; }
    docker_web_ports_ok || { echo "La direccion del Apache de Docker aun no esta en este Mac: pulsa «Permitir» en Configuracion, Docker"; return 1; }
    sudo_first || return 1
    task_plan "Pasando $folder al Apache de Docker" "Copiar su BBDD" "Quitar el proyecto de antes" "Montarlo en el Apache de Docker"
    task_step
    echo "Copia de su BBDD ($db)"
    if [ $copy -eq 1 ]; then
        copies_in bbdd/docker > /dev/null || return 1
        backup="$COPIES_DIR/bbdd/docker/docker-$slug-$db-$(date +%Y%m%d-%H%M%S).sql.gz"
    else
        # (sin copia: un fichero solo tuyo en ~/.nexum, que se borra cuando ya esta cargada)
        mkdir -p -m 700 "$LOG_DIR" || return 1
        backup=$(mktemp "$LOG_DIR/pasar-$slug-XXXXXX") || return 1
        mv -f "$backup" "$backup.sql.gz" && backup=$backup.sql.gz || { rm -f "$backup"; return 1; }
    fi
    dk compose --project-directory "$dir" -f "$dir/compose.yaml" up -d db > /dev/null || { rm -f "$backup"; return 1; }
    local i
    for i in $(seq 60); do
        dk compose --project-directory "$dir" -f "$dir/compose.yaml" exec -T db \
            sh -c 'MYSQL_PWD=$MARIADB_ROOT_PASSWORD exec $(command -v mariadb || command -v mysql) -uroot -e "SELECT 1"' < /dev/null > /dev/null 2>&1 && break
        sleep 1
    done
    ( umask 077
      set -o pipefail
      dk compose --project-directory "$dir" -f "$dir/compose.yaml" exec -T db \
          sh -c 'MYSQL_PWD=$MARIADB_ROOT_PASSWORD exec $(command -v mariadb-dump || command -v mysqldump) -uroot --single-transaction --routines --triggers --events "$0"' "$db" \
          < /dev/null | gzip > "$backup" )
    if [ $? -ne 0 ] || [ "$(gzip -dc "$backup" 2> /dev/null | head -c 4096 | wc -c)" -lt 100 ]; then
        echo "No se ha podido copiar su BBDD: no se cambia nada"
        rm -f "$backup"
        return 1
    fi
    [ $copy -eq 1 ] && echo "Copia de $db: $backup"
    task_step
    docker_action borrar "$slug" || { echo "No se ha podido quitar el proyecto de antes (la copia de su BBDD esta en $backup)"; return 1; }
    task_step
    if [ -n "$target" ]; then
        docker_web_add "$target" "$php" || return 1
        echo "$folder ya tenia BBDD en el sistema nuevo: la de $slug no se carga (esta en $backup)"
    else
        docker_web_create "$folder" "$php" "$maria" --bd "$db" --volcado "$backup" \
            || { echo "La copia de su BBDD sigue en $backup"; return 1; }
    fi
    # (si no se ha cargado, porque ya tenia BBDD, la descarga se queda: es lo unico que hay de ella)
    if [ $copy -eq 0 ] && [ -z "$target" ]; then
        rm -f "$backup"
        echo "Sin copia: la descarga de $db ya esta cargada y se ha borrado (con --copia se guarda en ~/nexum-backups)"
    fi
    echo "$slug ya funciona con el Apache de Docker"
}

# ¿Le falta a la version el parche de seguridad contra PHP2Shell que llevaria al rehacerla con PHP
# <php>? (solo 7.4.33, 8.0.30 y 8.1.34 lo llevan)
function php2shell_missing() {
    php2shell_backport "$2" > /dev/null && [ ! -f "$1/$PHP2SHELL_MARK" ]
}

# ¿Esta al dia una version? si|<php> / no|<php nuevo> / unificar|<php nuevo> (con el numero entero de su PHP en el
# nombre: el nuevo va en su carpeta, con unificar) / error
function gui_up_to_date() {
    local dir=$BASE_DIR/XAMPP-$1
    # (XAMPP-7.4.33 y las demas con la version en el nombre: solo falta, si acaso, el parche)
    if ! [[ "$1" =~ ^[0-9]+\.[0-9]+$ ]] && php2shell_backport "$1" > /dev/null; then
        php2shell_missing "$dir" "$1" && echo "no|$1" || echo "si|$1"
        return 0
    fi
    local full=$(rebuild_version "$dir" "$(php_releases)")

    if ! [[ "$1" =~ ^[0-9]+\.[0-9]+$ ]] && [ -n "$full" ] && [ "$full" != "$1" ]; then
        echo "unificar|$full"
    elif [ -z "$full" ]; then
        echo "error"
    elif [ "$(stack_fields "$dir")" == "$(stack_versions "$full")" ] && ! php2shell_missing "$dir" "$full" \
            && [ -z "$(stack_broken "$dir/xamppfiles")" ]; then
        # (con alguna pieza dañada no esta al dia: stack_broken)
        echo "si|$full"
    else
        echo "no|$full"
    fi
}

# arrancar / parar / reiniciar la version activa
function control_lampp() {
    if [ -z "$(active_dir)" ]; then
        echo "No hay ninguna version activa"

        return 1
    fi

    # Antes de arrancar, fuera los de otras versiones (ademas ocuparian los puertos 80, 443 y 3306)
    # y solo para este Mac
    if [ "$1" == start ] || [ "$1" == restart ]; then
        close_processes
        secure_version "$(active_dir)"
        secure_failed $? "$(active_dir)" && return 1
        vhosts_root
    fi
    local rc
    # (la MariaDB de esta version, si la tenia Docker en otro puerto: se para para que arranque la normal)
    [ "$1" != stop ] && lampp_bd_handover "$(active_dir)"
    run xampp_ctl "$1"
    rc=$?
    # Parada: no queda nada en memoria, tampoco de esta version
    if [ "$1" == stop ]; then
        close_processes --todos
        # (salvo lo que use Docker: su MariaDB vuelve, en otro puerto)
        lampp_bd_keep "$(active_dir)"
    else
        lampp_bd_retarget "$(active_dir)"
    fi
    # Mailpit (correo de pruebas) arranca y para con la version
    mailpit_sync
    return $rc
}

# desinstalar <version> [--copia]: sin preguntas (la ventana ya ha confirmado)
function cli_remove() {
    local version=$1 dir=$BASE_DIR/XAMPP-$1
    local blocker=$(remove_blocker "$version")

    if [ -n "$blocker" ]; then
        echo -e "$blocker"

        return 1
    fi

    if [ "$2" == "--copia" ] && [ -n "$(db_names "$dir")" ]; then
        if [ "$DRY" -eq 0 ] && [ -n "$SUDO" ]; then
            echo "Se necesita la contraseña de administrador (sudo):"
            sudo -v || return 1
        fi
        local size_kb=0
        [ "$DRY" -eq 0 ] && size_kb=$($SUDO du -sk "$dir/xamppfiles/var/mysql" 2> /dev/null | cut -f1)
        local free_kb=$(df -k "$HOME" | awk 'NR == 2 {print $4}')
        if [ -n "$size_kb" ] && [ "$free_kb" -lt "$size_kb" ]; then
            echo "No hay espacio para la copia: ocupan $((size_kb / 1024)) MB y hay $((free_kb / 1024)) MB libres en $HOME."
            echo "No se ha podido guardar la copia, asi que NO se desinstala nada."

            return 1
        fi
        if ! backup_databases "$version"; then
            echo "No se ha podido guardar la copia, asi que NO se desinstala nada."

            return 1
        fi
    fi

    remove_version "$version"
}

# Acerca de: que hace el instalador y la lista de versiones con sus cambios (la ultima, arriba)
# (detrás de VERSIONES, las novedades de este sistema: las pone construir.sh, de src/comun/version/novedades.txt)
ABOUT_TEXT="Herramientas de desarrollo web en local. Para Mac con Apple Silicon.

QUE HACE
- Instala varias versiones de PHP, de la 7.4 a la 8.5, cada una con su
  propia pila compilada en el Mac: Apache, PHP-FPM, MariaDB, ProFTPD,
  Perl y phpMyAdmin, en /Library/Nexum/XAMPP-X.Y.Z (de root) y con sus
  propias bases de datos. Cada rama de PHP lleva componentes compatibles
  entre si.
- Solo hay una versión activa (/Applications/XAMPP). Los proyectos y los
  virtual hosts se comparten en /Library/Nexum/XAMPP-compartido.
- El gestor está en /Library/Nexum/gestor, de root: lo que se ejecuta
  como administrador no lo puede cambiar ningún programa de tu usuario.
- Actualiza cada versión a los últimos parches de su rama, muestra sus
  bases de datos y desinstala versiones (con copia en ~/nexum-backups,
  si se pide).
- De Homebrew solo usa librerias, que se copian dentro de cada versión.
  No instala PHP ni MariaDB en el sistema.
- Lleva proyectos a Docker Desktop con cualquier versión de PHP, de la
  5.6 a la 8.5, a la vez que las versiones XAMPP-X.
- Correo de pruebas: lo que mandan las webs (formularios, pedidos,
  contraseñas) va a Mailpit y no llega a nadie.

VERSIONES

#@novedades
"

function about_text() {
    echo "$APP_NAME $APP_VERSION\n$SIGNATURE\n\n$ABOUT_TEXT"
}

# Lista de versiones de ABOUT_TEXT en Markdown: «## version · fecha», viñetas (las de «  *», dentro
# de la anterior) en una sola linea, el tema antes de «:» en negrita y rutas y ficheros como codigo
CHANGES_MD_PY='
import re, sys

VERSION = re.compile(r"^(\d+\.\d+\.\d+) \((.+)\)$")
# Rutas (/opt/..., ~/...) y nombres de fichero: en letra de codigo (no lo de detras de https://)
CODE = re.compile(r"(?<![\w`:/])((?:~/|\./|/)[\w.*<>@+-]+(?:/[\w.*<>@+-]*)*|[\w*<>-]+(?:\.[\w*<>-]+)*"
                  r"\.(?:php|conf|cnf|deb|dmg|sql|zip|gz|desktop|policy|md|py|sh|log|pid|run|sha256)\b)")


def inline(text):
    text = CODE.sub(lambda m: "`%s`" % m.group(1), text)
    # Un punto o una coma del final de la frase queda fuera del codigo
    return re.sub(r"`([^`]*?)([.,;:]+)`", r"`\1`\2", text)


def bullet(text, depth):
    # «Tema: explicacion» o «Tema:» -> el tema en negrita
    m = re.match(r"^([^:«`/]{2,45}):(\s+(.*))?$", text)
    if m:
        text = "**%s:**%s" % (m.group(1), " " + m.group(3) if m.group(3) else "")
        return "  " * depth + "- " + text[:text.index(":**") + 3] + inline(text[text.index(":**") + 3:])
    return "  " * depth + "- " + inline(text)


def convert(plain):
    out, item, depth = [], None, 0

    def flush():
        nonlocal item
        if item is not None:
            out.append(bullet(item, depth))
            item = None

    for line in plain.split("\n"):
        m = VERSION.match(line)
        if m:
            flush()
            if out and out[-1] != "":
                out.append("")
            out.append("## %s · %s" % (m.group(1), m.group(2)))
            out.append("")
        elif line.startswith("- "):
            flush()
            item, depth = line[2:].strip(), 0
        elif line.startswith("  * "):
            flush()
            item, depth = line[4:].strip(), 1
        elif line.strip() and item is not None:
            item += " " + line.strip()
        elif not line.strip():
            flush()
        else:
            flush()
            out.append(inline(line.strip()))
    flush()
    return "\n".join(out).strip() + "\n"


sys.stdout.write(convert(sys.stdin.read()))
'

# Solo la lista de versiones con sus cambios, en Markdown (ventana "Novedades")
function changes_text() {
    echo -e "$ABOUT_TEXT" | sed -n '/^VERSIONES$/,$p' | tail -n +3 | python3 -I -c "$CHANGES_MD_PY"
}

function panel_about() {
    ui_msg "$(about_text)"
}

function panel() {
    offer_command_install

    while true; do
        local options=()

        official_xampp && options+=("apartar" "Apartar el XAMPP oficial de $LINK (necesario para activar versiones)")
        ! official_xampp && ls -d "$APPS_DIR"/XAMPP-oficial-* > /dev/null 2>&1 \
            && options+=("volver" "Volver al XAMPP oficial apartado")

        options+=(
            "activar" "Cambiar la version activa"
            "instalar" "Instalar versiones de PHP"
            "estado" "Ver versiones instaladas"
            "bases" "Bases de datos (ver, cargar, crear y borrar)"
            "desinstalar" "Desinstalar versiones"
        )
        [ -n "$(version_dirs)" ] && options+=("actualizar" "Actualizar versiones de PHP")
        options+=("acerca" "Acerca de (version y cambios)" "salir" "Salir")

        local header="Version activa: "
        local active=$(active_dir)
        if [ -n "$active" ]; then
            header+="XAMPP-$(version_name "$active") (PHP $(php_version "$active"))"
        else
            header+="ninguna"
        fi
        [ "$DRY" -eq 1 ] && header+="\nMODO SIMULACION: no se hace ningun cambio"
        header+="\n\n¿Que quieres hacer?"

        # Firma abajo a la derecha de la cabecera, del ancho de la lista de opciones
        local cols=$(tput cols 2> /dev/null || echo 80)
        local sign_w=72
        (( sign_w > cols - 6 )) && sign_w=$(( cols - 6 ))
        if [ "$UI" == "text" ]; then
            header=$(with_signature "$header" $sign_w)
            header+="\n$(printf '%*s' $(( sign_w - ${#APP_VERSION} - 1 > 0 ? sign_w - ${#APP_VERSION} - 1 : 0 )) "")v$APP_VERSION"
        fi

        local choice
        choice=$(ui_menu "$header" "activar" "${options[@]}") || break

        case "$choice" in
            apartar) panel_set_aside ;;
            volver) panel_restore_official ;;
            instalar) panel_install ;;
            activar) panel_use ;;
            estado) ui_msg "$(status_text)" ;;
            bases) panel_databases ;;
            desinstalar) panel_remove ;;
            actualizar) panel_rebuild ;;
            acerca) panel_about ;;
            salir) break ;;
        esac
    done

    [ "$UI" == "whiptail" ] && clear

    return 0
}

