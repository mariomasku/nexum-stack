#!/bin/bash
# La plataforma del Mac, en un Mac de verdad (1.64.0): lo que en Linux solo se puede probar simulado (stat -f,
# el vsort del Mac, lsof…) con las órdenes de macOS. Lo pasa la comprobación de GitHub en un Mac (con el bash 5
# de Homebrew, el que usa el programa); en Linux no hace nada. Uso: mac-sistema.sh
HERE=$(cd "$(dirname "$0")" && pwd) ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$HERE/comun.sh"
M=$ROOT/macos/lvm-instalador.sh
[ "$(uname -s)" = Darwin ] || { echo "  (solo en un Mac)"; exit 0; }
W=$(mktemp -d "$TMPBASE/mac-sistema.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT

extract "$M" file_size file_owner file_group vsort human_size fd_watch version_label version_name version_dir version_files || exit 1
head -c 1234 /dev/zero > "$W/f"
check "file_size: los bytes, con el stat de macOS" '[ "$(file_size "$W/f")" = 1234 ]'
check "file_owner y file_group: los tuyos" '[ "$(file_owner "$W/f")" = "$(id -un)" ] && [ "$(file_group "$W/f")" = "$(id -gn)" ]'
check "vsort: 8.2.9 antes que 8.2.12, sin repetidas (macOS no tiene sort -V)" '[ "$(printf "%s\n" 8.2.12 8.2.9 8.2.12 7.4.33 | vsort | tr "\n" " ")" = "7.4.33 8.2.9 8.2.12 " ]'
check "human_size: 1,5 MB" '[ "$(human_size 1572864)" = "1,5 MB" ]'
check "versiones: XAMPP-X y su xamppfiles" 'BASE_DIR=/Library/Nexum; [ "$(version_label 8.4.15)" = XAMPP-8.4.15 ] && [ "$(version_name "$(version_dir 8.4.15)")" = 8.4.15 ] && [ "$(version_files /x/XAMPP-8.4.15)" = /x/XAMPP-8.4.15/xamppfiles ]'
# (el avance de una carga: lsof dice por dónde va el fichero abierto en el descriptor 3, como lo lee la ventana)
exec 3< "$W/f"
head -c 1000 <&3 > /dev/null
w=$(fd_watch $$ 3)
off=$(lsof -a -p "${w#lsof|}" -d 3 -o -Fo 2> /dev/null | sed -n "s/^o0t//p; s/^o0x//p" | head -1)
exec 3<&-
check "fd_watch: lsof|<pid>:3, y lsof ve por dónde va ($w, $off)" '[[ "$w" == "lsof|$$:3" ]] && [ -n "$off" ]'

# El script del Mac, de verdad
out=$(bash "$M" version < /dev/null 2>&1)
check "el script arranca y dice su versión" '[ "$out" = "Nexum Dev Stack $(grep -m1 -oE "^[0-9]+\.[0-9]+\.[0-9]+" "$ROOT/src/comun/version/novedades.txt")" ]' || echo "$out" | tail -3
out=$(bash "$M" novedades < /dev/null 2>&1)
check "novedades: en Markdown, empezando por la versión de ahora" 'grep -m1 -q "^## [0-9]" <<< "$out"' || echo "$out" | head -3

# gui-ramas con php.net simulado: los campos en el sitio del esquema (como en Linux)
n=$(grep -E "^gui-ramas +B " "$ROOT/src/comun/ordenes/registros.txt" | wc -w)
out=$(
    extract "$M" gui_branches || exit 1
    php_releases() { echo "8.4 8.4.15 x 2026-11-20 seguridad"; }; php_supported() { echo 8.4; }
    php_branch_states() { echo "8.4|security|2026-12-31|2028-12-31"; }
    stack_branches() { echo "x 11.4.9 y 5.40.2"; }; php_installed_in() { return 1; }; BASE_DIR=$W
    gui_branches
)
check "gui-ramas: $((n - 2)) campos, con el estado de php.net en su sitio" '[ "$(awk -F"|" "{print NF - 1}" <<< "$out")" = $((n - 2)) ] && [ "$(cut -d"|" -f9 <<< "$out")" = security ]' || echo "$out"

exit $fail
