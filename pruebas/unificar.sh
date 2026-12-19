#!/bin/bash
# Unificar una version de PHP con lo ultimo de su rama, en la carpeta con su numero entero (1.67.8), sin root:
# lo que no toca nada (uso, rama, hacia atras, ya unificada), el orden de los pasos y lo que guarda el nombre de la
# version (ultima activa, marcadas para borrar, importaciones, vinculos). Uso: unificar.sh <lvm-instalador.sh>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
grep -q '^function unify_version() {' "$SRC" || { echo "  ok    (sin unificar)"; exit 0; }
W=$(mktemp -d "$TMPBASE/w-unificar.XXXX"); trap 'rm -rf "$W"' EXIT
SYS=Linux; grep -q '^function use_version() {' "$SRC" && SYS=Mac

# (la funcion sola, en simulacion y con las versiones en una carpeta de prueba: el script del Mac no arranca en Linux)
BASE_DIR=$W/base TEST_DIR=$W/base DRY=1
mkdir -p "$BASE_DIR"
extract "$SRC" unify_version valid_version_name version_dir version_label php_version vsort || exit 1
uni() { ( unify_version "$@" ) 2>&1; }
out=$(uni)
check "$SYS: sin argumentos, el uso" 'grep -q "^Uso: nexum unificar <version instalada> <version de PHP" <<< "$out"'
out=$(uni 9.9.99 9.9.100)
check "$SYS: una version que no esta: no se cambia nada" 'grep -q "No existe" <<< "$out"'
out=$(uni ../x 8.5.14)
check "$SYS: nombre de version no valido" 'grep -qi "no valid" <<< "$out"'
check "$SYS: solo con su rama y nunca hacia atras" 'grep -q "solo se unifica con su rama" "$SRC" && grep -q "no se unifica hacia atras" "$SRC"'
# (el orden: la nueva, sus BBDD con sus vinculos, lo que guarda el nombre, la activa y, solo al final, fuera la de
# antes con copia; si algo falla antes, la de antes se queda)
check "$SYS: instala, copia las BBDD con sus vinculos, activa y solo al final desinstala la de antes con copia" \
    'awk "/^function unify_version\\(\\) \\{/{p=1} p" "$SRC" | awk "/install_plan \"php:\\\$php\"/{a=NR} /copy_database \"\\\$db\" \"\\\$from\" \"\\\$php\" \\\$\\{link:\\+--carpeta/{b=NR} /version_use \"\\\$php\"/{c=NR} /cli_remove \"\\\$from\" --copia/{d=NR} /^}/{exit} END{exit !(a && a<b && b<c && c<d)}"'
check "$SYS: las repetidas se quedan, salvo las de --sustituir (con copia de la sustituida)" 'grep -q "opts=(--sustituir --copia)" "$SRC" && grep -q "kept+=(\"\$db\")" "$SRC"'
check "$SYS: si una BBDD no se pasa, la de antes se queda" 'grep -q "se queda, con sus BBDD, hasta que lo arregles" "$SRC"'
check "$SYS: los proyectos de Docker con la BBDD de la de antes pasan a la nueva" 'grep -q "( docker_db_mode \"\$slug\" lampp \"\$php\" )" "$SRC"'
check "$SYS: unificar pide la contraseña antes de empezar (no esta entre las que no la piden)" 'grep -q "^    unificar) shift; unify_version \"\$@\" ;;" "$SRC" && ! sed -n "/^if \[ \"\${LVM_TAREA:-}\" == 1 \]; then/,/^fi/p" "$SRC" | grep -qE "(^|[ |])unificar[|)]"'

