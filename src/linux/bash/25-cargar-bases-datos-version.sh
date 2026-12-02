# ===========================================================================
# Cargar bases de datos en la version activa
# ===========================================================================

# El cliente /opt/lampp/bin/mysql lee el my.cnf de la version activa (socket y puerto). Si root tiene
# contraseña, se pasa en la variable MYSQL_PWD
DB_SYSTEM="information_schema|mysql|performance_schema|phpmyadmin|sys|test"
# Para pruebas se puede usar otro cliente (por ejemplo uno contra un MariaDB temporal)
DB_CLIENT=${LVM_BD_CLIENTE:-/opt/lampp/bin/mysql}
# Conexiones a la vez al cargar un volcado (SQL_PARALLEL_PY): 4 cargan asvarta (579 MB) en 1 min 31 s en lugar de
# 2 min 43 s. Con 1, por una sola, como antes
IMPORT_CONNECTIONS=4
# El cliente y mysqldump de XAMPP leen tambien ~/.my.cnf y $MYSQL_HOME/my.cnf, que cualquier programa
# tuyo puede preparar (plugin-dir/default-auth les hacen cargar una biblioteca) y se ejecutan en la
# terminal de la tarea, con el permiso de sudo recordado: siempre sin esos ficheros
DB_SAFE=(/usr/bin/env -u MYSQL_HOME -u MARIADB_HOME HOME=/nonexistent)

#@incluir comun/interfaz/human_size.sh

#@incluir comun/cargar-bases-datos-version/gui_db_sizes.sh

