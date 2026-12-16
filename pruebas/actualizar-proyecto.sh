#!/bin/bash
# Actualizar proyecto (Linux 1.56.27, Mac 1.40.9): el codigo de produccion (.zip, .tar.gz o carpeta) en
# un proyecto, fusionando o sobrescribiendo, sin salir de su carpeta, sin tocar .git y con lo sustituido
# en las copias; y el orden de los pasos. Uso: actualizar-proyecto.sh <script>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
grep -q "^function project_update()" "$SRC" || { echo "  ok    (sin Actualizar proyecto)"; exit 0; }
W=$(mktemp -d "$TMPBASE/actualizar.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
eval "$(sed -n "/^GROUP_FILES_PY='/,/^'\$/p; /^PULL_GONE_PY='/,/^'\$/p" "$SRC")"
CODE=$GROUP_FILES_PY$( eval "$(sed -n "/^PROJECT_CODE_PY='/,/^'\$/p" "$SRC")"; printf '%s' "$PROJECT_CODE_PY" )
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
check "lo sustituido queda en las copias; lo igual ni se copia" '[ "$(cat "$W/copias/index.php")" == viejo ] && [ ! -e "$W/copias/igual.txt" ] && ! grep -q "│   Iguales" <<< "$out" && grep -q "Lo que se ha sustituido o quitado esta en" <<< "$out"'
check "el registro: el recuadro con las cuentas (los títulos sin números y sin los iguales, 1.60.14) y, debajo, cada apartado con sus primeros (1.60.7)" 'grep -q "^Modificados · 1 fichero$" <<< "$out" && grep -q "^  ~ index.php$" <<< "$out" && grep -qE "│   Modificados: se sustituyen +1 │" <<< "$out" && grep -q "Código de producción" <<< "$out" && grep -qE "│ VIENEN EN EL CÓDIGO +│" <<< "$out" && grep -qE "│ SOLO EN TU CARPETA \(no vienen\) +│" <<< "$out" && grep -qE "│   Se dejan como están \(fusionar\) +[1-9]" <<< "$out" && [ "$(grep -n "^Nuevos · " <<< "$out" | cut -d: -f1)" -gt "$(grep -n "└" <<< "$out" | cut -d: -f1)" ]' || echo "$out" | tail -15
# Lo que no viene: hasta 25, una a una; con mas, por carpetas y la lista entera a un fichero (1.57.49)
check "registro: lo que no viene, en su grupo y con una linea en blanco delante" 'grep -q "^  · antiguo/[^ ]*$" <<< "$out" && grep -B1 "^Solo en tu carpeta · 2 ficheros$" <<< "$out" | head -1 | grep -q "^$"' || echo "$out"
fresh; mkdir -p "$P/viejos"; for i in $(seq 1 30); do echo x > "$P/viejos/f$i.php"; done
out=$(python3 -I -c "$CODE" "$P" "$W/normal.zip" fusionar "$W/copias" "$W/tmp" 0 "$W/informes/proyecto-registro-1" 2>&1)
check "registro: la lista entera de lo que no viene, en un fichero" 'grep -q "^  · viejos/... (30)$" <<< "$out" && ! grep -q "viejos/f1.php" <<< "$out" && grep -qF "Las listas enteras: $W/informes/proyecto-registro-1-*.txt" <<< "$out" && [ "$(grep -c "^viejos/f" "$W/informes/proyecto-registro-1-no-vienen-se-dejan.txt")" = 30 ]' || echo "$out" | tail -25
fresh; mkdir -p "$P/viejos"; for i in $(seq 1 30); do echo x > "$P/viejos/f$i.php"; done
out=$(python3 -I -c "$CODE" "$P" "$W/normal.zip" fusionar "$W/copias" "$W/tmp" 1 "$W/informes/simulado" 2>&1)
check "registro: en simulacion no guarda la lista" '[ ! -e "$W/informes/simulado-no-vienen-se-dejan.txt" ]'
fresh; mkdir -p "$W/muchos"; for i in $(seq 1 8); do echo n > "$W/muchos/n$i.php"; echo v > "$P/m$i.php"; echo n > "$W/muchos/m$i.php"; done
out=$(python3 -I -c "$CODE" "$P" "$W/muchos" fusionar "$W/copias" "$W/tmp" 0 "$W/informes/primeros" 2>&1)
check "registro: de nuevos y modificados, hasta 7 líneas de cada uno (1.60.10) y sus listas enteras (1.60.7); juntos, ni línea ni lista (1.60.17)" '[ "$(grep -c "^  + n" <<< "$out")" = 7 ] && [ "$(grep -c "^  ~ m" <<< "$out")" = 7 ] && [ "$(grep -c "^  ... y 1 fichero más$" <<< "$out")" = 2 ] && grep -q "^Nuevos · 8 ficheros$" <<< "$out" && [ "$(grep -c "^n" "$W/informes/primeros-nuevos.txt")" = 8 ] && [ "$(grep -c "^m" "$W/informes/primeros-modificados.txt")" = 8 ] && [ ! -e "$W/informes/primeros-nuevos-y-modificados.txt" ] && ! grep -q "Nuevos y modificados" <<< "$out"' || echo "$out" | head -30
check "no quedan ficheros a medias ni el temporal" '[ -z "$(find "$P" -name ".lvm-parte-*")" ] && [ -z "$(ls -A "$W/tmp")" ]'

fresh; out=$(go "$W/normal.tgz" sobrescribir); rc=$?
check "sobrescribir (.tar.gz): quita lo que no trae, a las copias" '[ $rc -eq 0 ] && [ ! -e "$P/antiguo" ] && [ ! -e "$P/wp-content/uploads" ] && [ -f "$W/copias/antiguo/solo-aqui.php" ] && [ -f "$W/copias/wp-content/uploads/foto.jpg" ]'
check "sobrescribir: lo quitado sale en el registro, con los ficheros de cada carpeta" 'grep -q "^  - antiguo/" <<< "$out" && grep -qE "│   Se quitan \(sobrescribir\) +[1-9]" <<< "$out" && grep -q "^Se quitan · " <<< "$out"' || echo "$out" | tail -15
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
check "zip: .. y rutas absolutas no salen de la carpeta; los enlaces no se crean" '[ -f "$P/bien.php" ] && [ ! -e "$W/fuera-zip.txt" ] && [ ! -e "$W/htdocs/fuera-zip.txt" ] && [ ! -e "$ABS" ] && [ ! -L "$P/enlace" ] && [ ! -e "$P/enlace" ] && grep -q "^No copiados: 3 (" <<< "$out"'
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
PROJECT_CODE_PY=${CODE#"$GROUP_FILES_PY"}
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
    check "Mac: el nombre de la BBDD, como texto y en azul (sin ninguna, su campo junto a «Crear la BBDD», 1.60.7)" 'grep -q "Text(model.upDb).fontWeight(.bold).foregroundColor(.blue)" "$SRC" && grep -q "if model.upDbKnown {" "$SRC" && grep -q "TextField(\"nombre de la bbdd\", text: \$model.upDb)" "$SRC"'
    check "Mac: pregunta por el pull antes de copiar" 'grep -q "\"¿Hacer git pull antes de copiar?\"" "$SRC" && grep -q "\[\"gui-proyecto-git\", folder\]" "$SRC"'
    check "Mac: sin BBDD lo dice y deja crearla (--crear-base)" 'grep -q "\"Este proyecto no tiene base de datos\"" "$SRC" && grep -q "(create ? \[\"--crear-base\"\] : \[\])" "$SRC"'
    check "Mac: sin fichero de BBDD dice que se sigue usando la misma" 'grep -q "var dbLine: String = hasSql ? \"Se carga en la BBDD\" : \"Se sigue usando la BBDD\"" "$SRC" && grep -qF "let can: Bool = only ? hasCode : (hasSql || hasCode || making)" "$SRC"'
    check "Mac: tambien solo con el codigo le dice su BBDD" 'grep -q "if !db.isEmpty { args += \[\"--base\", db\] }" "$SRC"'
else
    check "Linux: el boton, en los del proyecto cargado" 'grep -q "(\"actualizar\", \"Actualizar\", (\"logo\", \"actualizar\"))" "$SRC" && grep -q "btns\[\"actualizar\"\] = nv_button(icon(visor_icon(\"actualizar\"), 18), \"Actualizar\", \"Actualizar proyecto\"" "$SRC"'
    check "Linux: dialogo con sus dos zonas para arrastrar o elegir" 'grep -q "drag_dest_add_uri_targets()" "$SRC" && grep -q "connect(\"drag-data-received\"" "$SRC" && grep -q "def nv_update_project(self, x):" "$SRC"'
    check "Linux: las zonas, altas y de otro color; al arrastrar, otro color y el borde azul" 'grep -q "ev.set_size_request(-1, 112)" "$SRC" && grep -q "^.nv-zona { background-color: alpha(@theme_fg_color" "$SRC" && grep -q "^.nv-zona-lista { background-color: alpha(%(b)s, 0.10); border: 2px solid %(b)s; }" "$SRC" && grep -q "zone_ctx.add_class(\"nv-zona-lista\")" "$SRC" && grep -q "^.nv-zona:drop(active) { background-color: alpha(%(b)s, 0.30); border: 2px solid %(b)s" "$SRC"'
    check "Linux: el nombre de la BBDD, como texto y en azul (sin ninguna, su campo junto a «Crear la BBDD», 1.60.7)" 'grep -q "line.pack_start(label(known_db, \"nv-bbdd\", selectable=True), False, False, 0)" "$SRC" && grep -q "row.pack_start(db_entry, False, False, 0)" "$SRC" && grep -q "placeholder_text=\"nombre de la bbdd\")" "$SRC" && grep -q "^.nv-bbdd { color: mix(%(b)s" "$SRC"'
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
check "pull: solo lista los que ya no trae (borrados), con su recuadro" '! grep -q "^  + d$" <<< "$out" && ! grep -q "^  ~ b$" <<< "$out" && grep -q "^    - c$" <<< "$out" && grep -q "^QUITADOS DE TU ORDENADOR (ya no están en GitHub): 1 fichero$" <<< "$out" && grep -q "^  Borrados o movidos por el equipo · 1 fichero$" <<< "$out" && grep -qE "│ Nuevos +1 │" <<< "$out" && grep -qE "│ Sin tocar +1 │" <<< "$out" && grep -qE "Ficheros del repositorio \(total\) +3 │" <<< "$out"' || echo "$out"
( cd "$G/o" && mkdir -p tema && for i in $(seq 1 30); do echo $i > tema/t$i; done && git add -A && git -c user.name=x -c user.email=x@x.test commit -qm 3 \
    && git rm -rq tema && git -c user.name=x -c user.email=x@x.test commit -qm 4 )
b=$(git -C "$G/c" rev-parse HEAD); git -C "$G/c" pull -q 2> /dev/null; git -C "$G/c" pull -q 2> /dev/null
b2=$(git -C "$G/c" rev-parse HEAD~1)
out=$(LOG_DIR=$W/nexum LISTS_DIR=$W/nexum-listas repo_pull_summary "$G/c" "$b2")
check "pull: con mas de 25 borrados, por carpetas y la lista entera en un fichero" 'grep -q "^    - tema/... (30)$" <<< "$out" && ! grep -q "tema/t1$" <<< "$out" && f=$(ls "$W"/nexum-listas/c-*-borrados-en-github.txt) && ! ls "$W"/backups > /dev/null 2>&1 && [ "$(grep -c "^tema/t" "$f")" = 30 ]' || echo "$out"
# (1.67.5) Lo quitado que ahora deja fuera el .gitignore, aparte de lo que no; todo node_modules, en una línea
( cd "$G/o" && mkdir -p t/node_modules/.bin t/node_modules/x/y img && for i in $(seq 1 9); do echo $i > t/node_modules/p$i; echo $i > img/i$i; done \
    && echo 1 > t/node_modules/.bin/z && echo 1 > t/node_modules/x/y/z && git add -A && git -c user.name=x -c user.email=x@x.test commit -qm 5 )
git -C "$G/c" pull -q 2> /dev/null; b=$(git -C "$G/c" rev-parse HEAD)
( cd "$G/o" && git rm -rq t img && echo node_modules/ > .gitignore && git add -A && git -c user.name=x -c user.email=x@x.test commit -qm 6 )
git -C "$G/c" pull -q 2> /dev/null
out=$(LISTS_DIR=$W/nexum-listas2 repo_pull_summary "$G/c" "$b")
check "pull: lo que ahora se ignora, aparte, y todo node_modules en una línea (1.67.5)" 'grep -A1 "^  Ahora ignorados (.gitignore) · 11 ficheros$" <<< "$out" | grep -qx "    - t/node_modules/... (11)" && grep -A1 "^  Borrados o movidos por el equipo · 9 ficheros$" <<< "$out" | grep -qx "    - img/... (9)" && [ "$(grep -c "^t/\|^img/" "$W"/nexum-listas2/c-*)" = 20 ]' || echo "$out"
out=$(repo_pull_summary "$G/c" "$(git -C "$G/c" rev-parse HEAD)")
check "pull: si ya estaba al dia, lo dice" 'grep -q "ya estaba al día" <<< "$out"'
widths=$(summary_box "Título" "Uno|1" "Ya no están|12345" | while IFS= read -r l; do echo ${#l}; done | sort -u | wc -l)
check "recuadro: todas sus lineas igual de anchas (con tildes)" '[ "$widths" = 1 ]'
check "Los iconos de Reicon llevan su licencia MIT" 'grep -q "Copyright (c) 2025 REICON" "$SRC"'
if grep -q "^let ERROR_LOG = " "$SRC"; then
    check "Mac: el boton Log abre el error_log general de Apache" 'grep -q "^            self.showLogTail(ERROR_LOG)$" "$SRC" && grep -q "tip: hasLog ? \"Ver el log de Apache\"" "$SRC"'
fi
# (1.60.0, 1.67.5) Las columnas del recuadro: en git, sin añadir e ignorados (lo que deja fuera el .gitignore: node_modules, caches); y
# las listas de cada numero, cuya ruta sale en el registro. Sin git, una sola columna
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
    check "recuadro: En git (lo que sale en git status) e Ignorados (1.67.6)" 'grep -qE "│ Código de producción +Todo +En git +Ignorados │" <<< "$out" && grep -qE "│   Nuevos: se copian +3 +1 +2 │" <<< "$out" && grep -qE "│   Modificados: se sustituyen +2 +1 +1 │" <<< "$out" && grep -qE "│   Se dejan como están \(fusionar\) +3 +2 +1 │" <<< "$out"' || echo "$out"
    check "las listas: una por columna con ficheros, cada uno en la suya (1.67.5)" '[ "$(cd "$G/listas" && echo *)" = "proy-1-modificados-git.txt proy-1-modificados-ignorados.txt proy-1-no-vienen-se-dejan-git.txt proy-1-no-vienen-se-dejan-ignorados.txt proy-1-nuevos-git.txt proy-1-nuevos-ignorados.txt" ] && grep -qx nuevo.php "$G/listas/proy-1-nuevos-git.txt" && grep -qx "node_modules/x/b.js" "$G/listas/proy-1-nuevos-ignorados.txt"' || ls "$G/listas"
    check "debajo del recuadro, escueto: solo los que salen en git status, sin explicaciones (1.67.6)" '[ "$(sed -n "/^En git: los nuevos/,\$p" <<< "$out" | grep -c .)" -le 10 ] && grep -A1 "^Nuevos en git · 1 fichero$" <<< "$out" | grep -qx "  + nuevo.php" && ! grep -q "Qué significa\|^  + node_modules" <<< "$out"' || echo "$out"
    rm -rf "${G:?}/proy/.git"
    out=$(python3 -I -c "$CODE" "$G/proy" "$G/prod" fusionar "" "$W/tmp" 1 2>&1)
    check "sin git, una sola columna y lo dice (1.60.0)" '! grep -q "En git │" <<< "$out" && grep -q "no es un repositorio de git" <<< "$out"'
fi
if grep -q "^def project_brand(folder, kind=None):" "$SRC"; then
    check "ventana: la cabecera del proyecto, con el logotipo de su tipo (1.60.0)" 'grep -qF "img = logo(brand, 48) if brand else kind_icon(x[\"kind\"], 48)" "$SRC"'
fi
if grep -q "LISTS_LINK_RE = " "$SRC"; then
    check "ventana: las rutas de ~/nexum-listas del registro se pueden pulsar (1.60.0)" 'grep -qF "link_lists(self.log, self.app.open_uri)" "$SRC" && grep -qF "link_lists(view, self.open_uri)" "$SRC" && grep -qF "if path and os.path.realpath(path).startswith(folder + os.sep) and os.path.isfile(path):" "$SRC"'
fi
# (1.60.10) Los primeros de cada caso: hasta 7 líneas, con los que comparten carpeta juntos («carpeta/... (n)»), como
# en el ejemplo de 37 ficheros de wp-content; y en la ventana (LVM_TAREA=1), cada número con la ruta de su lista
python3 -I - "$SRC" > "$W/grupos" << 'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
code = s[s.index("GROUP_FILES_PY='"):]
g = {}
for name in ("num", "plural", "common_dir", "whole", "split_group", "group_entries"):
    exec(re.search(r"(?ms)^def %s\(.*?\n(?=\S)" % name, code).group(0), g)
files = (["wp-content/cache/wp-rocket/web.example/trabaja/index-%d.html" % i for i in range(4)] + ["wp-content/debug.log"]
         + ["wp-content/plugins/plugin-%d/license.txt" % i for i in range(12)] + ["wp-content/spam.log"]
         + ["wp-content/uploads/2022/09/img-%d.jpg" % i for i in range(13)] + ["wp-content/uploads/2023/03/img-%d.jpg" % i for i in range(6)])
lines, rest = g["group_entries"](files, 7)
print("\n".join(lines))
print("RESTO=%d" % rest)
lines, rest = g["group_entries"](["f%02d.txt" % i for i in range(20)], 7)
print("SUELTOS=%d,%d" % (len(lines), rest))
PY
check "registro: los primeros, agrupados por la carpeta que comparten (1.60.10)" '[ "$(cat "$W/grupos")" = "wp-content/cache/wp-rocket/web.example/trabaja/... (4)
wp-content/debug.log
wp-content/plugins/... (12)
wp-content/spam.log
wp-content/uploads/2022/09/... (13)
wp-content/uploads/2023/03/... (6)
RESTO=0
SUELTOS=7,13" ]' || cat "$W/grupos"
check "registro: en la ventana, cada número con su lista (⟦ruta⟧); en la terminal, las rutas en su línea (1.60.10)" 'grep -qF "LINKS = os.environ.get(\"LVM_TAREA\") == \"1\"" "$SRC" && grep -qF "return text + (LINK_OPEN + path + LINK_CLOSE if LINKS and path else \"\")" "$SRC" && grep -qF "print(\"Las listas enteras: %s-*.txt\" % report)" "$SRC"'
if grep -q "LISTS_LINK_RE = " "$SRC"; then
    check "ventana: el número es el enlace a su lista y la ruta no se ve (1.60.10)" 'grep -qF "LISTS_NUM_RE = re.compile(" "$SRC" && grep -qF "self.fixed += lists_insert(self.buf, self.buf.get_end_iter()" "$SRC" && grep -qF "lists_insert(buf, buf.get_start_iter(), text)" "$SRC"'
    # (1.60.16) Sin texto escondido en el buffer: con la ruta invisible detrás del número, GTK se caía al pasar el
    # ratón por una línea de la tabla («Byte index … is off the end of the line»). La ruta va en la etiqueta del número
    check "ventana: ningún texto invisible en los registros (GTK se caía con el ratón encima, 1.60.16)" '! grep -qF "invisible=True" "$SRC" && grep -qF "tag = table.lookup(\"lista:\" + path) or buf.create_tag(\"lista:\" + path" "$SRC"'
    if [ -n "$DISPLAY" ] && python3 -c 'import gi; gi.require_version("Gtk", "3.0")' 2> /dev/null; then
        awk '/cat <<.LVM_GUI_PY.$/{f=1;next} /^LVM_GUI_PY$/{f=0} f' "$SRC" > "$W/gui.py"
        out=$(GDK_BACKEND=x11 timeout 120 python3 -I - "$W/gui.py" 2>&1 << 'RATON'
import os, re, sys
import gi
gi.require_version("Gtk", "3.0"); gi.require_version("Gdk", "3.0")
from gi.repository import Gtk, Gdk, GLib
src = open(sys.argv[1], encoding="utf-8").read()
g = {"Gtk": Gtk, "Gdk": Gdk, "GLib": GLib, "re": re, "os": os, "LISTS_DIR": "/home/ana/nexum-listas"}
grab = lambda pat: re.search(pat, src, re.S | re.M).group(0)
for pat in (r"^LISTS_LINK_RE = .*?\n", r"^LISTS_NUM_RE = .*?\n", r"^def lists_insert\(.*?(?=^\S)",
            r"^def lists_clean\(.*?(?=^\S)", r"^def link_lists\(.*?(?=^\S)", r"^class Console:.*?(?=^\S)"):
    exec(grab(pat), g)
L = "/home/ana/nexum-listas/demo-20261202-124910-"
bar = "│"
text = "".join(bar + "   Modificados: se sustituyen          1        0              1⟦%smod-%d.txt⟧ " % (L, i) + bar
               + "\r\n  Nuevos: se copian · 9.474 ficheros: 0 en git, 9.474 fuera de git   nuevos-ignorados⟦%snue-%d.txt⟧\r\n"
               % (L, i) for i in range(30))
w = Gtk.Window(); w.set_default_size(600, 400)
sw = Gtk.ScrolledWindow(); w.add(sw)
v = Gtk.TextView(editable=False, monospace=True, cursor_visible=False, wrap_mode=Gtk.WrapMode.WORD_CHAR,
                 left_margin=14, right_margin=14, top_margin=10, bottom_margin=10, pixels_below_lines=3)
sw.add(v)
con = g["Console"](v.get_buffer())
g["link_lists"](v, lambda u: None)
con.write(text)
res = {}
def probe():
    buf = v.get_buffer()
    for y in range(0, 2400, 4):
        for x in range(0, v.get_allocated_width(), 3):
            v.get_iter_at_location(*v.window_to_buffer_coords(Gtk.TextWindowType.WIDGET, x, y))
    t = buf.get_text(buf.get_start_iter(), buf.get_end_iter(), True)
    it = buf.get_iter_at_offset(t.index("nuevos-ignorados") + 2)
    names = [tg.get_property("name") for tg in it.get_tags()]
    res["ok"] = "⟦" not in t and names == ["lista:%snue-0.txt" % L] and \
        g["lists_clean"]("1⟦%sx.txt⟧ y" % L) == "1 y"
    Gtk.main_quit()
GLib.timeout_add(800, probe)
w.show_all()
Gtk.main()
print("bien" if res.get("ok") else "mal")
RATON
)
        check "ventana: el ratón por encima de una tabla con enlaces no tira GTK, y cada número lleva su lista (1.60.16)" '[ "$(echo "$out" | tail -1)" = bien ]' || echo "$out" | tail -3
    fi
elif grep -q "^let LISTS_LINK_RX" "$SRC"; then
    check "ventana: el número es el enlace a su lista y la ruta no se ve (1.60.10)" 'grep -qF "let LISTS_NUM_RX = try! NSRegularExpression(" "$SRC" && grep -qF "numLinks.append((NSRange(location: plain.length, length: numRange.length)" "$SRC" && grep -qF "&& !listsMarkOpen(old), let storage = tv.textStorage {" "$SRC"'
fi
# (1.60.14) Un .zip no se saca entero: lo igual se reconoce por su tamaño y su huella (CRC32) sin descomprimirlo; un
# carácter cambiado (mismo tamaño) cuenta como modificado y se saca; lo igual no se vuelve a escribir
Z=$W/crc
mkdir -p "$Z/proy" "$Z/src"
printf "define('WP_DEBUG', false);\n" > "$Z/proy/wp-config.php"; printf "igual\n" > "$Z/proy/igual.txt"
printf "define('WP_DEBUG', fa1se);\n" > "$Z/src/wp-config.php"; printf "igual\n" > "$Z/src/igual.txt"
touch -d "2020-01-01" "$Z/proy/igual.txt"
(cd "$Z/src" && python3 -I -m zipfile -c "$Z/code.zip" wp-config.php igual.txt > /dev/null)
out=$(python3 -I -c "$CODE" "$Z/proy" "$Z/code.zip" fusionar "" "$W/tmp" 0 "" 2>&1)
check "zip: un carácter cambiado con el mismo tamaño, modificado; lo igual, por su huella y sin volver a escribirlo" '[ "$(cat "$Z/proy/wp-config.php")" = "define('"'"'WP_DEBUG'"'"', fa1se);" ] && grep -qE "│   Modificados: se sustituyen +1 │" <<< "$out" && ! grep -q "Iguales" <<< "$out" && [ "$(stat -c %Y "$Z/proy/igual.txt" 2> /dev/null || stat -f %m "$Z/proy/igual.txt")" -lt 1600000000 ]' || echo "$out"
check "zip: se compara por su índice, sin sacarlo entero a una carpeta temporal" 'grep -qF "and os.path.getsize(out) == m.file_size and file_crc(out) == m.CRC:" "$SRC" && ! grep -q "^def extract_zip" "$SRC"'
# (1.60.14) Separar git de una vez: lo mismo que preguntando ruta a ruta (check-ignore), también con un fichero del
# repositorio que casa con el .gitignore, una carpeta ignorada entera y una ruta que no está en la carpeta
if command -v git > /dev/null; then
    K=$W/gitonce
    mkdir -p "$K/node_modules/x" "$K/src"
    ( cd "$K" && git init -q && printf 'node_modules/\n*.log\n' > .gitignore && echo a > src/a.php && echo l > guardado.log \
        && git add -A && git add -f guardado.log && git -c user.email=t@t -c user.name=t commit -qm i ) > /dev/null 2>&1
    echo 1 > "$K/node_modules/x/a.js"; echo 2 > "$K/nuevo.log"; echo 3 > "$K/src/b.php"
    igual=$(python3 -I - "$SRC" "$K" << 'PY'
import os, re, subprocess, sys
s = open(sys.argv[1], encoding="utf-8").read()
code = s[s.index("PROJECT_CODE_PY='") + 17:]
import unicodedata
g = {"os": os, "subprocess": subprocess, "unicodedata": unicodedata, "target": sys.argv[2]}
g["git_before"], g["git_fold"] = None, False
for name in ("git_run", "git_key", "git_untracked", "git_snapshot", "git_ignored"):
    exec(re.search(r"(?ms)^def %s\(.*?\n(?=\S)" % name, code).group(0), g)
paths = ["src/a.php", "guardado.log", "node_modules/x/a.js", "nuevo.log", "src/b.php", "no-esta.log", "no-esta/a.php"]
g["git_snapshot"](["no-esta.log", "no-esta/a.php", "src/a.php"])
mine = g["git_ignored"](paths)
res = subprocess.run(["git", "-C", sys.argv[2], "check-ignore", "--stdin", "-z"], input="\0".join(paths).encode(), stdout=subprocess.PIPE)
ref = set(res.stdout.decode().split("\0")) - {""}
print("SI" if mine == ref else "NO %s %s" % (sorted(mine), sorted(ref)))
PY
)
    check "git de una vez: lo mismo que ruta a ruta (en el repositorio, carpetas ignoradas, rutas que no están) ($igual)" '[ "$igual" = SI ]'
    # (1.67.6) Contra el propio git status -uall después de copiar: con otro repositorio dentro (un vendor con su .git),
    # carpetas a medias ignoradas, tildes y el .gitignore de un subdirectorio. Nuevos y modificados, los mismos
    Y=$W/status
    mkdir -p "$Y/proy/vendor/lib" "$Y/proy/logs" "$Y/proy/sub" "$Y/listas"
    ( cd "$Y/proy" && git init -q && printf '*.log\ncache/*\n' > .gitignore && printf '*\n!.gitignore\n' > sub/.gitignore && echo a > "camión.php" \
        && git init -q vendor/lib && cd vendor/lib && echo 1 > l.php && git add -A && git -c user.email=t@t -c user.name=t commit -qm i \
        && cd ../.. && git add -A && git -c user.email=t@t -c user.name=t commit -qm i ) > /dev/null 2>&1
    echo 1 > "$Y/proy/logs/a.log"; echo 1 > "$Y/proy/sub/x"; echo 1 > "$Y/proy/suelto.php"
    mkdir -p "$Y/prod/vendor/lib" "$Y/prod/logs" "$Y/prod/sub" "$Y/prod/cache"
    for f in "camión.php" vendor/lib/l.php vendor/lib/n.php logs/a.log logs/n.php sub/x sub/y cache/c suelto.php "niño.php"; do echo 2 > "$Y/prod/$f"; done
    out=$(python3 -I -c "$CODE" "$Y/proy" "$Y/prod" fusionar "" "$W/tmp" 0 "$Y/listas/p" 2>&1)
    check "En git: los mismos ficheros que git status, también con otro repositorio dentro (1.67.6)" '[ "$(cat "$Y"/listas/p-nuevos-git.txt "$Y"/listas/p-modificados-git.txt | grep "\.php$" | sort)" = "$(git -C "$Y/proy" -c core.quotePath=false status --porcelain -uall --ignore-submodules=all | cut -c4- | sort)" ] && grep -qx vendor/lib/n.php "$Y/listas/p-nuevos-ignorados.txt" && grep -qx vendor/lib/l.php "$Y/listas/p-modificados-ignorados.txt" && grep -qx sub/x "$Y/listas/p-modificados-ignorados.txt"' || { echo "$out"; git -C "$Y/proy" status --short -uall; }
    H=$W/nombres
    mkdir -p "$H/proy/cache" "$H/prod/cache" "$H/listas"
    ( cd "$H/proy" && git init -q && printf 'cache/\n' > .gitignore && echo a > index.php && echo m > mio.php \
        && git add -A && git -c user.email=t@t -c user.name=t commit -qm i ) > /dev/null 2>&1
    echo v > "$H/proy/cache/viejo"; cp "$H/proy/.gitignore" "$H/prod/"
    echo a2 > "$H/prod/index.php"; echo n > "$H/prod/nuevo.php"; echo c > "$H/prod/cache/nuevo"
    out=$(LVM_TAREA=1 python3 -I -c "$CODE" "$H/proy" "$H/prod" fusionar "" "$W/tmp" 0 "$H/listas/proy-1" 2>&1)
    check "ventana: cada grupo, con el nombre de su lista como enlace" 'grep -qE "^Nuevos en git · 1 fichero   nuevos-git⟦[^⟧]*-nuevos-git.txt⟧$" <<< "$out" && grep -qE "^Solo en tu carpeta en git · .*   se_quedan-git⟦[^⟧]*⟧$" <<< "$out" && ! grep -q "Las listas enteras" <<< "$out"' || echo "$out"
    # (1.67.5) Un fichero nuevo en una carpeta que solo tenía ignorados, sin estar ella en el .gitignore, no es ignorado;
    # y los enlaces que vienen en el código no se quitan al sobrescribir, y sin ellos en el código, sí
    X=$W/enlaces
    mkdir -p "$X/proy/logs" "$X/proy/bin" "$X/prod/logs" "$X/prod/bin" "$X/sin"
    ( cd "$X/proy" && git init -q && echo "*.log" > .gitignore && echo a > index.php && ln -s ../index.php bin/enlace \
        && git add -A && git -c user.email=t@t -c user.name=t commit -qm i ) > /dev/null 2>&1
    echo l > "$X/proy/logs/a.log"; echo n > "$X/prod/logs/nuevo.php"; echo a > "$X/prod/index.php"; echo a > "$X/sin/index.php"
    ln -s ../index.php "$X/prod/bin/enlace"
    ( cd "$X/prod" && tar czf "$X/prod.tgz" . && python3 -I - "$X/prod.zip" << 'PY'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w") as z:
    z.write("index.php"); z.write("logs/nuevo.php")
    m = zipfile.ZipInfo("bin/enlace"); m.create_system = 3; m.external_attr = 0o120777 << 16
    z.writestr(m, "../index.php")
PY
    )
    for src in prod prod.tgz prod.zip sin; do
        rm -rf "${X:?}/w"; cp -R -P "$X/proy" "$X/w"
        out=$(python3 -I -c "$CODE" "$X/w" "$X/$src" sobrescribir "" "$W/tmp" 0 "" 2>&1)
        if [ $src = sin ]; then
            check "sobrescribir: lo guardado en git que no viene avisa de que un commit lo borraría de GitHub (1.67.5)" '[ ! -L "$X/w/bin/enlace" ] && grep -q "Ojo: si haces commit y push, se borrarán también de GitHub" <<< "$out"' || echo "$out"
        else
            check "sobrescribir: el enlace que viene en el código no se quita ($src, 1.67.5)" '[ -L "$X/w/bin/enlace" ]' || echo "$out"
            check "git: lo nuevo en una carpeta con solo ignorados no sale como ignorado ($src, 1.67.5)" 'grep -qE "│   Nuevos: se copian +1 +1 +0 │" <<< "$out"' || echo "$out"
        fi
    done
    # (1.60.20) Lo de git, con el .gitignore del proyecto de antes de copiar: el código de producción trae el suyo, sin
    # wp-content/cache/* (lo de enfriatec), y lo de la caché que solo está en tu carpeta salía «en git»
    E=$W/enfriatec
    mkdir -p "$E/proy/wp-content/cache/acorn/views" "$E/proy/wp-content/wp-rocket-config" "$E/prod/wp-content/cache/otra" "$E/listas"
    ( cd "$E/proy" && git init -q && printf 'wp-content/cache/*\nwp-content/wp-rocket-config/*\n' > .gitignore && echo a > index.php \
        && git add -A && git -c user.email=t@t -c user.name=t commit -qm i ) > /dev/null 2>&1
    echo v > "$E/proy/wp-content/cache/acorn/views/a.php"; echo r > "$E/proy/wp-content/wp-rocket-config/web.local.php"
    printf '*.log\n' > "$E/prod/.gitignore"; echo a > "$E/prod/index.php"; echo c > "$E/prod/wp-content/cache/otra/n.html"
    out=$(python3 -I -c "$CODE" "$E/proy" "$E/prod" fusionar "" "$W/tmp" 0 "$E/listas/proy-1" 2>&1)
    check "git: con el .gitignore del proyecto, aunque el código traiga otro (la caché que solo está en tu carpeta, fuera de git)" 'grep -qE "│   Se dejan como están \(fusionar\) +2 +0 +2" <<< "$out" && grep -qE "│   Nuevos: se copian +1 +0 +1 │" <<< "$out" && [ ! -e "$E/listas/proy-1-no-vienen-se-dejan-git.txt" ] && [ "$(cat "$E/proy/.gitignore")" = "*.log" ]' || echo "$out" | tail -25
    (cd "$E/prod" && python3 -I -m zipfile -c "$E/code.zip" .gitignore index.php wp-content > /dev/null)
    ( cd "$E/proy" && git checkout -q .gitignore )
    out=$(python3 -I -c "$CODE" "$E/proy" "$E/code.zip" fusionar "" "$W/tmp" 0 "" 2>&1)
    check "git: lo mismo desde un .zip" 'grep -qE "│   Se dejan como están \(fusionar\) +2 +0 +2" <<< "$out"' || echo "$out" | tail -25
fi
exit $fail
