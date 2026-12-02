#!/bin/bash
# Cargar un volcado con varias conexiones a la vez (1.60.14): las tablas de un volcado de mysqldump o mariadb-dump se
# reparten entre IMPORT_CONNECTIONS conexiones (cada una, entera, en una sola), la cabecera va a todas y las vistas,
# rutinas y eventos del final, al acabar, en otra; cualquier otro volcado, por una sola. Con un cliente de mysql de
# mentira que apunta lo que le llega. Uso: carga-paralelo.sh <script>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
W=$(mktemp -d "$TMPBASE/w-paralelo.XXXX") || exit 1
trap 'rm -rf "$W"' EXIT
grep -q "^SQL_PARALLEL_PY='" "$SRC" || { echo "  ok    (sin la carga en paralelo)"; exit 0; }
sed -n "/^SQL_PARALLEL_PY='/,/^'\$/p" "$SRC" | sed '1s/^SQL_PARALLEL_PY=.//;$d' > "$W/par.py"
python3 -I - "$W" << 'PY'
import sys
d = sys.argv[1]
L = ["-- MariaDB dump 10.19  Distrib 10.6", "--", "/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;", ""]
for i in range(1, 11):
    L += ["--", "-- Table structure for table `t%d`" % i, "--", "CREATE TABLE `t%d` (id int);" % i,
          "INSERT INTO `t%d` VALUES %s;" % (i, ",".join("(%d)" % j for j in range(i * 5000)))]
L += ["--", "-- Final view structure for view `v1`", "--", "CREATE VIEW `v1` AS SELECT 1;", "-- Dumping routines for database x"]
open(d + "/dump.sql", "w").write("\n".join(L) + "\n")
open(d + "/otro.sql", "w").write("-- phpMyAdmin SQL Dump\nCREATE TABLE a (id int);\nCREATE TABLE b (id int);\n")
PY
cat > "$W/cliente" << 'EOF2'
#!/bin/bash
f=$(mktemp "$1/con.XXXX"); cat > "$f"
EOF2
chmod +x "$W/cliente"
mkdir "$W/a" "$W/b"
python3 -I "$W/par.py" 4 "$W/cliente" "$W/a" < "$W/dump.sql"; rc=$?
tablas=$(cat "$W"/a/con.* | grep -c "^CREATE TABLE")
con=$(ls "$W"/a/con.* | wc -l)
cabeceras=$(grep -l "OLD_FOREIGN_KEY_CHECKS=@@" "$W"/a/con.* | wc -l)
vista=$(grep -l "CREATE VIEW" "$W"/a/con.* | xargs grep -c "^CREATE TABLE")
enteras=1
for i in $(seq 1 10); do
    [ "$(grep -l "^CREATE TABLE \`t$i\`" "$W"/a/con.* | wc -l)" = 1 ] && [ "$(grep -l "^INSERT INTO \`t$i\`" "$W"/a/con.* | wc -l)" = 1 ] \
        && [ "$(grep -l "^CREATE TABLE \`t$i\`" "$W"/a/con.*)" = "$(grep -l "^INSERT INTO \`t$i\`" "$W"/a/con.*)" ] || enteras=0
done
check "mysqldump: las 10 tablas, cada una una vez y entera en su conexión, entre 4 (más la del final)" '[ $rc -eq 0 ] && [ "$tablas" = 10 ] && [ "$con" = 5 ] && [ $enteras = 1 ]'
check "mysqldump: la cabecera (sus SET), en todas las conexiones" '[ "$cabeceras" = 5 ]'
check "mysqldump: las vistas y rutinas del final, en otra conexión, sin tablas" '[ "$vista" = 0 ]'
python3 -I "$W/par.py" 4 "$W/cliente" "$W/b" < "$W/otro.sql"
check "otro volcado (phpMyAdmin): por una sola conexión, entero, como siempre" '[ "$(ls "$W"/b/con.* | wc -l)" = 1 ] && cmp -s "$W/otro.sql" "$W"/b/con.*'
cat > "$W/falla" << 'EOF2'
#!/bin/bash
head -c 100 > /dev/null; exit 1
EOF2
chmod +x "$W/falla"
timeout 60 python3 -I "$W/par.py" 4 "$W/falla" < "$W/dump.sql" 2> /dev/null; rc=$?
check "si una conexión falla, se para y sale con error (sin quedarse esperando)" '[ $rc -ne 0 ] && [ $rc -ne 124 ]'
check "la carga usa SQL_PARALLEL_PY con IMPORT_CONNECTIONS (4) en sus tres formas" 'grep -qx "IMPORT_CONNECTIONS=4" "$SRC" && [ "$(grep -c "\"\${par\[@\]}\" \"\${imp\[@\]}\" --max-allowed-packet=1G \"\$db\" 2> \"\$errf\"" "$SRC")" -eq 3 ]'
exit $fail
