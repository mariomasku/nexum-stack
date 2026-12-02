# Intermediario de imagenes (1.57.17): lo que le falte a un proyecto con «Imagenes de produccion»
# (media-proyecto) se trae de su web real en el momento en que la pagina lo pide. Desde la 1.60.9 no se
# guarda en su carpeta: va reducida (como mucho MEDIA_SIDE px de lado) a una cache de la sesion del
# navegador (MEDIA_LOCAL_CACHE/<sesion>, por una cookie de sesion, nexum_imagenes, que el navegador borra
# al cerrarse): se pide una vez a produccion y, mientras el navegador siga abierto, sale de la cache. Al
# volver a abrirlo empieza otra (la de antes se borra), y al parar el intermediario se borran todas. Vale para las tiendas PrestaShop (img/) y para los WordPress (las imagenes de
# wp-content/uploads/; los videos y los PDF siguen con la redireccion de media-produccion), tambien
# con su dominio real falseado: una redireccion volveria a este equipo. Apache, en los vhosts de la
# carpeta del proyecto (y en web.local, si es el cargado), pasa a MEDIA_LOCAL_PY solo lo que no esta;
# MEDIA_LOCAL_PY pregunta la direccion de la web real al DNS cifrado (nunca al sistema), la pide con
# curl --resolve comprobando su certificado, la reduce, la sirve y la deja en la cache. Corre con tu usuario, solo en 127.0.0.1, mientras la version activa este en marcha y algun
# proyecto tenga sus imagenes de produccion (y no en pausa: media-proyecto <carpeta> pausar, que el
# intermediario mira en cada peticion, asi que corta al momento).
# Para no cargar la web real: como mucho 4 peticiones a la vez; lo que no tiene, 30 minutos sin volver a
# pedirlo (tambien despues de reiniciarse: va en MEDIA_LOCAL_MISSING); y si la web real no contesta o
# falla (5xx, tiempo agotado), 2 minutos sin pedirle nada a ese dominio
MEDIA_LOCAL_PORT=${LVM_MEDIA_LOCAL_PORT:-47817}
MEDIA_LOCAL_PID="$LOG_DIR/imagenes-intermediario.pid"
MEDIA_LOCAL_LOG="$LOG_DIR/imagenes-intermediario.log"
MEDIA_LOCAL_MISSING="$LOG_DIR/imagenes-no-estan"
MEDIA_LOCAL_CACHE="$LOG_DIR/imagenes-cache"
MEDIA_IMG_EXT="jpe?g|png|gif|webp|avif|svg|ico|bmp"
MEDIA_LOCAL_PY=$(cat <<'PYEOF'
import hashlib, http.cookies, http.server, ipaddress, json, os, platform, re, secrets, shutil, socketserver
import subprocess, sys, tempfile, threading, time, urllib.parse
port, conf, htdocs, doh, agent, pidfile = sys.argv[2:8]
# (la pausa y lo que no esta en produccion: desde la 1.60.7; la cache de cada sesion, desde la 1.60.9)
paused_file, missing_file, cache_dir = (sys.argv[8:11] + ["", "", ""])[:3]
port = int(port)
if not cache_dir:
    sys.exit("falta la carpeta de la cache")
cache_dir = os.path.realpath(cache_dir)
agent = "%s (imagenes que faltan en una copia local)" % agent.replace(" ", "-")
EXT = re.compile(r"(?i)\.(jpe?g|png|gif|webp|avif|svg|ico|bmp)$")
TYPES = {"jpg": "image/jpeg", "jpeg": "image/jpeg", "png": "image/png", "gif": "image/gif", "webp": "image/webp",
         "avif": "image/avif", "svg": "image/svg+xml", "ico": "image/x-icon", "bmp": "image/bmp"}
FOLDER = re.compile(r"^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$")
DOMAIN = re.compile(r"^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$")
lock = threading.Lock()
busy = threading.BoundedSemaphore(4)
ips_cache, missing, fetching, down = {}, {}, {}, {}
MISSING_TTL, DOWN_TTL = 1800, 120
# La cache de cada sesion del navegador: la cookie (de sesion: sin fecha, el navegador la borra al cerrarse), lo
# que tarda en borrarse una sesion sin usar (y, cuando empieza otra, la que lleva un rato sin usarse: su
# navegador se ha cerrado), lo que puede ocupar entre todas y el lado mas largo de las imagenes reducidas
COOKIE, SID = "nexum_imagenes", re.compile(r"^[0-9a-f]{20}$")
IDLE, IDLE_ON_NEW, CACHE_MAX, SIDE = 7200, 900, 1024 * 1024 * 1024, 1200
sessions, pending = {}, {}

def paused():
    """Las carpetas en pausa (media-proyecto <carpeta> pausar): se lee en cada peticion"""
    try:
        return {l.strip() for l in open(paused_file, errors="replace") if l.strip()}
    except OSError:
        return set()

def missing_load():
    """Lo que produccion no tiene, de antes de reiniciarse (carpeta|ruta|hasta)"""
    now = time.time()
    try:
        for l in open(missing_file, errors="replace"):
            f = l.rstrip("\n").split("|")
            if len(f) == 3 and float(f[2]) > now:
                missing[(f[0], f[1])] = float(f[2])
    except (OSError, ValueError):
        pass

def missing_add(key, until):
    with lock:
        missing[key] = until
        if not missing_file:
            return
        try:
            with open(missing_file, "a") as f:
                f.write("%s|%s|%d\n" % (key[0], key[1], until))
        except OSError:
            pass

def missing_compact():
    """Cada 10 minutos, el fichero solo con lo que sigue valiendo"""
    while missing_file:
        time.sleep(600)
        now = time.time()
        with lock:
            for k in [k for k, t in missing.items() if t <= now]:
                del missing[k]
            try:
                fd, tmp = tempfile.mkstemp(dir=os.path.dirname(missing_file), prefix=".nexum-")
                with os.fdopen(fd, "w") as f:
                    for (a, b), t in missing.items():
                        f.write("%s|%s|%d\n" % (a, b, t))
                os.replace(tmp, missing_file)
            except OSError:
                pass

def projects():
    out = {}
    try:
        for line in open(conf, errors="replace"):
            f = line.rstrip("\n").split("|")
            if len(f) == 2 and FOLDER.match(f[0]) and DOMAIN.match(f[1].lower()):
                out[f[0]] = f[1].lower()
    except OSError:
        pass
    return out

def resolve(domain):
    """Las direcciones publicas del dominio (y de www.), del DNS cifrado; 10 minutos en memoria"""
    now = time.time()
    with lock:
        c = ips_cache.get(domain)
        if c and c[0] > now:
            return c[1]
    found = []
    for name in (domain, "www." + domain if not domain.startswith("www.") else domain[4:]):
        ips = []
        for t, want in (("A", 1), ("AAAA", 28)):
            try:
                r = subprocess.run(["curl", "-q", "-s", "--proto", "=https", "--max-redirs", "0", "--connect-timeout", "10",
                                    "--max-time", "20", "-H", "accept: application/dns-json",
                                    "%s?name=%s&type=%s" % (doh, name, t)],
                                   stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=30)
                data = json.loads(r.stdout.decode(errors="replace") or "{}")
            except (subprocess.SubprocessError, ValueError, OSError):
                continue
            for a in data.get("Answer") or []:
                try:
                    ip = ipaddress.ip_address(str(a.get("data", "")).strip()) if a.get("type") == want else None
                except ValueError:
                    ip = None
                if ip and ip.is_global:
                    ips.append(str(ip) if ip.version == 4 else "[%s]" % ip)
        if ips:
            found.append((name, ",".join(ips[:4])))
    with lock:
        ips_cache[domain] = (now + (600 if found else 60), found)
    return found

def inside(base, path):
    """¿path (que aun puede no existir) queda dentro de base, sin enlaces que lleven fuera?"""
    d = os.path.dirname(path)
    while not os.path.lexists(d):
        d = os.path.dirname(d)
    real = os.path.realpath(d)
    return real == base or real.startswith(base + os.sep)

# Reducir una imagen: en un proceso aparte (viene de fuera: con limite de tiempo, de memoria y de pixeles). En
# el Mac, con sips (del sistema); en Linux, con la libreria de imagenes de Python (python3-pil), si esta. Sin
# ninguna, o si no sale mas pequena, se queda como venia
REDUCE_PY = r"""
import resource, sys, warnings
resource.setrlimit(resource.RLIMIT_AS, (1536 * 1024 * 1024,) * 2)
from PIL import Image, ImageOps
warnings.simplefilter("error", Image.DecompressionBombWarning)
Image.MAX_IMAGE_PIXELS = 40000000
src, dst, fmt, side = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
im = Image.open(src)
if getattr(im, "is_animated", False):
    sys.exit(3)
im = ImageOps.exif_transpose(im)
im.thumbnail((side, side))
if fmt == "JPEG":
    if im.mode not in ("RGB", "L"):
        im = im.convert("RGB")
    im.save(dst, "JPEG", quality=72, optimize=True, progressive=True)
elif fmt == "WEBP":
    im.save(dst, "WEBP", quality=72)
else:
    im.save(dst, "PNG", optimize=True)
"""
FORMATS = {"jpg": "JPEG", "jpeg": "JPEG", "png": "PNG", "webp": "WEBP"}
MAC = platform.system() == "Darwin"

def have_pil():
    try:
        return subprocess.run([sys.executable, "-I", "-c", "import PIL.Image, PIL.ImageOps"], stdout=subprocess.DEVNULL,
                              stderr=subprocess.DEVNULL, timeout=20).returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False
PIL_OK = not MAC and have_pil()

def reduce(data, ext):
    fmt = FORMATS.get(ext)
    if not fmt or not (PIL_OK or (MAC and fmt != "WEBP")):
        return data
    with tempfile.TemporaryDirectory(prefix="nexum-reducir-") as tmp:
        src, dst = os.path.join(tmp, "a." + ext), os.path.join(tmp, "b." + ext)
        with open(src, "wb") as f:
            f.write(data)
        try:
            if MAC:
                r = subprocess.run(["/usr/bin/sips", "-g", "pixelWidth", "-g", "pixelHeight", src], stdout=subprocess.PIPE,
                                   stderr=subprocess.DEVNULL, timeout=20)
                dims = [int(n) for n in re.findall(rb"pixel(?:Width|Height): (\d+)", r.stdout)]
                if len(dims) != 2:
                    return data
                cmd = ["/usr/bin/sips"] + (["-Z", str(SIDE)] if max(dims) > SIDE else []) \
                    + (["-s", "formatOptions", "72"] if fmt == "JPEG" else []) + [src, "--out", dst]
            else:
                cmd = [sys.executable, "-I", "-c", REDUCE_PY, src, dst, fmt, str(SIDE)]
            ok = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30).returncode == 0
            if ok and os.path.isfile(dst) and 0 < os.path.getsize(dst) < len(data):
                with open(dst, "rb") as f:
                    return f.read()
        except (OSError, ValueError, subprocess.SubprocessError):
            pass
    return data

