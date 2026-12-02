#!/bin/bash
# Intermediario de imagenes (1.57.17): las reglas de los vhosts (nexum-imagenes) para las tiendas y los
# WordPress con imagenes de produccion, y MEDIA_LOCAL_PY, que trae lo que falta de la web real (por la
# direccion del DNS cifrado, con --resolve), lo sirve y lo guarda sin salirse de img o de uploads.
# Sin red: curl de mentira. Uso: imagenes-intermediario.sh <lvm-instalador.sh>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
W=$(mktemp -d)
PX=""
trap '[ -n "$PX" ] && kill $PX 2> /dev/null; rm -rf "$W"' EXIT
LOG_DIR=$W/logs HTDOCS_DIR=$W/htdocs DRY=0 APP_NAME="Nexum Dev Stack" APP_VERSION=prueba
export LVM_MEDIA_LOCAL_PORT=$((20000 + RANDOM % 20000))
eval "$(sed -n '/^PS_IMAGES_DOH=/p' "$SRC")"
eval "$(awk '/^MEDIA_LOCAL_PORT=/ {p = 1} p {print} p && /^PYEOF$/ {getline; print; exit}' "$SRC")"
[ -n "$MEDIA_LOCAL_PY" ] || { echo "no esta MEDIA_LOCAL_PY"; exit 1; }
MEDIA_PROJECTS_FILE=$W/logs/media-produccion
MEDIA_PAUSED_FILE=$MEDIA_PROJECTS_FILE-pausa
extract "$SRC" media_local_wanted media_local_run_sync media_local_vhosts || exit 1
mkdir -p "$W/logs" "$W/bin" "$W/htdocs/tienda/img/p" "$W/htdocs/tienda/classes" "$W/htdocs/blog/wp-content/uploads" "$W/htdocs/otra"
chmod 700 "$W/logs"
touch "$W/htdocs/tienda/classes/PrestaShopAutoload.php" "$W/htdocs/blog/wp-config.php"
ln -s blog "$W/htdocs/web.local"
printf 'tienda|tienda.es\nblog|blog.es\n' > "$MEDIA_PROJECTS_FILE"
ACTIVE_VHOSTS=$W/vhosts.conf
cat > "$ACTIVE_VHOSTS" << EOF
<VirtualHost *:443>
    DocumentRoot "$W/htdocs/tienda"
    ServerName tienda.es
</VirtualHost>
<VirtualHost *:80>
    DocumentRoot "$W/htdocs/web.local"
    ServerName web.local
    # nexum-media blog.es: lo de antes
    RewriteRule ^/x$ https://blog.es/x [R=302,L]
    # /nexum-media
</VirtualHost>
<VirtualHost *:80>
    DocumentRoot "$W/htdocs/otra"
    ServerName otra.local
</VirtualHost>
EOF
cp "$ACTIVE_VHOSTS" "$W/vhosts.antes"
applied=0
edit_vhosts() { [ "$1" == --aplicar ] && cp "$2" "$ACTIVE_VHOSTS" && applied=$((applied + 1)); }
synced=0
media_local_run_sync() { synced=$((synced + 1)); }