# --- Lo que guarda el nombre de la version, de verdad (sobre ficheros de prueba) ---
LOG_DIR=$W/log; mkdir -p "$LOG_DIR"
DROP_MARKS_FILE=$LOG_DIR/bbdd-para-borrar IMPORTS_FILE=$LOG_DIR/importaciones PROJECTS_FILE=$LOG_DIR/proyectos
extract "$SRC" unify_version_state unify_version_links version_files || exit 1
echo "8.5" > "$LOG_DIR/ultima-version"
printf '8.5|wp_a|100\n8.4.29|wp_b|200\n' > "$DROP_MARKS_FILE"
S=$(version_files /x/v-8.5) D=$(version_files /x/v-8.5.14)
printf '%s/var/mysql|wp_a|1\n%s/var/mysql|wp_c|2\n' "$S" "$(version_files /x/v-8.4)" > "$IMPORTS_FILE"
printf 'wp_a@8.5=dob-a\nwp_a@8.5.14=dob-a\nwp_b@8.5.1=dob-b\nwp_c=dob-c\n' > "$PROJECTS_FILE"
unify_version_state 8.5 8.5.14 /x/v-8.5 /x/v-8.5.14
unify_version_links 8.5
check "$SYS: la ultima activa pasa a la nueva" '[ "$(cat "$LOG_DIR/ultima-version")" = 8.5.14 ]'
check "$SYS: las marcadas para borrar, a la nueva (las de otras versiones, igual)" '[ "$(cat "$DROP_MARKS_FILE")" = "$(printf "8.5.14|wp_a|100\n8.4.29|wp_b|200")" ]'
check "$SYS: las importaciones, a la ruta de sus datos nuevos" 'grep -qxF "$D/var/mysql|wp_a|1" "$IMPORTS_FILE" && ! grep -qF "$S/var/mysql|" "$IMPORTS_FILE" && [ $(wc -l < "$IMPORTS_FILE") -eq 2 ]'
check "$SYS: fuera los vinculos de la de antes; los de 8.5.1, 8.5.14 y los de todas, se quedan" '[ "$(cat "$PROJECTS_FILE")" = "$(printf "wp_a@8.5.14=dob-a\nwp_b@8.5.1=dob-b\nwp_c=dob-c")" ] && [ "$(stat -c %a "$PROJECTS_FILE" 2> /dev/null || stat -f %Lp "$PROJECTS_FILE")" = 600 ]'
echo "8.4.29" > "$LOG_DIR/ultima-version"
unify_version_state 8.5 8.5.14 /x/v-8.5 /x/v-8.5.14
check "$SYS: la ultima activa de otra version no se toca" '[ "$(cat "$LOG_DIR/ultima-version")" = 8.4.29 ]'

# --- Las ventanas: el menú ⋮, la respuesta de gui-al-dia y la pregunta con cada parche ---
if [ "$SYS" == Linux ]; then
    check "Linux: menú ⋮ «Unificar en lampp-…», gui-al-dia «unificar» y la pregunta al llegar las ramas" 'grep -qF "items.append((\"Unificar en lampp-%s…\" % unify" "$SRC" && grep -qF "elif res[0] == \"unificar\" and len(res) > 1:" "$SRC" && grep -qF "GLib.timeout_add(1500, self.nv_unify_offer)" "$SRC"'
    check "Linux: se pregunta una vez por cada PHP nuevo (unificar-preguntado), y las repetidas se eligen una a una" 'grep -qF "UNIFY_ASKED_FILE = os.path.join(LOG_DIR, \"unificar-preguntado\")" "$SRC" && grep -qF "[\"unificar\", folder, target] + ([\"--sustituir\", \",\".join(replace)] if replace else [])" "$SRC"'
    check "Linux: tras instalar lampp-8.5.14 no se ofrece «Activar lampp-8.5» (item_folder de php:)" 'grep -qF "    return name.rsplit(\".\", 1)[0] if kind == \"rehacer\" else name" "$SRC"'
else
    check "Mac: menú ⋯ «Unificar en XAMPP-…», gui-al-dia «unificar» y la pregunta al llegar las ramas" 'grep -qF "Button(\"Unificar en XAMPP-\\(t)…\") { model.unify(inst, t) }" "$SRC" && grep -qF "            case \"unificar\":" "$SRC" && grep -qF "DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.unifyOffer() }" "$SRC"'
    check "Mac: se pregunta una vez por cada PHP nuevo (unificar-preguntado)" 'grep -qF "let UNIFY_ASKED_FILE = LOG_DIR + \"/unificar-preguntado\"" "$SRC"'
fi
check "$SYS: una versión con el número entero y el último PHP se pone al día en su carpeta (componentes:)" 'grep -q "componentes) ( install_stack" "$SRC" && grep -q "install_plan \"\$item:\$full\"" "$SRC"'