def cache_path(sid, folder, rel):
    return os.path.join(cache_dir, sid, folder, rel)

def cache_read(path):
    try:
        with open(path, "rb") as f:
            return f.read()
    except OSError:
        return None

def cache_write(path, data):
    """Sin salirse de la cache (las rutas ya vienen limpias: sin .., sin enlaces)"""
    try:
        os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
        if not os.path.realpath(os.path.dirname(path)).startswith(cache_dir + os.sep):
            return
        fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".nexum-")
        with os.fdopen(fd, "wb") as f:
            f.write(data)
        os.replace(tmp, path)
    except OSError as e:
        print("no se ha podido guardar en la cache %s: %s" % (path, e), flush=True)

def session_drop(sid):
    with lock:
        sessions.pop(sid, None)
    shutil.rmtree(os.path.join(cache_dir, sid), ignore_errors=True)

def cache_size():
    total = 0
    for root, _dirs, files in os.walk(cache_dir):
        for f in files:
            try:
                total += os.path.getsize(os.path.join(root, f))
            except OSError:
                pass
    return total

def cache_clean(idle):
    """Borra las sesiones sin usar desde hace idle segundos (y las que no conoce, de antes) y, si entre todas pasan
    de CACHE_MAX, las que mas tiempo llevan sin usarse"""
    now = time.time()
    try:
        names = [n for n in os.listdir(cache_dir) if SID.match(n)]
    except OSError:
        return
    with lock:
        used = {n: sessions.get(n, 0) for n in names}
    for n, t in used.items():
        if now - t > idle:
            session_drop(n)
    if cache_size() > CACHE_MAX:
        for n, _t in sorted(used.items(), key=lambda x: x[1])[:-1]:
            session_drop(n)
            if cache_size() <= CACHE_MAX:
                break

