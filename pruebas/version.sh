#!/bin/bash
# Versión y novedades (1.64.0): se escriben en un solo sitio, src/comun/version/novedades.txt. construir.sh
# saca de ahí la versión (la de la primera entrada), las novedades de cada sistema, el número de los
# README y de PRUEBA-VENTANA.md y CHANGELOG.md. Que todo coincide, que una entrada nueva llega a todos
# los sitios, que lo de un solo sistema sale solo en ese y que no deja pasar errores. Uso: version.sh
HERE=$(cd "$(dirname "$0")" && pwd) ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$HERE/comun.sh"
W=$(mktemp -d "$TMPBASE/version.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
N=$ROOT/src/comun/version/novedades.txt
v=$(grep -m1 -oE "^[0-9]+\.[0-9]+\.[0-9]+" "$N")
check "la versión ($v) es la misma en los dos scripts, los README y PRUEBA-VENTANA.md" \
    '[ "$(grep -m1 "^APP_VERSION=" "$ROOT/lvm-instalador.sh")" = "APP_VERSION=\"$v\"" ] && [ "$(grep -m1 "^APP_VERSION=" "$ROOT/macos/lvm-instalador.sh")" = "APP_VERSION=\"$v\"" ] && grep -q "Versión actual: $v\*\*" "$ROOT/README.md" && grep -q "Versión $v\*\*" "$ROOT/macos/README.md" && [ "$(grep -o "$v" "$ROOT/macos/PRUEBA-VENTANA.md" | wc -l)" = 4 ]'
check "CHANGELOG.md empieza por esa versión" '[ "$(grep -m1 "^## " "$ROOT/CHANGELOG.md")" = "## $v · $(sed -n "/^$v (/{s/^[^(]*(//; s/)\$//; p; q}" "$N")" ]'
check "nadie escribe la versión ni las novedades a mano en src/" '! grep -q "^APP_VERSION=" "$ROOT"/src/linux/bash/*.sh "$ROOT"/src/mac/bash/*.sh && [ "$(grep -cx "#@novedades" "$ROOT"/src/linux/bash/*.sh "$ROOT"/src/mac/bash/*.sh | awk -F: "{s+=\$2} END {print s}")" = 2 ]'

# Una copia para probar cambios
mkdir -p "$W/r/macos"
cp -r "$ROOT/src" "$ROOT/construir.sh" "$ROOT/ayuda" "$ROOT/README.md" "$ROOT/CHANGELOG.md" "$ROOT/lvm-instalador.sh" "$W/r/"
cp "$ROOT/macos/README.md" "$ROOT/macos/PRUEBA-VENTANA.md" "$ROOT/macos/lvm-instalador.sh" "$W/r/macos/"
NN=$W/r/src/comun/version/novedades.txt
# add <entrada>: la pone delante de la primera de la copia (detrás de los comentarios)
add() {
    python3 -I - "$NN" "$1" << 'PY'
import sys
path, new = sys.argv[1:]
lines = open(path, encoding="utf-8").read().split("\n")
k = next(n for n, l in enumerate(lines) if l and not l.startswith("#"))
lines[k:k] = new.split("\n") + [""]
open(path, "w", encoding="utf-8").write("\n".join(lines))
PY
}
cp "$N" "$W/novedades"
add $'9.9.9 (1 ene 2030)\n- Algo nuevo para los dos con "comillas", $dinero y `esto`.\n[mac] - Solo en el Mac.\n[linux] - Solo en Linux.'
out=$("$W/r/construir.sh" 2>&1)
check "una entrada nueva: la versión llega a los dos scripts, los README, PRUEBA-VENTANA.md y CHANGELOG.md" \
    '[ "$(bash "$W/r/lvm-instalador.sh" version)" = "Nexum Dev Stack 9.9.9" ] && grep -qx "APP_VERSION=\"9.9.9\"" "$W/r/macos/lvm-instalador.sh" && grep -q "Versión actual: 9.9.9" "$W/r/README.md" && grep -q "Versión 9.9.9\*\*" "$W/r/macos/README.md" && [ "$(grep -o 9.9.9 "$W/r/macos/PRUEBA-VENTANA.md" | wc -l)" = 4 ] && grep -qx "## 9.9.9 · 1 ene 2030" "$W/r/CHANGELOG.md"' || echo "$out" | tail -3
out=$(bash "$W/r/lvm-instalador.sh" novedades 2>&1)
check "Linux: sus líneas y las comunes, tal cual (comillas, \$ y \`), y no las del Mac" 'grep -qF "Algo nuevo para los dos con \"comillas\", \$dinero y \`esto\`." <<< "$out" && grep -q "Solo en Linux" <<< "$out" && ! grep -q "Solo en el Mac" <<< "$out"' || echo "$out" | head -5
# (las del Mac, del ABOUT_TEXT de su script: el script entero no arranca en Linux. Sin el \0 de una entrada antigua)
out=$(python3 -I - "$W/r/macos/lvm-instalador.sh" << 'PY'
import re, subprocess, sys
t = open(sys.argv[1], encoding="utf-8").read()
a = re.search(r'^ABOUT_TEXT=".*?(?<!\\)"$', t, re.S | re.M).group(0)
print(subprocess.run(["bash", "-s"], input=a + '\necho -e "$ABOUT_TEXT"\n', capture_output=True, text=True).stdout.replace("\0", ""))
PY
)
check "Mac: las suyas y las comunes, y no las de Linux" 'grep -q "Solo en el Mac" <<< "$out" && ! grep -q "Solo en Linux" <<< "$out" && grep -qF "\$dinero" <<< "$out"'
check "con todo al día, --comprobar no se queja" '"$W/r/construir.sh" --comprobar > /dev/null'
sed -i 's/Versión actual: 9.9.9/Versión actual: 9.9.8/' "$W/r/README.md"
check "un README cambiado a mano: --comprobar falla y dice cuál" '! out=$("$W/r/construir.sh" --comprobar 2>&1) && grep -q "README.md" <<< "$out"'
cp "$W/novedades" "$NN"; add $'[mac] 9.9.9 (1 ene 2030)\n- Solo para el Mac.'
check "la primera entrada de un solo sistema: error (la versión es de los dos)" '! out=$("$W/r/construir.sh" 2>&1) && grep -q "la primera entrada tiene que ser de los dos sistemas" <<< "$out"'
cp "$W/novedades" "$NN"; add $'una entrada sin versión\n- algo'
check "una entrada que no empieza por su versión: error" '! out=$("$W/r/construir.sh" 2>&1) && grep -q "no empieza por «X.Y.Z (fecha)»" <<< "$out"'
exit $fail
