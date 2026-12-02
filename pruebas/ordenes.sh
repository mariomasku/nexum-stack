#!/bin/bash
# Órdenes (1.62.0): las órdenes del script están en una tabla, src/comun/ordenes/ordenes.txt, y construir.sh
# saca de ella, en cada sistema, el case de las órdenes y el de la contraseña de administrador (tareas de la
# ventana). Que las gui-* que piden las ventanas son las de la tabla, que las órdenes funcionan, que lo que no
# pide contraseña no la pide y que construir.sh no deja pasar una tabla mal hecha. Uso: ordenes.sh
HERE=$(cd "$(dirname "$0")" && pwd) ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$HERE/comun.sh"
L=$ROOT/lvm-instalador.sh T=$ROOT/src/comun/ordenes/ordenes.txt
W=$(mktemp -d "$TMPBASE/ordenes.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT

# Las gui-* de cada ventana, las de la tabla para ese sistema (ni una que falte ni una que sobre)
table_gui() { grep -E "^[^ #].*  (ambos|$1)  " "$T" | awk '{print $1}' | tr '|' '\n' | grep '^gui-' | sort -u; }
used_gui() { grep -ohE '"gui-[a-z0-9-]+' "$ROOT"/src/"$1"/ventana/*."$2" | tr -d '"' | sort -u; }
check "Linux: las gui-* que pide la ventana son las de la tabla" '[ "$(used_gui linux py)" = "$(table_gui linux)" ]'
check "Mac: las gui-* que pide la ventana son las de la tabla" '[ "$(used_gui mac swift)" = "$(table_gui mac)" ]'
check "el despachador ya no está en el fichero de phpMyAdmin" '! grep -q "^case \"\$1\" in" "$ROOT"/src/linux/bash/28-phpmyadmin.sh "$ROOT"/src/mac/bash/31-phpmyadmin.sh'

# Las órdenes, de verdad (en Linux)
out=$("$L" version < /dev/null 2>&1)
check "version: su nombre y su número" '[ "$out" = "Nexum Dev Stack $(grep -m1 -oE "^[0-9]+\.[0-9]+\.[0-9]+" "$ROOT/src/comun/version/novedades.txt")" ]' || echo "$out"
out=$("$L" no-existe < /dev/null 2>&1); rc=$?
check "una orden que no hay: lo dice y acaba con error" '[ $rc -eq 1 ] && grep -q "Accion desconocida: no-existe" <<< "$out"'
out=$(LVM_TAREA=1 SUDO_ASKPASS=/bin/false "$L" version < /dev/null 2>&1)
check "tarea de la ventana que no la necesita: sin pedir la contraseña" '[[ "$out" == "Nexum Dev Stack "* ]]' || echo "$out" | tail -3

# construir.sh, con una tabla mal hecha: falla y dice por qué
mkdir -p "$W/r/macos"
cp -r "$ROOT/src" "$ROOT/construir.sh" "$ROOT/ayuda" "$ROOT/README.md" "$ROOT/CHANGELOG.md" "$W/r/"
cp "$ROOT/macos/README.md" "$ROOT/macos/PRUEBA-VENTANA.md" "$W/r/macos/"
broken() {  # broken <qué se le hace a la tabla (sed)> <lo que tiene que decir>
    cp "$T" "$W/r/src/comun/ordenes/ordenes.txt"
    sed -i "$1" "$W/r/src/comun/ordenes/ordenes.txt"
    out=$("$W/r/construir.sh" 2>&1)
    [ $? -ne 0 ] && grep -qF "$2" <<< "$out" || { echo "$out" | tail -2; return 1; }
}
check "una orden que llama a una función que no hay: error, con su nombre" 'broken "s/^    gui_data\$/    gui_datos_que_no_hay/" "llaman a lo que no hay: gui_datos_que_no_hay"'
check "la de un solo sistema, con una función del otro: error" 'broken "/^use|usar  *mac /{n;s/.*/    use_lampp \"\$2\"/}" "órdenes de mac llaman a lo que no hay: use_lampp"'
check "una orden dos veces en el mismo sistema: error" 'broken "s/^gui-vuelta  /gui-datos   /" "gui-datos está dos veces"'
check "una línea que no se entiende: error" 'broken "s/^gui-vuelta  *ambos  *no/gui-vuelta  todos  no/" "no se entiende la orden"'
check "sin * al final: error" 'broken "/^\*  /,\$d" "la última orden tiene que ser *"'
cp "$T" "$W/r/src/comun/ordenes/ordenes.txt"
check "con la tabla como está, construye" '"$W/r/construir.sh" > /dev/null'

exit $fail
