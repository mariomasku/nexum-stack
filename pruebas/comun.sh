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
    db_cache_key file_size file_owner file_group root_group vsort fd_watch download_verified apache_reload_if_active human_size"
fail=0
ok()  { echo "  ok    $1"; }
bad() { echo "  FALLA $1"; fail=1; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