def cache_loop():
    while True:
        time.sleep(300)
        cache_clean(IDLE)

def redirect_host(url):
    """El nombre al que lleva una redireccion, si es https a un dominio (no una IP ni otro puerto)"""
    try:
        u = urllib.parse.urlsplit(url)
        host = (u.hostname or "").lower()
        if u.scheme != "https" or u.port not in (None, 443) or u.username or u.password:
            return None
    except ValueError:
        return None
    try:
        ipaddress.ip_address(host.strip("[]"))
        return None
    except ValueError:
        pass
    return host if DOMAIN.match(host) else None

def fetch(domain, rel):
    """(codigo, datos): 200 con la imagen, 404 si produccion no la tiene, 502 si no se ha podido y 503 si la web
    real falla o no contesta (5xx, 429, sin respuesta: hay que dejarla en paz un rato).
    Las redirecciones se siguen a mano (hasta 3): solo a https y a un dominio cuyas direcciones, del DNS
    cifrado, sean publicas (curl no pregunta nunca al DNS del sistema: va con --resolve), nunca a una
    IP privada o de este equipo"""
    url = "https://%s/%s" % (domain, urllib.parse.quote(rel, safe="/"))
    with tempfile.TemporaryDirectory(prefix="nexum-imagen-") as tmp:
        out = os.path.join(tmp, "f")
        for _hop in range(4):
            host = redirect_host(url)
            names = resolve(host) if host else []
            if not any(n == host for n, _ in names):
                return 502, b""
            cmd = ["curl", "-q", "-s", "--proto", "=https", "--fail", "--max-redirs", "0",
                   "--max-filesize", "30000000", "--connect-timeout", "10", "--max-time", "60", "-A", agent,
                   "-o", out, "-w", "%{http_code} %{content_type} %{redirect_url}"]
            for name, ips in names:
                cmd += ["--resolve", "%s:443:%s" % (name, ips)]
            cmd.append(url)
            try:
                r = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=90)
            except subprocess.SubprocessError:
                return 503, b""
            code, ctype, where = (r.stdout.decode(errors="replace").strip().split(" ", 2) + ["", ""])[:3]
            if code in ("301", "302", "303", "307", "308") and where:
                url = where
                continue
            break
        else:
            return 502, b""
        # (solo una imagen: una web que lleva lo que no tiene a su pagina de error, con 200, no deja un HTML
        # con nombre de .jpg)
        if r.returncode == 0 and code == "200" and ctype.lower().startswith("image/") \
                and os.path.isfile(out) and os.path.getsize(out) > 0:
            with open(out, "rb") as f:
                return 200, f.read()
        # (403: lo que da PrestaShop si falta la carpeta de la imagen, por su img/.htaccess)
        if code in ("200", "403", "404", "410"):
            print("no esta en produccion (%s): https://%s/%s" % (code, domain, rel), flush=True)
            return 404, b""
        print("no se ha podido traer (%s): https://%s/%s" % (code or "sin respuesta", domain, rel), flush=True)
        if not code or code == "000" or code == "429" or code.startswith("5"):
            return 503, b""
        return 502, b""

