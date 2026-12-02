#!/bin/bash
# Plataforma (1.61.0): lo de BBDD y phpMyAdmin que es igual en Linux y en Mac va una vez, en src/comun, y lo
# que cambia entre los dos va en src/linux/plataforma.sh y src/mac/plataforma.sh, con las mismas funciones.
# Que los dos dan las mismas (y las que dice su cabecera), que lo común no lleva nada de un sistema y que
# las funciones comunes, con cada plataforma, dan lo de ese sistema. Uso: plataforma.sh
HERE=$(cd "$(dirname "$0")" && pwd) ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$HERE/comun.sh"
L=$ROOT/lvm-instalador.sh M=$ROOT/macos/lvm-instalador.sh
W=$(mktemp -d "$TMPBASE/plataforma.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT

funcs() { grep -oE '^function [a-z_]+\(\)' "$1" | sed 's/^function //; s/()$//' | sort; }
header() { grep -oE '^#   [a-z_]+( / [a-z_]+)?' "$1" | sed 's/^#   //; s| / |\n|' | sort; }
check "Linux y Mac dan las mismas funciones de plataforma" '[ "$(funcs "$ROOT/src/linux/plataforma.sh")" = "$(funcs "$ROOT/src/mac/plataforma.sh")" ]' \
    || diff <(funcs "$ROOT/src/linux/plataforma.sh") <(funcs "$ROOT/src/mac/plataforma.sh")
check "las de su cabecera, ni una más ni una menos" '[ "$(header "$ROOT/src/linux/plataforma.sh")" = "$(funcs "$ROOT/src/linux/plataforma.sh")" ] && [ "$(header "$ROOT/src/mac/plataforma.sh")" = "$(funcs "$ROOT/src/mac/plataforma.sh")" ]'
check "las de plataforma, todas en la lista de extract (las pruebas las traen solas)" 'for f in $(funcs "$ROOT/src/linux/plataforma.sh"); do [[ " $(echo $PLATFORM_FUNCS) " == *" $f "* ]] || exit 1; done'
# (sin rutas, nombres ni órdenes de un solo sistema: eso va en plataforma.sh)
bad=$(for f in "$ROOT"/src/comun/cargar-bases-datos-version/*.sh "$ROOT"/src/comun/phpmyadmin/*.sh "$ROOT"/src/comun/interfaz/human_size.sh; do
    grep -vE '^\s*#' "$f" | grep -qE 'stat -[cf] |/opt/lampp|lampp-\$|XAMPP-\$|xamppfiles|numfmt|sort -V|/proc/|lsof|xampp_ctl|realpath_f|download_signed|lampp_dirs|data_owner' && echo "${f##*/}"
done | tr '\n' ' ')
check "lo común de BBDD y phpMyAdmin no lleva nada de un solo sistema${bad:+ (en: $bad)}" '[ -z "$bad" ]'

# Con cada plataforma, lo de ese sistema
for s in L M; do
    src=${!s}
    out=$(
        extract "$src" gui_db_check pma_for_php human_size fd_watch || exit 1
        active_dir() { [ "$s" = L ] && echo /opt/lampp-8.2.12 || echo /Library/Nexum/XAMPP-8.2.12; }
        latest_pma() { echo 5.2.3; }
        DB_CLIENT=/no/existe
        gui_db_check
        pma_for_php 8.2.12; pma_for_php 7.1.33; pma_for_php 5.6.40
        human_size 1572864; human_size 512
        fd_watch 4242 3
    )
    if [ "$s" = L ]; then
        want=$'no|lampp-8.2.12 no tiene el cliente de MariaDB (bin/mysql).\n5.2.3\n5.1.4\n4.9.11\n1,5 MB\n512 B\nfdpos|/proc/4242/fdinfo/3'
    else
        want=$'no|XAMPP-8.2.12 no tiene el cliente de MariaDB (bin/mysql).\n5.2.3\n5.1.4\n4.9.11\n1,5 MB\n512 B\nlsof|4242:3'
    fi
    check "$s: comprobar la BBDD, phpMyAdmin para cada PHP, tamaños y avance, con los de su sistema" '[ "$out" = "$want" ]'
    [ "$out" = "$want" ] || diff <(echo "$want") <(echo "$out")

    # actualizar-phpmyadmin --todas, en simulación: recorre las versiones con phpMyAdmin de ese sistema
    rm -rf "$W/v" && mkdir -p "$W/v"
    out=$(
        extract "$src" update_pma pma_for_php || exit 1
        if [ "$s" = L ]; then
            version_dir() { echo "$W/v/lampp-$1"; }
            lampp_dirs() { printf '%s\n' "$W/v/lampp-8.2.12" "$W/v/lampp-7.4.33"; }
            files() { echo "$1"; }
        else
            BASE_DIR=$W/v
            files() { echo "$1/xamppfiles"; }
        fi
        for v in 8.2.12 7.4.33; do mkdir -p "$(files "$(version_dir "$v")")/phpmyadmin"; done
        : > "$(files "$(version_dir 8.2.12)")/phpmyadmin/config.inc.php"
        valid_version_name() { [[ "$1" =~ ^[0-9.]+$ ]]; }
        php_version() { echo 8.2.12; }
        pma_installed() { echo 5.2.1; }
        latest_pma() { echo 5.2.3; }
        task_plan() { :; }
        DRY=1
        update_pma --todas
    )
    check "$s: actualizar-phpmyadmin --todas, solo la versión con phpMyAdmin (en simulación)" '[ "$(grep -c "5.2.1 -> 5.2.3" <<< "$out")" = 1 ] && grep -q "^phpMyAdmin de 8.2.12: 5.2.1 -> 5.2.3 (PHP 8.2.12)$" <<< "$out" && grep -q "\[simulacion\]" <<< "$out"' || echo "$out" | tail -5
done

exit $fail
