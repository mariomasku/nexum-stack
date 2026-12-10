#!/bin/bash
# Rendimiento y defensa de la ventana de Linux (1.60.1): las ordenes de datos (gui-datos, gui-vuelta y gui-docker)
# leen una sola vez lo que no cambia en lo que tardan (gui_memo) y dicen lo mismo que antes; gui-docker, con un
# solo docker ps -a, un solo docker volume ls y la version en el docker info; gui-bandeja (la linea A de
# gui-datos) para el icono junto al reloj; el repaso de permisos de ~/.nexum, como mucho cada 10 minutos en
# las ordenes de datos; y en la ventana, Proyectos rehecho una vez, project_pairs con su indice, el menu ⋮
# de cada fila al abrirlo, el progreso de las tareas sin leer ficheros enteros, las animaciones quietas sin
# foco, la pagina de acceso al panel servida una vez, las contraseñas copiadas que se borran a los 60 s y
# solo direcciones http(s). Uso: rendimiento-1601.sh <lvm-instalador.sh>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
grep -q "LVM_SWIFT" "$SRC" && { echo "  ok    (solo Linux)"; exit 0; }
grep -q '^function gui_memo() {' "$SRC" || { echo "  ok    (sin gui_memo)"; exit 0; }
W=$(mktemp -d "$TMPBASE/w-rendimiento-1601.XXXX") || exit 1
trap 'rm -rf "$W"' EXIT
extract "$SRC" docker_conf docker_conf_memo docker_valid_slug docker_projects docker_state docker_web_state \
    gui_docker_state gui_docker_web_state || exit 1

# --- docker_conf con lo memorizado: lo mismo que el awk de siempre ---
DOCKER_DIR=$W/docker
mkdir -p "$DOCKER_DIR/uno" "$DOCKER_DIR/dos" "$DOCKER_DIR/Malo" "$DOCKER_DIR/sin-conf"
printf 'CARPETA=Mi Tienda\nPHP=8.4 8.2\nCARPETA=otra\nURL=a=b=c\nVACIO=\nSOLO\n=raro\nFIN=sin salto' > "$DOCKER_DIR/uno/proyecto.conf"
printf 'MODO=web\r\nBBDD=wp_x\n' > "$DOCKER_DIR/dos/proyecto.conf"
printf 'X=1\n' > "$DOCKER_DIR/Malo/proyecto.conf"
keys="CARPETA PHP URL VACIO SOLO FIN MODO BBDD NADA X"
expect=""
for p in uno dos Malo sin-conf; do
    for k in $keys; do expect+="$p|$k|$(docker_conf "$p" "$k"; echo "rc=$?")"$'\n'; done
done
projects_before=$(docker_projects)
declare -A GUI_MEMO_DCONF=()
GUI_MEMO_DPROJ=$(docker_projects)
for p in $GUI_MEMO_DPROJ; do docker_conf_memo "$p"; done
GUI_MEMO_DOCKER=1
got=""
for p in uno dos Malo sin-conf; do
    for k in $keys; do got+="$p|$k|$(docker_conf "$p" "$k"; echo "rc=$?")"$'\n'; done
done
check "docker_conf memorizado: lo mismo que el awk (claves repetidas, con =, sin =, vacias, CRLF, sin salto final)" \
    '[ "$got" == "$expect" ]'
check "docker_projects memorizado: los mismos (y sin basename)" '[ "$(docker_projects)" == "$projects_before" ] && [ "$projects_before" == "$(printf "dos\nuno")" ] && ! awk "/^function docker_projects\\(\\)/,/^}/" "$SRC" | grep -q basename'
GUI_MEMO_DOCKER=0

# --- Estado de los proyectos y del Apache de Docker: el de un solo docker ps -a, igual que docker_state ---
# (un docker falso que filtra por la etiqueta de compose y por el nombre, como el de verdad)
cat > "$W/docker-falso" << 'EOF'
#!/bin/bash
f=$(dirname "$0")/ps.txt
[ -f "$(dirname "$0")/falla" ] && exit 1
case "$*" in
    *"label=com.docker.compose.project="*)
        a="$*"; l=${a#*label=com.docker.compose.project=}; l=${l%% *}
        awk -F'|' -v l="$l" '{ lab = $6; for (i = 7; i < NF; i++) lab = lab "|" $i } lab == l { print $3 }' "$f" ;;
    *"name=^nexum-web\$"*) awk -F'|' '$1 == "nexum-web" { print $3 }' "$f" ;;
    *) cat "$f" ;;