class Handler(http.server.BaseHTTPRequestHandler):
    server_version = "nexum-imagenes"
    sys_version = ""

    def log_message(self, *args):
        pass

    def session(self):
        """La sesion del navegador, de su cookie. Sin ella, una nueva: la misma para todo lo que pida ese navegador
        en los primeros 20 segundos (una pagina pide muchas imagenes a la vez, antes de tener la cookie)"""
        c = http.cookies.SimpleCookie()
        try:
            c.load(self.headers.get("Cookie") or "")
        except http.cookies.CookieError:
            pass
        sid = c[COOKIE].value if COOKIE in c else ""
        now = time.time()
        with lock:
            if SID.match(sid):
                sessions[sid] = now
                return sid
            who = hashlib.sha256(("%s|%s" % (self.headers.get("User-Agent"), self.headers.get("X-Forwarded-For")))
                                 .encode(errors="replace")).hexdigest()
            p = pending.get(who)
            fresh = not (p and now - p[1] < 20)
            sid = secrets.token_hex(10) if fresh else p[0]
            pending[who] = (sid, now)
            for k in [k for k, v in pending.items() if now - v[1] > 60]:
                del pending[k]
            sessions[sid] = now
        self.cookie = sid
        # (otra sesion: el navegador de la de antes se habra cerrado; si lleva un rato sin usarse, fuera)
        if fresh:
            threading.Thread(target=cache_clean, args=(IDLE_ON_NEW,), daemon=True).start()
        return sid

    def answer(self, code, data=b"", ctype="text/plain; charset=utf-8"):
        self.send_response(code)
        if getattr(self, "cookie", None):
            self.send_header("Set-Cookie", "%s=%s; Path=/; HttpOnly; SameSite=Lax" % (COOKIE, self.cookie))
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-cache")
        self.send_header("X-Content-Type-Options", "nosniff")
        if ctype == "image/svg+xml":
            self.send_header("Content-Security-Policy", "script-src 'none'")
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(data)

    def do_HEAD(self):
        self.do_GET()

    def do_GET(self):
        # (la cookie de una sesion nueva: solo en la respuesta en la que se crea; la conexion puede seguir abierta)
        self.cookie = None
        # Solo lo que manda el Apache de este equipo: con su cabecera (una web no puede ponerla sin
        # permiso) y a esta direccion (otro nombre que lleve a 127.0.0.1 no vale)
        if self.headers.get("X-Nexum-Imagenes") != "1" or self.headers.get("Host") not in (
                "127.0.0.1:%d" % port, "localhost:%d" % port):
            return self.answer(403, b"solo para el Apache de este equipo")
        path = urllib.parse.unquote(urllib.parse.urlsplit(self.path).path, errors="strict")
        parts = path.lstrip("/").split("/", 1)
        if path == "/__nexum/ok":
            return self.answer(200, b"ok")
        if len(parts) != 2 or not FOLDER.match(parts[0]):
            return self.answer(404)
        folder, rel = parts
        segs = rel.split("/")
        if "\x00" in rel or "\\" in rel or any(s in ("", ".", "..") or s.startswith(".") for s in segs) \
                or not EXT.search(rel) or len(rel) > 400:
            return self.answer(404)
        if rel.startswith("img/"):
            base_rel = "img"
        elif rel.startswith("wp-content/uploads/"):
            base_rel = "wp-content/uploads"
        else:
            return self.answer(404)
        domain = projects().get(folder)
        # (en pausa: no se pide nada a produccion; lo que ya esta en local lo sirve Apache)
        if domain and folder in paused():
            return self.answer(404)
        root = os.path.join(htdocs, folder)
        if not domain or not os.path.isdir(root) or os.path.islink(root):
            return self.answer(404)
        if not os.path.isdir(os.path.join(root, base_rel)):
            if base_rel == "img":
                return self.answer(404)
        base = os.path.realpath(os.path.join(root, base_rel)) if os.path.isdir(os.path.join(root, base_rel)) \
            else os.path.join(os.path.realpath(os.path.join(root, "wp-content")), "uploads")
        dest = os.path.join(root, rel)
        ext = rel.rsplit(".", 1)[-1].lower()
        ctype = TYPES.get(ext, "application/octet-stream")
        # (ya esta en su carpeta: la sirve, sin salirse de ella)
        if os.path.isfile(dest) and inside(base, dest):
            with open(dest, "rb") as f:
                return self.answer(200, f.read(), ctype)
        # (ya esta en la cache de esta sesion del navegador: sin pedir nada)
        sid = self.session()
        cached = cache_path(sid, folder, rel)
        data = cache_read(cached)
        if data is not None:
            return self.answer(200, data, ctype)
        key = (sid, folder, rel)
        now = time.time()
        with lock:
            if missing.get((folder, rel), 0) > now:
                return self.answer(404)
            # (la web real ha fallado hace poco: no se le insiste)
            if down.get(domain, 0) > now:
                return self.answer(503)
            ev = fetching.get(key)
            first = ev is None
            if first:
                ev = fetching[key] = threading.Event()
        if not first:
            ev.wait(90)
            data = cache_read(cached)
            return self.answer(200, data, ctype) if data is not None else self.answer(404)
        try:
            with busy:
                code, data = fetch(domain, rel)
            if code == 200:
                # (reducida, a la cache de la sesion. Los .svg tambien: de aqui solo salen por este intermediario,
                # que los sirve sin scripts)
                data = reduce(data, ext)
                cache_write(cached, data)
                return self.answer(200, data, ctype)
            if code == 404:
                missing_add((folder, rel), now + MISSING_TTL)
            elif code == 503:
                code = 502
                with lock:
                    if down.get(domain, 0) <= time.time():
                        print("%s no contesta bien: 2 minutos sin pedirle nada" % domain, flush=True)
                    down[domain] = time.time() + DOWN_TTL
            return self.answer(code)
        finally:
            with lock:
                fetching.pop(key, None)
            ev.set()