# --- Las reglas de los vhosts
media_local_vhosts
v=$(cat "$ACTIVE_VHOSTS")
check "vhosts: la tienda, sus /img/ al intermediario (en el vhost, antes que nada)" 'grep -A1 "^<VirtualHost \*:443>" <<< "$v" | grep -q "# nexum-imagenes tienda tienda.es:" && grep -qF "RewriteRule ^/(img/.+\.(jpe?g|png|gif|webp|avif|svg|ico|bmp))\$ http://127.0.0.1:$LVM_MEDIA_LOCAL_PORT/tienda/\$1 [NC,P,L]" <<< "$v"'
check "vhosts: web.local, del WordPress cargado (su enlace), las de /wp-content/uploads/" 'grep -qF "RewriteRule ^/(wp-content/uploads/.+\.(jpe?g|png|gif|webp|avif|svg|ico|bmp))\$ http://127.0.0.1:$LVM_MEDIA_LOCAL_PORT/blog/\$1 [NC,P,L]" <<< "$v"'
check "vhosts: solo GET y HEAD, lo que no esta, y con la cabecera para el intermediario" '[ "$(grep -cF "RewriteCond %{REQUEST_METHOD} ^(GET|HEAD)\$" <<< "$v")" -eq 2 ] && [ "$(grep -cF "RewriteCond %{DOCUMENT_ROOT}%{REQUEST_URI} !-f" <<< "$v")" -eq 2 ] && grep -qF "RequestHeader set X-Nexum-Imagenes 1 \"expr=%{REQUEST_URI} =~ m#^/img/#\"" <<< "$v"'
check "vhosts: el bloque del intermediario va antes que la redireccion de media-produccion" 'awk "/nexum-imagenes blog/ { a = NR } /nexum-media blog.es/ { b = NR } END { exit !(a && b && a < b) }" <<< "$v"'
check "vhosts: sin imagenes de produccion (otra), nada" '! grep -q "nexum-imagenes otra" <<< "$v" && [ "$(grep -c "# nexum-imagenes " <<< "$v")" -eq 2 ]'
check "vhosts: se aplican con edit_vhosts --aplicar y se pone al dia el intermediario" '[ $applied -eq 1 ] && [ $synced -eq 1 ]'
media_local_vhosts
check "vhosts: otra vez, igual (no se vuelven a aplicar, pero el intermediario si)" '[ $applied -eq 1 ] && [ $synced -eq 2 ] && [ "$(cat "$ACTIVE_VHOSTS")" == "$v" ]'
printf 'blog|blog.es\n' > "$MEDIA_PROJECTS_FILE"
media_local_vhosts
check "vhosts: sin la tienda, se quita su bloque (el resto, como estaba)" '! grep -q "nexum-imagenes tienda" "$ACTIVE_VHOSTS" && grep -q "nexum-imagenes blog" "$ACTIVE_VHOSTS"'
: > "$MEDIA_PROJECTS_FILE"
media_local_vhosts
check "vhosts: sin ninguno, quedan como estaban al principio" 'cmp -s "$ACTIVE_VHOSTS" "$W/vhosts.antes"'
check "intermediario: solo con algun proyecto con imagenes de produccion" '! media_local_wanted && echo "blog|blog.es" > "$MEDIA_PROJECTS_FILE" && media_local_wanted'
# (1.60.7) En pausa: sin reglas en sus vhosts, y sin intermediario si todos lo estan
printf 'tienda|tienda.es\nblog|blog.es\n' > "$MEDIA_PROJECTS_FILE"; echo tienda > "$MEDIA_PAUSED_FILE"
media_local_vhosts
check "pausa: sin las reglas de esa carpeta (las de las demas, si)" '! grep -q "nexum-imagenes tienda" "$ACTIVE_VHOSTS" && grep -q "nexum-imagenes blog" "$ACTIVE_VHOSTS" && media_local_wanted'
printf 'tienda\nblog\n' > "$MEDIA_PAUSED_FILE"
check "pausa: con todos en pausa, el intermediario no hace falta" '! media_local_wanted'
rm -f "$MEDIA_PAUSED_FILE"; : > "$MEDIA_PROJECTS_FILE"; media_local_vhosts

# --- El intermediario, con un curl de mentira: el DNS cifrado da 1.2.3.4 (y una privada, que no vale);
# la web real tiene img/p/1/1.jpg y wp-content/uploads/2026/01/foto con espacio.jpg; lo demas, 404, y
# img/p/2/2.jpg lleva a una pagina de error (200, pero HTML)
cat > "$W/bin/curl" << 'EOF'
#!/bin/bash
echo "$*" >> "$CURL_LOG"
for a in "$@"; do last=$a; done
case "$last" in
    *dns-query*type=AAAA*) echo '{"Answer":[]}'; exit 0 ;;
    *dns-query*name=interno.lan*|*dns-query*name=www.interno.lan*) echo '{"Answer":[{"type":1,"data":"192.168.1.5"}]}'; exit 0 ;;
    *dns-query*) echo '{"Answer":[{"type":1,"data":"10.0.0.9"},{"type":1,"data":"1.2.3.4"}]}'; exit 0 ;;
esac
while [ $# -gt 0 ]; do [ "$1" == -o ] && out=$2; shift; done
case "$last" in
    https://tienda.es/img/p/1/1.jpg|"https://blog.es/wp-content/uploads/2026/01/foto%20con%20espacio.jpg")
        printf 'JPEGDATA' > "$out"; printf '200 image/jpeg' ;;
    https://tienda.es/img/p/2/2.jpg) printf '<html>error</html>' > "$out"; printf '200 text/html' ;;
    # (1.60.1: redirecciones a www, a una red privada y a una IP; un .svg)
    https://tienda.es/img/p/4/4.jpg) printf '301 text/html https://www.tienda.es/img/p/4/4.jpg' ;;
    https://www.tienda.es/img/p/4/4.jpg) printf 'JPEG4' > "$out"; printf '200 image/jpeg' ;;
    https://tienda.es/img/p/5/5.jpg) printf '302 text/html https://interno.lan/img/p/5/5.jpg' ;;
    https://tienda.es/img/p/6/6.jpg) printf '302  https://127.0.0.1/img/p/6/6.jpg' ;;
    https://tienda.es/img/p/7/7.jpg) printf '302 text/html http://www.tienda.es/img/p/7/7.jpg' ;;
    https://tienda.es/img/logo.svg) printf '<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>' > "$out"; printf '200 image/svg+xml' ;;
    *) printf '404 text/html'; exit 22 ;;
