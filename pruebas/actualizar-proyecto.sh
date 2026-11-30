#!/bin/bash
# Actualizar proyecto (Linux 1.56.27, Mac 1.40.9): el codigo de produccion (.zip, .tar.gz o carpeta) en
# un proyecto, fusionando o sobrescribiendo, sin salir de su carpeta, sin tocar .git y con lo sustituido
# en las copias; y el orden de los pasos. Uso: actualizar-proyecto.sh <script>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
grep -q "^function project_update()" "$SRC" || { echo "  ok    (sin Actualizar proyecto)"; exit 0; }
W=$(mktemp -d "$TMPBASE/actualizar.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
CODE=$( eval "$(sed -n "/^PROJECT_CODE_PY='/,/^'\$/p" "$SRC")"; printf '%s' "$PROJECT_CODE_PY" )
P=$W/htdocs/proyecto
fresh() {
    rm -rf "${W:?}/htdocs" "${W:?}/copias" "${W:?}/tmp"
    mkdir -p "$P/.git/refs" "$P/wp-content/uploads" "$P/antiguo"
    echo repo > "$P/.git/config"
    echo viejo > "$P/index.php"
    echo igual > "$P/igual.txt"
    echo foto > "$P/wp-content/uploads/foto.jpg"
    echo fuera > "$P/antiguo/solo-aqui.php"
}
go() { python3 -I -c "$CODE" "$P" "$1" "$2" "$W/copias" "$W/tmp" "${3:-0}" 2>&1; }

# Un paquete normal, dentro de public_html
mkdir -p "$W/src/public_html/wp-content"
echo nuevo > "$W/src/public_html/index.php"
echo igual > "$W/src/public_html/igual.txt"
echo tema > "$W/src/public_html/wp-content/tema.php"
printf '#!/bin/sh\n' > "$W/src/public_html/run.sh"; chmod 755 "$W/src/public_html/run.sh"
(cd "$W/src" && python3 -I -m zipfile -c "$W/normal.zip" public_html > /dev/null && tar czf "$W/normal.tgz" public_html)

fresh; out=$(go "$W/normal.zip" fusionar); rc=$?
check "fusionar (.zip): copia lo que trae, de dentro de public_html" '[ $rc -eq 0 ] && [ "$(cat "$P/index.php")" == nuevo ] && [ "$(cat "$P/wp-content/tema.php")" == tema ] && [ ! -e "$P/public_html" ]'
check "fusionar: deja lo que no trae y .git" '[ -f "$P/antiguo/solo-aqui.php" ] && [ -f "$P/wp-content/uploads/foto.jpg" ] && [ "$(cat "$P/.git/config")" == repo ]'
check "lo sustituido queda en las copias; lo igual ni se copia" '[ "$(cat "$W/copias/index.php")" == viejo ] && [ ! -e "$W/copias/igual.txt" ] && grep -qE "│   Iguales: no se tocan +1 │" <<< "$out" && grep -q "Lo que se ha sustituido o quitado esta en" <<< "$out"'
check "el registro: los primeros nuevos y modificados, cada uno aparte, y el recuadro con las cuentas (1.57.50)" 'grep -q "^Modificados, se sustituyen: 1 fichero$" <<< "$out" && grep -q "^  ~ index.php$" <<< "$out" && grep -q "^Nuevos, se copian: " <<< "$out" && grep -qE "│   Modificados: se sustituyen +1 │" <<< "$out" && grep -q "Código de producción" <<< "$out" && grep -qE "│ VIENEN EN EL CÓDIGO +[0-9]+ │" <<< "$out" && grep -qE "│ SOLO EN TU CARPETA \(no vienen\) +[1-9]" <<< "$out" && grep -qE "│   Se dejan como están \(fusionar\) +[1-9]" <<< "$out"' || echo "$out" | tail -15
# Lo que no viene: hasta 25, una a una; con mas, por carpetas y la lista entera a un fichero (1.57.49)
check "registro: lo que no viene, uno a uno y con una linea en blanco delante" 'grep -q "^  · antiguo/ (1 fichero)$" <<< "$out" && grep -B1 "^Solo en tu carpeta (no vienen en el código), se dejan como están: " <<< "$out" | head -1 | grep -q "^$"'
fresh; mkdir -p "$P/viejos"; for i in $(seq 1 30); do echo x > "$P/viejos/f$i.php"; done
out=$(python3 -I -c "$CODE" "$P" "$W/normal.zip" fusionar "$W/copias" "$W/tmp" 0 "$W/informes/proyecto-registro-1" 2>&1)
check "registro: con mas de 25, por carpetas y la lista entera en un fichero" 'grep -q "^  · viejos/ (30 ficheros)$" <<< "$out" && ! grep -q "viejos/f1.php" <<< "$out" && grep -q "La lista entera, fichero a fichero: $W/informes/proyecto-registro-1-no-vienen-se-dejan.txt" <<< "$out" && [ "$(grep -c "^viejos/f" "$W/informes/proyecto-registro-1-no-vienen-se-dejan.txt")" = 30 ]' || echo "$out" | tail -25
fresh; mkdir -p "$P/viejos"; for i in $(seq 1 30); do echo x > "$P/viejos/f$i.php"; done
out=$(python3 -I -c "$CODE" "$P" "$W/normal.zip" fusionar "$W/copias" "$W/tmp" 1 "$W/informes/simulado" 2>&1)
check "registro: en simulacion no guarda la lista" '[ ! -e "$W/informes/simulado-no-vienen-se-dejan.txt" ]'
fresh; mkdir -p "$W/muchos"; for i in $(seq 1 8); do echo n > "$W/muchos/n$i.php"; echo v > "$P/m$i.php"; echo n > "$W/muchos/m$i.php"; done
out=$(python3 -I -c "$CODE" "$P" "$W/muchos" fusionar "$W/copias" "$W/tmp" 0 "$W/informes/primeros" 2>&1)
check "registro: de nuevos y modificados, los 5 primeros de cada uno y la lista entera a un fichero" '[ "$(grep -c "^  + n" <<< "$out")" = 5 ] && [ "$(grep -c "^  ~ m" <<< "$out")" = 5 ] && [ "$(grep -c "^  ... y 3 más$" <<< "$out")" = 2 ] && grep -q "^Nuevos, se copian: 8 ficheros (los 5 primeros)$" <<< "$out" && [ "$(grep -c "^n" "$W/informes/primeros-nuevos.txt")" = 8 ] && [ "$(grep -c "^m" "$W/informes/primeros-modificados.txt")" = 8 ]' || echo "$out" | head -30
check "no quedan ficheros a medias ni el temporal" '[ -z "$(find "$P" -name ".lvm-parte-*")" ] && [ -z "$(ls -A "$W/tmp")" ]'

fresh; out=$(go "$W/normal.tgz" sobrescribir); rc=$?
check "sobrescribir (.tar.gz): quita lo que no trae, a las copias" '[ $rc -eq 0 ] && [ ! -e "$P/antiguo" ] && [ ! -e "$P/wp-content/uploads" ] && [ -f "$W/copias/antiguo/solo-aqui.php" ] && [ -f "$W/copias/wp-content/uploads/foto.jpg" ]'
check "sobrescribir: lo quitado sale en el registro, con los ficheros de cada carpeta" 'grep -q "^  - antiguo/ (1 fichero)" <<< "$out" && grep -qE "│   Se quitan \(sobrescribir\) +[1-9]" <<< "$out" && grep -q "^Solo en tu carpeta (no vienen en el código), se quitan: " <<< "$out"' || echo "$out" | tail -15
check "sobrescribir: .git no se toca" '[ "$(cat "$P/.git/config")" == repo ] && [ ! -e "$W/copias/.git" ]'
check "sobrescribir: lo que trae se queda" '[ "$(cat "$P/index.php")" == nuevo ] && [ "$(cat "$P/igual.txt")" == igual ] && [ -x "$P/run.sh" ]'

# Sin carpeta de copias (sin --copia): lo sustituido o quitado se borra, y se dice
fresh; out=$(python3 -I -c "$CODE" "$P" "$W/normal.tgz" sobrescribir "" "$W/tmp" 0 2>&1); rc=$?
check "sin --copia: sustituye y quita sin guardar nada, y lo dice" '[ $rc -eq 0 ] && [ "$(cat "$P/index.php")" == nuevo ] && [ ! -e "$P/antiguo" ] && [ ! -e "$W/copias" ] && [ -z "$(find "$W" -name solo-aqui.php)" ] && grep -q "Sin copia" <<< "$out" && ! grep -q "Lo que se ha sustituido" <<< "$out"'
check "sin --copia: .git no se toca" '[ "$(cat "$P/.git/config")" == repo ]'

# Simulacion: no cambia nada
fresh; out=$(go "$W/normal.zip" sobrescribir 1); rc=$?
check "simulacion: dice lo que haria y no cambia nada" '[ $rc -eq 0 ] && grep -q "^\[simulacion\] " <<< "$out" && [ "$(cat "$P/index.php")" == viejo ] && [ -f "$P/antiguo/solo-aqui.php" ] && [ ! -e "$W/copias" ]'

# Paquetes con mala intencion
ABS=$W/absoluto-lvm-prueba.txt
python3 -I - "$W/malo.zip" "$ABS" <<'EOF'
import stat, sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w") as z:
    z.writestr("bien.php", "bien")
    z.writestr("../../fuera-zip.txt", "x")
    z.writestr(sys.argv[2], "x")
    i = zipfile.ZipInfo("enlace"); i.external_attr = (stat.S_IFLNK | 0o777) << 16
    z.writestr(i, "/etc/passwd")
EOF
fresh; out=$(go "$W/malo.zip" fusionar)
check "zip: .. y rutas absolutas no salen de la carpeta; los enlaces no se crean" '[ -f "$P/bien.php" ] && [ ! -e "$W/fuera-zip.txt" ] && [ ! -e "$W/htdocs/fuera-zip.txt" ] && [ ! -e "$ABS" ] && [ ! -L "$P/enlace" ] && [ ! -e "$P/enlace" ] && grep -q "no se han copiado" <<< "$out"'
python3 -I - "$W/malo.tar" "$W" <<'EOF'
import io, sys, tarfile
with tarfile.open(sys.argv[1], "w") as t:
    def add(name, data=b"x", kind=tarfile.REGTYPE, link=""):
        i = tarfile.TarInfo(name); i.type = kind; i.linkname = link; i.size = len(data) if kind == tarfile.REGTYPE else 0
        t.addfile(i, io.BytesIO(data) if kind == tarfile.REGTYPE else None)
    add("bien.php")
    add("../../fuera-tar.txt")
    add("sale", kind=tarfile.SYMTYPE, link=sys.argv[2])
    add("sale/por-enlace.txt")
    add("duro", kind=tarfile.LNKTYPE, link="/etc/passwd")
    add("nodo", kind=tarfile.CHRTYPE)
EOF
fresh; out=$(go "$W/malo.tar" fusionar)
check "tar: ni .., ni enlaces, ni enlaces duros, ni dispositivos" '[ -f "$P/bien.php" ] && [ ! -e "$W/fuera-tar.txt" ] && [ ! -e "$W/por-enlace.txt" ] && [ ! -L "$P/sale" ] && [ ! -e "$P/duro" ] && [ ! -e "$P/nodo" ]'

# Un enlace en el proyecto no se sigue
mkdir -p "$W/externo" "$W/src2/wp-content"; echo a > "$W/src2/wp-content/nuevo.php"; echo secreto > "$W/externo/dato"
fresh; rm -rf "${P:?}/wp-content"; ln -s "$W/externo" "$P/wp-content"
out=$(go "$W/src2" fusionar)
check "un enlace del proyecto no se sigue: se aparta y no se escribe fuera" '[ ! -L "$P/wp-content" ] && [ -f "$P/wp-content/nuevo.php" ] && [ ! -e "$W/externo/nuevo.php" ] && [ -L "$W/copias/wp-content" ] && [ "$(cat "$W/externo/dato")" == secreto ]'
fresh; rm -f "${P:?}/index.php"; ln -s "$W/externo/dato" "$P/index.php"; mkdir -p "$W/src3"; echo pisa > "$W/src3/index.php"
go "$W/src3" fusionar > /dev/null
check "un fichero enlazado del proyecto tampoco: el de fuera no se cambia" '[ "$(cat "$W/externo/dato")" == secreto ] && [ ! -L "$P/index.php" ] && [ "$(cat "$P/index.php")" == pisa ]'
# Enlaces en una carpeta elegida: no se copian
mkdir -p "$W/src4"; echo a > "$W/src4/a.php"; ln -s /etc/passwd "$W/src4/enlace"
fresh; out=$(go "$W/src4" fusionar)
check "carpeta elegida: sus enlaces no se copian" '[ -f "$P/a.php" ] && [ ! -e "$P/enlace" ] && [ ! -L "$P/enlace" ]'
# La carpeta de wp-content sola va en su sitio (no se confunde con public_html)
mkdir -p "$W/src5/wp-content"; echo a > "$W/src5/wp-content/solo.php"
fresh; go "$W/src5" fusionar > /dev/null
check "un paquete solo con wp-content va en su sitio" '[ -f "$P/wp-content/solo.php" ] && [ ! -e "$P/solo.php" ]'
# Lo que no sirve
fresh; echo nada > "$W/no.txt"; out=$(go "$W/no.txt" sobrescribir); rc=$?
check "un fichero que no es un paquete: lo dice y no toca nada" '[ $rc -ne 0 ] && grep -q "no es un .zip" <<< "$out" && [ -f "$P/antiguo/solo-aqui.php" ]'
mkdir -p "$W/vacia"; fresh; out=$(go "$W/vacia" sobrescribir); rc=$?
check "una carpeta vacia con sobrescribir: no borra el proyecto" '[ $rc -ne 0 ] && grep -q "No trae ningun fichero" <<< "$out" && [ -f "$P/index.php" ]'
fresh; out=$(go "$P/antiguo" sobrescribir); rc=$?
check "una carpeta dentro del proyecto: no se admite" '[ $rc -ne 0 ] && grep -q "se solapan" <<< "$out" && [ -f "$P/index.php" ]'
fresh; out=$(go "$W/htdocs" fusionar); rc=$?
check "una carpeta que contiene el proyecto: tampoco" '[ $rc -ne 0 ] && grep -q "se solapan" <<< "$out"'
python3 -I - "$W/clave.zip" <<'EOF'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w") as z:
    z.writestr("a.php", "x")
data = bytearray(open(sys.argv[1], "rb").read())
# (el bit de cifrado, en la cabecera local y en la central)
for sig, off in ((b"PK\x03\x04", 6), (b"PK\x01\x02", 8)):
    i = data.find(sig)
    data[i + off] |= 1
open(sys.argv[1], "wb").write(data)
EOF
fresh; out=$(go "$W/clave.zip" fusionar); rc=$?
check "zip con contraseña: lo dice" '[ $rc -ne 0 ] && grep -q "lleva contraseña" <<< "$out"'
# Un fichero que no se puede sustituir: se dice y sale con error
if [ "$(id -u)" != 0 ]; then
    fresh; mkdir -p "$P/cerrada" "$W/src6/cerrada"; echo nuevo > "$W/src6/cerrada/x"; echo old > "$P/cerrada/x"; chmod 555 "$P/cerrada"
    out=$(go "$W/src6" fusionar); rc=$?
    chmod 755 "$P/cerrada"
    check "sin permiso: lo dice, sale con error y lo de antes sigue" '[ $rc -ne 0 ] && grep -q "No se han podido copiar o quitar 1" <<< "$out" && [ "$(cat "$P/cerrada/x")" == old ]'
fi

# El orden de los pasos, y que un fallo pare los siguientes
extract "$SRC" project_update gui_project_git project_config_db project_config_local || exit 1
PROJECT_CODE_PY=$CODE
HTDOCS_DIR=$W/htdocs HOME=$W/casa LOG_DIR=$W/casa/.nexum COPIES_DIR=$W/casa/nexum-backups DRY=0 SUDO="" GIT_KNOWN_HOSTS=x
mkdir -p "$HOME"
valid_project() { [[ "$1" =~ ^[A-Za-z0-9._-]+$ ]]; }
db_valid_name() { [[ "$1" =~ ^[a-z_]+$ ]]; }
db_connect() { echo connect >> "$W/orden"; }
repo_clones() { echo "empresa/proyecto proyecto"; }
repo_pull() { echo "pull $2" >> "$W/orden"; return ${PULL_RC:-0}; }
htdocs_close_world() { echo cierra >> "$W/orden"; }
import_database() { echo "bd $*" >> "$W/orden"; return ${BD_RC:-0}; }
saved_project_db() { echo guardada; }
load_project() { echo "carga $*" >> "$W/orden"; }
is_prestashop() { [ -n "$ES_PS" ]; }
is_wordpress() { [ -n "$ES_WP" ]; }
ps_config() { echo "${PS_BD}|ps_"; }
wp_config_read() { sed -n "s/.*DB_NAME', '\([^']*\)'.*/\1/p" "$1"; }
wp_config_has_url() { grep -q "WP_HOME', '$2'" "$1"; }
wp_local_url() { echo https://web.local; }
echo "SELECT 1;" > "$W/d.sql"
fresh; : > "$W/orden"; out=$(project_update proyecto --codigo "$W/normal.zip" --modo fusionar --pull --bd "$W/d.sql" --base wp_x); rc=$?
check "pasos: pull, codigo, BBDD (protegida, de este proyecto) y volver a cargar" '[ $rc -eq 0 ] && [ "$(grep -v connect "$W/orden" | cut -d" " -f1 | tr "\n" " ")" == "pull cierra bd carga " ] && grep -q "bd $W/d.sql wp_x --crear --proyecto proyecto" "$W/orden" && grep -q "carga proyecto  wp_x" "$W/orden" && [ "$(cat "$P/index.php")" == nuevo ] && [ ! -e "$COPIES_DIR" ] && grep -q "Sin copia" <<< "$out"'
check "pull por SSH de su repositorio" 'grep -q "pull git@github.com:empresa/proyecto.git" "$W/orden"'
# Sin BBDD (1.57.48): --crear-base la crea (vacia o con el volcado) y queda como la suya
db_exists() { [ -n "$EXISTE" ]; }
create_database() { echo "crea $1" >> "$W/orden"; }
import_project() { echo "asocia $1 $2" >> "$W/orden"; }
fresh; : > "$W/orden"; out=$(project_update proyecto --crear-base --base wp_nueva); rc=$?
check "--crear-base sin nada mas: crea la BBDD vacia, la asocia y vuelve a cargarlo con ella" '[ $rc -eq 0 ] && [ "$(grep -v connect "$W/orden" | cut -d" " -f1 | tr "\n" " ")" == "crea asocia carga " ] && grep -q "asocia wp_nueva proyecto" "$W/orden" && grep -q "carga proyecto  wp_nueva" "$W/orden" && grep -q "no tenía BBDD" <<< "$out"' || echo "$out"
fresh; : > "$W/orden"; out=$(EXISTE=1 project_update proyecto --crear-base --base wp_nueva); rc=$?
check "--crear-base con una BBDD que ya existe: no la crea, solo la asocia" '[ $rc -eq 0 ] && ! grep -q "^crea" "$W/orden" && grep -q "asocia wp_nueva proyecto" "$W/orden"'
fresh; : > "$W/orden"; out=$(project_update proyecto --crear-base --bd "$W/d.sql" --base wp_nueva); rc=$?
check "--crear-base con volcado: se crea al cargarlo (importar-bd --crear)" '[ $rc -eq 0 ] && ! grep -q "^crea" "$W/orden" && grep -q "bd $W/d.sql wp_nueva --crear --proyecto proyecto" "$W/orden"'
out=$(project_update proyecto --crear-base); rc=$?
check "--crear-base sin --base: no vale" '[ $rc -ne 0 ] && grep -q "^Uso:" <<< "$out"'
unset -f db_exists create_database import_project
fresh; : > "$W/orden"; out=$(project_update proyecto --codigo "$W/normal.zip" --modo fusionar --bd "$W/d.sql" --base wp_x --copia); rc=$?
check "con --copia: lo sustituido en ~/nexum-backups y la BBDD se carga con --copia" '[ $rc -eq 0 ] && [ "$(cat "$COPIES_DIR"/proyectos/proyecto/antes-de-actualizar-*/index.php)" == viejo ] && grep -q "bd $W/d.sql wp_x --crear --proyecto proyecto --copia" "$W/orden"'
# (1.60.1) Por defecto, con el usuario de la base; --como-root pasa a importar-bd
check "sin --como-root, importar-bd no lo lleva" '! grep -q -- "--como-root" "$W/orden"'
fresh; : > "$W/orden"; out=$(project_update proyecto --bd "$W/d.sql" --base wp_x --como-root); rc=$?
check "--como-root: la BBDD se carga con importar-bd --como-root" '[ $rc -eq 0 ] && grep -q "bd $W/d.sql wp_x --crear --proyecto proyecto --como-root" "$W/orden"' || echo "$out" | tail -5
fresh; : > "$W/orden"; out=$(PULL_RC=1 project_update proyecto --codigo "$W/normal.zip" --pull --bd "$W/d.sql" --base wp_x); rc=$?
check "si el pull falla, no se copia ni se carga nada" '[ $rc -ne 0 ] && [ "$(cat "$P/index.php")" == viejo ] && ! grep -qE "^(bd|carga)" "$W/orden" && grep -q "No se ha copiado" <<< "$out"'
fresh; : > "$W/orden"; out=$(BD_RC=1 project_update proyecto --bd "$W/d.sql" --base wp_x); rc=$?
check "si la BBDD falla, no se vuelve a cargar" '[ $rc -ne 0 ] && ! grep -q "^carga" "$W/orden"'
fresh; : > "$W/orden"; out=$(project_update proyecto --codigo "$W/no.txt" --bd "$W/d.sql" --base wp_x); rc=$?
check "si el codigo falla, no se carga la BBDD" '[ $rc -ne 0 ] && ! grep -qE "^(bd|carga)" "$W/orden"'
fresh; : > "$W/orden"; out=$(project_update proyecto --codigo "$W/normal.zip"); rc=$?
check "solo el codigo: sin pull si no se pide, y vuelve a cargarlo con su base de siempre" '[ $rc -eq 0 ] && ! grep -q "^pull" "$W/orden" && grep -q "carga proyecto  guardada" "$W/orden"'
fresh; : > "$W/orden"; out=$(DRY=1 project_update proyecto --codigo "$W/normal.zip" --pull); rc=$?
check "simulacion: ni pull ni cambios" '! grep -q "^pull" "$W/orden" && [ "$(cat "$P/index.php")" == viejo ] && grep -q "simulacion" <<< "$out"'
# Las tres formas: la BBDD, el codigo o las dos
fresh; : > "$W/orden"; out=$(project_update proyecto --bd "$W/d.sql" --base wp_x); rc=$?
check "solo la BBDD: se importa y la carpeta no se toca" '[ $rc -eq 0 ] && grep -q "^bd " "$W/orden" && ! grep -qE "^(pull|cierra)" "$W/orden" && [ "$(cat "$P/index.php")" == viejo ] && [ -f "$P/antiguo/solo-aqui.php" ] && grep -q "carga proyecto  wp_x" "$W/orden"'
fresh; : > "$W/orden"; out=$(project_update proyecto --codigo "$W/normal.zip" --base wp_x); rc=$?
check "solo el codigo: la BBDD no se toca (ni se importa ni se conecta) y sigue siendo la misma" '[ $rc -eq 0 ] && ! grep -qE "^(bd|connect)" "$W/orden" && [ "$(cat "$P/index.php")" == nuevo ] && grep -q "carga proyecto  wp_x" "$W/orden"'
fresh; : > "$W/orden"; out=$(project_update proyecto --codigo "$W/normal.zip" --bd "$W/d.sql" --base wp_x); rc=$?
check "la BBDD y el codigo: los dos" '[ $rc -eq 0 ] && grep -q "^bd " "$W/orden" && [ "$(cat "$P/index.php")" == nuevo ]'
# Solo el codigo: la BBDD se sabe aunque el de produccion pise la configuracion
saved_project_db() { :; }
mkdir -p "$W/prod"; printf "<?php define('DB_NAME', 'bd_produccion');\n" > "$W/prod/wp-config.php"
fresh; : > "$W/orden"; printf "<?php define('DB_NAME', 'bd_local'); define('WP_HOME', 'https://web.local');\n" > "$P/wp-config.php"
out=$(ES_WP=1 project_update proyecto --codigo "$W/prod"); rc=$?
check "solo el codigo y sin base asociada: se vuelve a cargar con la que usaba antes de copiar, no con la de produccion" 'grep -q "carga proyecto  bd_local" "$W/orden" && grep -q bd_produccion "$P/wp-config.php"'
check "si tras cargarlo el wp-config.php sigue con lo de produccion: lo dice y sale con error" '[ $rc -ne 0 ] && grep -q "usa la BBDD bd_produccion y tendría que usar bd_local" <<< "$out" && ! grep -q "Proyecto actualizado" <<< "$out"'
# La ventana le dice cual es
fresh; : > "$W/orden"; out=$(project_update proyecto --codigo "$W/prod" --base wp_x)
check "--base sin --bd: se vuelve a cargar con ella, sin importar nada" 'grep -q "carga proyecto  wp_x" "$W/orden" && ! grep -q "^bd" "$W/orden"'
# Cuando lo corrige al cargar, acaba bien
load_project() { printf "<?php define('DB_NAME', '%s'); define('WP_HOME', 'https://web.local');\n" "$3" > "$HTDOCS_DIR/$1/wp-config.php"; }
fresh; printf "<?php define('DB_NAME', 'bd_local');\n" > "$P/wp-config.php"
out=$(ES_WP=1 project_update proyecto --codigo "$W/prod"); rc=$?
check "WordPress: con el wp-config.php corregido al cargarlo, acaba bien, sin recargar a mano" '[ $rc -eq 0 ] && grep -q "Proyecto actualizado" <<< "$out" && grep -q bd_local "$P/wp-config.php"'
load_project() { :; }
mkdir -p "$W/prod2"; printf "<?php define('DB_NAME', 'bd_local');\n" > "$W/prod2/wp-config.php"
fresh; out=$(ES_WP=1 project_update proyecto --codigo "$W/prod2" --base bd_local); rc=$?
check "WordPress: sin la direccion local (WP_HOME), tambien lo dice" '[ $rc -ne 0 ] && grep -q "no lleva WP_SITEURL y WP_HOME" <<< "$out"'
fresh; out=$(ES_PS=1 PS_BD=otra project_update proyecto --codigo "$W/prod" --base bd_local); rc=$?
check "PrestaShop: con parameters.php en otra BBDD, lo dice" '[ $rc -ne 0 ] && grep -q "usa la BBDD otra y tendría que usar bd_local" <<< "$out"'
fresh; out=$(ES_PS=1 PS_BD=bd_local project_update proyecto --codigo "$W/prod" --base bd_local); rc=$?
check "PrestaShop: con parameters.php en su BBDD, acaba bien" '[ $rc -eq 0 ] && grep -q "Proyecto actualizado" <<< "$out"'
load_project() { echo "carga $*" >> "$W/orden"; }
saved_project_db() { echo guardada; }
unset -f wp_config_read wp_config_has_url

# El wp_config de verdad sobre un wp-config.php de produccion: queda con la base y la direccion locales
(
    extract "$SRC" wp_config wp_config_read wp_config_has_url project_write || exit 1
    WP_CONFIG_DIR=$W/wpc DB_SAFE=() DB_CLIENT=true DRY=0
    mkdir -p "$WP_CONFIG_DIR"
    project_path_ok() { return 0; }
    run() { "$@"; }
    saved_project_db() { echo bd_local; }
    db_exists() { return 0; }
    db_login_ok() { [ "$1" == root ]; }
    wp_table_prefixes() { echo wp_; }
    wp_local_url() { echo https://web.local; }
    is_prestashop() { return 1; }
    is_wordpress() { return 0; }
    fresh
    cat > "$P/wp-config.php" << 'EOF'
<?php
define('DB_NAME', 'bd_produccion');
define('DB_USER', 'usuario_prod');
define('DB_PASSWORD', 'clave_prod');
define('DB_HOST', 'servidor.prod');
$table_prefix = 'wp_';
EOF
    wp_config proyecto bd_local > "$W/wp-config.log" 2>&1
    project_config_local proyecto bd_local > /dev/null \
        && [ "$(wp_config_read "$P/wp-config.php" | head -1)" == bd_local ] && ! grep -q clave_prod "$P/wp-config.php"
)
rc=$?
check "wp_config real: el de produccion queda en local, y project_config_local lo da por bueno" '[ $rc -eq 0 ]'
[ $rc -eq 0 ] || sed 's/^/        /' "$W/wp-config.log"
extract "$SRC" wp_config_read wp_config_has_url > /dev/null

for bad in "--modo otro --codigo $W/normal.zip" "" "--bd $W/d.sql --base mal;nombre" "--codigo $W/no-existe.zip"; do
    fresh; : > "$W/orden"; out=$(project_update proyecto $bad); rc=$?
    check "no se admite: [${bad//$W\//}]" '[ $rc -ne 0 ] && [ "$(cat "$P/index.php")" == viejo ] && ! grep -qE "^(cierra|bd|carga)" "$W/orden"'
done
out=$(project_update "../fuera" --codigo "$W/normal.zip"); rc=$?
check "una carpeta que no es un proyecto: no" '[ $rc -ne 0 ]'
fresh; ln -s "$W/externo" "$W/htdocs/enlazado"; out=$(project_update enlazado --codigo "$W/normal.zip"); rc=$?
check "un proyecto que es un enlace: no" '[ $rc -ne 0 ] && [ ! -e "$W/externo/index.php" ]'

# Lo que se sabe del repositorio antes de copiar
fresh; rm -rf "${P:?}/.git"
check "gui-proyecto-git: sin repositorio" '[ "$(gui_project_git proyecto)" == "G|0||0|0|0" ]'
if command -v git > /dev/null; then
    git -C "$P" init -q
    git -C "$P" symbolic-ref HEAD refs/heads/principal
    git -C "$P" add index.php > /dev/null
    git -C "$P" -c user.name=a -c user.email=a@a commit -q -m uno
    echo cambio >> "$P/index.php"
    IFS='|' read -r g is branch dirty ahead origin <<< "$(gui_project_git proyecto)"
    check "gui-proyecto-git: rama y cambios sin commit, sin origin" '[ "$is" == 1 ] && [ "$branch" == principal ] && [ "$dirty" -ge 1 ] && [ "$origin" == 0 ]'
fi

# La ventana
if grep -q "LVM_SWIFT" "$SRC"; then
    check "Mac: el boton, en los del proyecto cargado" 'grep -q "(\"actualizar\", \"Actualizar\")" "$SRC" && grep -q "name: \"Actualizar\", icon: visorChoice(\"actualizar\", self.look.iconos)" "$SRC" && grep -q "tip: \"Actualizar proyecto\") {" "$SRC"'
    check "Mac: dialogo con sus dos zonas para arrastrar o elegir" 'grep -q "struct UpdateProjectSheet: View" "$SRC" && [ "$(grep -c "\.onDrop(of: \[UTType.fileURL\]" "$SRC")" -ge 1 ] && grep -q "func upPick(code: Bool, folder: Bool)" "$SRC" && grep -q "^import UniformTypeIdentifiers" "$SRC"'
    check "Mac: las zonas, altas y de otro color; al arrastrar, otro color y el borde azul" 'grep -q ".frame(minHeight: 112)" "$SRC" && grep -q ".stroke(over.wrappedValue || !path.isEmpty ? Color.blue : Color.primary.opacity(0.28)" "$SRC"'
    check "Mac: el nombre de la BBDD, como texto y en azul (campo solo si no tiene ninguna)" 'grep -q "Text(model.upDb).fontWeight(.bold).foregroundColor(.blue)" "$SRC" && grep -q "if model.upDbKnown {" "$SRC"'
    check "Mac: pregunta por el pull antes de copiar" 'grep -q "\"¿Hacer git pull antes de copiar?\"" "$SRC" && grep -q "\[\"gui-proyecto-git\", folder\]" "$SRC"'
    check "Mac: sin BBDD lo dice y deja crearla (--crear-base)" 'grep -q "\"Este proyecto no tiene base de datos\"" "$SRC" && grep -q "(create ? \[\"--crear-base\"\] : \[\])" "$SRC"'
    check "Mac: sin fichero de BBDD dice que se sigue usando la misma" 'grep -q "var dbLine: String = hasSql ? \"Se carga en la BBDD\" : \"Se sigue usando la BBDD\"" "$SRC" && grep -qF "let can: Bool = only ? hasCode : (hasSql || hasCode || making)" "$SRC"'
    check "Mac: tambien solo con el codigo le dice su BBDD" 'grep -q "if !db.isEmpty { args += \[\"--base\", db\] }" "$SRC"'
else
    check "Linux: el boton, en los del proyecto cargado" 'grep -q "(\"actualizar\", \"Actualizar\", (\"logo\", \"actualizar\"))" "$SRC" && grep -q "btns\[\"actualizar\"\] = nv_button(icon(visor_icon(\"actualizar\"), 18), \"Actualizar\", \"Actualizar proyecto\"" "$SRC"'
    check "Linux: dialogo con sus dos zonas para arrastrar o elegir" 'grep -q "drag_dest_add_uri_targets()" "$SRC" && grep -q "connect(\"drag-data-received\"" "$SRC" && grep -q "def nv_update_project(self, x):" "$SRC"'
    check "Linux: las zonas, altas y de otro color; al arrastrar, otro color y el borde azul" 'grep -q "ev.set_size_request(-1, 112)" "$SRC" && grep -q "^.nv-zona { background-color: alpha(@theme_fg_color" "$SRC" && grep -q "^.nv-zona-lista { background-color: alpha(%(b)s, 0.10); border: 2px solid %(b)s; }" "$SRC" && grep -q "zone_ctx.add_class(\"nv-zona-lista\")" "$SRC" && grep -q "^.nv-zona:drop(active) { background-color: alpha(%(b)s, 0.30); border: 2px solid %(b)s" "$SRC"'
    check "Linux: el nombre de la BBDD, como texto y en azul (campo solo si no tiene ninguna)" 'grep -q "db_entry if no_db else label(known_db, \"nv-bbdd\", selectable=True)" "$SRC" && grep -q "^.nv-bbdd { color: mix(%(b)s" "$SRC"'
    check "Linux: pregunta por el pull antes de copiar" 'grep -q "\"¿Hacer git pull antes de copiar?\"" "$SRC" && grep -q "run_quick(\[\"gui-proyecto-git\", folder\], got)" "$SRC"'
    check "Linux: sin BBDD lo dice y deja crearla (--crear-base)" 'grep -q "\"Este proyecto no tiene base de datos\" if not known_db" "$SRC" && grep -q "\[\"--crear-base\"\] if making" "$SRC"'
    check "Linux: sin fichero de BBDD dice que se sigue usando la misma" 'grep -q "\"Se carga en la BBDD\" if state\[\"sql\"\] else \"Se sigue usando la BBDD\"" "$SRC" && grep -q "go.set_sensitive(bool(state\[\"sql\"\] or state\[\"code\"\] or making)" "$SRC"'
    check "Linux: tambien solo con el codigo le dice su BBDD" 'grep -q "args += \[\"--base\", db\]" "$SRC"'
    check "Linux: el boton Log abre el error_log general de Apache" 'grep -q "^APACHE_ERROR_LOG = \"/opt/lampp/logs/error_log\"$" "$SRC" && grep -q "lambda \*_: self.show_log_tail(APACHE_ERROR_LOG), \"nv-proyecto-btn\"" "$SRC" && ! grep -q "loaded_project_log" "$SRC"'
fi
check "Imagenes de produccion: solo en WordPress y PrestaShop, en los dos visores" 'if grep -q "^let ERROR_LOG = " "$SRC"; then [ "$(grep -c "items\[\"imagenes\"\] = AnyView" "$SRC")" = 2 ] && grep -q "x.kind == \"wp\" || x.kind == \"ps\"" "$SRC" && grep -q "(\"imagenes\", \"Imágenes de producción\")" "$SRC" && [ "$(grep -c "name: \"Imágenes de producción\", icon: .logo(\"imagenes\")" "$SRC")" = 2 ] && grep -q "tip: \"Traer de producción las imágenes que falten\") {" "$SRC" && grep -q "tip.hasPrefix(name) ? tip" "$SRC" && ! grep -q "name: \"Importar\"" "$SRC"; else [ "$(grep -c "btns\[\"imagenes\"\] = self.nv_images_button" "$SRC")" = 2 ] && grep -q "if x\[\"kind\"\] in (\"wp\", \"ps\"):" "$SRC" && grep -q "(\"imagenes\", \"Imágenes de producción\", (\"logo\", \"imagenes\"))" "$SRC" && grep -q "nv_button(logo(\"imagenes\", 18), \"Imágenes de producción\"," "$SRC" && grep -q "\"Traer de producción las imágenes que falten\"," "$SRC"; fi'
# Lo que trae el git pull, en el registro (1.57.49): la lista de lo que ya no trae y el recuadro
extract "$SRC" repo_pull_summary summary_box || exit 1
G=$W/git; mkdir -p "$G"
( cd "$G" && git init -q o && cd o && for f in a b c; do echo $f > $f; done && git add . \
    && git -c user.name=x -c user.email=x@x.test commit -qm 1 && cd .. && git clone -q o c && cd o && echo b2 > b && rm c \
    && echo d > d && git add -A && git -c user.name=x -c user.email=x@x.test commit -qm 2 )
b=$(git -C "$G/c" rev-parse HEAD); git -C "$G/c" pull -q 2> /dev/null
out=$(repo_pull_summary "$G/c" "$b")
check "pull: solo lista los que ya no trae (borrados), con su recuadro" '! grep -q "^  + d$" <<< "$out" && ! grep -q "^  ~ b$" <<< "$out" && grep -q "^  - c$" <<< "$out" && grep -q "^Ya no los trae (borrados en GitHub): 1 fichero$" <<< "$out" && grep -qE "│ Nuevos +1 │" <<< "$out" && grep -qE "│ Sin tocar +1 │" <<< "$out" && grep -qE "Ficheros del repositorio \(total\) +3 │" <<< "$out"' || echo "$out"
( cd "$G/o" && mkdir -p tema && for i in $(seq 1 30); do echo $i > tema/t$i; done && git add -A && git -c user.name=x -c user.email=x@x.test commit -qm 3 \
    && git rm -rq tema && git -c user.name=x -c user.email=x@x.test commit -qm 4 )
b=$(git -C "$G/c" rev-parse HEAD); git -C "$G/c" pull -q 2> /dev/null; git -C "$G/c" pull -q 2> /dev/null
b2=$(git -C "$G/c" rev-parse HEAD~1)
out=$(LOG_DIR=$W/nexum repo_pull_summary "$G/c" "$b2")
check "pull: con mas de 25 borrados, por carpetas y la lista entera en un fichero" 'grep -q "^  - tema/ (30 ficheros)$" <<< "$out" && ! grep -q "tema/t1$" <<< "$out" && f=$(ls "$W"/nexum/listas/c-*-borrados-en-github.txt) && ! ls "$W"/backups > /dev/null 2>&1 && [ "$(grep -c "^tema/t" "$f")" = 30 ]' || echo "$out"
out=$(repo_pull_summary "$G/c" "$(git -C "$G/c" rev-parse HEAD)")
check "pull: si ya estaba al dia, lo dice" 'grep -q "ya estaba al día" <<< "$out"'
widths=$(summary_box "Título" "Uno|1" "Ya no están|12345" | while IFS= read -r l; do echo ${#l}; done | sort -u | wc -l)
check "recuadro: todas sus lineas igual de anchas (con tildes)" '[ "$widths" = 1 ]'
check "Los iconos de Reicon llevan su licencia MIT" 'grep -q "Copyright (c) 2025 REICON" "$SRC"'
if grep -q "^let ERROR_LOG = " "$SRC"; then
    check "Mac: el boton Log abre el error_log general de Apache" 'grep -q "^            self.showLogTail(ERROR_LOG)$" "$SRC" && grep -q "tip: hasLog ? \"Ver el log de Apache\"" "$SRC"'
fi
# (1.60.0) La columna «En git» del recuadro: lo mismo, sin lo que deja fuera el .gitignore (node_modules, caches); y
# las listas de los cambiados (todos y solo los de git), cuya ruta sale en el registro. Sin git, una sola columna
if command -v git > /dev/null; then
    G=$W/git
    mkdir -p "$G/proy" "$G/prod/node_modules/x" "$G/prod/cache" "$G/listas"
    ( cd "$G/proy" && git init -q && printf 'node_modules/\ncache/\n' > .gitignore && echo a > index.php && echo b > estilo.css \
        && echo solo > local.php && git add -A && git -c user.email=t@t -c user.name=t commit -qm i ) > /dev/null 2>&1
    mkdir -p "$G/proy/node_modules/x" "$G/proy/cache"
    echo 1 > "$G/proy/node_modules/x/a.js"; echo 2 > "$G/proy/cache/c1"
    echo a2 > "$G/prod/index.php"; echo b > "$G/prod/estilo.css"; echo nuevo > "$G/prod/nuevo.php"
    echo 9 > "$G/prod/node_modules/x/a.js"; echo 8 > "$G/prod/node_modules/x/b.js"; echo 7 > "$G/prod/cache/c2"
    out=$(python3 -I -c "$CODE" "$G/proy" "$G/prod" fusionar "" "$W/tmp" 0 "$G/listas/proy-1" 2>&1)
    check "recuadro: la columna En git, sin node_modules ni la caché (1.60.0)" 'grep -qE "│ Código de producción +Todo +En git │" <<< "$out" && grep -qE "│   Nuevos: se copian +3 +1 │" <<< "$out" && grep -qE "│   Modificados: se sustituyen +2 +1 │" <<< "$out" && grep -qE "│ SOLO EN TU CARPETA \(no vienen\) +3 +2 │" <<< "$out"' || echo "$out" | tail -14
    check "las listas de los cambiados, todos y solo los de git, con su ruta en el registro (1.60.0)" 'grep -qF "Todos los cambiados: $G/listas/proy-1-cambiados.txt" <<< "$out" && grep -qF "Solo los de git: $G/listas/proy-1-cambiados-git.txt" <<< "$out" && grep -qx "nuevo.php" "$G/listas/proy-1-cambiados-git.txt" && ! grep -q "node_modules" "$G/listas/proy-1-cambiados-git.txt" && grep -q "node_modules/x/b.js" "$G/listas/proy-1-cambiados.txt"'
    rm -rf "${G:?}/proy/.git"
    out=$(python3 -I -c "$CODE" "$G/proy" "$G/prod" fusionar "" "$W/tmp" 1 2>&1)
    check "sin git, una sola columna y lo dice (1.60.0)" '! grep -q "En git │" <<< "$out" && grep -q "no es un repositorio de git" <<< "$out"'
fi
if grep -q "^def project_brand(folder, kind=None):" "$SRC"; then
    check "ventana: la cabecera del proyecto, con el logotipo de su tipo (1.60.0)" 'grep -qF "img = logo(brand, 48) if brand else kind_icon(x[\"kind\"], 48)" "$SRC"'
fi
if grep -q "LISTS_LINK_RE = " "$SRC"; then
    check "ventana: las rutas de ~/.nexum/listas del registro se pueden pulsar (1.60.0)" 'grep -qF "link_lists(self.log, self.app.open_uri)" "$SRC" && grep -qF "link_lists(view, self.open_uri)" "$SRC" && grep -qF "if path and os.path.realpath(path).startswith(folder + os.sep) and os.path.isfile(path):" "$SRC"'
fi
exit $fail