class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True

missing_load()
threading.Thread(target=missing_compact, daemon=True).start()
# (la cache empieza vacia: la de antes era de otras sesiones)
shutil.rmtree(cache_dir, ignore_errors=True)
os.makedirs(cache_dir, mode=0o700, exist_ok=True)
threading.Thread(target=cache_loop, daemon=True).start()
srv = Server(("127.0.0.1", port), Handler)
# (aparte de la terminal o la tarea que lo arranca: sigue aunque se cierren)
try:
    os.setsid()
except OSError:
    pass
fd = os.open(pidfile + ".nuevo", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
os.write(fd, str(os.getpid()).encode())
os.close(fd)
os.replace(pidfile + ".nuevo", pidfile)
print("intermediario de imagenes en 127.0.0.1:%d (%s)" % (port, time.strftime("%d/%m/%Y %H:%M")), flush=True)
srv.serve_forever()
PYEOF
)

# El intermediario en marcha (su PID), si es el de verdad: tuyo y con su marca
function media_local_pid() {
    local p
    p=$(head -c 20 "$MEDIA_LOCAL_PID" 2> /dev/null | tr -d ' \n')
    [[ "$p" =~ ^[0-9]+$ ]] && [ "$p" -gt 1 ] || return 0
    [ "$(ps -o user= -p "$p" 2> /dev/null | tr -d ' ')" == "$(id -un)" ] || return 0
    ps -o command= -p "$p" 2> /dev/null | grep -q -- " nexum-imagenes $MEDIA_LOCAL_PORT " && echo "$p"
}

