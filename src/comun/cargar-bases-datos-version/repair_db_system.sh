# reparar-bd-sistema [--copia]: pone al dia las tablas del sistema de MariaDB de la version montada (con su
# propio mysql_upgrade, solo las del sistema: las bases de los proyectos no se tocan), despues de
# guardar (con --copia) una copia de la base mysql en ~/nexum-backups, y vacia su registro de errores si es grande
function repair_db_system() {
    local dir files name upgrade dump log size backup="" out copy=0
    [ "$1" == "--copia" ] && copy=1
    dir=$(active_dir)
    if [ -z "$dir" ] || ! lampp_running; then
        echo "La version activa tiene que estar en marcha: arrancala y vuelve a intentarlo."
        return 1
    fi
    if ! wait_mariadb; then
        echo "MariaDB no responde o root tiene contraseña (ponla en MYSQL_PWD y vuelve a intentarlo)."
        return 1
    fi
    name=$(basename "$dir")
    files=$(version_files "$dir")
    if [ -x "$files/mysql/bin/mariadb-upgrade" ] && [ -x "$files/mysql/bin/mariadb-dump" ]; then
        upgrade=("$files/mysql/bin/mariadb-upgrade") dump=("$files/mysql/bin/mariadb-dump")
    elif [ -x "$files/bin/mysql_upgrade" ] && [ -x "$files/bin/mysqldump" ]; then
        upgrade=("$files/bin/mysql_upgrade") dump=("$files/bin/mysqldump")
    else
        echo "$name no tiene mariadb-upgrade ni mysql_upgrade"
        return 1
    fi
    upgrade+=(--no-defaults -S "$files/var/mysql/mysql.sock" -uroot)
    dump+=(--no-defaults -S "$files/var/mysql/mysql.sock" -uroot)
    log=$(db_error_log "$dir")
    # mysql_upgrade escribe en la carpeta de datos (mysql_upgrade_info): se ejecuta con su dueño
    # (mysql, o tu usuario en el Mac), nunca como root. Con sudo -u, MYSQL_PWD no pasaria
    local owner as_owner=()
    owner=$(file_owner "$files/var/mysql" 2> /dev/null)
    if [ -n "$owner" ] && [ "$owner" != "$(id -un)" ]; then
        [[ "$owner" =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]{0,31}$ ]] && [ "$owner" != root ] || {
            echo "La carpeta de datos de $name es de $owner: no se ejecuta mysql_upgrade con ese usuario."
            return 1
        }
        as_owner=(sudo -u "$owner")
        if [ -n "$MYSQL_PWD" ]; then
            echo "root de MariaDB tiene contraseña y con sudo -u no se le pasa: hazlo a mano en la terminal:"
            echo "  sudo -u $owner ${upgrade[0]} --no-defaults -S <socket> -uroot -p --upgrade-system-tables --force"
            return 1
        fi
    fi
    if db_system_outdated; then
        echo "Las tablas del sistema de MariaDB de $name son de una version anterior: se ponen al dia"
        echo "(las bases de los proyectos no se tocan)."
        [ $copy -eq 1 ] && backup="$COPIES_DIR/bbdd/$name/mysql-sistema-$(date +%Y%m%d-%H%M%S).sql.gz"
        [ $copy -eq 0 ] && echo "Sin copia: las tablas del sistema de ahora no se podran recuperar (con --copia se guardan antes)"
        if [ "$DRY" -eq 1 ]; then
            [ -n "$backup" ] && echo "  [simulacion] copia de la base mysql en $backup"
            echo "  [simulacion] ${upgrade[0]##*/} --upgrade-system-tables --force"
        else
            if [ -n "$backup" ]; then
                copies_dir_of "$backup" || return 1
                if ! ( set -o pipefail; umask 077; "${dump[@]}" --databases mysql < /dev/null | gzip > "$backup" ); then
                    rm -f "$backup"
                    echo "No se ha podido guardar la copia de la base mysql: no se cambia nada."
                    return 1
                fi
                echo "Copia de las tablas del sistema: $backup"
            fi
            if ! out=$("${as_owner[@]}" "${upgrade[@]}" --upgrade-system-tables --force < /dev/null 2>&1); then
                echo "$out" | tail -8 | sed 's/^/  /'
                echo "No se han podido poner al dia${backup:+ (la copia esta en $backup)}."
                return 1
            fi
            echo "$out" | grep -E '^(Phase|OK)' | sed 's/^/  /'
            if db_system_outdated; then
                echo "Siguen sin estar al dia: revisa la salida de arriba."
                return 1
            fi
            echo "Tablas del sistema al dia."
            # Con las tablas antiguas, MariaDB no leia mysql.proc: rutinas INVOKER de volcados de
            # antes de la 1.42 (que nunca se neutralizaron) vuelven a funcionar. Se avisa de cuales
            local inv
            inv=$("${DB_SAFE[@]}" "$DB_CLIENT" -uroot --raw -N --force -e "SELECT CONCAT(ROUTINE_SCHEMA, '.', ROUTINE_NAME) FROM information_schema.ROUTINES
                    WHERE SECURITY_TYPE = 'INVOKER' AND ROUTINE_SCHEMA NOT IN ('mysql', 'sys');
                SELECT CONCAT(TABLE_SCHEMA, '.', TABLE_NAME) FROM information_schema.VIEWS
                    WHERE SECURITY_TYPE = 'INVOKER' AND TABLE_SCHEMA NOT IN ('mysql', 'sys');
                SELECT CONCAT(EVENT_SCHEMA, '.', EVENT_NAME, ' (evento)') FROM information_schema.EVENTS" < /dev/null 2> /dev/null)
            if [ -n "$inv" ]; then
                echo "Aviso: estas rutinas, vistas o eventos se ejecutan con los permisos de quien las use (root en"
                echo "phpMyAdmin). Si no las reconoces, vuelve a cargar esa BBDD con el gestor, que las neutraliza:"
                printf '%s\n' "$inv" | tr -c '[:alnum:]_ .()\n-' '?' | head -30 | sed 's/^/  /'
            fi
        fi
    else
        echo "Las tablas del sistema de MariaDB de $name ya estan al dia."
    fi
    # El registro: si pasa de 100 MB se vacia (solo son errores, ya corregidos; MariaDB sigue
    # escribiendo en el mismo fichero)
    if [ -n "$log" ] && [ -f "$log" ] && [ ! -L "$log" ] && [[ "$log" == "$files"/var/mysql/*.err ]]; then
        size=$(file_size "$log")
        if [ "$size" -gt 104857600 ]; then
            echo "El registro de errores de MariaDB ($log) ocupa $((size / 1048576)) MB: se vacia."
            # (con su dueño, no como root: no hace falta, y root seguiria un enlace puesto ahi. En Linux
            # es mysql; en el Mac, tu usuario, que es quien corre MariaDB)
            if [ "$DRY" -eq 1 ]; then
                echo "  [simulacion] vaciar $log"
            elif ! "${as_owner[@]}" sh -c ': > "$1"' sh "$log"; then
                echo "No se ha podido vaciar: vacialo a mano con: sudo -u ${owner:-$(id -un)} sh -c ': > \"$log\"'"
                return 1
            fi
        fi
    fi
    return 0
}