esac
EOF
chmod +x "$W/bin/curl"
printf 'tienda|tienda.es\nblog|blog.es\n' > "$MEDIA_PROJECTS_FILE"
P=$LVM_MEDIA_LOCAL_PORT
# (una cache de antes: al arrancar se borra)
mkdir -p "$W/logs/imagenes-cache/0123456789abcdef0123/tienda" && touch "$W/logs/imagenes-cache/0123456789abcdef0123/tienda/vieja.jpg"
CURL_LOG=$W/curl.log PATH=$W/bin:$PATH python3 -I -c "$MEDIA_LOCAL_PY" nexum-imagenes "$P" "$MEDIA_PROJECTS_FILE" \
    "$W/htdocs" "$PS_IMAGES_DOH" "Nexum Dev Stack/prueba" "$W/logs/pid" "$W/logs/media-produccion-pausa" \
    "$W/logs/imagenes-no-estan" "$W/logs/imagenes-cache" >> "$W/logs/proxy.log" 2>&1 &
for i in $(seq 50); do [ -s "$W/logs/pid" ] && break; sleep 0.1; done
PX=$(cat "$W/logs/pid" 2> /dev/null)
g() { curl -s -o "$W/out" -w "%{http_code}" -H "X-Nexum-Imagenes: 1" "${@:2}" "http://127.0.0.1:$P/$1"; }
check "intermediario: en marcha, solo en 127.0.0.1" '[ -n "$PX" ] && [ "$(g __nexum/ok)" == 200 ]'
check "intermediario: sin la cabecera de Apache, o con otro nombre, no atiende" '[ "$(curl -s -o /dev/null -w "%{http_code}" "http://127.0.0.1:$P/tienda/img/p/1/1.jpg")" == 403 ] && [ "$(g tienda/img/p/1/1.jpg -H "Host: otro.es:$P")" == 403 ]'
check "al arrancar, la cache de antes se borra (1.60.9)" '[ ! -e "$W/logs/imagenes-cache/0123456789abcdef0123" ]'
code=$(curl -s -D "$W/cab" -o "$W/out" -w "%{http_code}" -H "X-Nexum-Imagenes: 1" "http://127.0.0.1:$P/tienda/img/p/1/1.jpg")
sid=$(sed -n "s/^Set-Cookie: nexum_imagenes=\([0-9a-f]*\);.*/\1/p" "$W/cab" | tr -d '\r')
check "tienda: la trae y la sirve como imagen, con la cookie de la sesion del navegador (sin fecha: se borra al cerrarlo)" '[ "$code" == 200 ] && [ "$(cat "$W/out")" == JPEGDATA ] && [ ${#sid} -eq 20 ] && grep -qi "^Set-Cookie: nexum_imagenes=$sid; Path=/; HttpOnly; SameSite=Lax" "$W/cab" && ! grep -qi "^Set-Cookie:.*expires" "$W/cab"'
check "tienda: no la deja en img, sino en la cache de esa sesion (1.60.9)" '[ ! -e "$W/htdocs/tienda/img/p/1/1.jpg" ] && [ "$(cat "$W/logs/imagenes-cache/$sid/tienda/img/p/1/1.jpg")" == JPEGDATA ]'
n=$(grep -c "https://tienda.es/img/p/1/1.jpg" "$W/curl.log")
check "con la misma sesion, sale de la cache: no se pide otra vez a produccion (ni se pone otra cookie)" '[ "$(g tienda/img/p/1/1.jpg -H "Cookie: otra=1; nexum_imagenes=$sid" -D "$W/cab2")" == 200 ] && [ "$(cat "$W/out")" == JPEGDATA ] && [ "$(grep -c "https://tienda.es/img/p/1/1.jpg" "$W/curl.log")" -eq $n ] && ! grep -qi "^Set-Cookie" "$W/cab2"'
check "sin cookie, enseguida y desde el mismo navegador (el resto de la pagina): la misma sesion" '[ "$(g tienda/img/p/1/1.jpg)" == 200 ] && [ "$(grep -c "https://tienda.es/img/p/1/1.jpg" "$W/curl.log")" -eq $n ]'
check "otra sesion (el navegador se ha cerrado y vuelto a abrir): la suya, y se pide otra vez" '[ "$(g tienda/img/p/1/1.jpg -H "Cookie: nexum_imagenes=fedcba9876543210fedc")" == 200 ] && [ "$(grep -c "https://tienda.es/img/p/1/1.jpg" "$W/curl.log")" -eq $((n + 1)) ] && [ -f "$W/logs/imagenes-cache/fedcba9876543210fedc/tienda/img/p/1/1.jpg" ]'
check "una cookie que no es de las suyas no vale como sesion" '[ "$(g tienda/img/p/1/1.jpg -H "Cookie: nexum_imagenes=../../x")" == 200 ] && [ ! -e "$W/logs/x" ] && [ -z "$(find "$W/logs/imagenes-cache" -maxdepth 1 -name "*x*")" ]'
check "tienda: a la direccion del DNS cifrado (la publica), con --resolve y comprobando https" 'grep -F "https://tienda.es/img/p/1/1.jpg" "$W/curl.log" | grep -qF -- "--resolve tienda.es:443:1.2.3.4 " && grep -F "https://tienda.es/img/p/1/1.jpg" "$W/curl.log" | grep -qF -- "--proto =https"'
check "wordpress: una de uploads con espacio, igual (en la cache, con su nombre)" '[ "$(g "blog/wp-content/uploads/2026/01/foto%20con%20espacio.jpg" -H "Cookie: nexum_imagenes=$sid")" == 200 ] && [ -f "$W/logs/imagenes-cache/$sid/blog/wp-content/uploads/2026/01/foto con espacio.jpg" ] && [ ! -e "$W/htdocs/blog/wp-content/uploads/2026" ]'
check "lo que da una pagina de error (200, pero HTML), 404 y no se guarda" '[ "$(g tienda/img/p/2/2.jpg -H "Cookie: nexum_imagenes=$sid")" == 404 ] && [ ! -e "$W/htdocs/tienda/img/p/2/2.jpg" ] && [ ! -e "$W/logs/imagenes-cache/$sid/tienda/img/p/2/2.jpg" ]'
n=$(grep -c "img/p/3/3.jpg" "$W/curl.log")
check "lo que no esta en produccion, 404, y no se vuelve a preguntar enseguida" '[ "$(g tienda/img/p/3/3.jpg)" == 404 ] && [ "$(g tienda/img/p/3/3.jpg)" == 404 ] && [ "$(grep -c "img/p/3/3.jpg" "$W/curl.log")" -eq $((n + 1)) ]'
check "ni fuera de img o uploads, ni lo que no es una imagen, ni de un proyecto sin imagenes de produccion" '[ "$(g tienda/img/../../x.jpg)" == 404 ] && [ "$(g tienda/img/p/1/x.php)" == 404 ] && [ "$(g tienda/config/x.jpg)" == 404 ] && [ "$(g otra/img/x.jpg)" == 404 ]'
# (1.60.1) Redirecciones: a mano, solo a https y a dominios con direcciones publicas (nunca el DNS del sistema)
check "redireccion a www (publica): la sigue, con --resolve de www" '[ "$(g tienda/img/p/4/4.jpg)" == 200 ] && [ "$(cat "$W/out")" == JPEG4 ] && grep -F "https://www.tienda.es/img/p/4/4.jpg" "$W/curl.log" | grep -qF -- "--resolve www.tienda.es:443:1.2.3.4"'
check "redireccion a un dominio con IP privada, a una IP o a http: no se sigue (502)" '[ "$(g tienda/img/p/5/5.jpg)" == 502 ] && ! grep -q "https://interno.lan/img" "$W/curl.log" && [ "$(g tienda/img/p/6/6.jpg)" == 502 ] && ! grep -q "https://127.0.0.1/img" "$W/curl.log" && [ "$(g tienda/img/p/7/7.jpg)" == 502 ] && ! grep -q "http://www.tienda.es" "$W/curl.log"'
check "curl sin --location ni sus ficheros de configuracion (-q primero)" '! grep -q -- "--location" "$W/curl.log" && ! grep -qv "^-q " "$W/curl.log"'
code=$(curl -s -D "$W/cab" -o "$W/out" -w "%{http_code}" -H "X-Nexum-Imagenes: 1" "http://127.0.0.1:$P/tienda/img/logo.svg")
check "un .svg: se sirve sin scripts (Content-Security-Policy) y no va a img (a la cache, que solo sirve el intermediario)" '[ "$code" == 200 ] && grep -qi "^Content-Security-Policy: script-src .none." "$W/cab" && [ ! -e "$W/htdocs/tienda/img/logo.svg" ]'
mkdir -p "$W/fuera" && ln -s "$W/fuera" "$W/htdocs/tienda/img/enlace"
check "un enlace dentro de img que lleva fuera: no se guarda nada alli" '[ "$(g tienda/img/enlace/1.jpg)" != 500 ] && [ -z "$(ls "$W/fuera")" ]'
check "sin ficheros a medias en las carpetas" '[ -z "$(find "$W/htdocs" -name ".nexum-*")" ]'
# (1.60.7) La pausa: al momento, sin pedir nada; lo que no esta, recordado en un fichero; y si la web real
# falla (5xx), un rato sin pedirle nada a ese dominio
n=$(wc -l < "$W/curl.log")
echo tienda > "$W/logs/media-produccion-pausa"
check "pausa: al momento, 404 sin pedir nada a produccion (lo que ya esta, Apache lo sirve)" '[ "$(g tienda/img/p/9/9.jpg)" == 404 ] && [ "$(wc -l < "$W/curl.log")" -eq $n ] && [ "$(g "blog/wp-content/uploads/2026/01/foto%20con%20espacio.jpg")" == 200 ]'
: > "$W/logs/media-produccion-pausa"
check "lo que no esta en produccion queda en imagenes-no-estan (para despues de reiniciarse)" 'grep -q "^tienda|img/p/3/3.jpg|[0-9]*$" "$W/logs/imagenes-no-estan"'
check "una redireccion que no se sigue no deja al dominio sin servicio" '[ "$(g tienda/img/p/4/4.jpg)" == 200 ]'
cat > "$W/bin/curl" << 'EOF'
#!/bin/bash
echo "$*" >> "$CURL_LOG"
for a in "$@"; do last=$a; done
case "$last" in
    *dns-query*type=AAAA*) echo '{"Answer":[]}'; exit 0 ;;
    *dns-query*) echo '{"Answer":[{"type":1,"data":"1.2.3.4"}]}'; exit 0 ;;