# ¿Algun proyecto con imagenes de produccion (y no en pausa)?
function media_local_wanted() {
    awk -F'|' 'FILENAME == ARGV[1] { p[$0] = 1; next }
        $1 ~ /^[A-Za-z0-9_][A-Za-z0-9_.-]*$/ && $2 ~ /^[a-z0-9.-]+$/ && NF == 2 && !($1 in p) { ok = 1 }
        END { exit !ok }' "$([ -f "$MEDIA_PAUSED_FILE" ] && echo "$MEDIA_PAUSED_FILE" || echo /dev/null)" "$MEDIA_PROJECTS_FILE" 2> /dev/null
}

function media_local_start() {
    local i
    [ -n "$(media_local_pid)" ] && return 0
    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] intermediario de imagenes en 127.0.0.1:$MEDIA_LOCAL_PORT"
        return 0
    fi
    [ "$(id -u)" -eq 0 ] && { echo "El intermediario de imagenes no se arranca como root"; return 1; }
    mkdir -p -m 700 "$LOG_DIR" || return 1
    [ -L "$MEDIA_LOCAL_LOG" ] && rm -f "$MEDIA_LOCAL_LOG"
    rm -f "$MEDIA_LOCAL_PID"
    ( cd / && exec env -i HOME="$HOME" USER="$USER" PATH=/usr/bin:/bin python3 -I -c "$MEDIA_LOCAL_PY" \
        nexum-imagenes "$MEDIA_LOCAL_PORT" "$MEDIA_PROJECTS_FILE" "$HTDOCS_DIR" "$PS_IMAGES_DOH" \
        "$APP_NAME/$APP_VERSION" "$MEDIA_LOCAL_PID" "$MEDIA_PAUSED_FILE" "$MEDIA_LOCAL_MISSING" \
        "$MEDIA_LOCAL_CACHE" ) < /dev/null >> "$MEDIA_LOCAL_LOG" 2>&1 &
    for i in $(seq 30); do
        sleep 0.1
        [ -n "$(media_local_pid)" ] && curl -q -s --noproxy '*' --max-time 1 -o /dev/null -H "X-Nexum-Imagenes: 1" \
            "http://127.0.0.1:$MEDIA_LOCAL_PORT/__nexum/ok" 2> /dev/null && break
    done
    if [ -z "$(media_local_pid)" ]; then
        echo "El intermediario de imagenes no ha arrancado (¿otro programa en el puerto $MEDIA_LOCAL_PORT?): mira $MEDIA_LOCAL_LOG"
        return 1
    fi
}

