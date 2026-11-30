#!/bin/bash
# Tunel de Cloudflare (Linux 1.56.0, Mac 1.40.0): con un cloudflared falso (sin Internet) y una web falsa de este
# equipo, el proxy pide la contraseña, bloquea el admin y lo de LAMPP, cambia el dominio local por el
# del tunel y se cierra del todo. Y solo comparte webs de este equipo. Uso: tunel.sh <lvm-instalador.sh>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
W=$(mktemp -d "$TMPBASE/w-tunel.XXXX") || exit 1
UP=""
trap '[ -n "$UP" ] && kill $UP 2> /dev/null; [ -n "$(tunnel_pid 2> /dev/null)" ] && tunnel_close > /dev/null; rm -rf "$W"' EXIT
grep -q '^function tunnel_open() {' "$SRC" || { echo "  ok    (sin tunel de Cloudflare)"; exit 0; }
extract "$SRC" tunnel_installed tunnel_installed_version tunnel_install tunnel_new_pass \
    tunnel_pid tunnel_close tunnel_open tunnel_status tunnel_domains || exit 1
eval "$(sed -n "/^TUNNEL_PY=\$(cat <<'PYEOF'/,/^PYEOF/p" "$SRC"; echo ')')"
[ -n "$TUNNEL_PY" ] || { echo "no esta TUNNEL_PY"; exit 1; }

LOG_DIR=$W/log DRY=0 HTDOCS_DIR=$W/htdocs TEST_DIR=$W
TUNNEL_VERSION=$(grep -oP '^TUNNEL_VERSION="\K[^"]+' "$SRC")
TUNNEL_DIR=$LOG_DIR/tunel TUNNEL_BIN=$LOG_DIR/tunel/cloudflared
TUNNEL_STATE=$LOG_DIR/tunel/estado TUNNEL_LOG=$LOG_DIR/tunel/registro
ICON_PNG_B64=$(printf 'png' | base64)
mkdir -p "$LOG_DIR" "$HTDOCS_DIR/tienda/admin123abc" "$HTDOCS_DIR/tienda/img"
touch "$HTDOCS_DIR/tienda/admin123abc/index.php" "$HTDOCS_DIR/tienda/admin123abc/ajax-tab.php"
valid_domain() { [[ "$1" =~ ^[a-z0-9.-]+$ ]]; }
is_prestashop() { [ "$1" == tienda ]; }
ps_domain() { echo localhost; }
# (los vhosts y el dominio de la base de un WordPress, de mentira; *.localhost lleva a 127.0.0.1 sin /etc/hosts)
project_link() { return 1; }
vhosts_info() { cat "$W/vhosts" 2> /dev/null; }
gui_wp_prod() { [ "$1" == blog ] && echo "G|" && echo "D|Blog.localhost"; }

# (el Mac: realpath_f y cloudflared en un .tgz)
grep -q "function realpath_f() {" "$SRC" && realpath_f() { readlink -f "$1"; }
# Instalar: solo si coincide su sha256
printf '#!/bin/bash\necho falso\n' > "$W/bueno"
if grep -q "cloudflared-darwin-" "$SRC"; then
    mkdir -p "$W/tgz" && cp "$W/bueno" "$W/tgz/cloudflared" && tar -czf "$W/bueno.tgz" -C "$W/tgz" cloudflared && mv "$W/bueno.tgz" "$W/bueno"
fi
LVM_CLOUDFLARED_URL=file://$W/bueno LVM_CLOUDFLARED_SHA=0000
out=$(tunnel_install 2>&1); rc=$?
check "instalar: con otra sha256, no se instala" '[ $rc -ne 0 ] && grep -q "no coincide" <<< "$out" && ! tunnel_installed'
LVM_CLOUDFLARED_SHA=$(sha256sum "$W/bueno" | cut -d" " -f1)
out=$(tunnel_install 2>&1); rc=$?
check "instalar: con su sha256, queda en su carpeta y con su version" '[ $rc -eq 0 ] && tunnel_installed && [ "$(tunnel_installed_version)" == "$TUNNEL_VERSION" ]'
check "instalar: la carpeta del tunel, solo tuya" '[ "$(stat -c %a "$TUNNEL_DIR")" == 700 ]'

# Lo de cada tunel: sus horas, el admin y su contraseña (sin configuracion comun)
k1=$(tunnel_new_pass); k2=$(tunnel_new_pass)
check "contraseña al azar, facil de dictar y nueva cada vez" '[[ "$k1" =~ ^[a-z2-9]{4}-[a-z2-9]{4}-[a-z2-9]{4}$ ]] && [ "$k1" != "$k2" ]'
out=$(tunnel_open http://localhost/ --horas 0 2>&1); rc=$?
check "abrir: las horas, de 1 a 12" '[ $rc -ne 0 ] && grep -q "de 1 a 12" <<< "$out"'
out=$(tunnel_open http://localhost/ --admin abierto 2>&1); rc=$?
check "abrir: el admin, bloquear o permitir" '[ $rc -ne 0 ] && grep -q "bloquear o permitir" <<< "$out"'

# Solo webs de este equipo
out=$(tunnel_open https://example.com/ 2>&1); rc=$?
check "abrir: una web de fuera no se comparte" '[ $rc -ne 0 ] && grep -q "no es una web de este equipo" <<< "$out"'
out=$(tunnel_open http://localhost/ /etc 2>&1); rc=$?
check "abrir: una carpeta fuera de htdocs no vale" '[ $rc -ne 0 ] && grep -q "no es la carpeta de un proyecto" <<< "$out"'

# La web falsa (en localhost): enlaces a si misma, una cookie con Domain, una redireccion, y lo que le llega
cat > "$W/web.py" << 'EOF'
import base64, http.server, json, sys
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def reply(self):
        n = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(n).decode() if n else ""
        port = self.server.server_address[1]
        if self.path == "/ir-real":
            self.send_response(301); self.send_header("Location", "http://blog.localhost:%d/real" % port)
            self.send_header("Content-Length", "0"); self.end_headers(); return
        if self.path == "/ir":
            self.send_response(302); self.send_header("Location", "http://localhost:%d/destino" % port)
            self.send_header("Content-Length", "0"); self.end_headers(); return
        seen = json.dumps({"path": self.path, "host": self.headers["Host"], "cookie": self.headers.get("Cookie", ""),
                           "origin": self.headers.get("Origin", ""), "body": body, "cf": self.headers.get("Cf-Connecting-IP", "")})
        page = ('<a href="http://localhost:%d/pagina">x</a> <a href="//localhost:%d/b">y</a> "http:\\/\\/localhost:%d\\/c" '
                'http%%3A%%2F%%2Flocalhost%%3A%d%%2Fd http://localhost.otro/e <img src="https://blog.localhost/f.jpg"> '
                'https://fuera.invalid/g <pre>%s</pre>' % (port, port, port, port,
                base64.b64encode(seen.encode()).decode())).encode()
        self.send_response(200); self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Set-Cookie", "sesion=1; Domain=localhost; Path=/")
        self.send_header("Content-Length", str(len(page))); self.end_headers(); self.wfile.write(page)
    do_GET = do_POST = reply
s = http.server.HTTPServer(("127.0.0.1", 0), H)
print(s.server_address[1], flush=True)
s.serve_forever()
EOF
exec 3< <(python3 -I "$W/web.py")
UP=$!
read -r -t 10 WP <&3
# cloudflared falso: dice su direccion como el de verdad, apunta a donde manda y espera
cat > "$TUNNEL_BIN" << EOF
#!/bin/bash
echo "\$@" > "$W/args"
echo "INF |  https://prueba-uno-dos.trycloudflare.com                                     |"
exec sleep 600
EOF
chmod 755 "$TUNNEL_BIN"
out=$(NEXUM_TUNEL_CLAVE=puesta-a-mano tunnel_open "http://localhost:$WP/" tienda --horas 3 2>&1); rc=$?
k2=$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))[\"password\"])" "$TUNNEL_STATE")
check "abrir: la contraseña, siempre nueva al azar (ninguna puesta a mano)" '[[ "$k2" =~ ^[a-z2-9]{4}-[a-z2-9]{4}-[a-z2-9]{4}$ ]] && [ "$k2" != "$k1" ]'
check "abrir: dice la direccion del tunel y su contraseña" '[ $rc -eq 0 ] && grep -q "^URL|https://prueba-uno-dos.trycloudflare.com$" <<< "$out" && grep -q "Contraseña para entrar: $k2" <<< "$out"'
check "abrir: la contraseña no va en la linea de ordenes ni queda el fichero de datos" '! ps -p "$(tunnel_pid)" -o command= | grep -q -- "$k2" && [ -z "$(ls "$TUNNEL_DIR"/abrir.* 2> /dev/null)" ]'
check "abrir: cloudflared sin la configuracion de ~/.cloudflared y sin actualizarse solo" 'grep -q -- "--no-autoupdate --config /dev/null --url http://127.0.0.1:" "$W/args"'
check "estado: lo de ese tunel (su contraseña, sus horas y el admin), solo tuyo" 'python3 -c "import json,sys; d=json.load(open(sys.argv[1])); sys.exit(not (d[\"password\"] == sys.argv[2] and d[\"hours\"] == 3 and d[\"admin\"] == \"bloquear\"))" "$TUNNEL_STATE" "$k2" && [ "$(stat -c %a "$TUNNEL_STATE")" == 600 ]'
check "estado: se cierra a sus horas" 'e=$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))[\"expires\"])" "$TUNNEL_STATE"); d=$((e - $(date +%s))); [ $d -gt 10700 ] && [ $d -le 10800 ]'
check "estado: el tunel abierto, con su hora de cierre" 'tunnel_status | grep -qE "^T\|https://prueba-uno-dos.trycloudflare.com\|http://localhost:$WP\|$HTDOCS_DIR/tienda\|[0-9]{10}$"'
PX=$(grep -oP "127.0.0.1:\K[0-9]+" "$W/args")
B=http://127.0.0.1:$PX
c() { curl -s --max-time 10 -H "Cf-Connecting-IP: 203.0.113.$IPN" "$@"; }
IPN=1
check "sin contraseña: la pagina para escribirla (y nada de la web)" 'o=$(c -w "%{http_code}" $B/); [[ "$o" == *401 ]] && grep -q "Escribe la contraseña" <<< "$o" && ! grep -q pagina <<< "$o"'
check "contraseña equivocada: no entra" 'o=$(c -w "%{http_code}" -d "clave=mala&volver=/" $B/__nexum-tunel/entrar); [[ "$o" == *401 ]] && grep -q "Esa no es" <<< "$o"'
for n in 1 2 3 4 5 6 7; do c -o /dev/null -d "clave=mala" $B/__nexum-tunel/entrar; done
check "muchos intentos equivocados: espera, aunque luego acierte" '[ "$(c -o /dev/null -w "%{http_code}" -d "clave=$k2" $B/__nexum-tunel/entrar)" == 429 ]'
IPN=2
h=$(c -D - -o /dev/null -d "clave=$k2&volver=/hola" $B/__nexum-tunel/entrar)
check "contraseña buena: cookie segura y vuelve a donde iba" 'grep -q "^HTTP/1.0 303" <<< "$h" && grep -qi "^Location: /hola" <<< "$h" && grep -qi "Set-Cookie: nexum_tunel=[0-9a-f]*; Path=/; Secure; HttpOnly; SameSite=Lax" <<< "$h"'
CK=$(grep -oPi "Set-Cookie: \Knexum_tunel=[0-9a-f]+" <<< "$h")
check "volver a otra web tras entrar: no" '[ "$(c -o /dev/null -D - -d "clave=$k2&volver=//otra.web/" $B/__nexum-tunel/entrar | grep -i "^Location" | tr -d "\r")" == "Location: /" ]'
o=$(c -D "$W/h" -H "Cookie: nexum_tunel=${CK#*=}; otra=2" -H "Origin: https://prueba-uno-dos.trycloudflare.com" $B/pagina)
seen() { grep -oP "<pre>\K[^<]+" <<< "$1" | base64 -d; }
check "dentro: la web, con su dominio y sin la cookie del tunel ni datos de Cloudflare" 'seen "$o" | grep -q "\"host\": \"localhost:$WP\"" && seen "$o" | grep -q "\"cookie\": \"otra=2\"" && seen "$o" | grep -q "\"cf\": \"\""'
check "dentro: Origin del tunel llega como el de la web" 'seen "$o" | grep -q "\"origin\": \"http://localhost:$WP\""'
check "dentro: los enlaces llevan al tunel (normales, sin esquema, escapados y codificados)" 'grep -q "href=\"https://prueba-uno-dos.trycloudflare.com/pagina\"" <<< "$o" && grep -q "href=\"https://prueba-uno-dos.trycloudflare.com/b\"" <<< "$o" && grep -qF "https:\/\/prueba-uno-dos.trycloudflare.com\/c" <<< "$o" && grep -q "https%3A%2F%2Fprueba-uno-dos.trycloudflare.com%2Fd" <<< "$o"'
check "dentro: otro dominio que empieza igual no se toca" 'grep -q "http://localhost.otro/e" <<< "$o"'
check "dentro: la cookie de la web, sin Domain" 'grep -qi "^Set-Cookie: sesion=1; Path=/" "$W/h" && ! grep -qi "domain=" "$W/h"'
check "dentro: sin indexar" 'grep -qi "^X-Robots-Tag: noindex" "$W/h"'
o=$(c -H "Cookie: $CK" -d "url=https://prueba-uno-dos.trycloudflare.com/x" $B/formulario)
check "formulario: la direccion del tunel llega como la de la web" 'seen "$o" | grep -q "\"body\": \"url=http://localhost:$WP/x\""'
check "redireccion: lleva al tunel" '[ "$(c -o /dev/null -D - -H "Cookie: $CK" $B/ir | grep -i "^Location" | tr -d "\r")" == "Location: https://prueba-uno-dos.trycloudflare.com/destino" ]'
code() { c -o /dev/null -w "%{http_code}" -H "Cookie: $CK" "$B$1"; }
check "bloqueado: el admin de WordPress, su acceso y xmlrpc" '[ "$(code /wp-admin/)" == 403 ] && [ "$(code /WP-ADMIN/options.php)" == 403 ] && [ "$(code /wp-login.php)" == 403 ] && [ "$(code /xmlrpc.php)" == 403 ]'
check "bloqueado: el admin de la tienda (su carpeta)" '[ "$(code /admin123abc/index.php)" == 403 ] && [ "$(code /Admin123ABC)" == 403 ]'
check "bloqueado: phpMyAdmin y lo de LAMPP, ocultos y rutas con .." '[ "$(code /phpmyadmin/)" == 403 ] && [ "$(code /server-status)" == 403 ] && [ "$(code /.env)" == 403 ] && [ "$(code /.git/config)" == 403 ] && [ "$(code /x/%2e%2e/phpmyadmin/)" == 403 ] && [ "$(code /%70hpmyadmin/)" == 403 ]'
check "no bloqueado: admin-ajax de WordPress y .well-known" '[ "$(code /wp-admin/admin-ajax.php)" == 200 ] && [ "$(code /.well-known/x)" == 200 ]'
# (1.60.1) Con la direccion entera en la peticion (GET http://x/wp-admin/), la lista de bloqueados no
# miraria la ruta: 400
check "peticion con la direccion entera (o *): 400, no pasa a la web" '[ "$(c -o /dev/null -w "%{http_code}" -H "Cookie: $CK" --request-target "http://localhost/wp-admin/" "$B/")" == 400 ] && [ "$(c -o /dev/null -w "%{http_code}" -X OPTIONS --request-target "*" -H "Cookie: $CK" "$B/")" == 400 ]'
check "cookie inventada: no entra" '[ "$(c -o /dev/null -w "%{http_code}" -H "Cookie: nexum_tunel=0000" $B/)" == 401 ]'

# Cerrar: el tunel, cloudflared y el proxy
P1=$(tunnel_pid)
out=$(tunnel_close); sleep 0.5
check "cerrar: se para todo y se olvida" '! kill -0 $P1 2> /dev/null && [ ! -e "$TUNNEL_STATE" ] && ! pgrep -f "$W/log/tunel/cloudflared" > /dev/null && ! tunnel_status | grep -q "^T|"'
check "cerrado: el proxy ya no contesta" '! curl -s --max-time 3 $B/ > /dev/null'
# Con el admin permitido
tunnel_open "http://localhost:$WP/" tienda --admin permitir > /dev/null 2>&1
k3=$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))[\"password\"])" "$TUNNEL_STATE")
check "sin contraseña: una nueva al azar, distinta de la del tunel de antes" '[[ "$k3" =~ ^[a-z2-9]{4}-[a-z2-9]{4}-[a-z2-9]{4}$ ]] && [ "$k3" != "$k2" ]'
PX=$(grep -oP "127.0.0.1:\K[0-9]+" "$W/args") B=http://127.0.0.1:$PX IPN=3
check "la contraseña del tunel de antes ya no vale" '[ "$(c -o /dev/null -w "%{http_code}" -d "clave=$k2" $B/__nexum-tunel/entrar)" == 401 ]'
IPN=4
h=$(c -D - -o /dev/null -d "clave=$k3" $B/__nexum-tunel/entrar); CK=$(grep -oPi "Set-Cookie: \Knexum_tunel=[0-9a-f]+" <<< "$h")
check "admin permitido: wp-admin pasa, phpMyAdmin sigue bloqueado" '[ "$(code /wp-admin/)" == 200 ] && [ "$(code /phpmyadmin/)" == 403 ]'
# Un WordPress con su dominio real falseado: quien lo recibe ve lo mismo que tu, no la web real
mkdir -p "$HTDOCS_DIR/blog" && touch "$HTDOCS_DIR/blog/wp-config.php"
printf '443|blog|www.blog.localhost|blog.localhost fuera.invalid||\n80|otro|otro.localhost|||\n' > "$W/vhosts"
check "dominios: el compartido y los falseados del proyecto (su base y sus vhosts), sin repetir" '[ "$(tunnel_domains localhost "$HTDOCS_DIR/blog" | tr "\n" " ")" == "localhost blog.localhost www.blog.localhost " ]'
check "dominios: uno que no lleva a este equipo, ni los de otro proyecto, no" '! tunnel_domains localhost "$HTDOCS_DIR/blog" | grep -qx "fuera.invalid\|otro.localhost"'
check "dominios: sin carpeta, solo el compartido" '[ "$(tunnel_domains localhost "")" == localhost ]'
out=$(tunnel_open "http://localhost:$WP/" blog 2>&1)
check "abrir: dice que dominios falseados ve tambien quien lo abra" 'grep -q "Quien lo abra vera tambien por el tunel (no la web real): blog.localhost www.blog.localhost" <<< "$out"'
PX=$(grep -oP "127.0.0.1:\K[0-9]+" "$W/args") B=http://127.0.0.1:$PX IPN=5
k4=$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))[\"password\"])" "$TUNNEL_STATE")
h=$(c -D - -o /dev/null -d "clave=$k4" $B/__nexum-tunel/entrar); CK=$(grep -oPi "Set-Cookie: \Knexum_tunel=[0-9a-f]+" <<< "$h")
o=$(c -D "$W/h" -H "Cookie: $CK" $B/ir-real)
check "falseado: la redireccion al dominio real se sigue aqui (en tu equipo), no en el de quien lo abre" 'grep -q "^HTTP/1.0 200" "$W/h" && seen "$o" | grep -q "\"host\": \"blog.localhost:$WP\"" && seen "$o" | grep -q "\"path\": \"/real\""'
check "falseado: sus enlaces e imagenes llevan al tunel; un dominio de fuera, no" 'grep -qF "<img src=\"https://prueba-uno-dos.trycloudflare.com/f.jpg\">" <<< "$o" && grep -qF "https://fuera.invalid/g" <<< "$o"'
rm -f "$W/vhosts"
# Abrir otro cierra el de antes
P1=$(tunnel_pid)
tunnel_open "http://localhost:$WP/" > /dev/null 2>&1
check "abrir otro: el de antes se cierra (uno cada vez)" '! kill -0 $P1 2> /dev/null && [ -n "$(tunnel_pid)" ] && [ "$(tunnel_pid)" != "$P1" ]'
tunnel_close > /dev/null
# cloudflared que no da direccion: lo dice y no deja nada
printf '#!/bin/bash\necho "ERR failed to request quick Tunnel"\nexit 1\n' > "$TUNNEL_BIN"
out=$(tunnel_open "http://localhost:$WP/" 2>&1); rc=$?
check "sin direccion de Cloudflare: lo dice, con lo ultimo de cloudflared" '[ $rc -ne 0 ] && grep -q "No se ha podido abrir el tunel" <<< "$out" && grep -q "failed to request quick Tunnel" <<< "$out" && [ ! -e "$TUNNEL_STATE" ]'

