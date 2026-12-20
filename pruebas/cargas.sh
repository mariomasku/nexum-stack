#!/bin/bash
# importar-bd sobre una base que ya existe: siempre se vacia antes (con --copia, y si tiene tablas,
# antes una copia en ~/nexum-backups), contra un MariaDB temporal (mysql_install_db de la 8.2.4 en una carpeta temporal,
# sin red: solo un socket; nunca el de una version). Volcados como los de phpMyAdmin: sin DROP TABLE.
# Uso: cargas.sh <lvm-instalador.sh>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
MAC=0; grep -qE '^    BASE_DIR=(/Applications|/Library/Nexum)$' "$SRC" && MAC=1
MDB=$(mktemp -d "$TMPBASE/w-carga.XXXX") || exit 1
SOCKD=$MDB; [ ${#SOCKD} -gt 80 ] && SOCKD=$(mktemp -d /tmp/lvm-mdb.XXXX)
trap 'kill "$(cat "$MDB/pid" 2> /dev/null)" 2> /dev/null; wait; rm -rf "$MDB"; [ "$SOCKD" != "$MDB" ] && rm -rf "$SOCKD"' EXIT
LD_LIBRARY_PATH=$XT/lib $XT/bin/mysql_install_db --no-defaults --basedir=$XTB \
    --datadir="$MDB/data" --auth-root-authentication-method=normal > "$MDB/install.log" 2>&1 \
    || { echo "  FALLA no se ha podido crear el MariaDB temporal (mysql_install_db)"; tail -5 "$MDB/install.log"; exit 1; }
for p in mysql mysqldump; do
    printf '#!/bin/sh\nLD_LIBRARY_PATH=$XT/lib exec $XT/bin/%s --no-defaults -S %s/sock "$@"\n' "$p" "$SOCKD" > "$MDB/$p"
    chmod +x "$MDB/$p"
done
DB_CLIENT=$MDB/mysql
LD_LIBRARY_PATH=$XT/lib $XT/sbin/mysqld --no-defaults --basedir=$XTB --datadir="$MDB/data" --socket="$SOCKD/sock" --skip-networking \
    --pid-file="$MDB/pid" --log-error="$MDB/err.log" > /dev/null 2>&1 &
for i in $(seq 50); do "$DB_CLIENT" -uroot -e 'SELECT 1' > /dev/null 2>&1 && break; sleep 0.2; done
"$DB_CLIENT" -uroot -e 'SELECT 1' > /dev/null 2>&1 || { echo "  FALLA el MariaDB temporal no arranca"; exit 1; }
trap '"$DB_CLIENT" -uroot -e "SHUTDOWN" > /dev/null 2>&1; wait; rm -rf "$MDB"; [ "$SOCKD" != "$MDB" ] && rm -rf "$SOCKD"' EXIT

extract "$SRC" import_database db_exists db_pass_hash db_drop_import_users db_kill_user db_neutralize_extras \
    db_neutralize_invoker db_lock_import_user db_root_cleanup || exit 1
# (1.60.1: con el usuario de la base por defecto; --como-root, con la foto de antes y despues)
extract "$SRC" db_import_denied db_root_snapshot db_root_changes db_scheduler_off db_scheduler_restore || exit 1
[ $MAC -eq 1 ] && { extract "$SRC" human_size || exit 1; }
for v in DB_SAFE; do eval "$(grep -m1 "^$v=(" "$SRC")"; done
for v in INVOKER_PY DB_DIRECTORY_PY ZIP_SQL_PY SQL_PARALLEL_PY; do
    # (SQL_PARALLEL_PY, desde la 1.60.14: la carga por varias conexiones)
    grep -q "^$v='" "$SRC" || continue
    eval "$(sed -n "/^$v='/,/^'\$/p" "$SRC")"
    [ -n "${!v}" ] || { echo "  FALLA no esta $v"; exit 1; }
done
eval "$(grep -m1 "^IMPORT_CONNECTIONS=" "$SRC")"
db_valid_name() { true; }; valid_project() { true; }
run() { if [ "$DRY" -eq 1 ]; then echo "  [simulacion] $*"; else "$@"; fi; }
db_connect() { DB_FOLDER=prueba DB_VERSION=10.4; }
db_note_import() { :; }; test_admin() { :; }; import_project() { :; }
# (el stat del Mac es stat -f %z)
[ $MAC -eq 1 ] && stat() { if [ "$1" == -f ]; then command stat -c %s "$3"; else command stat "$@"; fi; }
# Linux: la copia la hace export_database (aqui, con el mysqldump del MariaDB temporal); Mac: el
# mysqldump de LVM_BD_VOLCADO
NOCOPY=0
export_database() {
    [ $NOCOPY -eq 0 ] || return 1
    [ "$DRY" -eq 1 ] && { echo "  [simulacion] mysqldump $1 > $2"; return 0; }
    ( set -o pipefail; "$MDB/mysqldump" -uroot "$1" | gzip > "$2" ) || { rm -f "$2"; return 1; }
}
export LVM_BD_VOLCADO=$MDB/mysqldump
H=$MDB/casa; mkdir -p "$H"
sql() { "$DB_CLIENT" -uroot -N -e "$1" 2> /dev/null; }
C=$H/nexum-backups
load() { HOME=$H COPIES_DIR=$C DRY=0 LVM_PROGRESO="" import_database "$@" < /dev/null 2>&1; }
copies() { ls "$C" 2> /dev/null | grep -c -- "-wpz-antes-de-cargar-.*\.sql\.gz$"; }

# Volcado como el de phpMyAdmin: sin DROP TABLE
cat > "$MDB/volcado.sql" <<'SQL'
CREATE TABLE `claims` (`id` INT NOT NULL, `v` VARCHAR(10));
INSERT INTO `claims` VALUES (1,'a'),(2,'b'),(3,'c');
ALTER TABLE `claims` ADD PRIMARY KEY (`id`);
SQL
# Base que ya existe, con latin1, una tabla que el volcado ya no trae y las filas de una carga que
# fallo a medias (claims sin clave y repetida)
sql "CREATE DATABASE wpz CHARACTER SET latin1 COLLATE latin1_spanish_ci;
     CREATE TABLE wpz.vieja (x INT); INSERT INTO wpz.vieja VALUES (7);
     CREATE TABLE wpz.claims (id INT, v VARCHAR(10)); INSERT INTO wpz.claims VALUES (1,'a'),(1,'a'),(2,'b')"

out=$(load "$MDB/volcado.sql" wpz); rc=$?
check "sin --copia: vacia y carga sin guardar copia, y lo dice" '[ $rc -eq 0 ] && [ "$(copies)" = 0 ] && grep -q "Sin copia" <<< "$out" && [ "$(sql "SELECT COUNT(*) FROM wpz.claims")" = 3 ]' || echo "$out" | tail -5
sql "DROP DATABASE wpz; CREATE DATABASE wpz CHARACTER SET latin1 COLLATE latin1_spanish_ci;
     CREATE TABLE wpz.vieja (x INT); INSERT INTO wpz.vieja VALUES (7);
     CREATE TABLE wpz.claims (id INT, v VARCHAR(10)); INSERT INTO wpz.claims VALUES (1,'a'),(1,'a'),(2,'b')"

out=$(load "$MDB/volcado.sql" wpz --copia); rc=$?
check "carga con --copia sobre una base con tablas: termina bien" '[ $rc -eq 0 ]' || echo "$out" | tail -5
check "... no queda la tabla que el volcado ya no trae" '[ "$(sql "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=\"wpz\" AND TABLE_NAME=\"vieja\"")" = 0 ]'
check "... ni las filas de la carga a medias: 3 filas, con su clave primaria" '[ "$(sql "SELECT COUNT(*) FROM wpz.claims")" = 3 ] && [ "$(sql "SELECT COUNT(*) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA=\"wpz\" AND TABLE_NAME=\"claims\" AND INDEX_NAME=\"PRIMARY\"")" = 1 ]'
check "... la base conserva su juego de caracteres" '[ "$(sql "SELECT DEFAULT_COLLATION_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME=\"wpz\"")" = latin1_spanish_ci ]'
f=$(ls "$C"/bbdd/*/wpz-antes-de-cargar-*.sql.gz 2> /dev/null | head -1)
check "... antes guarda una copia en ~/nexum-backups con lo que tenia (la tabla vieja)" '[ -n "$f" ] && gzip -dc "$f" | grep -q "CREATE TABLE \`vieja\`" && grep -qF "$f" <<< "$out"'
check "... ~/nexum-backups es solo tuya" '[ "$(command stat -c %a "$C")" = 700 ]'

out=$(load "$MDB/volcado.sql" wpz); rc=$?
check "cargar el mismo volcado otra vez no suma filas ni falla (no lleva DROP TABLE)" '[ $rc -eq 0 ] && [ "$(sql "SELECT COUNT(*) FROM wpz.claims")" = 3 ]'

n=$(copies)
out=$(load "$MDB/volcado.sql" wpz --sin-copia); rc=$?
check "--sin-copia (copiar-bd): vacia y carga sin guardar copia" '[ $rc -eq 0 ] && [ "$(copies)" = "$n" ] && [ "$(sql "SELECT COUNT(*) FROM wpz.claims")" = 3 ]'
out=$(load "$MDB/volcado.sql" wpz --vaciar); rc=$?
check "--vaciar se sigue admitiendo" '[ $rc -eq 0 ] && [ "$(sql "SELECT COUNT(*) FROM wpz.claims")" = 3 ]'

sql "CREATE DATABASE wpv"
n=$(ls "$C" | wc -l)
out=$(load "$MDB/volcado.sql" wpv --copia); rc=$?
check "base vacia: carga sin copia aunque se pida (no hay nada que guardar)" '[ $rc -eq 0 ] && [ "$(ls "$C" | wc -l)" = "$n" ] && [ "$(sql "SELECT COUNT(*) FROM wpv.claims")" = 3 ]'

out=$(load "$MDB/volcado.sql" wpn --crear); rc=$?
check "--crear: crea la base y carga" '[ $rc -eq 0 ] && [ "$(sql "SELECT COUNT(*) FROM wpn.claims")" = 3 ]'

# Si no se puede guardar la copia, no se toca nada
sql "CREATE TABLE wpz.vieja (x INT)"
NOCOPY=1; export LVM_BD_VOLCADO=/bin/false
out=$(load "$MDB/volcado.sql" wpz --copia); rc=$?
check "si no se puede guardar la copia, no se vacia ni se carga" '[ $rc -ne 0 ] && [ "$(sql "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=\"wpz\" AND TABLE_NAME=\"vieja\"")" = 1 ] && grep -q "no se ha cambiado nada" <<< "$out"'
NOCOPY=0; export LVM_BD_VOLCADO=$MDB/mysqldump

# Un fichero que no sirve no vacia la base
printf 'esto no es gzip' > "$MDB/malo.sql.gz"
out=$(load "$MDB/malo.sql.gz" wpz --copia); rc=$?
check "un .gz roto no vacia la base" '[ $rc -ne 0 ] && [ "$(sql "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=\"wpz\" AND TABLE_NAME=\"vieja\"")" = 1 ]'

# Volcado que falla a medias: dice donde esta la copia de lo que habia
printf 'CREATE TABLE a (x INT);\nINSERT INTO noexiste VALUES (1);\n' > "$MDB/roto.sql"
out=$(load "$MDB/roto.sql" wpz --copia); rc=$?
check "si el volcado falla, dice donde esta la copia de lo que habia" '[ $rc -ne 0 ] && grep -q "Lo que tenia antes esta en .*nexum-backups/bbdd/[^/]*/wpz-antes-de-cargar-" <<< "$out"'

# Por defecto (1.60.1, como antes de la 1.57.48), con el usuario de la base: un volcado que toca otra
# base o crea usuarios da «Access denied», no cambia nada fuera de su base y el mensaje dice --como-root
printf '%s\n' 'CREATE TABLE propia (x INT);' 'CREATE SQL SECURITY INVOKER VIEW vi AS SELECT x FROM propia;' \
    'CREATE DATABASE IF NOT EXISTS otra_de_volcado;' 'CREATE TABLE otra_de_volcado.t (x INT);' \
    "CREATE USER IF NOT EXISTS 'u_volcado'@'localhost';" > "$MDB/root.sql"
out=$(load "$MDB/root.sql" wpu --crear); rc=$?
check "con el usuario de la base: lo de otras bases da «Access denied» y no se crea" '[ $rc -ne 0 ] && grep -q "Access denied" <<< "$out" && [ "$(sql "SELECT COUNT(*) FROM information_schema.SCHEMATA WHERE SCHEMA_NAME=\"otra_de_volcado\"")" = 0 ] && [ "$(sql "SELECT COUNT(*) FROM mysql.user WHERE User=\"u_volcado\"")" = 0 ]' || echo "$out" | tail -5
check "... el mensaje dice que se puede cargar con --como-root, solo con volcados de confianza" 'grep -q -- "--como-root" <<< "$out" && grep -q "volcados de confianza" <<< "$out"'
check "... la vista INVOKER queda DEFINER, del usuario de la base" '[ "$(sql "SELECT CONCAT(SECURITY_TYPE, \" \", DEFINER) FROM information_schema.VIEWS WHERE TABLE_SCHEMA=\"wpu\"")" = "DEFINER lvm_bd_wpu@localhost" ]'
check "... y el usuario de la base queda bloqueado" 'sql "SELECT Priv FROM mysql.global_priv WHERE User=\"lvm_bd_wpu\"" | grep -q "\"account_locked\":true"'
# (un DEFINER de otro usuario se quita y la vista queda del usuario de la base: se carga sin error)
printf '%s\n' 'CREATE TABLE t (x INT);' '/*!50001 CREATE ALGORITHM=UNDEFINED */' '/*!50013 DEFINER=`admin`@`%` SQL SECURITY DEFINER */' \
    '/*!50001 VIEW v AS SELECT x FROM t */;' > "$MDB/definer.sql"
out=$(load "$MDB/definer.sql" wpd --crear); rc=$?
check "con el usuario de la base: el DEFINER de otro usuario se quita y carga" '[ $rc -eq 0 ] && [ "$(sql "SELECT DEFINER FROM information_schema.VIEWS WHERE TABLE_SCHEMA=\"wpd\"")" = lvm_bd_wpd@localhost ]' || echo "$out" | tail -5
check "... sin mencionar --como-root (no ha hecho falta)" '! grep -q -- "--como-root" <<< "$out"'

# --como-root: un volcado que toca otra base, crea usuarios o trae SQL SECURITY INVOKER se carga tal
# cual, sin «Access denied», con el planificador apagado mientras carga y el aviso de lo que ha cambiado
sql "SET GLOBAL event_scheduler = ON"
printf '%s\n' 'CREATE TABLE ev_visto (s VARCHAR(10), t DATETIME(6));' 'CREATE EVENT ev_volcado ON SCHEDULE EVERY 1 SECOND DO INSERT INTO ev_visto VALUES (@@GLOBAL.event_scheduler, NOW(6));' 'DO SLEEP(1.5);' 'CREATE TABLE ev_fin AS SELECT NOW(6) AS t;' > "$MDB/root2.sql"
cat "$MDB/root.sql" "$MDB/root2.sql" > "$MDB/root-todo.sql"
out=$(load "$MDB/root-todo.sql" wpr --crear --como-root); rc=$?
check "--como-root: carga lo de otras bases, los usuarios y las vistas INVOKER" '[ $rc -eq 0 ] && [ "$(sql "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA=\"otra_de_volcado\"")" = 1 ] && [ "$(sql "SELECT COUNT(*) FROM mysql.user WHERE User=\"u_volcado\"")" = 1 ] && [ "$(sql "SELECT SECURITY_TYPE FROM information_schema.VIEWS WHERE TABLE_SCHEMA=\"wpr\"")" = INVOKER ]' || echo "$out" | tail -5
check "--como-root: no se crea el usuario lvm_bd_ de la base" '[ "$(sql "SELECT COUNT(*) FROM mysql.user WHERE User=\"lvm_bd_wpr\"")" = 0 ]'
check "--como-root: avisa de la base, la cuenta y el evento nuevos" 'grep -q "ATENCION: el volcado, cargado como root" <<< "$out" && grep -q "nuevo o cambiado: base otra_de_volcado" <<< "$out" && grep -q "nuevo o cambiado: cuenta u_volcado@localhost" <<< "$out" && grep -q "nuevo o cambiado: evento wpr.ev_volcado" <<< "$out"' || echo "$out" | tail -8
# (por la hora: al acabar la carga el planificador vuelve, y con el equipo ocupado ya se ha ejecutado al mirarlo)
check "--como-root: el evento no se ha ejecutado durante la carga (planificador apagado)" '[ "$(sql "SELECT COUNT(*) FROM wpr.ev_visto v JOIN wpr.ev_fin f ON v.t <= f.t")" = 0 ] && [ "$(sql "SELECT COUNT(*) FROM wpr.ev_fin")" = 1 ]'
check "--como-root: el planificador vuelve a estar como estaba (ON)" '[ "$(sql "SELECT @@GLOBAL.event_scheduler")" = ON ]'
check "--como-root: las contraseñas no salen en el aviso" '! grep -qE "\*[0-9A-F]{40}|[0-9a-f]{32}" <<< "$out"'
sql "SET GLOBAL event_scheduler = OFF; DROP DATABASE otra_de_volcado; DROP USER u_volcado@localhost"
printf 'CREATE TABLE t (x INT);\n' > "$MDB/limpio.sql"
out=$(load "$MDB/limpio.sql" wpl --crear --como-root); rc=$?
check "--como-root con un volcado normal: nada que avisar" '[ $rc -eq 0 ] && grep -q "nada nuevo" <<< "$out" && ! grep -q ATENCION <<< "$out"' || echo "$out" | tail -5
printf '%s\n' 'CREATE TABLE t (x INT);' 'SET SESSION sql_mode = "", GLOBAL event_scheduler = ON;' > "$MDB/sched.sql"
out=$(load "$MDB/sched.sql" wpl --como-root); rc=$?
check "--como-root: si el volcado enciende el planificador (esquivando el sed), se avisa y se apaga" 'grep -q "ha encendido el planificador" <<< "$out" && [ "$(sql "SELECT @@GLOBAL.event_scheduler")" = OFF ]' || echo "$out" | tail -5

# Volcados que empiezan con SET GLOBAL: pasan a DO 0 (no cambian el MariaDB de todas las webs)
printf '%s\n' '/*!40030 SET GLOBAL max_allowed_packet=16777216 */;' 'SET @@GLOBAL.net_buffer_length=16384;' \
    '/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE */;' "CREATE TABLE g (x VARCHAR(40));" \
    "INSERT INTO g VALUES ('SET GLOBAL no se toca dentro de un valor');" > "$MDB/global.sql"
out=$(load "$MDB/global.sql" wpg --crear); rc=$?
check "un volcado con SET GLOBAL se carga sin cambiar el paquete del servidor" '[ $rc -eq 0 ] && [ "$(sql "SELECT @@GLOBAL.max_allowed_packet")" = 1073741824 ] && [ "$(sql "SELECT x FROM wpg.g")" = "SET GLOBAL no se toca dentro de un valor" ]' || echo "$out" | tail -5
# (lo de despues del error, largo: el cliente se para y el filtro de Python se queda escribiendo)
{ printf 'INSERT INTO noexiste VALUES (1);\n'; yes "INSERT INTO g VALUES ('relleno');" | head -n 400000; } > "$MDB/roto-largo.sql"
out=$(load "$MDB/roto-largo.sql" wpg); rc=$?
check "si el volcado falla, no sale un BrokenPipeError de Python" '[ $rc -ne 0 ] && ! grep -q "Traceback\|BrokenPipe" <<< "$out"' || echo "$out" | tail -5

# Simulacion: no cambia nada
t0=$(sql "SELECT GROUP_CONCAT(TABLE_NAME) FROM information_schema.TABLES WHERE TABLE_SCHEMA=\"wpz\"")
n=$(ls "$C" | wc -l)
out=$(HOME=$H COPIES_DIR=$C DRY=1 import_database "$MDB/volcado.sql" wpz --copia < /dev/null 2>&1); rc=$?
check "--simular: no vacia ni guarda nada" '[ $rc -eq 0 ] && [ -n "$t0" ] && [ "$(sql "SELECT GROUP_CONCAT(TABLE_NAME) FROM information_schema.TABLES WHERE TABLE_SCHEMA=\"wpz\"")" = "$t0" ] && [ "$(ls "$C" | wc -l)" = "$n" ]'

exit $fail