esac
printf '503 text/html'; exit 22
EOF
n=$(grep -c "https://blog.es/wp-content/uploads/caido" "$W/curl.log")
check "si la web real falla (5xx), 2 minutos sin pedirle nada (503 al momento)" '[ "$(g blog/wp-content/uploads/caido1.jpg)" == 502 ] && [ "$(g blog/wp-content/uploads/caido2.jpg)" == 503 ] && [ "$(grep -c "https://blog.es/wp-content/uploads/caido" "$W/curl.log")" -eq $((n + 1)) ]'
# (1.60.9) Reducidas: con la libreria de imagenes de Python (si esta), como mucho 1200 px de lado y mas pequenas
if python3 -I -c "import PIL.Image" 2> /dev/null; then
    python3 -I -c "
from PIL import Image
import random, sys
random.seed(1)
im = Image.new('RGB', (2400, 1600))
im.putdata([(random.randrange(256), random.randrange(256), random.randrange(256)) for _ in range(2400 * 1600)])
im.save(sys.argv[1], 'JPEG', quality=95)" "$W/grande.jpg"
    {
        echo '#!/bin/bash'
        echo 'echo "$*" >> "$CURL_LOG"'
        echo 'for a in "$@"; do last=$a; done'
        echo 'case "$last" in *dns-query*type=AAAA*) echo "{\"Answer\":[]}"; exit 0 ;; *dns-query*) echo "{\"Answer\":[{\"type\":1,\"data\":\"1.2.3.4\"}]}"; exit 0 ;; esac'
        echo 'while [ $# -gt 0 ]; do [ "$1" == -o ] && out=$2; shift; done'
        echo "cp \"$W/grande.jpg\" \"\$out\"; printf '200 image/jpeg'"
    } > "$W/bin/curl"
    check "reducida: como mucho 1200 px de lado, y ocupa menos (1.60.9)" '[ "$(g tienda/img/p/8/8.jpg)" == 200 ] && [ "$(python3 -I -c "from PIL import Image; import sys; print(max(Image.open(sys.argv[1]).size))" "$W/out")" -le 1200 ] && [ "$(wc -c < "$W/out")" -lt "$(wc -c < "$W/grande.jpg")" ]'
fi
exit $fail