if grep -q "LVM_SWIFT" "$SRC"; then
    check "ventana (Mac): Compartir en el visor del proyecto cargado (por su direccion, la de Abrir web) y en el de Docker" 'grep -q "items\[\"compartir\"\] = AnyView(self.shareButton(String(web.dropLast" "$SRC" && grep -q "model.share(t.1, folder: folder, name: p.folder)" "$SRC"'
    check "ventana (Mac): el logotipo de Cloudflare (solo M, L, C y Z) y su apartado en Configuración" 'grep -qE "^    \"cloudflare\": \"M [0-9. LCMZ-]+\",$" "$SRC" && grep -q "tunnelCard()" "$SRC"'
    check "ventana (Mac): al compartir se eligen el tiempo (desde 15 minutos) y el admin; la contraseña, al azar (sin escribirla)" 'awk "/    func share\\(_ url/,/    func shareDialog/" "$SRC" > "$W/share" && grep -q "\"--minutos\", String(minutes)," "$W/share" && ! grep -qi "password\|NSTextField(string" "$W/share" && ! grep "\"tunel-config\"" "$SRC" | grep -qv ": \"tunel-config\""'
    check "ventana (Mac): el tunel abierto, con su contraseña" 'grep -q "copy(t.password, \"Contraseña copiada\", secret: true)" "$SRC"'
