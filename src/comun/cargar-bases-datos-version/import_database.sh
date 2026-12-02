# importar-bd <fichero .sql, .gz o .zip> <base> [--crear] [--copia] [--como-root]: carga el fichero en el
# MariaDB de la version activa, con el usuario de esa base (lvm_bd_<base>, que solo puede tocarla); con
# --como-root, como root (solo para volcados de confianza: vistas y rutinas de otros usuarios).
# --crear crea la base si no existe. Si ya existe, siempre se vacia
# antes (se borra y se crea de nuevo con su juego de caracteres): asi no quedan tablas que el volcado
# ya no trae ni filas de una carga anterior que fallo a medias (los volcados de phpMyAdmin no llevan
# DROP TABLE y sus INSERT se suman a lo que haya). Si tiene tablas y se pide --copia, antes se guarda
# una copia suya en ~/nexum-backups (sin --copia, no se guarda y se dice). --sin-copia y --vaciar se
# admiten, pero ya no hacen falta.
# Las copias hechas con mariadb-dump moderno empiezan por "/*M!999999\- enable the sandbox mode */"
# (o "/*!999999\- ...", sin la M, la de 10.5.25, 10.6.18, 10.11.8 y 11.x de esa tanda),
# que los clientes de MariaDB anteriores a 10.5.25 (el de XAMPP es 10.4) no entienden: esa primera
# linea se quita al vuelo, sin tocar el fichero.
# Avance: el fichero se abre como descriptor 3 del script y los programas que lo leen comparten su
# posicion, que se ve en /proc/<pid>/fdinfo/3 en Linux (asi lo hace pv -d) y con lsof en el Mac
# (fd_watch). Con LVM_PROGRESO (o $PROGRESS, en el panel del Mac) se escribe una linea S con ese modo
# para la ventana; en una terminal con pv se muestra la barra de pv.
function import_database() {
    local file=$1 db=$2 create=0 backup=0 told=0 saved="" project="" rc as_root=0
    shift 2
    while [ $# -gt 0 ]; do
        case "$1" in
            --crear) create=1 ;;
            --como-root) as_root=1 ;;
            --vaciar) ;;
            --copia) backup=1 ;;
            # (copiar-bd: ya ha guardado la copia, o ya ha dicho que no la hay)
            --sin-copia) backup=0; told=1 ;;
            --proyecto) project=${2%/}; shift ;;
        esac
        shift
    done

    if [ -z "$file" ] || [ -z "$db" ]; then
        echo "Uso: nexum importar-bd <fichero.sql|.gz|.zip> <base de datos> [--crear] [--copia] [--proyecto <carpeta>] [--como-root]"

        return 1
    fi
    if [ ! -f "$file" ] || [ ! -r "$file" ]; then
        echo "No se puede leer el fichero $file"

        return 1
    fi
    db_valid_name "$db" || return 1
    # (como en el resto: sin ., .. ni saltos de linea, que meterian lineas en ~/.nexum/proyectos)
    if [ -n "$project" ] && ! valid_project "$project"; then
        return 1
    fi

    # Tipo de fichero (por su contenido) y si empieza por la linea del modo sandbox. Se mira antes
    # de crear o vaciar la base, para no vaciarla si el fichero no sirve
    local kind=sql first="" sandbox=0 inner="" inner_size=0
    case "$(head -c 4 "$file" | od -An -tx1 | tr -d ' \n')" in
        1f8b*) kind=gz ;;
        504b0304) kind=zip ;;
    esac
    case "${file,,}" in
        *.zip) [ $kind == zip ] || { echo "$(basename "$file") no es un .zip valido"; return 1; } ;;
        *.gz) [ $kind == gz ] || { echo "$(basename "$file") no es un .gz valido"; return 1; } ;;
    esac
    case $kind in
        sql) first=$(head -c 200 "$file" | head -1) ;;
        gz) first=$(gzip -dc "$file" 2> /dev/null | head -c 200 | head -1) ;;
        zip)
            local info
            info=$(python3 -I -c "$ZIP_SQL_PY" info "$file")
            if [ $? -ne 0 ]; then
                echo "${info#ERROR|}"

                return 1
            fi
            IFS='|' read -r inner inner_size sandbox <<< "$info"
            ;;
    esac
    first=${first#$'\xef\xbb\xbf'}
    [[ "$first" == '/*M!999999\-'* || "$first" == '/*!999999\-'* ]] && sandbox=1

    # (copiar-bd a una version que no es la activa: DB_CLIENT ya va a su MariaDB temporal)
    if [ -n "$DB_TARGET_FOLDER" ]; then
        DB_FOLDER=$DB_TARGET_FOLDER
        DB_VERSION=$("${DB_SAFE[@]}" "$DB_CLIENT" -uroot -N -e "SELECT VERSION()" < /dev/null 2> /dev/null | cut -d- -f1)
        [ -n "$DB_VERSION" ] || { echo "No se puede entrar en el MariaDB de $(version_label "$DB_FOLDER")"; return 1; }
    else
        db_connect
        rc=$?
        [ $rc -ne 0 ] && return $rc
    fi

    # --binary-mode: el cliente no ejecuta sus propios comandos que traiga el volcado (\! orden,
    # system, source, tee: con ellos un .sql manipulado ejecutaria programas en este equipo), solo
    # SQL. --local-infile=0: el volcado no puede leer ficheros del equipo (LOAD DATA LOCAL INFILE)
    local mysql=("${DB_SAFE[@]}" "$DB_CLIENT" -uroot --default-character-set=utf8mb4 --binary-mode --local-infile=0)
    local size=$(file_size "$file") name=$(basename "$file")
    # (el nombre va en el fichero de progreso, separado por |)
    name=${name//[|$'\n'$'\r']/_}
    local progress=${LVM_PROGRESO:-$PROGRESS}

    echo "Fichero: $file ($(human_size "$size"))"
    [ $kind == zip ] && echo "Dentro del zip: $inner ($(human_size "$inner_size"), se descomprime al vuelo)"
    echo "Destino: base $db en $(version_label "$DB_FOLDER") (MariaDB $DB_VERSION)"
    [ $sandbox -eq 1 ] && echo "Se quita la linea del modo sandbox (/*M!999999\- o /*!999999\- enable the sandbox mode */), que los MariaDB antiguos no entienden"
    # (antes de crear o vaciar la base: si no se puede cargar, no se toca nada)
    # Con FEDERATED, CONNECT o SPIDER activos, una tabla del volcado podria conectarse a este mismo
    # MariaDB como root (sin contraseña) y leer o cambiar cualquier base: con el usuario de la base no
    # se carga (vienen desactivados; se activan a mano con INSTALL SONAME). Con --como-root da igual
    local engines
    [ $as_root -eq 0 ] && engines=$("${mysql[@]}" -N -e "SELECT GROUP_CONCAT(ENGINE) FROM information_schema.ENGINES
        WHERE ENGINE IN ('FEDERATED', 'CONNECT', 'SPIDER', 'OQGRAPH') AND SUPPORT IN ('YES', 'DEFAULT')" < /dev/null 2> /dev/null)
    if [ -n "$engines" ] && [ "$engines" != NULL ]; then
        echo "No se carga: MariaDB tiene activos los motores $engines, con los que una tabla del volcado"
        echo "podria entrar como root en este MariaDB. Desactivalos (UNINSTALL SONAME) y vuelve a cargarlo."
        return 1
    fi
    if ! db_exists "$db"; then
        if [ $create -eq 0 ]; then
            echo "La base $db no existe en $(version_label "$DB_FOLDER") (con --crear se crea)"

            return 1
        fi
        echo "Creando la base de datos $db..."
        run "${mysql[@]}" -e "CREATE DATABASE \`$db\` CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci" < /dev/null || return 1
    else
        # (ya existe: se vacia siempre, con copia antes si tiene tablas y se ha pedido)
        local tables
        tables=$("${mysql[@]}" -N -e "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA='$db'" < /dev/null)
        if ! [[ "$tables" =~ ^[0-9]+$ ]]; then
            echo "No se pueden ver las tablas de $db: no se ha cambiado nada."
            return 1
        fi
        if [ "$tables" -gt 0 ] && [ $backup -eq 1 ]; then
            saved="$COPIES_DIR/bbdd/$(version_label "$DB_FOLDER")/$db-antes-de-cargar-$(date +%Y%m%d-%H%M%S).sql.gz"
            echo "$db ya tiene $tables $([ "$tables" == 1 ] && echo tabla || echo tablas): se borran todas antes de cargar."
            echo "Antes se guarda una copia suya en $saved"
            copies_dir_of "$saved"
            if ! export_database "$db" "$saved" "$DB_FOLDER"; then
                echo "No se ha podido guardar la copia de $db, asi que no se ha cambiado nada."
                return 1
            fi
        fi
        if [ "$tables" -gt 0 ] && [ $backup -eq 0 ] && [ $told -eq 0 ]; then
            echo "$db ya tiene $tables $([ "$tables" == 1 ] && echo tabla || echo tablas): se borran todas antes de cargar."
            echo "Sin copia: lo que tenia no se podra recuperar (con --copia se guarda antes en ~/nexum-backups)"
        fi
        echo "Vaciando la base de datos $db..."
        local charset=$("${mysql[@]}" -N -e "SELECT CONCAT(DEFAULT_CHARACTER_SET_NAME, ' COLLATE ', DEFAULT_COLLATION_NAME)
            FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='$db'" < /dev/null)
        run "${mysql[@]}" -e "DROP DATABASE \`$db\`; CREATE DATABASE \`$db\` CHARACTER SET $charset" < /dev/null || return 1
    fi

    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] mysql $db < $file"
        [ -n "$project" ] && import_project "$db" "$project"

        return 0
    fi

    # Las copias de WordPress o PrestaShop pueden traer filas grandes: el servidor admite paquetes
    # de hasta 1 GB (hasta que se reinicie) y el cliente tambien
    "${mysql[@]}" -e "SET GLOBAL max_allowed_packet = GREATEST(@@GLOBAL.max_allowed_packet, 1073741824)" < /dev/null 2> /dev/null

    # Con quien se carga. Por defecto, con el usuario de esa base (lvm_bd_<base>), que solo puede
    # tocarla (no root): un .sql de una web comprometida no puede cambiar otras bases, crear usuarios,
    # instalar plugins ni leer o escribir ficheros desde el servidor (sin el permiso FILE). En el
    # permiso, el _ va escapado (si no, wp_x valdria tambien para wpYx). Al terminar se bloquea: no
    # puede entrar, pero las vistas y disparadores del volcado (que son suyos) siguen funcionando.
    # Con --como-root (solo para volcados de confianza: los que traen vistas y rutinas de otros
    # usuarios, que con el de la base dan «Access denied»), como root: lo que traiga se ejecuta con
    # todos los permisos. El sed de abajo no es una barrera (un volcado hecho a mala idea lo esquiva):
    # por eso, como root, el planificador de eventos se apaga mientras carga y se mira antes y despues
    # lo de fuera de la base (cuentas, plugins, eventos, registros, bases), y se avisa de lo que cambie.
    # Si la carga se interrumpe, solo se marca: despues se limpia lo que haya cargado (con su usuario,
    # que aun puede entrar) y se bloquea igual
    local imp_stop=0 imp_user="" imp_pass imp_hash before="" sched="" errf denied=0
    local imp=("${mysql[@]}") definer=(cat)
    if [ $as_root -eq 1 ]; then
        echo "Se carga como root (--como-root): solo para volcados de confianza"
        before=$(db_root_snapshot "${mysql[@]}")
        sched=$(db_scheduler_off "${mysql[@]}")
    else
        imp_user="lvm_bd_$db"
        local grant_db=${db//_/\\_}
        imp_pass=$(head -c 18 /dev/urandom | base64 | tr -d '/+=\n')
        db_drop_import_users "${mysql[@]}"
        # (con su huella, no con la contraseña: la orden se ve en ps; la contraseña va en MYSQL_PWD)
        imp_hash=$(printf '%s' "$imp_pass" | db_pass_hash) || return 1
        if ! "${mysql[@]}" -e "CREATE USER IF NOT EXISTS '$imp_user'@'localhost' IDENTIFIED BY PASSWORD '$imp_hash';
                ALTER USER '$imp_user'@'localhost' IDENTIFIED BY PASSWORD '$imp_hash' ACCOUNT UNLOCK;
                GRANT ALL PRIVILEGES ON \`$grant_db\`.* TO '$imp_user'@'localhost'" < /dev/null; then
            echo "No se ha podido preparar el usuario de la base para cargar el volcado"
            return 1
        fi
        imp=(env MYSQL_PWD="$imp_pass" "${DB_SAFE[@]}" "$DB_CLIENT" -u"$imp_user" --default-character-set=utf8mb4
             --binary-mode --local-infile=0)
        # (lo SQL SECURITY INVOKER pasa a DEFINER al vuelo: INVOKER_PY)
        definer=(python3 -I -c "$INVOKER_PY")
    fi
    # (los errores del cliente, para decir despues si han sido de permisos)
    errf=$(mktemp "${TMPDIR:-/tmp}/lvm-carga-XXXXXX") || return 1
    trap 'imp_stop=1' INT TERM HUP PIPE

    # Lectura: descomprimir (gzip o zip), quitar la linea del modo sandbox (en sus dos formas) y los
    # DEFINER de vistas, disparadores y rutinas (son usuarios del servidor de origen, que aqui no
    # existen: quedan del usuario que carga).
    # Los SET GLOBAL (algunos volcados empiezan con /*!40030 SET GLOBAL max_allowed_packet=... */) pasan
    # a DO 0: cambiarian el MariaDB para todas las webs (bajarian el paquete de 1 GB de arriba); con el
    # usuario de la base, ademas, darian «Access denied»
    local globals='s/^([[:space:]]*(\/\*!M?[0-9]*[[:space:]]*)?)[Ss][Ee][Tt][[:space:]]+([Gg][Ll][Oo][Bb][Aa][Ll][[:space:]]|@@[Gg][Ll][Oo][Bb][Aa][Ll]\.)[^;*]*/\1DO 0 /'
    local source=(cat) filter=(env LC_ALL=C sed -E -e '/^\/\*M?!999999\\-/d' -e "$globals" -e 's/DEFINER=`[^`]*`@`[^`]*`//g')
    case $kind in
        gz) source=(gzip -dc) ;;
        zip) source=(python3 -I -c "$ZIP_SQL_PY" extraer -) ;;
    esac
    # (varias tablas a la vez, cada una por su conexion: SQL_PARALLEL_PY, con IMPORT_CONNECTIONS; un volcado que no
    # sea de mysqldump o mariadb-dump va por una sola, como siempre)
    local par=(python3 -I -c "$SQL_PARALLEL_PY" "$IMPORT_CONNECTIONS")
    local start=$(date +%s)

    exec 3< "$file"
    # (el pid, fuera de $(…): dentro seria el de esa subshell)
    local me=$BASHPID watch
    watch=$(fd_watch "$me" 3)
    if [ -n "$TASK_OWNER" ]; then
        task_detail "cargando" "${watch%%|*}" "${watch#*|}" "$size" "$start"
    elif [ -n "$progress" ]; then
        { echo "I|1|1|Cargando $name en $db|$start"
          echo "S|1|0|100|cargando|$watch|$size|$start"; } >> "$progress"
    fi
    echo "Cargando..."
    if [ -z "$progress" ] && [ -t 2 ] && command -v pv > /dev/null; then
        # En una terminal, la barra de pv (el zip necesita poder saltar dentro del fichero: pv va
        # sobre el .sql ya descomprimido)
        if [ $kind == zip ]; then
            ( set -o pipefail; python3 -I -c "$ZIP_SQL_PY" extraer "$file" | pv -s "$inner_size" \
                | "${filter[@]}" | "${definer[@]}" | "${par[@]}" "${imp[@]}" --max-allowed-packet=1G "$db" 2> "$errf" )
        else
            ( set -o pipefail; pv -s "$size" <&3 | "${source[@]}" | "${filter[@]}" \
                | "${definer[@]}" | "${par[@]}" "${imp[@]}" --max-allowed-packet=1G "$db" 2> "$errf" )
        fi
    else
        ( set -o pipefail; "${source[@]}" <&3 | "${filter[@]}" | "${definer[@]}" | "${par[@]}" "${imp[@]}" --max-allowed-packet=1G "$db" 2> "$errf" )
    fi
    rc=$?
    exec 3<&-
    cat "$errf" >&2
    [ $rc -ne 0 ] && [ $as_root -eq 0 ] && db_import_denied "$errf" && denied=1
    rm -f "$errf"
    if [ $as_root -eq 1 ]; then
        db_scheduler_restore "$sched" "${mysql[@]}"
        db_root_changes "$before" "${mysql[@]}"
    else
        # Primero se cortan sus conexiones (un evento del volcado que ya estuviera corriendo), despues
        # eventos y tablas con DIRECTORY, luego lo INVOKER; se bloquea y root repasa que no quede nada
        db_kill_user "$imp_user" "${mysql[@]}"
        db_neutralize_extras "$db" "${imp[@]}"
        db_neutralize_invoker "$db" "${imp[@]}"
        db_lock_import_user "$imp_user" "${mysql[@]}"
        db_root_cleanup "$db" "${mysql[@]}"
    fi
    trap - INT TERM HUP PIPE
    if [ $imp_stop -eq 1 ]; then
        echo "Carga interrumpida. Lo anterior ya esta en $db."
        [ -n "$saved" ] && echo "Lo que tenia antes esta en $saved (se vuelve a cargar con importar-bd)."
        return 130
    fi
    [ -n "$progress" ] && [ -z "$TASK_OWNER" ] && echo "R|bd:$db|$rc" >> "$progress"

    local secs=$(( $(date +%s) - start ))
    if [ $rc -ne 0 ]; then
        echo "Error al cargar $name. Lo anterior al error ya esta en $db."
        if [ $denied -eq 1 ]; then
            echo "El error es de permisos: se carga con el usuario de la base ($imp_user), que solo puede tocar"
            echo "$db, y el volcado trae vistas o rutinas de otros usuarios (DEFINER), necesita SUPER o toca otras"
            echo "bases o usuarios. Si el volcado es de confianza, se puede volver a cargar como root: con"
            echo "--como-root (en la ventana, «Cargar como root»). Solo con volcados de confianza: como root, lo"
            echo "que traiga se ejecuta con todos los permisos sobre todo el MariaDB."
        fi
        [ -n "$saved" ] && echo "Lo que tenia antes esta en $saved (se vuelve a cargar con importar-bd)."

        return 1
    fi

    local tables=$("${mysql[@]}" -N -e "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA='$db'" < /dev/null)
    echo "Cargado en $((secs / 60)) min $((secs % 60)) s. La base $db tiene ahora $tables $([ "$tables" == 1 ] && echo tabla || echo tablas)."
    db_note_import "${DB_TARGET_DATA:-$(active_files)/var/mysql}" "$db" "$(date +%s)"
    # Administrador de pruebas para el boton del panel de Cargar proyecto (WordPress o PrestaShop)
    local admin
    admin=$(test_admin "$db" "$project")
    grep -v '^A|' <<< "$admin" | grep .
    grep -q '^A|' <<< "$admin" && test_admin_note
    # Correo de pruebas: lo que mande la web (sus plugins de correo, la configuracion de la tienda) va a
    # Mailpit (o, apagado, se deshace lo que traiga hecho)
    mail_db "$db"
    [ -n "$project" ] && { import_project "$db" "$project" || return 1; }
    return 0
}
