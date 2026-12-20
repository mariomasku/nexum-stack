# Ayudas de las pruebas. extract <script> <funcion...>: define en este bash las funciones del script
# TMPBASE: donde cada prueba crea su carpeta de trabajo (mktemp -d). todas.sh crea una por ejecucion
# (LVM_TMP) y la borra al acabar; una prueba lanzada sola usa ${TMPDIR:-/tmp}.
TMPBASE=${LVM_TMP:-${TMPDIR:-/tmp}}
# DATOS: ficheros fijos de las pruebas (certificado de fabrica falso, script viejo del Mac...)
DATOS=$(cd "$(dirname "${BASH_SOURCE[0]}")/datos" && pwd)
extract() {
    local src=$1 f; shift
    for f in "$@"; do
        eval "$(awk -v n="$f" '$0 ~ "^function "n"\\(\\) \\{" {p=1} p {print} p && /^}/ {exit}' "$src")"
        declare -F "$f" > /dev/null || { echo "no esta la funcion $f"; return 1; }
        # (las copias van a su carpeta de ~/nexum-backups con copies_in: con lo que la use, tambien ella)
        if [ "$f" != copies_in ] && declare -f "$f" | grep -qE "copies_(in|dir_of) " && ! declare -F copies_dir_of > /dev/null; then
            extract "$src" copies_in copies_dir_of || return 1
        fi
        # (las constantes que usa y la prueba no ha puesto: solo las de «NOMBRE='literal'», que no ejecutan nada)
        local c line
        for c in $(declare -f "$f" | grep -oE '\$\{?[A-Z][A-Z0-9_]+' | tr -d '${' | sort -u); do
            [ -n "${!c+x}" ] && continue
            line=$(grep -m1 -E "^$c='[^'\\$\`]*'\$" "$src") && eval "$line"
        done
        # (y las de la plataforma, src/linux|mac/plataforma.sh, que usa lo de src/comun: las que la
        # prueba no haya puesto ya a su manera)
        local p
        for p in $PLATFORM_FUNCS; do
            [ "$p" != "$f" ] && ! declare -F "$p" > /dev/null && declare -f "$f" | grep -qE "(^|[^A-Za-z0-9_])$p( |\)|$)" \
                && { extract "$src" "$p" || return 1; }
        done
    done
    return 0
}
PLATFORM_FUNCS="version_label version_dir version_name version_dirs version_files active_files version_dir_trusted
    db_cache_key file_size file_owner file_group root_group vsort fd_watch download_verified apache_reload_if_active human_size version_use"
# asks_password <script> <orden> [argumentos]: en una tarea de la ventana (LVM_TAREA=1), ¿pide antes la
# contraseña de administrador? Ejecuta el bloque de LVM_TAREA del script construido (el último) con
# sudo_first cambiado por un aviso: lo que hace, no cómo está escrito
asks_password() {
    local src=$1 block
    shift
    block=$(awk '/^if \[ "\$\{LVM_TAREA:-\}" == 1 \]; then$/ {f=1; b=""} f {b = b $0 "\n"} f && /^fi$/ {f=0; last=b} END {printf "%s", last}' "$src")
    [ -n "$block" ] || { echo "no esta el bloque de LVM_TAREA en $src"; return 2; }
    ( sudo_first() { echo PIDE; }; LVM_TAREA=1; eval "$block" ) 2> /dev/null < /dev/null | grep -q PIDE
}
# XT: de donde sacan las pruebas una MariaDB y un Apache de verdad (bin, sbin, lib y etc, como en un XAMPP), y XTB, el
# basedir de esa MariaDB. El XAMPP de /opt/lampp-8.2.4 si esta; si no, la MariaDB de una pila propia (la mas antigua,
# con sus programas enlazados en una carpeta con esa forma) y sin Apache: lo que lo necesita, no se prueba (xt_apache).
# Exportadas: tambien las leen los programas de una linea que escriben las pruebas
xt_find() {
    local d
    export XT=/opt/lampp-8.2.4 XTB=/opt/lampp-8.2.4
    [ -x "$XT/sbin/mysqld" ] && return 0
    for d in $(ls -d /opt/lampp-*/ 2> /dev/null | sort -V); do
        d=${d%/}
        [ -L "$d" ] || [ ! -x "$d/mysql/bin/mariadbd" ] && continue
        XT=$TMPBASE/lampp-prueba-${d##*/lampp-} XTB=$d/mysql
        [ -d "$XT" ] && return 0
        # (los bloques van a la vez: se prepara aparte y se pone de una vez; si otro se adelanta, el suyo vale)
        local t
        t=$(mktemp -d "$TMPBASE/lampp-nueva.XXXXXX") || return 1
        mkdir -p "$t/bin" "$t/sbin" "$t/lib"
        ln -s "$XTB/bin/mariadbd" "$t/sbin/mysqld"
        ln -s "$XTB/bin/mariadb" "$t/bin/mysql"
        ln -s "$XTB/bin/mariadb-dump" "$t/bin/mysqldump"
        ln -s "$XTB/bin/my_print_defaults" "$t/bin/my_print_defaults"
        # (de una en una: con todos los bloques creando la suya a la vez, alguna fallaba)
        printf '#!/bin/bash\nexec 9> "%s/mariadb-crear.lock"\nflock 9\n"%s" "$@" 9>&-\n' "$TMPBASE" \
            "$XTB/scripts/$(ls "$XTB/scripts" | grep -m1 -E '^(mariadb-install-db|mysql_install_db)$')" > "$t/bin/mysql_install_db"
        chmod +x "$t/bin/mysql_install_db"
        mv -T "$t" "$XT" 2> /dev/null || rm -rf "$t"
        return 0
    done
}
xt_find
xt_apache() { [ -x "$XT/bin/httpd" ] && [ -f "$XT/etc/httpd.conf" ] && return 0; echo "  ok    (sin el Apache de un XAMPP en /opt: ${1:-no se prueba en Apache})"; return 1; }
fail=0
ok()  { echo "  ok    $1"; }
bad() { echo "  FALLA $1"; fail=1; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