# Lo que ocupa en el disco cada proyecto de /opt/htdocs (du), para la lista de Proyectos:
# T|carpeta|bytes|cuando se midio. Se guarda y se vuelven a medir los que tienen la medida de hace mas
# de 6 horas, de 10 en 10 (du tarda mas de un minuto con todos), los mas antiguos antes. Si quedan mas
# por medir, lo dice al final (F|cuantos) y la ventana pide la siguiente tanda. Con "ya", sin esperar
function gui_project_sizes() {
    local cache=$LOG_DIR/cache/proyectos-tamanos now dir name b t left
    local -a stale=()
    local -A when=() redo=()
    now=$(date +%s)
    mkdir -p -m 700 "$LOG_DIR/cache" || return 0
    if [ -f "$cache" ]; then
        while IFS='|' read -r name b t; do [[ "$t" =~ ^[0-9]+$ ]] && when[$name]=$t; done < "$cache"
    fi
    for dir in "$HTDOCS_DIR"/*; do
        name=${dir##*/}
        [ -d "$dir" ] && [ ! -L "$dir" ] && [[ "$name" != *'|'* ]] || continue
        t=${when[$name]:-0}
        if [ "$1" == ya ] || [ $((now - t)) -ge 21600 ]; then
            stale+=("$t|$name")
        fi
    done
    left=0
    if [ ${#stale[@]} -gt 0 ]; then
        mapfile -t stale < <(printf '%s\n' "${stale[@]}" | sort -t'|' -k1,1n)
        left=$(( ${#stale[@]} > 10 ? ${#stale[@]} - 10 : 0 ))
        local -a dirs=()
        for b in "${stale[@]:0:10}"; do
            name=${b#*|}
            redo[$name]=1
            dirs+=("$HTDOCS_DIR/$name")
        done
        # (sin salir del disco ni seguir enlaces; lo que no se puede leer no cuenta)
        { [ -f "$cache" ] && while IFS='|' read -r name b t; do
              [ -z "${redo[$name]}" ] && [ -d "$HTDOCS_DIR/$name" ] && [ ! -L "$HTDOCS_DIR/$name" ] && echo "$name|$b|$t"
          done < "$cache"
          du -sb --one-file-system "${dirs[@]}" 2> /dev/null | while IFS=$'\t' read -r b dir; do
              [[ "$b" =~ ^[0-9]+$ ]] && echo "${dir##*/}|$b|$now"
          done
        } > "$cache.nuevo" && mv -f "$cache.nuevo" "$cache"
    fi
    [ -f "$cache" ] && grep -E '^[^|]+\|[0-9]+\|[0-9]+$' "$cache" | sed 's/^/T|/'
    [ "$left" -gt 0 ] && echo "F|$left"
    return 0
}

#@incluir comun/cargar-bases-datos-version/gui_db_check.sh

#@incluir comun/cargar-bases-datos-version/db_connect.sh

#@incluir comun/cargar-bases-datos-version/db_valid_name.sh
#@incluir comun/cargar-bases-datos-version/db_mark_drop.sh
#@incluir comun/cargar-bases-datos-version/create_database.sh

#@incluir comun/cargar-bases-datos-version/gui_db_info.sh

#@incluir comun/cargar-bases-datos-version/drop_database.sh

#@incluir comun/cargar-bases-datos-version/db_socket_alive.sh

# MariaDB temporal de una version que no esta en marcha: sin red, sin comprobar usuarios
# (--skip-grant-tables: solo se llega por un socket en una carpeta temporal) y con los ficheros de
# esa version (las de XAMPP tienen en su my.cnf y en el RPATH las rutas de /opt/lampp, la version
# activa: se cambian por las suyas). Deja el socket en DB_TMP_SOCK; db_temp_stop lo para.
DB_TMP=""
function db_temp_start() {
    local dir=$1 data=$1/var/mysql server args user grants=(--skip-grant-tables)
    # (con --con-permisos, con sus usuarios y permisos: para cargar una base con su usuario lvm_bd_<base>,
    # o como root con --como-root)
    [ "$2" == "--con-permisos" ] && grants=()
    # Si su MariaDB ya esta en marcha (la arranco Docker, sin red), se usa esa: otra no podria abrir los
    # mismos datos. DB_TMP se queda vacio: db_temp_stop no la para
    if db_socket_alive "$data/mysql.sock"; then
        echo "Se usa el MariaDB que ya esta en marcha para Docker (sin red)"
        DB_TMP_SOCK=$data/mysql.sock DB_TMP_PID=""
        return 0
    fi
    # El dueño de los datos de verdad (-L: si var/mysql es un enlace, el de su destino). Nunca root:
    # un MariaDB de root escribiria como root donde le pidiera una base (DATA DIRECTORY, registros)
    user=$($SUDO stat -L -c %U "$data") || return 1
    [ -n "$TEST_DIR" ] && user=$(id -un)
    if [ "$user" == "root" ] || ! [[ "$user" =~ ^[a-z_][a-z0-9_-]*$ ]]; then
        echo "Las BBDD de lampp-${dir#/opt/lampp-} son de $user: no se arranca su MariaDB con ese usuario"
        return 1
    fi

    if [ -x "$dir/mysql/bin/mariadbd" ]; then
        server=("$dir/mysql/bin/mariadbd" --defaults-file="$dir/etc/my.cnf")
    elif [ -x "$dir/sbin/mysqld" ]; then
        server=(env LD_LIBRARY_PATH="$dir/lib" "$dir/sbin/mysqld" --defaults-file="$dir/etc/my.cnf"
            --basedir="$dir" --plugin-dir="$dir/lib/mysql/plugin/"
            --innodb-data-home-dir="$data/" --innodb-log-group-home-dir="$data/")
    else
        echo "lampp-${dir#/opt/lampp-} no tiene el servidor de MariaDB"

        return 1
    fi

    # La carpeta la crea root y es solo del dueño de los datos (700, como en el Mac): el servidor no
    # pide contraseña mientras dura la copia y otros usuarios del equipo no pueden llegar a su socket.
    # Si el dueño es otro (mysql), tu usuario entra por una ACL solo para ti (no por tu grupo, que
    # pueden compartir otros); sin ACL (sin setfacl o en un sistema de ficheros que no las admite),
    # como antes: 750 con tu grupo principal
    DB_TMP=$($SUDO mktemp -d /tmp/lvm-mysql-XXXX) || { DB_TMP=""; return 1; }
    DB_TMP_SOCK=$DB_TMP/mysql.sock
    if ! $SUDO chown "$user" "$DB_TMP" || ! $SUDO chmod 700 "$DB_TMP"; then
        $SUDO rm -rf "$DB_TMP"; DB_TMP=""; return 1
    fi
    if [ "$user" != "$(id -un)" ] && ! $SUDO setfacl -m "u:$(id -un):rx" "$DB_TMP" 2> /dev/null; then
        $SUDO chown "$user:$(id -gn)" "$DB_TMP" && $SUDO chmod 750 "$DB_TMP" || { $SUDO rm -rf "$DB_TMP"; DB_TMP=""; return 1; }
    fi

    echo "Arrancando un MariaDB temporal de lampp-${dir#/opt/lampp-} (sin red, solo para esta copia)..."
    $SUDO "${server[@]}" --datadir="$data" --user="$user" --skip-networking "${grants[@]}" \
        --socket="$DB_TMP_SOCK" --pid-file="$DB_TMP/mysql.pid" --log-error="$DB_TMP/mysql.log" \
        < /dev/null > /dev/null 2>&1 &
    local server_pid=$!
    DB_TMP_PID=$server_pid

    local i
    for i in $(seq 300); do
        [ -S "$DB_TMP_SOCK" ] && return 0
        # Si se ha parado (por ejemplo, porque otro MariaDB usa ya esa carpeta), no se espera mas
        # (sin kill -0: el pid es el del sudo, que es de root, y kill -0 a un proceso de root da
        # «no permitido» aunque siga vivo)
        [ -d "/proc/$server_pid" ] || break
        sleep 0.2
    done
    echo "No ha arrancado. Ultimas lineas de su registro:"
    # (lo lee el dueño de los datos, no root: si el registro fuera un enlace a un fichero de root,
    # root lo mostraria)
    $SUDO ${SUDO:+-u "$user"} tail -15 "$DB_TMP/mysql.log" 2> /dev/null | sed 's/^/  /'

    return 1
}

#@incluir comun/cargar-bases-datos-version/db_temp_kill_launched.sh
#@incluir comun/cargar-bases-datos-version/db_temp_stop.sh

# copiar-bd <base> <version de origen> <version de destino> [--como <nombre>] [--carpeta <carpeta|->]
# [--sustituir [--copia]] [--como-root] [--desde-fichero <volcado>]: copia una base a otra version, para probar el
# proyecto con otro PHP. Con --desde-fichero, en lugar de descargarla de la de origen, se carga ese volcado (.sql, .gz o
# .zip: una copia de produccion mas nueva) con el mismo nombre, vinculo y demas en la de destino. --como le da
# otro nombre en la de destino (base_8_4 -> base_8_5) y --carpeta la vincula alli a esa carpeta de
# proyecto (- = a ninguna; sin --carpeta, el vinculo no se toca). Se descarga de la de origen (como exportar-bd) a un
# fichero solo tuyo y se carga en la de destino con importar-bd (con el usuario de la base, sin DEFINER;
# con --como-root, como root: solo si la de origen es de confianza). Si la de destino no es la activa en
# marcha, se arranca su MariaDB solo para la copia (sin red y con su propio socket). La de origen no
# se toca
function copy_database() {
    local db=$1 src=$2 dst=$3 sdir ddir src_owner dst_owner tmp rc active active_owner
    local replace=0 load=(--crear) new="" link="" usage=0 backup=0 as_root=() from_file=""
    shift 3 2> /dev/null
    # --sustituir: si la de destino ya la tiene, se carga la de origen encima (la de destino se vacia
    # antes de cargar); con --copia, antes se guarda una copia suya en ~/nexum-backups
    while [ $# -gt 0 ]; do
        case $1 in
            --sustituir) replace=1; shift ;;
            --copia) backup=1; shift ;;
            --como-root) as_root=(--como-root); shift ;;
            --desde-fichero)
                [ -n "$2" ] || { usage=1; break; }
                from_file=$2
                shift 2 ;;
            --como|--carpeta)
                [ -n "$2" ] || { usage=1; break; }
                [ "$1" == --como ] && new=$2 || link=$2
                shift 2 ;;
            *) usage=1; break ;;
        esac
    done
    if [ -z "$db" ] || [ -z "$src" ] || [ -z "$dst" ] || [ $usage -eq 1 ]; then
        echo "Uso: nexum copiar-bd <base de datos> <version de origen> <version de destino> [--como <nombre>] [--carpeta <carpeta|->] [--sustituir [--copia]] [--como-root] [--desde-fichero <volcado>]"
        return 1
    fi
    if [ -n "$from_file" ] && { [ ! -f "$from_file" ] || [ ! -r "$from_file" ]; }; then
        echo "No se puede leer el fichero $from_file"
        return 1
    fi
    new=${new:-$db}
    db_valid_name "$db" || return 1
    db_valid_name "$new" || return 1
    link=${link%/}
    if [ -n "$link" ] && [ "$link" != "-" ]; then
        valid_project "$link" || return 1
    fi
    valid_version_name "$src" && valid_version_name "$dst" || { echo "Version no valida"; return 1; }
    sdir="${TEST_DIR:-/opt}/lampp-$src" ddir="${TEST_DIR:-/opt}/lampp-$dst"
    [ -d "$sdir" ] && [ ! -L "$sdir" ] || { echo "No existe la version lampp-$src"; return 1; }
    [ -d "$ddir" ] && [ ! -L "$ddir" ] || { echo "No existe la version lampp-$dst"; return 1; }
    src_owner=$(data_owner "$sdir"); src_owner=${src_owner:-$src}
    dst_owner=$(data_owner "$ddir"); dst_owner=${dst_owner:-$dst}
    if [ "$src_owner" == "$dst_owner" ]; then
        echo "lampp-$src y lampp-$dst comparten las BBDD: $db ya esta en las dos"
        return 1
    fi
    local shown=$db
    [ "$new" != "$db" ] && shown="$db (como $new)"
    # (con un volcado, la de origen no hace falta: solo da el nombre)
    if [ -z "$from_file" ] && ! db_names "/opt/lampp-$src_owner" | grep -qxF "$db"; then
        echo "No hay ninguna BBDD $db en lampp-$src"
        return 1
    fi
    if db_names "/opt/lampp-$dst_owner" | grep -qxF "$new"; then
        if [ $replace -eq 0 ]; then
            echo "lampp-$dst ya tiene una BBDD $new: no se toca (con --sustituir se pone la de lampp-$src en"
            echo "su lugar, y con --copia antes se guarda una copia suya; o copiala con otro nombre: --como)"
            return 1
        fi
        load=(--crear --sin-copia)
    else
        replace=0
    fi
    load+=("${as_root[@]}")
    active=$(active_dir)
    active_owner=""
    [ -n "$active" ] && { active_owner=$(data_owner "$active"); active_owner=${active_owner:-${active#/opt/lampp-}}; }
    if [ -n "$from_file" ]; then
        echo "Carga de $(basename "$from_file") en lampp-$dst como BBDD $new (lampp-$src no se toca)"
    else
        echo "Copia de la BBDD $shown: de lampp-$src a lampp-$dst (lampp-$src no se toca)"
    fi
    if [ "$DRY" -eq 1 ]; then
        [ $replace -eq 1 ] && [ $backup -eq 1 ] && echo "  [simulacion] copia de $new de lampp-$dst en ~/nexum-backups (la sustituida)"
        [ $replace -eq 1 ] && [ $backup -eq 0 ] && echo "  [simulacion] sin copia de $new de lampp-$dst (la sustituida)"
        if [ -n "$from_file" ]; then
            echo "  [simulacion] sin descargar nada de lampp-$src: se carga $from_file"
        else
            echo "  [simulacion] descarga de $db de lampp-$src a un fichero temporal en ~/.nexum"
        fi
        if [ "$dst_owner" == "$active_owner" ] && lampp_running; then
            echo "  [simulacion] carga en el MariaDB en marcha de lampp-$dst (importar-bd ${load[*]})"
        else
            echo "  [simulacion] MariaDB temporal de lampp-$dst (sin red) y carga de $new"
        fi
        if [ "$link" == "-" ]; then
            echo "  [simulacion] $new sin vincular a ningun proyecto en lampp-$dst"
        elif [ -n "$link" ]; then
            echo "  [simulacion] $new vinculada a $link en lampp-$dst"
        fi
        return 0
    fi
    if [ $replace -eq 1 ] && [ $backup -eq 0 ]; then
        echo "lampp-$dst ya tiene $new: se sustituye."
        echo "Sin copia: la que tenia no se podra recuperar (con --copia se guarda antes en ~/nexum-backups)"
    elif [ $replace -eq 1 ]; then
        local saved="$COPIES_DIR/bbdd/lampp-$dst/$new-antes-de-copiar-$(date +%Y%m%d-%H%M%S).sql.gz"
        echo "lampp-$dst ya tiene $new: antes se guarda una copia suya en $saved"
        copies_dir_of "$saved" || return 1
        if ! export_database "$new" "$saved" "$dst"; then
            echo "No se ha podido guardar la copia de $new de lampp-$dst, asi que no se ha cambiado nada."
            return 1
        fi
        db_temp_stop
    fi
    if [ -n "$from_file" ]; then
        # (el volcado que se ha dado, tal cual: no es una copia temporal, no se borra al acabar)
        tmp=$from_file
    else
        mkdir -p -m 700 "$LOG_DIR" || return 1
        tmp=$(mktemp "$LOG_DIR/copia-$db-XXXXXX") || return 1
        mv -f "$tmp" "$tmp.sql.gz" && tmp=$tmp.sql.gz || { rm -f "$tmp"; return 1; }
        # (si se cancela, db_cleanup la borra)
        DB_COPY_TMP=$tmp
        if ! export_database "$db" "$tmp" "$src"; then
            rm -f "$tmp"
            echo "No se ha podido descargar $db de lampp-$src: no se ha copiado nada."
            return 1
        fi
        db_temp_stop
    fi
    if [ "$dst_owner" == "$active_owner" ] && lampp_running; then
        import_database "$tmp" "$new" "${load[@]}"
        rc=$?
    else
        # MariaDB de la de destino solo para la copia, con sus usuarios (la carga va con el usuario de
        # la base). El cliente es el de esa version, sin sus ficheros de opciones (llevarian al socket
        # de la activa), por un envoltorio solo tuyo
        # El MariaDB y el cliente de la version duena de las BBDD de destino (si las comparte con
        # otra, la de la otra): su servidor es el que corresponde a esos datos
        local client libs="" odir="${TEST_DIR:-/opt}/lampp-$dst_owner"
        [ -d "$odir" ] && [ ! -L "$odir" ] || { { [ -n "$from_file" ] || rm -f "$tmp"; }; echo "No existe la version lampp-$dst_owner"; return 1; }
        if [ -x "$odir/mysql/bin/mariadb" ]; then
            client=$odir/mysql/bin/mariadb
        else
            # (el de XAMPP busca sus librerias en /opt/lampp/lib, que es la de la version activa)
            client=$odir/bin/mysql libs=$odir/lib
        fi
        if ! db_temp_start "$odir" --con-permisos; then
            { [ -n "$from_file" ] || rm -f "$tmp"; }
            db_temp_stop
            return 1
        fi
        if ! db_client_wrapper "$client" "$libs" "$DB_TMP_SOCK"; then
            { [ -n "$from_file" ] || rm -f "$tmp"; }
            db_temp_stop
            return 1
        fi
        DB_CLIENT=$DB_CLI DB_TARGET_FOLDER=$dst DB_TARGET_DATA="/opt/lampp-$dst_owner/var/mysql" import_database "$tmp" "$new" "${load[@]}"
        rc=$?
        db_client_wrapper_remove
        db_temp_stop
    fi
    { [ -n "$from_file" ] || rm -f "$tmp"; }
    DB_COPY_TMP=""
    if [ $rc -eq 0 ]; then
        if [ "$link" == "-" ]; then
            remember_project "$new" "" "$dst"
            echo "$new no queda vinculada a ningun proyecto en lampp-$dst (vinculala en Cargar proyecto)."
        elif [ -n "$link" ]; then
            remember_project "$new" "$link" "$dst"
            echo "$new queda vinculada al proyecto $link en lampp-$dst."
        fi
        echo "$new esta ahora en lampp-$dst. Para probar el proyecto con PHP $(php_version "$ddir" 2> /dev/null), cargalo"
        echo "en Proyectos y elige lampp-$dst en su Entorno."
    fi
    return $rc
}

# exportar-bd <base> <fichero .zip, .sql o .sql.gz> [version]: descarga una copia de la base (estructura,
# datos, rutinas y disparadores; sin eventos, que el MariaDB de XAMPP tiene desactivados), que se
# puede volver a cargar con importar-bd. Sin version, de la activa. Si la version (o la que tiene sus bases) es la activa y esta en marcha, se usa su
# MariaDB; si no, uno temporal (pide sudo).
function export_database() {
    local db=$1 dest=$2 folder=$3 rc

    if [ -z "$db" ] || [ -z "$dest" ]; then
        echo "Uso: nexum exportar-bd <base de datos> <fichero.zip|.sql|.sql.gz> [version]"

        return 1
    fi
    db_valid_name "$db" || return 1
    local active=$(active_dir)
    folder=${folder:-${active#/opt/lampp-}}
    local dir="${TEST_DIR:-/opt}/lampp-$folder"
    if [ -z "$folder" ] || [ ! -d "$dir" ]; then
        echo "No existe la version lampp-$folder"

        return 1
    fi
    local owner=$(data_owner "$dir")
    owner=${owner:-$folder}
    if ! db_names "/opt/lampp-$owner" | grep -qxF "$db"; then
        echo "No hay ninguna base de datos $db en lampp-$folder"

        return 1
    fi
    dest=$(readlink -m "$dest")
    if [ ! -d "$(dirname "$dest")" ] || [ ! -w "$(dirname "$dest")" ]; then
        echo "No se puede escribir en $(dirname "$dest")"

        return 1
    fi

    local active_owner=""
    if [ -n "$active" ]; then
        active_owner=$(data_owner "$active")
        active_owner=${active_owner:-${active#/opt/lampp-}}
    fi

    echo "Base de datos: $db (lampp-$folder$([ "$owner" != "$folder" ] && echo ", bases de lampp-$owner"))"
    echo "Destino: $dest"
    local dump=() query=() check i
    trap db_cleanup EXIT
    trap 'exit 130' INT TERM HUP
    if [ "$owner" == "$active_owner" ] && check=$(gui_db_check) && [[ "$check" != no\|* ]]; then
        db_connect
        rc=$?
        [ $rc -ne 0 ] && return $rc
        echo "Se usa el MariaDB en marcha de lampp-$DB_FOLDER (MariaDB $DB_VERSION)"
        dump=("${DB_SAFE[@]}" "${LVM_BD_VOLCADO:-$(dirname "$DB_CLIENT")/mysqldump}" -uroot)
        query=("${DB_SAFE[@]}" "$DB_CLIENT" -uroot -N)
    elif [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] MariaDB temporal de lampp-$owner y mysqldump $db > $dest"

        return 0
    else
        db_temp_start "/opt/lampp-$owner" || return 1
        # El cliente de la propia version (el de XAMPP, con sus bibliotecas)
        local client=/opt/lampp-$owner/mysql/bin/mariadb-dump sql=/opt/lampp-$owner/mysql/bin/mariadb
        [ -x "$client" ] || client=/opt/lampp-$owner/bin/mysqldump sql=/opt/lampp-$owner/bin/mysql
        dump=(env LD_LIBRARY_PATH="/opt/lampp-$owner/lib" "$client" --no-defaults -S "$DB_TMP_SOCK" -uroot)
        query=(env LD_LIBRARY_PATH="/opt/lampp-$owner/lib" "$sql" --no-defaults -S "$DB_TMP_SOCK" -uroot -N)
    fi
    # El administrador de pruebas (test_admin) no sale en la copia: sus filas de los usuarios de
    # WordPress y de los empleados de PrestaShop se quedan fuera del volcado (la BBDD de trabajo no
    # se toca). Esas tablas van aparte, con --where
    local skip=() only=() wheres=() mail_sql=""
    test_admin_filter "$db"
    [ ${#only[@]} -gt 0 ] && echo "El administrador de pruebas ($TEST_ADMIN_USER$([ ${#TEST_ADMIN_MAILS[@]} -gt 1 ] && echo " y los de antes")) no va en la copia"
    # Lo que cambio el correo de pruebas (plugins de WordPress, correo de PrestaShop) tampoco: la copia
    # lleva lo que habia antes (al final del volcado) y sin la tabla donde se apunto
    mail_export_filter "$db"
    [ -n "$mail_sql" ] && echo "Los cambios del correo de pruebas no van en la copia: lleva el correo como estaba"

    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] mysqldump $db > $dest"

        return 0
    fi

    local out=(cat) inner
    [[ "${dest,,}" == *.gz ]] && out=(gzip -6)
    if [[ "${dest,,}" == *.zip ]]; then
        inner=$(basename "$dest")
        inner=${inner%.*}
        out=(python3 -I -c "$ZIP_WRITE_PY" "${inner%.sql}.sql")
    fi
    local part="$dest.parte" errors=$(mktemp) routines=--routines pid
    DB_PART=$part
    echo "Descargando..."
    while :; do
        # (solo para ti: lleva la base entera, aunque la carpeta de destino sea de todos)
        ( umask 077; set -o pipefail
          { "${dump[@]}" --default-character-set=utf8mb4 --single-transaction --quick \
                $routines --triggers --max-allowed-packet=1G "${skip[@]}" "$db" || exit 1
            # (sin la linea del modo sandbox de cada volcado: solo la del primero, al principio, que la
            # carga sabe quitar para los MariaDB antiguos)
            for i in "${!only[@]}"; do
                "${dump[@]}" --default-character-set=utf8mb4 --single-transaction --quick --triggers \
                    --max-allowed-packet=1G --where="${wheres[$i]}" "$db" "${only[$i]}" | LC_ALL=C sed -E '/^\/\*M?!999999\\-/d' || exit 1
            done
            [ -z "$mail_sql" ] || printf '%s\n' "$mail_sql"; } < /dev/null 2> "$errors" | "${out[@]}" > "$part" ) &
        pid=$!
        while kill -0 $pid 2> /dev/null; do
            sleep 2
            kill -0 $pid 2> /dev/null && echo "  $(numfmt --to=iec --suffix=B "$(stat -c %s "$part" 2> /dev/null || echo 0)") escritos"
        done
        wait $pid && break
        rm -f "$part"
        # MariaDB actualizados sin mysql_upgrade (como el XAMPP 8.2.4 con datos de 10.1): mysql.proc
        # tiene columnas de menos y no se pueden leer las rutinas. Se descarga sin ellas
        if [ -n "$routines" ] && grep -q "mysql.proc" "$errors"; then
            echo "Aviso: no se pueden leer sus funciones y procedimientos (la tabla mysql.proc es de un"
            echo "MariaDB anterior); se descarga sin ellos. Las tablas y los datos van completos."
            routines=""
            continue
        fi
        cat "$errors"
        rm -f "$errors"
        echo "No se ha podido descargar la base de datos."

        return 1
    done
    rm -f "$errors"
    mv -f "$part" "$dest"
    DB_PART=""
    echo "Copia guardada: $dest ($(du -h "$dest" | cut -f1))"
}

# Correo de pruebas en las BBDD: WordPress (sus plugins de correo) y PrestaShop (su configuracion de
# correo, por SMTP a Mailpit). Lo que cambia se apunta, con lo de antes, en MAIL_TABLE de la propia
# base; MAIL_DB_PY lo deshace al cambiar de modo o apagarlo y para las copias (ver mail_export_filter)
MAIL_DB_PY='
import re, sys
# Correo de pruebas en una BBDD (mail_db y exportar-bd). Ordenes:
#   consulta                      (entrada: tabla<TAB>columna de la base) -> SQL que saca las filas
#   cambios <modo> <puerto> <sql> (entrada: esas filas) -> en <sql>, lo que deshace lo de antes y aplica
#                                 el modo (mailpit, desactivar, nada o apagado); en la salida, que cambia
#   copia                         (entrada: esas filas) -> SQL que deja los valores de antes (para el
#                                 final de un volcado)
# Las filas llegan con los valores en hexadecimal (- = NULL): O (opciones de WordPress), M (sitemeta de
# un multisitio), C (configuracion de PrestaShop), T (tabla y su tipo) y R (lo apuntado en MAIL_TABLE:
# tabla, fila, clave, tipo, ruta, valor de antes y valor puesto). Los nombres de tablas y claves se
# comprueban: la tabla apuntada puede venir de un volcado
Q = chr(39)
NAME = re.compile(r"^[A-Za-z0-9_]+$")
REC = "lvm_correo_original"
WP_OPTS = ("active_plugins", "wp_mail_smtp", "easy_wp_smtp", "solid_smtp_providers")
PS_MAIL = (("PS_MAIL_METHOD", "2"), ("PS_MAIL_SERVER", "127.0.0.1"), ("PS_MAIL_SMTP_PORT", None),
           ("PS_MAIL_SMTP_ENCRYPTION", "off"), ("PS_MAIL_USER", ""), ("PS_MAIL_PASSWD", ""))
# Plugins de correo de WordPress, por su carpeta: nombre y si su correo se lleva a Mailpit con
# phpmailer_init (los demas sustituyen wp_mail o mandan por una API: se desactivan). WP SMTP (Solid
# Mail) tambien se desactiva si tiene una conexion de Postmark, que va por API
PLUGINS = {
    "wp-mail-smtp": ("WP Mail SMTP", True), "wp-mail-smtp-pro": ("WP Mail SMTP Pro", True),
    "easy-wp-smtp": ("Easy WP SMTP", True), "smtp-mailer": ("SMTP Mailer", True),
    "wp-smtp": ("WP SMTP (Solid Mail)", True),
    "mailin": ("Brevo", False), "woocommerce-sendinblue-newsletter-subscription": ("Brevo para WooCommerce", False),
    "post-smtp": ("Post SMTP", False), "fluent-smtp": ("FluentSMTP", False), "gmail-smtp": ("Gmail SMTP", False),
    "wp-ses": ("WP Offload SES", False), "wp-offload-ses": ("WP Offload SES", False),
    "sendgrid-email-delivery-simplified": ("SendGrid", False), "mailgun": ("Mailgun", False),
    "postmark-approved-wordpress-plugin": ("Postmark", False), "sparkpost": ("SparkPost", False),
    "wp-mail-bank": ("Mail Bank", False), "mailjet-for-wordpress": ("Mailjet", False),
    "mailpoet": ("MailPoet", False), "suremails": ("SureMail", False),
}
# Opciones de WP Mail SMTP y Easy WP SMTP: con un servicio por API (brevo, sendgrid...), a mail()
MAILER_OPTS = {"wp_mail_smtp": ("wp-mail-smtp", "wp-mail-smtp-pro"), "easy_wp_smtp": ("easy-wp-smtp",)}
SMTP_MAILERS = (b"mail", b"smtp", b"pepipost")


def plugin_info(path):
    folder = path.split(b"/")[0].decode("utf-8", "replace").lower()
    if folder in PLUGINS:
        return PLUGINS[folder]
    if folder.startswith(("sendinblue", "brevo")):
        return ("Brevo", False)
    return None


# Datos serializados de PHP (los de las opciones): N, b, i, d, s y a (las claves, en orden). Los
# objetos no: esa opcion no se toca
def unser(b, i=0):
    t = b[i:i + 1]
    if t == b"N" and b[i + 1:i + 2] == b";":
        return ("N", b""), i + 2
    if t in (b"b", b"i", b"d") and b[i + 1:i + 2] == b":":
        j = b.index(b";", i)
        return (t.decode(), b[i + 2:j]), j + 1
    if t == b"s" and b[i + 1:i + 2] == b":":
        j = b.index(b":", i + 2)
        n = int(b[i + 2:j])
        if b[j + 1:j + 2] != b"\x22" or b[j + 2 + n:j + 4 + n] != b"\x22;":
            raise ValueError("cadena")
        return ("s", b[j + 2:j + 2 + n]), j + 4 + n
    if t == b"a" and b[i + 1:i + 2] == b":":
        j = b.index(b":", i + 2)
        n = int(b[i + 2:j])
        if b[j + 1:j + 2] != b"{":
            raise ValueError("lista")
        k, items = j + 2, []
        for _ in range(n):
            key, k = unser(b, k)
            if key[0] not in ("i", "s"):
                raise ValueError("clave")
            val, k = unser(b, k)
            items.append([key, val])
        if b[k:k + 1] != b"}":
            raise ValueError("fin de lista")
        return ("a", items), k + 1
    raise ValueError("tipo")


def parse(b):
    if b is None:
        return None
    try:
        v, i = unser(b)
    except (ValueError, IndexError):
        return None
    return v if i == len(b) else None


def ser(v):
    t, x = v
    if t == "N":
        return b"N;"
    if t in ("b", "i", "d"):
        return t.encode() + b":" + x + b";"
    if t == "s":
        return b"s:%d:\x22" % len(x) + x + b"\x22;"
    return b"a:%d:{" % len(x) + b"".join(ser(k) + ser(val) for k, val in x) + b"}"


def get_path(v, path):
    for part in path:
        if not v or v[0] != "a":
            return None
        v = next((val for k, val in v[1] if k == ("s", part)), None)
    return v


def set_path(v, path, new):
    for part in path[:-1]:
        v = next((val for k, val in v[1] if k == ("s", part)), None)
    for item in v[1]:
        if item[0] == ("s", path[-1]):
            item[1] = new


def sql(b):
    if b is None:
        return "NULL"
    return "0x" + b.hex().upper() if b else Q + Q


def unhex(x):
    if x == "-":
        return None
    if not re.fullmatch(r"(?:[0-9A-Fa-f]{2})*", x):
        raise ValueError("hex")
    return bytes.fromhex(x)


def read_rows():
    tables, rows, recs = {}, {}, []
    for line in sys.stdin.read().splitlines():
        f = line.split("\t")
        try:
            if f[0] == "T" and len(f) >= 3 and NAME.match(f[1]):
                tables[f[1]] = f[2]
            elif f[0] in ("O", "M", "C") and len(f) >= 5 and NAME.match(f[1]) and f[2].isdigit():
                rows[(f[1], f[2])] = {"kind": f[0], "name": f[3], "value": unhex(f[4]), "table": f[1], "id": f[2]}
            elif f[0] == "R" and len(f) >= 8:
                recs.append({"tabla": f[1], "fila": f[2], "clave": f[3], "tipo": f[4], "ruta": f[5],
                             "original": unhex(f[6]), "puesto": unhex(f[7])})
        except ValueError:
            continue
    # (solo lo apuntado sobre tablas de esta base que se han leido, con claves y tipos conocidos)
    known = set(WP_OPTS) | {"active_sitewide_plugins"} | {n for n, _ in PS_MAIL}
    recs = [r for r in recs if r["tabla"] in tables and tables[r["tabla"]] in ("wp", "ms", "ps")
            and r["fila"].isdigit() and r["clave"] in known
            and r["tipo"] in ("quitados", "ruta", "valor", "nuevo") and r["ruta"] in ("", "mail/mailer")]
    return tables, rows, recs


def restore(rows, recs, notes):
    """Deja en rows lo de antes (lo apuntado, del ultimo al primero). Lo que se ha cambiado despues en
    local (otro plugin activado, otro servidor de correo) se respeta."""
    back = {}
    for r in reversed(recs):
        row = rows.get((r["tabla"], r["fila"]))
        if not row or row.get("gone") or row["name"] != r["clave"]:
            continue
        if r["tipo"] == "nuevo":
            if row["value"] == r["puesto"]:
                row["gone"] = True
        elif r["tipo"] == "valor":
            if row["value"] == r["puesto"]:
                row["value"] = r["original"]
                back.setdefault(r["tabla"], set()).add("correo de PrestaShop")
        elif r["tipo"] == "ruta":
            cur = parse(row["value"])
            path = [p.encode() for p in r["ruta"].split("/")]
            got = get_path(cur, path)
            if got and got[0] == "s" and got[1] == r["puesto"] and r["original"] is not None:
                set_path(cur, path, ("s", r["original"]))
                row["value"] = ser(cur)
                back.setdefault(r["tabla"], set()).add("su servicio de correo")
        elif r["tipo"] == "quitados":
            cur, old = parse(row["value"]), parse(r["original"])
            if not cur or not old or cur[0] != "a" or old[0] != "a":
                continue
            names = []
            if r["clave"] == "active_plugins":
                have = {ser(v) for _k, v in cur[1]}
                last = max([int(k[1]) for k, _v in cur[1] if k[0] == "i"] + [-1])
                for _k, v in old[1]:
                    if ser(v) not in have and v[0] == "s":
                        last += 1
                        cur[1].append([("i", str(last).encode()), v])
                        names.append(v[1])
            else:
                have = {k for k, _v in cur[1]}
                for k, v in old[1]:
                    if k not in have:
                        cur[1].append([k, v])
                        names.append(k[1])
            if names:
                row["value"] = ser(cur)
                back.setdefault(r["tabla"], set()).update(
                    (plugin_info(n) or (n.decode("utf-8", "replace"),))[0] for n in names)
    for t in sorted(back):
        notes.append("Correo de pruebas deshecho en %s: vuelve %s" % (t, ", ".join(sorted(back[t]))))


def apply(tables, rows, mode, port, recs, inserts, notes):
    """Aplica el modo sobre rows (ya con lo de antes) y apunta en recs lo que cambia."""
    if mode not in ("mailpit", "desactivar"):
        return
    for t, kind in sorted(tables.items()):
        mine = [r for r in rows.values() if r["table"] == t and not r.get("gone")]
        if kind in ("wp", "ms"):
            key = "active_plugins" if kind == "wp" else "active_sitewide_plugins"
            providers = next((r["value"] or b"" for r in mine if r["name"] == "solid_smtp_providers"), b"")
            row = next((r for r in mine if r["name"] == key), None)
            cur = parse(row["value"]) if row else None
            active = set()
            if row and not (cur and cur[0] == "a"):
                notes.append("Aviso: WordPress (%s): no se pueden leer sus plugins activos; revisa sus plugins de correo" % t)
            if cur and cur[0] == "a":
                keep, gone = [], []
                for k, v in cur[1]:
                    path = (v if kind == "wp" else k)
                    path = path[1] if path[0] == "s" else b""
                    info = plugin_info(path) if path else None
                    off = info is not None and (mode == "desactivar" or not info[1]
                                                or (path.startswith(b"wp-smtp/") and b"postmark" in providers.lower()))
                    (gone if off else keep).append([k, v])
                    if not off and path:
                        active.add(path.split(b"/")[0].decode("utf-8", "replace").lower())
                if gone:
                    if kind == "wp":
                        keep = [[("i", str(n).encode()), v] for n, (_k, v) in enumerate(keep)]
                    row["value"] = ser(("a", keep))
                    recs.append((t, row["id"], key, "quitados", "", ser(("a", gone)), None))
                    names = sorted({(plugin_info((v if kind == "wp" else k)[1]) or ("?",))[0] for k, v in gone})
                    notes.append("WordPress (%s): desactivados en la copia local: %s" % (t, ", ".join(names)))
            if mode == "mailpit" and kind == "wp":
                for opt, folders in MAILER_OPTS.items():
                    r = next((x for x in mine if x["name"] == opt), None)
                    if not r or not active & set(folders):
                        continue
                    cur = parse(r["value"])
                    got = get_path(cur, [b"mail", b"mailer"])
                    if cur is None:
                        notes.append("Aviso: WordPress (%s): no se puede leer la configuracion de %s; revisa por donde manda"
                                     % (t, PLUGINS[folders[0]][0]))
                    if got and got[0] == "s" and got[1] not in SMTP_MAILERS:
                        set_path(cur, [b"mail", b"mailer"], ("s", b"mail"))
                        r["value"] = ser(cur)
                        recs.append((t, r["id"], opt, "ruta", "mail/mailer", got[1], b"mail"))
                        notes.append("WordPress (%s): %s mandaba por %s (API): ahora por PHP, a Mailpit"
                                     % (t, PLUGINS[folders[0]][0], got[1].decode("utf-8", "replace")))
        elif kind == "ps":
            changed = False
            for name, want in PS_MAIL:
                want = (want if want is not None else port).encode()
                same = [r for r in mine if r["name"] == name]
                if not same:
                    # (una que se borro al deshacer, con su numero, o una nueva para todas las tiendas)
                    old = next((r for r in rows.values() if r["table"] == t and r.get("gone") and r["name"] == name), None)
                    if old:
                        old["gone"], old["value"] = False, want
                        recs.append((t, old["id"], name, "nuevo", "", None, want))
                    else:
                        inserts.append((t, name, want))
                    changed = True
                for r in same:
                    if r["value"] != want:
                        recs.append((t, r["id"], name, "valor", "", r["value"], want))
                        r["value"] = want
                        changed = True
            if changed or any(x[0] == t for x in recs):
                notes.append("PrestaShop (%s): correo por SMTP a Mailpit (127.0.0.1:%s)" % (t, port))


COLS = {"O": ("option_value", "option_id"), "M": ("meta_value", "meta_id"), "C": ("value", "id_configuration")}


def statements(rows, before):
    out = []
    for key, r in sorted(rows.items()):
        val, idc = COLS[r["kind"]]
        if r.get("gone"):
            out.append("DELETE FROM `%s` WHERE %s = %s;" % (r["table"], idc, r["id"]))
        elif r["value"] != before[key]:
            out.append("UPDATE `%s` SET %s = %s WHERE %s = %s;" % (r["table"], val, sql(r["value"]), idc, r["id"]))
    return out


cmd = sys.argv[1] if len(sys.argv) > 1 else ""
if cmd == "consulta":
    cols = {}
    for line in sys.stdin.read().splitlines():
        f = line.split("\t")
        if len(f) >= 2 and NAME.match(f[0]):
            cols.setdefault(f[0], set()).add(f[1])
    out = []
    lit = lambda s: Q + s + Q
    for t, c in sorted(cols.items()):
        if t == REC and {"tabla", "fila", "clave", "tipo", "ruta", "original", "puesto"} <= c:
            out.append("SELECT %s, %s, %s;" % (lit("T"), lit(t), lit("rec")))
            out.append("SELECT %s, tabla, fila, clave, tipo, ruta, IFNULL(HEX(original), %s), IFNULL(HEX(puesto), %s) FROM `%s` ORDER BY id;"
                       % (lit("R"), lit("-"), lit("-"), t))
        elif {"option_id", "option_name", "option_value"} <= c:
            out.append("SELECT %s, %s, %s;" % (lit("T"), lit(t), lit("wp")))
            out.append("SELECT %s, %s, option_id, option_name, IFNULL(HEX(option_value), %s) FROM `%s` WHERE option_name IN (%s);"
                       % (lit("O"), lit(t), lit("-"), t, ", ".join(lit(n) for n in WP_OPTS)))
        elif {"meta_id", "meta_key", "meta_value", "site_id"} <= c:
            out.append("SELECT %s, %s, %s;" % (lit("T"), lit(t), lit("ms")))
            out.append("SELECT %s, %s, meta_id, meta_key, IFNULL(HEX(meta_value), %s) FROM `%s` WHERE meta_key = %s;"
                       % (lit("M"), lit(t), lit("-"), t, lit("active_sitewide_plugins")))
        elif {"id_configuration", "name", "value", "id_shop", "id_shop_group"} <= c:
            out.append("SELECT %s, %s, %s;" % (lit("T"), lit(t), lit("ps")))
            out.append("SELECT %s, %s, id_configuration, name, IFNULL(HEX(value), %s) FROM `%s` WHERE name IN (%s);"
                       % (lit("C"), lit(t), lit("-"), t, ", ".join(lit(n) for n, _v in PS_MAIL)))
    print("\n".join(out))
elif cmd in ("cambios", "copia"):
    tables, rows, recs = read_rows()
    before = {k: r["value"] for k, r in rows.items()}
    notes, new_recs, inserts = [], [], []
    restore(rows, recs, notes)
    if cmd == "copia":
        st = statements(rows, before)
        if st:
            print("\n-- lvm-instalador: el correo de pruebas cambio esto en la copia local; aqui vuelve lo de antes")
            print("\n".join(st))
        sys.exit(0)
    mode, port, dst = sys.argv[2], sys.argv[3], sys.argv[4]
    if not port.isdigit():
        sys.exit("puerto no valido")
    apply(tables, rows, mode, port, new_recs, inserts, notes)
    st = statements(rows, before)
    has_rec = "rec" in tables.values()
    out = []
    if st or inserts or new_recs or has_rec:
        if new_recs or inserts:
            out.append("CREATE TABLE IF NOT EXISTS `%s` (id INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY, "
                       "tabla VARCHAR(64) NOT NULL, fila VARCHAR(20) NOT NULL, clave VARCHAR(191) NOT NULL, "
                       "tipo VARCHAR(16) NOT NULL, ruta VARCHAR(64) NOT NULL DEFAULT %s, original LONGTEXT NULL, "
                       "puesto LONGTEXT NULL, cuando DATETIME NULL) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 "
                       "COMMENT=%s;" % (REC, Q + Q, Q + "lvm-instalador: correo de pruebas, valores de antes (no va en las copias)" + Q))
        out.append("START TRANSACTION;")
        if has_rec and (new_recs or inserts):
            out.append("DELETE FROM `%s`;" % REC)
        out += st
        cols = "(tabla, fila, clave, tipo, ruta, original, puesto, cuando)"
        for t, fila, clave, tipo, ruta, orig, put in new_recs:
            out.append("INSERT INTO `%s` %s VALUES (%s, %s, %s, %s, %s, %s, %s, NOW());"
                       % (REC, cols, Q + t + Q, Q + fila + Q, Q + clave + Q, Q + tipo + Q, Q + ruta + Q, sql(orig), sql(put)))
        for t, name, val in inserts:
            out.append("INSERT INTO `%s` (id_shop_group, id_shop, name, value, date_add, date_upd) VALUES (NULL, NULL, %s, %s, NOW(), NOW());"
                       % (t, Q + name + Q, sql(val)))
            out.append("INSERT INTO `%s` %s VALUES (%s, LAST_INSERT_ID(), %s, %s, %s, NULL, %s, NOW());"
                       % (REC, cols, Q + t + Q, Q + name + Q, Q + "nuevo" + Q, Q + Q, sql(val)))
        out.append("COMMIT;")
        if has_rec and not (new_recs or inserts):
            out.append("DROP TABLE IF EXISTS `%s`;" % REC)
    with open(dst, "w", encoding="utf-8") as f:
        f.write("\n".join(out) + ("\n" if out else ""))
    for n in notes:
        print(n)
else:
    sys.exit("uso: consulta | cambios <modo> <puerto> <sql> | copia")
'

#@incluir comun/cargar-bases-datos-version/mail_db_rows.sh
#@incluir comun/cargar-bases-datos-version/mail_export_filter.sh

# Copias en .zip (como las que se descargan del servidor): el .sql de dentro se lee sin
# descomprimirlo a disco. "info <zip>" -> nombre|tamaño|empieza por la linea del modo sandbox (1/0);
# "extraer <zip o ->" lo escribe en la salida ("-": el zip es la entrada estandar, para que el
# avance se vea en la posicion del descriptor)
ZIP_SQL_PY='
import re, shutil, sys, zipfile
# Los nombres de dentro del .zip salen en la terminal: sin caracteres de control
def clean(name):
    return re.sub(r"[\x00-\x1f\x7f-\x9f]", "?", name)
mode, src = sys.argv[1], sys.argv[2]
f = open(0, "rb", closefd=False) if src == "-" else open(src, "rb")
try:
    z = zipfile.ZipFile(f)
except Exception as exc:
    print("ERROR|El fichero .zip no es valido: %s" % clean(str(exc)))
    sys.exit(1)
sqls = [i for i in z.infolist() if not i.is_dir() and not i.filename.startswith("__MACOSX/")
        and i.filename.lower().endswith(".sql")]
if not sqls:
    print("ERROR|El .zip no tiene ningun fichero .sql dentro")
    sys.exit(1)
if len(sqls) > 1:
    print("ERROR|El .zip tiene varios .sql (%s): deja solo el que quieras cargar"
          % ", ".join(clean(i.filename) for i in sqls))
    sys.exit(1)
if mode == "info":
    with z.open(sqls[0]) as m:
        first = m.readline(200)
    print("%s|%d|%d" % (clean(sqls[0].filename).replace("|", " "), sqls[0].file_size,
                        1 if re.match(rb"/\*M?!999999\\-", first.lstrip(b"\xef\xbb\xbf")) else 0))
    sys.exit(0)
try:
    with z.open(sqls[0]) as m:
        shutil.copyfileobj(m, sys.stdout.buffer, 1 << 20)
except BrokenPipeError:
    sys.exit(1)
'

# Escribe en un .zip (en la salida) lo que llega por la entrada, como un unico <nombre>.sql
ZIP_WRITE_PY='
import shutil, sys, time, zipfile
info = zipfile.ZipInfo(sys.argv[1], time.localtime()[:6])
info.compress_type = zipfile.ZIP_DEFLATED
info.external_attr = 0o644 << 16
with zipfile.ZipFile(sys.stdout.buffer, "w", zipfile.ZIP_DEFLATED) as z:
    with z.open(info, "w", force_zip64=True) as m:
        shutil.copyfileobj(sys.stdin.buffer, m, 1 << 20)
'

#@incluir comun/cargar-bases-datos-version/import_database.sh

#@incluir comun/cargar-bases-datos-version/import_need_root.sh
#@incluir comun/cargar-bases-datos-version/db_lock_import_user.sh
#@incluir comun/cargar-bases-datos-version/db_import_checks.sh
#@incluir comun/cargar-bases-datos-version/sql_parallel.sh
#@incluir comun/cargar-bases-datos-version/db_system_outdated.sh

# Registro de errores de MariaDB de una version: el .err mas grande de var/mysql (solo su ruta)
function db_error_log() {
    find "$1/var/mysql" -maxdepth 1 -type f -name '*.err' -printf '%s %p\n' 2> /dev/null | sort -rn | head -1 | cut -d' ' -f2-
}

#@incluir comun/cargar-bases-datos-version/repair_db_system.sh

#@incluir comun/cargar-bases-datos-version/wait_mariadb.sh

#@incluir comun/cargar-bases-datos-version/secure_mariadb.sh

#@incluir comun/cargar-bases-datos-version/import_project.sh

# Codigo de la ventana (Python). No puede contener una linea con solo LVM_GUI_PY.
function gui_source() {
    cat <<'LVM_GUI_PY'
#@incluir ventana/
LVM_GUI_PY
}