else
# La ventana: Compartir en los dos visores, con el logotipo de Cloudflare, y su apartado en Configuración
check "ventana: Compartir en el visor del proyecto cargado y en el de Docker" '[ "$(grep -c "self.nv_share_button(" "$SRC")" -ge 2 ] && grep -q "self.nv_share(t, folder, p\[\"folder\"\])" "$SRC"'
check "ventana: el logotipo de Cloudflare y su apartado en Configuración" 'grep -q "^    \"cloudflare\": ($" "$SRC" && grep -q "self.nv_tunnel_tools()" "$SRC"'
check "ventana: al compartir se eligen el tiempo (desde 15 minutos) y el admin; la contraseña, al azar (sin escribirla)" 'awk "/    def nv_share\\(self/,/    def nv_share_dialog/" "$SRC" > "$W/share" && grep -q "\"--minutos\", minutes, \"--admin\", admin" "$W/share" && ! grep -q "Gtk.Entry\|password\|env=" "$W/share" && ! grep "\"tunel-config\"" "$SRC" | grep -qv ": \"tunel-config\""'
check "ventana: el tunel abierto, con su contraseña" 'grep -q "password, blocked = st.get(\"password\", \"\"), st.get(\"admin\") != \"permitir\"" "$SRC"'
fi
if grep -q "^let ERROR_LOG = " "$SRC"; then
    check "ventana (Mac): las filas del túnel abierto se dan su alto (sin NSBox, que se quedaba a 0) y se copian por separado" 'awk "/    func shareDialog\\(\\)/,/    func tunnelClose/" "$SRC" > "$W/dlg" && ! grep -qF "NSBox()" "$W/dlg" && grep -qF "row.layer?.cornerRadius = 8" "$W/dlg" && ! grep -q "Copiar para enviar" "$W/dlg"'
fi
check "tunel-abrir --minutos: de 15 a 720; --horas sigue valiendo; el proxy, en minutos (y entiende los de horas)" 'grep -qF "minutos=\$(( \$2 * 60 )); shift 2 ;;" "$SRC" && grep -qF "echo \"Los minutos van de 15 a 720 (12 horas)\"" "$SRC" && grep -qF "MINUTES = int(P[\"minutes\"]) if \"minutes\" in P else int(P[\"hours\"]) * 60" "$SRC" && grep -qF "\"minutes\": int(e[\"T_MINUTOS\"])," "$SRC"'
exit $fail