esac
EOF
chmod +x "$W/docker-falso"
dk() { shift 0; "$W/docker-falso" "$@"; }
cmp_states() {
    local ps p a b ok=0 total up web_state="" web_seen=0 rest state label line ps_ok=0
    local -A up=() total=()
    ps=$(dk ps -a --format all) && ps_ok=1
    while IFS= read -r line; do
        rest=${line#*|*|}; state=${rest%%|*}
        [ -n "$line" ] && [ -n "$state" ] && [ "$rest" != "$line" ] || continue
        [ "${line%%|*}" == nexum-web ] && [ $web_seen -eq 0 ] && web_state=$state web_seen=1
        rest=${line#*|*|*|*|*|}
        [ "$rest" != "$line" ] && [ "${rest%|*}" != "$rest" ] || continue
        label=${rest%|*}
        [ -n "$label" ] || continue
        total[$label]=$(( ${total[$label]:-0} + 1 ))
        [ "$state" == running ] && up[$label]=$(( ${up[$label]:-0} + 1 ))
    done <<< "$ps"
    for p in uno dos tres nuevo; do
        a=$(docker_state "$p") b=$(gui_docker_state "$p")
        [ "$a" == "$b" ] || { echo "  ($p: docker_state $a, del ps -a $b)"; ok=1; }
    done
    a=$(docker_web_state) b=$(gui_docker_web_state)
    [ "$a" == "$b" ] || { echo "  (Apache de Docker: $a / $b)"; ok=1; }
    return $ok
}
# (que el bucle de cmp_states sea el de gui_docker)
check "gui_docker: el estado de cada proyecto sale de su docker ps -a (el bucle de esta prueba es el suyo)" \
    'awk "/^function gui_docker\\(\\)/,/^}/" "$SRC" | grep -qF "rest=\${line#*|*|*|*|*|}" && awk "/^function gui_docker\\(\\)/,/^}/" "$SRC" | grep -qF "[ \"\${line%%|*}\" == nexum-web ] && [ \$web_seen -eq 0 ] && web_state=\$state web_seen=1"'
printf '%s\n' "nexum-uno-php-1|php|running|Up|9000/tcp|nexum-uno|a1" "nexum-uno-db-1|mariadb|running|Up||nexum-uno|a2" \
    "nexum-dos-php-1|php|running|Up||nexum-dos|b1" "nexum-dos-db-1|mariadb|exited|Exited (0)||nexum-dos|b2" \
    "nexum-tres-php-1|php|exited|Exited (0)||nexum-tres|c1" "suelto|postgres:17|running|Up|||d1" \
    "nexum-web|httpd|running|Up|80/tcp|nexum-web|e1" "raro|x|running|Up||nexum-uno|x|f1" > "$W/ps.txt"
check "estados: marcha, parcial, parado, nuevo y el Apache en marcha, como docker_state y docker_web_state" 'cmp_states'
printf '%s\n' "nexum-web|httpd|exited|Exited (0)||nexum-web|e1" "nexum-uno-php-1|php|created|Created||nexum-uno|a1" > "$W/ps.txt"
check "estados: Apache parado y un contenedor solo creado (parado)" 'cmp_states'
: > "$W/ps.txt"
check "estados: sin ningun contenedor (nuevo)" 'cmp_states'
touch "$W/falla"
check "estados: Docker no responde (? en los proyectos y nuevo en el Apache, como antes)" 'cmp_states'
rm -f "$W/falla"

# --- gui-docker: cuatro llamadas a docker y no nueve ---
check "gui-docker: la version en el mismo docker info, sin docker version (salvo un docker que no la de)" \
    'awk "/^function gui_docker\\(\\)/,/^}/" "$SRC" | grep -qF "{{json .SecurityOptions}}|{{.ServerVersion}}"'
check "gui-docker: un solo docker ps -a y un solo docker volume ls (docker_lost los recibe)" \
    '[ "$(awk "/^function gui_docker\\(\\)/,/^}/" "$SRC" | grep -c "dk ps -a")" == 1 ] && [ "$(awk "/^function gui_docker\\(\\)/,/^}/" "$SRC" | grep -c "dk volume ls")" == 1 ] && awk "/^function gui_docker\\(\\)/,/^}/" "$SRC" | grep -q "docker_lost \"\${names%" && grep -q "^    if \[ \$# -ge 1 \]; then$" <<< "$(awk "/^function docker_lost\\(\\)/,/^}/" "$SRC")"'
check "gui-docker: el ps -a, despues de los arreglos (pueden arrancar algun contenedor)" \
    'awk "/^function gui_docker\\(\\)/,/^}/" "$SRC" | awk "/docker_fix_restart > \\/dev\\/null/ { f = 1 } f && /dk ps -a/ { ok = 1 } END { exit !ok }"'

# --- gui_memo: una vez por orden ---
check "gui-datos y gui-vuelta: gui_memo antes de leer nada (en gui-vuelta, antes del bucle: los subshells lo heredan)" \
    'awk "/^function gui_round\\(\\)/,/^}/" "$SRC" | awk "/gui_memo lampp procesos/ { m = NR } /for part in/ { f = NR } END { exit !(m && f && m < f) }" && awk "/^function gui_data\\(\\)/,/^}/" "$SRC" | grep -q "^    gui_memo lampp procesos$"'
check "gui_memo: un solo readlink para los var/mysql de todas las versiones" \
    'awk "/^function gui_memo\\(\\)/,/^}/" "$SRC" | grep -qF "readlink -f -- \"\${paths[@]}\""'
check "con GUI_MEMO=0 (las demas ordenes), todo se mira cada vez" \
    'grep -q "^GUI_MEMO=0 " "$SRC" && awk "/^function lampp_running\\(\\)/,/^}/" "$SRC" | grep -q "pgrep -f" && awk "/^function lampp_dirs\\(\\)/,/^}/" "$SRC" | grep -q "find /opt -maxdepth 1"'
extract "$SRC" data_owner || exit 1
check "data_owner: sin sed (con [[ =~ ]]), lo mismo" \
    '! awk "/^function data_owner\\(\\)/,/^}/" "$SRC" | grep -q "sed " && [ -z "$(data_owner "$W/no-existe")" ] && [ -z "$(data_owner "$W")" ]'
check "remove_blocker: las versiones que usan las BBDD, leidas una vez" \
    '[ "$(awk "/^function remove_blocker\\(\\)/,/^}/" "$SRC" | grep -c "data_users \"\$version\"")" == 1 ]'

# --- gui-bandeja ---
check "gui-bandeja: en el despacho, y da la misma linea A que gui-datos (gui_active_line)" \
    'grep -q "^    gui-bandeja) gui_tray ;;$" "$SRC" && awk "/^function gui_tray\\(\\)/,/^}/" "$SRC" | grep -q "^    gui_active_line$" && awk "/^function gui_data\\(\\)/,/^}/" "$SRC" | grep -q "^    gui_active_line$"'
out=$(LVM_PRUEBA=1 bash "$SRC" --simular gui-bandeja 2> /dev/null)
check "gui-bandeja: la linea A|activa|en marcha|sin registrar|x86_64|acceso y, detras, solo los dominios (gui-hosts, 1.66.1)" '[[ "$(head -1 <<< "$out")" =~ ^A\|[^|]*\|[01]\|[01]\|[01]\|[01]$ ]] && ! tail -n +2 <<< "$out" | grep -qv "^[FL]|" && awk "/^function gui_tray\\(\\)/,/^}/" "$SRC" | grep -q "^    gui_hosts$"'
check "ventana: escondida, cada minuto gui-bandeja y no gui-datos; gui-datos entero solo si ha cambiado" \
    'grep -A1 "if self.tray_ticks == 0:" "$SRC" | grep -q "run_quick(\[\"gui-bandeja\"\], self.on_tray_data)" && grep -A14 "def on_tray_data(self, rc, out):" "$SRC" | grep -q "run_quick(\[\"gui-datos\"\], self.on_data)"'

# --- Permisos de ~/.nexum: en las ordenes de datos, como mucho cada 10 minutos ---
check "permisos: las ordenes gui-* se saltan el repaso si se hizo hace menos de 10 minutos (cache/permisos)" \
    'grep -q "^perms_stamp=\$LOG_DIR/cache/permisos perms_due=1$" "$SRC" && grep -q "\[ \$((perms_now - perms_last)) -lt 600 \]" "$SRC" && grep -q "^if \[ \$perms_due -eq 1 \]; then$" "$SRC"'
check "curl -q en lo del correo (la descarga de Mailpit, su readyz y vaciar la bandeja)" \
    'grep -qF "if ! curl -q -fsSL \"\${tls[@]}\" --retry 2 --max-time 600" "$SRC" && grep -qF "curl -q -s --noproxy" "$SRC" && grep -qF "run curl -q -fs --noproxy" "$SRC"'

# --- Ventana ---
PY=$W/ventana.py
awk '/^def count_lines\(file\):/ { p = 1 } p { print } p && /^    return nl/ { exit }' "$SRC" > "$PY"
check "progreso: count_lines cuenta como sum(1 for _ in fh), solo lo nuevo, y vuelve a empezar si encoge" 'python3 -I - "$PY" "$W/l.txt" << "EOF"
import os, sys
_LINES_SEEN = {}
exec(open(sys.argv[1]).read())
f = sys.argv[2]
def real():
    with open(f, "rb") as fh:
        return sum(1 for _ in fh)
ok = True
for content in (b"", b"a", b"a\n", b"a\nb", b"a\nb\n", b"a\nb\nc" + b"x" * 3000000, b"z\n", b"z\nyy\n\n"):
    open(f, "wb").write(content)
    ok &= count_lines(f) == real()
open(f, "wb").write(b"1\n2\n")
count_lines(f)
open(f, "ab").write(b"3\n4")
ok &= count_lines(f) == real() == 4
open(f, "ab").write(b"\n5\n")
ok &= count_lines(f) == real() == 5
sys.exit(0 if ok else 1)
EOF'
check "progreso: el modo percent lee solo los ultimos 8000 bytes" 'grep -q "fh.seek(max(0, os.fstat(fh.fileno()).st_size - 8000))" "$SRC"'
check "Proyectos: update_project_search no la rehace aparte; lo que llega seguido, una sola vez (80 ms)" \
    'grep -A5 "    def update_project_search(self):" "$SRC" | grep -q "self.nv_projects_refresh()" && grep -q "GLib.timeout_add(80, build)" "$SRC"'
check "project_pairs: con su indice, guardado por datos y proyectos (comparados con is)" \
    'grep -q "cache\[0\] is self.data and cache\[1\] is self.projects" "$SRC" && grep -q "linked, free = self.project_pairs_index()" "$SRC"'
check "menu ⋮ de cada fila: se llena al abrirlo (toggled)" 'grep -q "m.connect(\"toggled\", first_open)" "$SRC" && grep -A2 "    def nv_row_menu(self, x):" "$SRC" | grep -q "\"\"\"" && grep -A10 "    def nv_row_menu(self, x):" "$SRC" | grep -q "        def items():"'
check "versiones: de lo de antes solo los avisos (nv_warn_only); las fechas de php.net, solo la lista" \
    'grep -q "if getattr(self, \"nv_warn_only\", False):" "$SRC" && grep -A12 "    def on_php_dates(self, rc, out):" "$SRC" | grep -q "self.nv_build_versions()"'
check "sin foco: los chevrones parados y nv-quieta (animation: none)" \
    'grep -q "window.nv-quieta .nv-latido, window.nv-quieta .nv-tarea-flecha { animation: none; }" "$SRC" && grep -q "chev.set_paused(quiet)" "$SRC" && grep -q "self.remove_tick_callback(self.tick)" "$SRC"'
check "registro de las tareas: guardado mas espaciado si es muy largo; enlaces desde el primer cambio" \
    'grep -q "every = min(TASK_LOG_LIVE \* (1 + chars // 500000), 30)" "$SRC" && grep -q "buf.connect(\"insert-text\", lambda _b, it, \*_: mark(it.get_offset()))" "$SRC"'
check "copias de seguridad: medidas en un hilo, sin copies_size() en build_tools" \
    '! awk "/    def build_tools\\(self\\):/,/self.build_error_logs/" "$SRC" | grep -q "= copies_size()" && grep -q "res = copies_size()" "$SRC"'
check "acceso al panel: la pagina, una sola vez y como mucho 20 s" \
    'grep -q "def serve_once(page, seconds=20):" "$SRC" && grep -q "while time.time() < end and not served.is_set():" "$SRC" && grep -q "end = time.time() + min(seconds, 20)" "$SRC"'
check "contraseñas copiadas (root de la BBDD de Docker y la del tunel): se borran a los 60 s si siguen" \
    'grep -q "^def copy_secret(text, seconds=60):" "$SRC" && grep -q "        copy_secret(pw)$" "$SRC" && grep -q "copy_secret(text)$" "$SRC" && ! grep -q "set_text(pw, -1)" "$SRC"'
check "solo direcciones http(s): Node y el tunel" \
    'grep -q "web_url_ok(p\[\"url\"\]) and self.open_uri(p\[\"url\"\])" "$SRC" && grep -q "web_url_ok(st\[\"url\"\]) and self.open_uri(st\[\"url\"\])" "$SRC"'
check "la direccion de Mailpit, entera o la de siempre" 'grep -qF "re.fullmatch(r\"http://127\\.0\\.0\\.1:\\d{1,5}/\", f[6])" "$SRC"'
if grep -q "^MAIL_VIEW_KEEP = " "$SRC"; then
    check "ventana: el visor del correo, solo mientras se ve (se crea al verse y se suelta 5 minutos después) (1.60.2)" 'grep -q "^MAIL_VIEW_KEEP = 300$" "$SRC" && grep -qF "box.connect(\"map\", self.nv_mail_attach)" "$SRC" && grep -qF "box.connect(\"unmap\", self.nv_mail_release_later)" "$SRC" && grep -qF "self.mail_web, self.mail_web_url, self.mail_web_ctx = None, None, None" "$SRC"'
fi
exit $fail
