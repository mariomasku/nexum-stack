#!/bin/bash
# WordPress en local se puede actualizar (1.67.8): al rehacer el wp-config.php, DISALLOW_FILE_MODS a true (la de
# produccion) se comenta, y un wp-config.php que la lleve se rehace. Uso: wp-actualizar.sh <lvm-instalador.sh>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
grep -q '^function wp_config_no_updates() {' "$SRC" || { echo "  ok    (sin wp_config_no_updates)"; exit 0; }
W=$(mktemp -d "$TMPBASE/w-wpact.XXXX"); trap 'rm -rf "$W"' EXIT
extract "$SRC" wp_config_no_updates || exit 1
printf "<?php\ndefine( 'DISALLOW_FILE_MODS', TRUE );\n" > "$W/a.php"
printf "<?php\n  define(\"DISALLOW_FILE_MODS\", 1); // prod\n" > "$W/b.php"
printf "<?php\ndefine('DISALLOW_FILE_MODS', false);\n// define('DISALLOW_FILE_MODS', true);\n" > "$W/c.php"
check "DISALLOW_FILE_MODS a true (con espacios, comillas dobles, mayúsculas o 1): no deja actualizar" 'wp_config_no_updates "$W/a.php" && wp_config_no_updates "$W/b.php"'
check "a false o comentada: sí deja" '! wp_config_no_updates "$W/c.php"'
# (el python que rehace el wp-config.php, con su sustitución, sobre esos ficheros)
RX=$(grep -m1 -A1 '^text = re.sub(r"""(?mi)^(\[ \\t\]\*)(define\\(\\s\*\[' "$SRC")
check "al rehacerlo, la de true queda comentada con la nota de Nexum (y la de false, igual)" 'for f in a b c; do python3 -I -c "import re,sys
text=open(sys.argv[1]).read()
$RX
open(sys.argv[1],\"w\").write(text)" "$W/$f.php" || exit 1; done; ! wp_config_no_updates "$W/a.php" && ! wp_config_no_updates "$W/b.php" && grep -q "^// nexum: en local se puede actualizar // define( .DISALLOW_FILE_MODS., TRUE );" "$W/a.php" && grep -q "^  // nexum: en local se puede actualizar // define(\"DISALLOW_FILE_MODS\", 1);" "$W/b.php" && grep -qx "define(.DISALLOW_FILE_MODS., false);" "$W/c.php"'
check "un wp-config.php que no deja actualizar se rehace (aunque lo demás esté bien)" 'grep -q "wp_config_has_url \"\$file\" \"\$url\" && ! wp_config_no_updates \"\$file\"; then" "$SRC"'
