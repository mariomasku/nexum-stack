# Lo que cambia entre Linux y Mac, para lo de src/comun: las dos plataformas dan estas mismas funciones
# (src/linux/plataforma.sh y src/mac/plataforma.sh), y lo común solo las usa a ellas. En Linux, cada
# versión es /opt/lampp-<versión> (lampp-<versión>), con sus programas y sus datos ahí mismo
#
#   version_label <versión>          el nombre que se enseña: lampp-8.2.12
#   version_dir <versión>            su carpeta: /opt/lampp-8.2.12
#   version_name <carpeta>           de la carpeta, la versión
#   version_dirs                     las carpetas de las versiones instaladas
#   version_files <carpeta>          donde están bin/, var/mysql y phpmyadmin de esa versión
#   active_files                     lo mismo de la versión activa (por su enlace)
#   version_dir_trusted <versión>    root puede tocarla: es suya y no es un enlace
#   db_cache_key <carpeta>           de qué versión son los datos de MariaDB (la caché de los tamaños)
#   file_size <fichero>              en bytes
#   file_owner / file_group <ruta>   el nombre del dueño y del grupo
#   root_group                       el grupo de root para lo que instala root
#   vsort                            ordena versiones (8.2.9 antes que 8.2.12), sin repetidas
#   fd_watch <pid> <fd>              cómo se ve cuánto se ha leído: «modo|ruta» del fichero de progreso
#   download_verified <url> <fichero> <sha256> <clave>   descarga con su suma y su firma (.asc)
#   apache_reload_if_active <versión>   si es la activa y Apache está en marcha, lo recarga
#   version_use <versión>            la activa (use)

function version_label() {
    echo "lampp-$1"
}

function version_dir() {
    echo "/opt/lampp-$1"
}

function version_name() {
    echo "${1##*/lampp-}"
}

function version_dirs() {
    lampp_dirs
}

function version_files() {
    echo "$1"
}

function active_files() {
    echo /opt/lampp
}

# (también /opt, de root: si no, quien pudiera escribir en /opt cambiaría la carpeta de la versión)
function version_dir_trusted() {
    local root
    root=$(version_dir "$1")
    vhosts_root > /dev/null
    [ ! -L "$root" ] && [ "$(stat -c %u /opt)" == 0 ] && [ "$(stat -c %u "$root")" == 0 ]
}

# (con datos compartidos, los de la versión que los tiene; si no, los de la suya)
function db_cache_key() {
    local owner
    owner=$(data_owner "$1")
    echo "${owner:-$(version_name "$1")}"
}

function file_size() {
    stat -c %s "$1"
}

function file_owner() {
    stat -c %U "$1"
}

function file_group() {
    stat -c %G "$1"
}

function root_group() {
    echo root
}

function vsort() {
    sort -V -u
}

function fd_watch() {
    echo "fdpos|/proc/$1/fdinfo/$2"
}

function download_verified() {
    local fprs=GPG_FPR_$4
    download_signed "$1" "$2" "$3" "${!fprs}"
}

function apache_reload_if_active() {
    if [ "$(active_dir)" == "$(version_dir "$1")" ] && [ -f /opt/lampp/logs/httpd.pid ]; then
        run sudo /opt/lampp/lampp reloadapache > /dev/null
    fi
    return 0
}

function version_use() {
    use_lampp "$1"
}
