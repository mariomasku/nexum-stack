#!/bin/bash
# Memoria para desarrollo (Linux y Mac 1.60.2): SECURE_PY pone en cada version un bloque de Nexum al final
# de etc/httpd.conf (prefork con pocos procesos esperando que se renuevan cada 100 conexiones; event y
# worker con menos hilos esperando), en my.cnf key_buffer_size = 16M y aria_pagecache_buffer_size = 32M
# (comentando los mas altos) y, en un PHP-FPM con procesos esperando, pm = ondemand. Una version ya
# protegida sale en el aviso hasta ponerlo, y aplicarlo dos veces no cambia nada la segunda. Las pilas
# propias salen ya con todo. Con XAMPP 8.2.4 en /opt/lampp-8.2.4 (y una pila en /opt/lampp-8.5), tambien
# httpd -t y MariaDB con los ficheros de verdad (sin root: solo se leen).
# Uso: memoria-1602.sh <script>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
MAC=0; grep -qE '^    BASE_DIR=(/Applications|/Library/Nexum)$' "$SRC" && MAC=1
W=$(mktemp -d "$TMPBASE/w-mem1602.XXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
getvar() { ( eval "$(sed -n "/^$1='/,/^'\$/p" "$SRC")"; printf '%s.' "${!1}" ); }
SECURE_PY=$(getvar SECURE_PY); SECURE_PY=${SECURE_PY%.}
APACHE_MEMORY_CONF=$(getvar APACHE_MEMORY_CONF); APACHE_MEMORY_CONF=${APACHE_MEMORY_CONF%.}
MARIADB_MEMORY_CNF=$(getvar MARIADB_MEMORY_CNF); MARIADB_MEMORY_CNF=${MARIADB_MEMORY_CNF%.}
VH=$(getvar UNKNOWN_HOST_VHOST); VH=${VH%.}; SSL=$(getvar UNKNOWN_HOST_SSL); SSL=${SSL%.}
CONF=$(grep -m1 '^UNKNOWN_HOST_CONF=' "$SRC" | cut -d= -f2)
[ -n "$SECURE_PY" ] && [ -n "$APACHE_MEMORY_CONF" ] && [ -n "$MARIADB_MEMORY_CNF" ] || { echo "no estan SECURE_PY o los ajustes de memoria"; exit 1; }
body() { awk -v n="$1" '$0 ~ "^function "n"\\(\\) \\{" {p=1} p {print} p && /^}/ {exit}' "$SRC"; }

# SECURE_PY como lo llama el script: sec <base> [sin] (sin: sin los ajustes de memoria, como la 1.60.1)
sec() {
    local o=$W/o.$RANDOM
    mkdir -p "$o"
    if [ "$2" == sin ]; then
        python3 -I -c "$SECURE_PY" "$1" "$o" 1 "$CONF" "$VH" "$SSL"
    else
        LVM_MEMORIA_APACHE=$APACHE_MEMORY_CONF LVM_MEMORIA_MARIADB=$MARIADB_MEMORY_CNF \
            python3 -I -c "$SECURE_PY" "$1" "$o" 1 "$CONF" "$VH" "$SSL"
    fi
}
# Aplica lo que diga SECURE_PY (como secure_lampp, sin root): apply <base> [sin]
apply() {
    local rel src what
    while IFS='|' read -r rel src what; do
        [ -n "$rel" ] || continue
        if [[ "$rel" == */ ]]; then mkdir -p "$1/$rel"; continue; fi
        mkdir -p "$(dirname "$1/$rel")" && cp "$src" "$1/$rel"
    done <<< "$(sec "$1" "$2")"
}
of() { awk -F'|' -v r="$2" '$1 == r {print $3}' <<< "$1"; }

# --- Un XAMPP (prefork, PHP dentro de Apache) con lo de fabrica: el httpd-mpm.conf sin incluir y key_buffer=160M
X=$W/xampp; mkdir -p "$X/etc/extra" "$X/bin"
if [ -f /opt/lampp-8.2.4/etc/httpd.conf ] && [ -f /opt/lampp-8.2.4/etc/my.cnf ] && [ -r /opt/lampp-8.2.4/etc/my.cnf ]; then
    cp /opt/lampp-8.2.4/etc/httpd.conf /opt/lampp-8.2.4/etc/my.cnf "$X/etc/"
    # (si ya se han protegido en este equipo, sin los ajustes de memoria: la prueba parte de como estaban antes)
    python3 -I - "$X/etc/httpd.conf" "$X/etc/my.cnf" << 'PY'
import re, sys
h, m = sys.argv[1:3]
t = open(h).read()
t = re.sub(r"(?ms)\n?^# >>> lvm-instalador: memoria para desarrollo\n.*?^# <<< lvm-instalador: memoria para desarrollo\n", "", t)
open(h, "w").write(t)
t = open(m).read()
t = re.sub(r"(?m)^# Memoria para desarrollo \(lvm-instalador\)[^\n]*\n", "", t)
t = re.sub(r"(?m)^(key_buffer_size = 16M|aria_pagecache_buffer_size = 32M)\n", "", t)
t = re.sub(r"(?m)^# \(lvm-instalador: memoria para desarrollo\) ", "", t)
open(m, "w").write(t)
PY
    REAL=1
else
    printf 'ServerRoot "/opt/lampp"\nListen 127.0.0.1:80\n#Include etc/extra/httpd-mpm.conf\nInclude %s\nInclude etc/extra/httpd-vhosts.conf\n' "$CONF" > "$X/etc/httpd.conf"
    printf '[client]\nport=3306\n[mysqld]\nport=3306\nkey_buffer=160M\nmax_allowed_packet=512M\ninnodb_buffer_pool_size=16M\n[isamchk]\nkey_buffer=20M\n[myisamchk]\nkey_buffer=20M\n' > "$X/etc/my.cnf"
    REAL=0
fi
touch "$X/bin/aria_chk"
printf '' > "$X/etc/extra/httpd-vhosts.conf"
# Protegida como en la 1.60.1 (sin los ajustes de memoria)
apply "$X" sin; apply "$X" sin
check "la version de prueba queda protegida como en la 1.60.1" '[ -z "$(sec "$X" sin)" ]'
o=$(sec "$X")
check "a una version ya protegida le faltan los ajustes de memoria (httpd.conf y my.cnf)" \
    '[ "$(cut -d"|" -f1 <<< "$o" | sort | tr "\n" " ")" == "etc/httpd.conf etc/my.cnf " ]'
check "lo que se dice al protegerla: Apache y MariaDB, al reiniciar la version" \
    'grep -q "^Apache, memoria para desarrollo.*al reiniciar la version)$" <<< "$(of "$o" etc/httpd.conf)" && grep -q "^MariaDB, memoria para desarrollo.*al reiniciar la version)$" <<< "$(of "$o" etc/my.cnf)"'
H0=$(cat "$X/etc/httpd.conf"); M0=$(cat "$X/etc/my.cnf")
apply "$X"
H=$(cat "$X/etc/httpd.conf"); MY=$(cat "$X/etc/my.cnf")
check "httpd.conf: el bloque de Nexum al final, tal cual (lo demas igual)" \
    '[ "$H" == "$H0"$'"'"'\n\n'"'"'"${APACHE_MEMORY_CONF%$'"'"'\n'"'"'}" ]'
check "el bloque: prefork 2 / 1-3 esperando / 30 como mucho / se renuevan cada 100 conexiones" \
    'sed -n "/<IfModule mpm_prefork_module>/,/<\/IfModule>/p" <<< "$H" | tr -s " " | tr "\n" "|" | grep -qF "| StartServers 2| MinSpareServers 1| MaxSpareServers 3| MaxRequestWorkers 30| MaxConnectionsPerChild 100|"'
check "el bloque: event y worker con 1 proceso al arrancar y 25-75 hilos esperando" \
    '[ "$(grep -c "^    MaxSpareThreads         75$" <<< "$H")" == 2 ] && [ "$(grep -c "^    StartServers             1$" <<< "$H")" == 2 ]'
check "el bloque va despues de cualquier Include (tambien del de httpd-mpm.conf): manda el" \
    '[ "$(grep -n "^[ \t]*Include" <<< "$H" | tail -1 | cut -d: -f1)" -lt "$(grep -n "^# >>> lvm-instalador: memoria para desarrollo$" <<< "$H" | cut -d: -f1)" ]'
check "my.cnf: key_buffer=160M de [mysqld] comentado con la marca" 'grep -qx "# (lvm-instalador: memoria para desarrollo) key_buffer=160M" <<< "$MY"'
check "my.cnf: key_buffer_size = 16M y aria_pagecache_buffer_size = 32M justo detras de [mysqld]" \
    'sed -n "/^\[mysqld\]/,/^\[/p" <<< "$MY" | sed -n 2,4p | tr "\n" "|" | grep -qF "# Memoria para desarrollo (lvm-instalador): caches de MyISAM y Aria pequeñas|key_buffer_size = 16M|aria_pagecache_buffer_size = 32M|"'
check "my.cnf: el key_buffer de [isamchk] y [myisamchk] (herramientas) no se toca" '[ "$(grep -c "^key_buffer=20M$" <<< "$MY")" == "$(grep -c "^key_buffer=20M$" <<< "$M0")" ] && [ "$(grep -c "^key_buffer=20M$" <<< "$MY")" -ge 1 ]'
check "my.cnf: innodb_buffer_pool_size sigue igual" '[ "$(grep -i "^innodb_buffer_pool_size" <<< "$MY")" == "$(grep -i "^innodb_buffer_pool_size" <<< "$M0")" ]'
check "aplicarlo otra vez no cambia nada (y el aviso deja de salir)" '[ -z "$(sec "$X")" ]'
if [ $REAL -eq 1 ] && [ -x /opt/lampp-8.2.4/bin/my_print_defaults ]; then
    check "MariaDB 10.4 de XAMPP lee 16M y 32M (my_print_defaults)" \
        'env LD_LIBRARY_PATH=/opt/lampp-8.2.4/lib /opt/lampp-8.2.4/bin/my_print_defaults --defaults-file="$X/etc/my.cnf" mysqld | grep -E "^--(key_buffer|aria)" | tr "\n" " " | grep -qx -- "--key_buffer_size=16M --aria_pagecache_buffer_size=32M "'
    check "y mysqld los acepta (--verbose --help, sin arrancar)" \
        'env LD_LIBRARY_PATH=/opt/lampp-8.2.4/lib timeout 30 /opt/lampp-8.2.4/sbin/mysqld --defaults-file="$X/etc/my.cnf" --verbose --help 2> /dev/null | grep -E "^(key-buffer-size|aria-pagecache-buffer-size) " | tr -s " " | tr "\n" "|" | grep -qx "aria-pagecache-buffer-size 33554432|key-buffer-size 16777216|"'
fi
# (su httpd.conf carga los módulos de /opt/lampp: solo con la 8.2.4 activa)
if [ $REAL -eq 1 ] && [ -x /opt/lampp-8.2.4/bin/httpd ] && [ "$(readlink -f /opt/lampp)" == /opt/lampp-8.2.4 ]; then
    check "httpd -t del XAMPP 8.2.4 (prefork) con el bloque: Syntax OK" \
        'env LD_LIBRARY_PATH=/opt/lampp-8.2.4/lib timeout 30 /opt/lampp-8.2.4/bin/httpd -t -DPHP -f "$X/etc/httpd.conf" 2>&1 | grep -qx "Syntax OK"'
fi

# --- Lo puesto a mano: un bloque de Nexum cambiado se respeta; valores mas bajos en my.cnf tambien
B=$W/mano; mkdir -p "$B/etc/extra" "$B/bin"; touch "$B/bin/aria_chk"
cp "$X/etc/httpd.conf" "$B/etc/httpd.conf"; cp -r "$X/$CONF" "$B/$CONF" 2> /dev/null; cp "$X/etc/extra/httpd-vhosts.conf" "$B/etc/extra/"
[ -d "$X/etc/lvm-sin-ficheros" ] && mkdir -p "$B/etc/lvm-sin-ficheros"
sed 's/^    MaxRequestWorkers       30$/    MaxRequestWorkers       12/' "$X/etc/httpd.conf" > "$B/etc/httpd.conf"
printf '[mysqld]\nbind-address = 127.0.0.1\nsecure-file-priv = "%s/etc/lvm-sin-ficheros"\nlocal-infile = 0\nkey_buffer_size=8M\nloose-aria-pagecache-buffer-size = 64M # grande\n' "$B" > "$B/etc/my.cnf"
mkdir -p "$B/etc/lvm-sin-ficheros"
o=$(sec "$B")
check "un bloque de Nexum cambiado a mano no se vuelve a escribir" '! grep -q "^etc/httpd.conf|" <<< "$o"'
apply "$B"; MY=$(cat "$B/etc/my.cnf")
check "key_buffer_size=8M (mas bajo) se respeta y no se añade otro" 'grep -qx "key_buffer_size=8M" <<< "$MY" && ! grep -q "^key_buffer_size = 16M" <<< "$MY"'
check "aria de 64M (con loose- y un comentario detras) se comenta y se pone el de 32M" \
    'grep -qx "# (lvm-instalador: memoria para desarrollo) loose-aria-pagecache-buffer-size = 64M # grande" <<< "$MY" && grep -qx "aria_pagecache_buffer_size = 32M" <<< "$MY"'
check "y la segunda vez, nada" '[ -z "$(sec "$B")" ]'

# --- Sin Aria (un MySQL: no arrancaria con una opcion que no conoce) y sin [mysqld]
N=$W/mysql; mkdir -p "$N/etc"
printf '[client]\nport=3306\n' > "$N/etc/my.cnf"
apply "$N"; MY=$(cat "$N/etc/my.cnf")
check "sin aria_chk ni ser pila propia: solo key_buffer_size, en un [mysqld] nuevo" \
    'sed -n "/^\[mysqld\]/,\$p" <<< "$MY" | grep -qx "key_buffer_size = 16M" && ! grep -q aria <<< "$MY"'
check "CRLF: se respeta en el my.cnf" 'printf "[mysqld]\r\nkey_buffer = 64M\r\n" > "$N/etc/my.cnf"; apply "$N"; [ "$(grep -c $'"'"'\r$'"'"' "$N/etc/my.cnf")" == "$(wc -l < "$N/etc/my.cnf")" ] && [ -z "$(sec "$N")" ]'

# --- Sin los ajustes (quien llame a SECURE_PY sin ellos, como antes): no se mira nada de memoria
check "sin LVM_MEMORIA_*: nada de memoria" 'printf "[mysqld]\nkey_buffer=160M\n" > "$N/etc/my.cnf"; printf "Listen 127.0.0.1:80\n" > "$N/etc/httpd.conf"; o=$(sec "$N" sin); [ -n "$o" ] && ! cut -d"|" -f3 <<< "$o" | grep -q "memoria para desarrollo"'

# --- PHP-FPM: con procesos esperando (dynamic) pasa a ondemand; el de las pilas (ondemand) se queda
P=$W/fpm; mkdir -p "$P/php/etc" "$P/etc"
printf '[lampp]\npm = dynamic\npm.max_children = 20\npm.start_servers = 4\npm.max_requests = 50\n' > "$P/php/etc/php-fpm.conf"
apply "$P"; F=$(cat "$P/php/etc/php-fpm.conf")
check "PHP-FPM dynamic -> ondemand, se cierran a los 30 s, max_children igual" \
    'grep -qx "pm = ondemand" <<< "$F" && grep -qx "pm.process_idle_timeout = 30s" <<< "$F" && grep -qx "pm.max_children = 20" <<< "$F" && grep -qx "pm.max_requests = 50" <<< "$F"'
check "y la segunda vez, nada" '[ -z "$(sec "$P")" ]'
printf '[lampp]\npm = ondemand\npm.max_children = 20\npm.max_requests = 50\npm.process_idle_timeout = 60s\n' > "$P/php/etc/php-fpm.conf"
check "PHP-FPM ondemand (el de las pilas propias): no se toca" '! grep -q "^php/etc/php-fpm.conf|" <<< "$(sec "$P")"'

# --- Una pila propia de verdad (event, PHP-FPM): con todo y httpd -t
if [ $MAC -eq 0 ] && [ -f /opt/lampp-8.5/etc/lvm-stack ] && [ -x /opt/lampp-8.5/apache2/bin/httpd ]; then
    S=$W/pila; mkdir -p "$S/etc/extra" "$S/php/etc"
    cp /opt/lampp-8.5/etc/httpd.conf /opt/lampp-8.5/etc/my.cnf /opt/lampp-8.5/etc/lvm-stack "$S/etc/"
    cp /opt/lampp-8.5/php/etc/php-fpm.conf "$S/php/etc/"
    apply "$S"
    check "pila 8.5 (event): httpd -t con el bloque: Syntax OK" 'timeout 30 /opt/lampp-8.5/apache2/bin/httpd -t -f "$S/etc/httpd.conf" 2>&1 | grep -qx "Syntax OK"'
    check "pila 8.5: MariaDB lee 16M y 32M" 'timeout 30 /opt/lampp-8.5/mysql/bin/mariadbd --defaults-file="$S/etc/my.cnf" --verbose --help 2> /dev/null | grep -E "^(key-buffer-size|aria-pagecache-buffer-size) " | tr -s " " | tr "\n" "|" | grep -qx "aria-pagecache-buffer-size 33554432|key-buffer-size 16777216|"'
    check "pila 8.5: su PHP-FPM (ondemand) sigue igual" 'cmp -s /opt/lampp-8.5/php/etc/php-fpm.conf "$S/php/etc/php-fpm.conf"'
    check "pila 8.5: la segunda vez, nada" '[ -z "$(sec "$S")" ]'
fi

# --- Las pilas propias nuevas ya salen con todo (lo que escribe la instalacion)
build=$(awk '/^    cat > "\$S\/etc\/httpd.conf" <<EOF$/,/^EOF$/' "$SRC")
check "pila nueva: httpd.conf acaba con el bloque de Nexum" 'grep -B1 -x "EOF" <<< "$build" | head -1 | grep -qx "\$APACHE_MEMORY_CONF"'
cnf=$(awk '/^    cat > "\$S\/etc\/my.cnf" <<EOF$/,/^EOF$/' "$SRC")
check "pila nueva: my.cnf con los ajustes de memoria en [mysqld]" 'sed -n "/^\[mysqld\]/,/^\[mysqldump\]/p" <<< "$cnf" | grep -q "^\$MARIADB_MEMORY_CNF# Mismo cotejamiento"'
fpm=$(awk '/^    cat > "\$S\/php\/etc\/php-fpm.conf" <<EOF$/,/^EOF$/' "$SRC")
check "pila nueva: PHP-FPM ondemand, se cierran a los 30 s y se renuevan cada 50 peticiones" \
    'grep -qx "pm = ondemand" <<< "$fpm" && grep -qx "pm.process_idle_timeout = 30s" <<< "$fpm" && grep -qx "pm.max_requests = 50" <<< "$fpm"'
# (y lo que sale de verdad: la pila nueva, con su httpd.conf y my.cnf, ya no tiene nada que cambiar)
check "pila nueva: con el texto puesto, SECURE_PY no cambia nada de memoria" '
    T=$W/nueva; mkdir -p "$T/etc"
    { printf "Listen 127.0.0.1:80\n\n"; printf "%s\n" "$APACHE_MEMORY_CONF"; } > "$T/etc/httpd.conf"
    { printf "[mysqld]\nport = 3306\n"; printf "%s" "$MARIADB_MEMORY_CNF"; } > "$T/etc/my.cnf"; touch "$T/etc/lvm-stack" "$T/etc/pvm-stack"
    o=$(sec "$T"); [ -n "$o" ] && ! cut -d"|" -f3 <<< "$o" | grep -q "memoria para desarrollo"'

# --- El aviso de versiones sin proteger: los ajustes llegan a SECURE_PY y cuentan en la cache
uv=$(body unsecured_versions); sv=$(body "$([ $MAC -eq 1 ] && echo secure_version || echo secure_lampp)")
check "unsecured_versions pasa los ajustes a SECURE_PY" 'grep -qF "LVM_MEMORIA_APACHE=\$APACHE_MEMORY_CONF LVM_MEMORIA_MARIADB=\$MARIADB_MEMORY_CNF" <<< "$uv"'
check "y su cache cambia con ellos y con SECURE_PY (un programa nuevo vuelve a mirar)" 'grep -qF "\"\$SECURE_PY\" \"\$APACHE_MEMORY_CONF\" \"\$MARIADB_MEMORY_CNF\"" <<< "$uv"'
check "al proteger (comprobar sin sudo y aplicar con sudo) tambien" \
    '[ "$(grep -cF "LVM_MEMORIA_APACHE=\$APACHE_MEMORY_CONF LVM_MEMORIA_MARIADB=\$MARIADB_MEMORY_CNF" <<< "$sv")" == 1 ] && [ "$(grep -cF "LVM_MEMORIA_APACHE=\"\$APACHE_MEMORY_CONF\" LVM_MEMORIA_MARIADB=\"\$MARIADB_MEMORY_CNF\"" <<< "$sv")" == 1 ]'
# unsecured_versions de verdad, con una version de prueba (sin cache)
U=$W/u; mkdir -p "$U"
if [ $MAC -eq 1 ]; then
    D=$U/XAMPP-8.2; mkdir -p "$D"; cp -a "$X" "$D/xamppfiles"; touch "$D/xamppfiles/etc/pvm-stack"
    legacy_dirs() { :; }; version_dirs() { echo "$D"; }; trusted_version_dir() { return 0; }
    version_name() { basename "$1" | sed 's/^XAMPP-//'; }; unknown_host_vhost() { printf '%s' "$VH"; }
    T=$D/xamppfiles
else
    D=$U/lampp-8.2; cp -a "$X" "$D"
    lampp_dirs() { echo "$D"; }; host_vhost() { HOST_VHOST=$VH; }
    SECURE_MARK=etc/lvm-seguridad T=$D
fi
mail_secure_spec() { :; }
eval "$uv"
# (la de prueba, como protegida en la 1.60.1: sin el bloque ni los ajustes de MariaDB)
printf '%s\n' "$H0" > "$T/etc/httpd.conf"; printf '%s\n' "$M0" > "$T/etc/my.cnf"
apply "$T" sin
LOG_DIR=$W/log TEST_DIR= LVM_SIN_CACHE=1 PHP_SECURE_INI= PHP_SECURE_INI_85= PHP_SECURITY_INI= PHP_SECURITY_INI_85=
r=$(unsecured_versions)
check "aviso: una version protegida en la 1.60.1 sale como sin proteger" '[ -n "$r" ]'
apply "$T"
r=$(unsecured_versions)
check "aviso: al protegerla deja de salir" '[ -z "$r" ]'

# --- Protegerlas reinicia la version activa (Apache y MariaDB) si ha cambiado algo
sc=$(body secure_command)
check "Protegerlas (asegurar --todas) reinicia la version activa entera si ha cambiado algo" \
    'grep -qE "(lampp restart|xampp_ctl restart)" <<< "$sc" && grep -qF "[ \$rc -eq 0 ] || [ -n \"\$(exposed_ports)\" ]" <<< "$sc"'
exit $fail
