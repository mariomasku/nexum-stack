#!/bin/bash
# Con qué está hecho cada proyecto (1.66.0): lo dice el script en gui-proyectos (el campo tech, su logotipo en las
# dos ventanas), de sus ficheros, igual en Linux y en el Mac. Antes lo miraba cada ventana por su cuenta.
# Uso: tecnologia.sh
HERE=$(cd "$(dirname "$0")" && pwd) ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$HERE/comun.sh"
W=$(mktemp -d "$TMPBASE/tecnologia.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
H=$W/htdocs
mk() { mkdir -p "$H/$1"; [ -n "$2" ] && printf '%s' "$3" > "$H/$1/$2"; return 0; }
pkg() { mk "$1" package.json "{\"dependencies\": {$2}, \"devDependencies\": {$3}}"; }
pkg astro '"astro": "5"' ''
pkg nextjs '"next": "15", "react": "19"' ''
pkg react-vite '"react": "19"' '"vite": "6"'
pkg solo-vite '' '"vite": "6"'
pkg vue '"vue": "3"' '"vite": "6"'
pkg remix '"@remix-run/react": "2", "react": "19"' ''
pkg gatsby '"gatsby": "5", "react": "18"' ''
pkg solid '"solid-js": "1"' '"vite": "6"'
pkg qwik '"@builder.io/qwik": "1"' ''
pkg preact '"preact": "10"' ''
pkg nest '"@nestjs/core": "10", "express": "4"' ''
pkg express '"express": "4"' ''
pkg node-solo '' ''
mk laravel artisan ""
mk symfony composer.json '{"require": {"symfony/framework-bundle": "7"}}'
mk ci composer.json '{"require": {"codeigniter4/framework": "4"}}'
mk cake composer.json '{"require": {"cakephp/cakephp": "5"}}'
mk php-suelto index.php '<?php echo 1;'
mk html-suelto index.html '<html></html>'
mk vacio
mk wordpress wp-config.php "<?php define('DB_NAME', 'wp_demo');"
mk roto package.json '{esto no es json'
want="astro|astro cake|cakephp ci|codeigniter express|express gatsby|gatsby html-suelto|html5 laravel|laravel nest|nestjs nextjs|nextdotjs node-solo|node php-suelto|php preact|preact qwik|qwik react-vite|react remix|remix roto|node solid|solid solo-vite|vite symfony|symfony vacio| vue|vuedotjs wordpress|wordpress"
for s in "$ROOT/lvm-instalador.sh" "$ROOT/macos/lvm-instalador.sh"; do
    out=$(extract "$s" gui_projects; project_link() { :; }; HTDOCS_DIR=$H PROJECTS_FILE=$W/nada gui_projects | awk -F'|' '$1 == "P" { printf "%s|%s ", $2, $6 }')
    check "$([[ "$s" == */macos/* ]] && echo Mac || echo Linux): cada proyecto, con su tecnología (Astro, Next.js, React con Vite, Vite solo, Laravel, PHP, HTML…)" '[ "${out% }" = "$want" ]'
    [ "${out% }" = "$want" ] || { echo "    esperado: $want"; echo "    sale:     ${out% }"; }
done
check "las dos ventanas tienen el logotipo de cada tecnología que puede decir el script" '
    techs=$(grep -oE "return \"[a-z0-9]+\"|, \"[a-z0-9]+\"\)" "$ROOT/src/comun/proyectos-opt-htdocs/gui_projects.sh" | grep -oE "\"[a-z0-9]+\"" | tr -d "\"" | sort -u)
    for t in $techs; do
        case $t in wordpress|prestashop|wp|ps) continue ;; esac
        grep -qE "^    \"$t\": " "$ROOT/src/linux/ventana/02-utilidades-interfaz.py" || { echo "    Linux sin $t"; exit 1; }
        grep -qE "\"$t\": \"M " "$ROOT/src/mac/ventana/36-iconos.swift" "$ROOT/src/mac/ventana/14-piezas-interfaz.swift" || { echo "    Mac sin $t"; exit 1; }
    done'
check "ninguna ventana mira los ficheros del proyecto para saberlo (lo dice el script)" '! grep -q "def project_brand(folder" "$ROOT"/src/linux/ventana/*.py && ! grep -q "func projectBrandRead" "$ROOT"/src/mac/ventana/*.swift'
exit $fail