function media_local_stop() {
    local p i
    p=$(media_local_pid)
    [ -n "$p" ] || { rm -f "$MEDIA_LOCAL_PID"; return 0; }
    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] se para el intermediario de imagenes ($p)"
        return 0
    fi
    kill "$p" 2> /dev/null
    for i in $(seq 30); do
        kill -0 "$p" 2> /dev/null || break
        sleep 0.1
    done
    kill -0 "$p" 2> /dev/null && kill -9 "$p" 2> /dev/null
    rm -f "$MEDIA_LOCAL_PID"
    # (su cache, con el: era de las sesiones de los navegadores)
    rm -rf "$MEDIA_LOCAL_CACHE"
}

# En marcha solo con la version activa en marcha y algun proyecto con imagenes de produccion (va con
# mailpit_sync: al arrancar, parar y reiniciar la version, y desde la ventana cada 20 s)
function media_local_run_sync() {
    if media_local_wanted && lampp_running; then
        media_local_start > /dev/null 2>&1 || true
    else
        media_local_stop > /dev/null 2>&1
    fi
    return 0
}

# Reglas del intermediario en los vhosts (nexum-imagenes): en cada vhost cuya carpeta (la de su
# DocumentRoot o, en web.local, la del proyecto cargado) tiene imagenes de produccion: en una tienda,
# las de /img/ (tambien las de sus direcciones amigables, /12-home_default/x.jpg, que su .htaccess pasa
# a /img/p/1/2/12-home_default.jpg); en un WordPress, las de /wp-content/uploads/. Antes que todo lo
# demas del vhost (la redireccion de media-produccion queda para los videos y los PDF).
# Solo GET y HEAD y lo que no esta en la carpeta. Solo cambia los vhosts si hace falta
function media_local_vhosts() {
    local copy rc vf
    # (en el Mac, realpath_f: su readlink no tiene -f en todas las versiones)
    if declare -F realpath_f > /dev/null; then vf=$(realpath_f "$ACTIVE_VHOSTS"); else vf=$(readlink -f "$ACTIVE_VHOSTS"); fi
    [ -f "$vf" ] || return 0
    mkdir -p -m 700 "$LOG_DIR" || return 1
    copy=$(mktemp "$LOG_DIR/vhosts-imagenes-XXXXXX") || return 1
    python3 -I - "$vf" "$copy" "$HTDOCS_DIR" "$MEDIA_PROJECTS_FILE" "$MEDIA_LOCAL_PORT" "$MEDIA_IMG_EXT" "$MEDIA_PAUSED_FILE" << 'EOF'
import os, re, sys
src, dst, htdocs, conf, port, ext, paused_file = sys.argv[1:8]
lines = open(src, encoding="utf-8", errors="surrogateescape", newline="").read().split("\n")
want = {}
try:
    for l in open(conf, errors="replace"):
        f = l.rstrip("\n").split("|")
        if len(f) == 2 and re.match(r"^[A-Za-z0-9_][A-Za-z0-9_.-]*$", f[0]) and re.match(r"^[a-z0-9.-]+$", f[1]):
            want[f[0]] = f[1]
except OSError:
    pass
# (en pausa: sin reglas, como si no tuviera)
try:
    for l in open(paused_file, errors="replace"):
        want.pop(l.strip(), None)
except OSError:
    pass
def kind(folder):
    p = os.path.join(htdocs, folder)
    if "prestashop" in folder.lower() or os.path.isdir(os.path.join(p, "src/PrestaShopBundle")) \
            or os.path.isfile(os.path.join(p, "classes/PrestaShopAutoload.php")):
        return "ps"
    if os.path.isfile(os.path.join(p, "wp-config.php")) or os.path.isdir(os.path.join(p, "wp-includes")):
        return "wp"
    return ""
def rule(block):
    root = folder = ""
    for l in block:
        w = l.split("#", 1)[0].strip()
        m = re.match(r'(?i)^DocumentRoot\s+"?([^"]+?)"?\s*$', w)
        if m:
            root = m.group(1).rstrip("/")
    m = re.search(r"/htdocs/([^/]+)$", root)
    if not m:
        return []
    folder = m.group(1)
    link = os.path.join(htdocs, folder)
    if os.path.islink(link):
        folder = os.path.basename(os.readlink(link).rstrip("/"))
    if folder not in want or not os.path.isdir(os.path.join(htdocs, folder)) or os.path.islink(os.path.join(htdocs, folder)):
        return []
    k = kind(folder)
    head = "    # nexum-imagenes %s %s: lo que falte se pide a produccion por el intermediario de Nexum (no se edita a mano: nexum media-proyecto)" % (folder, want[folder])
    proxy = "http://127.0.0.1:%s/%s" % (port, folder)
    # (en el vhost, no en <Directory img>: va antes que los permisos de img/.htaccess, que con una carpeta
    # que aun no existe no dejarian pasar. Tambien con las direcciones amigables de una tienda: su .htaccess
    # las pasa a /img/p/... y Apache vuelve a mirar las reglas del vhost con la ruta nueva)
    base = {"ps": "img", "wp": "wp-content/uploads"}.get(k)
    if not base:
        return []
    return [head,
            "    <IfModule proxy_http_module>",
            "        RewriteEngine On",
            "        RewriteCond %{REQUEST_METHOD} ^(GET|HEAD)$",
            "        RewriteCond %{DOCUMENT_ROOT}%{REQUEST_URI} !-f",
            "        RewriteRule ^/(%s/.+\\.(%s))$ %s/$1 [NC,P,L]" % (base, ext, proxy),
            "        <IfModule headers_module>",
            '            RequestHeader set X-Nexum-Imagenes 1 "expr=%%{REQUEST_URI} =~ m#^/%s/#"' % base,
            "        </IfModule>",
            "    </IfModule>",
            "    # /nexum-imagenes"]
    return []
def fix(block):
    out, skip = [], False
    for l in block:
        s = l.strip()
        if s.startswith("# nexum-imagenes "):
            skip = True
        elif skip and s == "# /nexum-imagenes":
            skip = False
        elif not skip:
            out.append(l)
    # (justo despues de <VirtualHost>: antes que cualquier otra regla del vhost)
    return out[:1] + rule(out) + out[1:]
out, block = [], None
for line in lines:
    if block is None:
        if re.match(r"^\s*<VirtualHost\b", line, re.I):
            block = [line]
        else:
            out.append(line)
        continue
    block.append(line)
    if re.match(r"^\s*</VirtualHost>", line, re.I):
        out += fix(block)
        block = None
if block:
    out += block
if out == lines:
    sys.exit(3)
with open(dst, "w", encoding="utf-8", errors="surrogateescape", newline="") as f:
    f.write("\n".join(out))
EOF
    rc=$?
    if [ $rc -eq 3 ]; then
        rm -f "$copy"
        media_local_run_sync
        return 0
    fi
    if [ $rc -ne 0 ]; then
        rm -f "$copy"
        return 1
    fi
    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] reglas del intermediario de imagenes en $vf"
        rm -f "$copy"
        return 0
    fi
    edit_vhosts --aplicar "$copy" || { rm -f "$copy"; return 1; }
    rm -f "$copy"
    media_local_run_sync
}
