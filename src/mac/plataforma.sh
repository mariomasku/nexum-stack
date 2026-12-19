# Lo que cambia entre Linux y Mac, para lo de src/comun: las dos plataformas dan estas mismas funciones
# (src/linux/plataforma.sh y src/mac/plataforma.sh), y lo común solo las usa a ellas. En el Mac, cada
# versión es $BASE_DIR/XAMPP-<versión> (XAMPP-<versión>), con sus programas y sus datos en xamppfiles
#
#   version_label <versión>          el nombre que se enseña: XAMPP-8.2.12
#   version_dir <versión>            su carpeta: /Library/Nexum/XAMPP-8.2.12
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
    echo "XAMPP-$1"
}

function version_dir() {
    echo "$BASE_DIR/XAMPP-$1"
}

function version_name() {
    echo "${1##*/XAMPP-}"
}

# (de la más antigua a la más nueva; hasta la 1.36, XAMPP-X.Y)
function version_dirs() {
    local dir name

    for dir in "$BASE_DIR"/XAMPP-*; do
        name=${dir##*/XAMPP-}
        [ -d "$dir" ] && [ ! -L "$dir" ] && [[ "$name" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] && echo "$name $dir"
    done | sort -t. -k1,1n -k2,2n -k3,3n | cut -d' ' -f2-
}

function version_files() {
    echo "$1/xamppfiles"
}

function active_files() {
    echo "$LINK/xamppfiles"
}

# (sin sudo, en las pruebas, no hay nada de root que proteger)
function version_dir_trusted() {
    [ -z "$SUDO" ] || trusted_version_dir "$(version_dir "$1")"
}

function db_cache_key() {
    version_name "$1"
}

function file_size() {
    stat -f %z "$1"
}

function file_owner() {
    stat -f %Su "$1"
}

function file_group() {
    stat -f %Sg "$1"
}

function root_group() {
    echo admin
}

# (macOS no tiene sort -V; 1.3.9 < 1.3.9a < 1.3.10)
function vsort() {
    python3 -I -c 'import re, sys
items = {line.strip() for line in sys.stdin if line.strip()}
key = lambda s: [(0, int(p)) if p.isdigit() else (1, p) for p in re.findall(r"\d+|[a-z]+", s)]
print("\n".join(sorted(items, key=key)))'
}

# (macOS no tiene /proc: lsof dice por dónde va)
function fd_watch() {
    echo "lsof|$1:$2"
}

function download_verified() {
    download "$1" "$2" "$3" "$1.asc" "$4"
}

function apache_reload_if_active() {
    if [ "$(active_dir)" == "$(realpath_f "$(version_dir "$1")")" ] && service_running apache; then
        run xampp_ctl reloadapache > /dev/null
    fi
    return 0
}

function version_use() {
    use_version "$1"
}
