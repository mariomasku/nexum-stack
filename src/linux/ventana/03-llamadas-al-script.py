# ---------------------------------------------------------------- llamadas al script

# @registros


def script_cmd(*args):
    if DEMO:
        return ["/usr/bin/python3", "-I", "-c", DEMO_PY, DEMO] + list(args)
    return ["/bin/bash", SCRIPT] + (["--simular"] if SIMULATE else []) + list(args)


# Respuesta de un comando en el modo demostración: <comando>_<argumento>.txt o <comando>.txt de la carpeta
# (nada si no está), con @DEMO@ cambiado por la carpeta
DEMO_PY = r"""
import os, re, sys
folder, args = sys.argv[1], sys.argv[2:]
for n in range(len(args), 0, -1):
    name = re.sub(r"[^A-Za-z0-9_.-]", "_", "_".join(args[:n])) + ".txt"
    path = os.path.join(folder, name)
    if os.path.isfile(path):
        with open(path, encoding="utf-8") as f:
            sys.stdout.write(f.read().replace("@DEMO@", folder))
        break
"""


# Solo estas variables de la sesion pasan a las tareas: el resto podria cambiar lo que hace bash
# (funciones exportadas BASH_FUNC_*, SHELLOPTS con PS4, BASH_ENV) o lo que toca el gestor con sudo
ENV_KEEP = {"HOME", "USER", "LOGNAME", "LANG", "LANGUAGE", "DISPLAY", "WAYLAND_DISPLAY", "XAUTHORITY", "SSH_AUTH_SOCK",
            "DBUS_SESSION_BUS_ADDRESS", "TMPDIR", "PATH", "LVM_PRUEBA", "PHP_TIMEZONE",
            "http_proxy", "https_proxy", "no_proxy", "all_proxy", "HTTP_PROXY", "HTTPS_PROXY",
            "NO_PROXY", "ALL_PROXY"}


def script_env(**extra):
    # (en las pruebas, con LVM_PRUEBA, tambien las LVM_* que cambian las carpetas)
    test = bool(os.environ.get("LVM_PRUEBA"))
    env = {k: v for k, v in os.environ.items()
           if k in ENV_KEEP or k.startswith(("LC_", "XDG_"))
           or (test and k.startswith("LVM_") and k != "LVM_SIMULAR")}
    env.update(LVM_UI="text", SUDO_PROMPT=SUDO_MARK, TERM="dumb")
    env.update(extra)
    return env


def once(callback, *args):
    """Llama a callback(*args) una sola vez en la interfaz. GLib.idle_add repite la llamada mientras
    devuelva algo verdadero: un callback que devolviera sus datos se quedaria dando vueltas a toda
    CPU, tambien despues de cerrar la ventana."""
    GLib.idle_add(lambda: (callback(*args), False)[1])


def close_stale_windows(script):
    """Cierra las ventanas de Nexum de este usuario que van con un código anterior al instalado: las de este
    mismo script (python3 -I - <script>) que arrancaron antes de que se instalara (su ctime). Las de la
    versión instalada no se tocan: si hay una abierta, el sistema le pasa la petición y se trae al frente."""
    if not script or not os.path.isfile(script):
        return
    try:
        installed = os.stat(script).st_ctime
        with open("/proc/stat") as fh:
            boot = int(next(l for l in fh if l.startswith("btime ")).split()[1])
    except (OSError, StopIteration, ValueError):
        return
    tick, me, uid = os.sysconf("SC_CLK_TCK"), os.getpid(), os.getuid()
    want = [b"/usr/bin/python3", b"-I", b"-", os.fsencode(script)]
    stale = []
    for name in os.listdir("/proc"):
        if not name.isdigit() or int(name) == me:
            continue
        pid = int(name)
        try:
            if os.stat("/proc/%d" % pid).st_uid != uid:
                continue
            with open("/proc/%d/cmdline" % pid, "rb") as fh:
                if fh.read().split(b"\0")[:-1] != want:
                    continue
            with open("/proc/%d/stat" % pid) as fh:
                st = fh.read()
            started = boot + int(st[st.rfind(")") + 2:].split()[19]) / tick
        except (OSError, ValueError, IndexError):
            continue
        if started < installed - 1:
            stale.append(pid)
    for sig in (signal.SIGTERM, signal.SIGKILL):
        for pid in stale:
            try:
                os.kill(pid, sig)
            except OSError:
                pass
        if not stale:
            break
        time.sleep(1.5)
        stale = [pid for pid in stale if os.path.exists("/proc/%d" % pid)]


# Buscador de Nuevo proyecto: al abrir el asistente, si hace más de estos segundos que no se pregunta a
# GitHub, se le pregunta por detrás
NP_REPOS_FRESH = 300
# Cuántos resultados enseña debajo
NP_REPOS_HITS = 6


def repo_query(text):
    """Lo que se busca en la lista de repositorios: dueño/repo si es una dirección de GitHub."""
    q = text.strip().lower()
    q = re.sub(r"^(git@github\.com:|ssh://git@github\.com/|https?://github\.com/)", "", q)
    return re.sub(r"(\.git)?/?$", "", q)


def branch_name_ok(name):
    """¿Nombre de rama nueva que vale? Las reglas de git check-ref-format --branch (sin espacios ni ~ ^ : ? * [ \\,
    sin .., @{ ni //, ninguna parte que empiece por punto o acabe en .lock, sin / ni punto al final) y, como
    rama-proyecto, sin - al principio ni |."""
    if not name or name.startswith(("-", "/")) or name in ("HEAD", "@") or "|" in name:
        return False
    if re.search(r"[\x00-\x20\x7f~^:?*\[\\]|\.\.|@\{|//", name) or name.endswith(("/", ".")):
        return False
    return all(part and not part.startswith(".") and not part.endswith(".lock") for part in name.split("/"))


# Lo último que leyó la ventana de cada una de estas órdenes, guardado para pintarla al momento la próxima vez que se
# abra (la lectura de verdad tarda segundo y medio y lo sustituye al llegar). Se escribe en el hilo de la orden, solo
# si ha cambiado: a la ventana no le cuesta nada. No en la simulación ni en la demostración (no son tus datos)
DATA_CACHE_DIR = os.path.join(LOG_DIR, "cache", "ventana")
DATA_CACHED = ("gui-datos", "gui-hosts", "gui-servicios", "gui-proyectos", "gui-docker")


def data_cache_read(cmd):
    """Lo guardado de una orden de DATA_CACHED, o None."""
    if SIMULATE or DEMO or cmd not in DATA_CACHED:
        return None
    try:
        with open(os.path.join(DATA_CACHE_DIR, cmd), encoding="utf-8", errors="replace") as fh:
            return fh.read(4 * 1024 * 1024) or None
    except OSError:
        return None


def data_cache_write(cmd, out):
    """Guarda la salida de una orden de DATA_CACHED (solo para ti, y solo si ha cambiado)."""
    if SIMULATE or DEMO or cmd not in DATA_CACHED or not out:
        return
    path = os.path.join(DATA_CACHE_DIR, cmd)
    try:
        with open(path, encoding="utf-8", errors="replace") as fh:
            if fh.read(4 * 1024 * 1024 + 1) == out:
                return
    except OSError:
        pass
    try:
        os.makedirs(DATA_CACHE_DIR, mode=0o700, exist_ok=True)
        fd = os.open(path + ".nuevo", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(out)
        os.replace(path + ".nuevo", path)
    except OSError:
        pass


def run_quick(args, callback, env=None, timeout=180):
    """Comando sin sudo ni preguntas, en segundo plano. callback(rc, salida) en la interfaz."""
    def work():
        try:
            res = subprocess.run(script_cmd(*args), stdin=subprocess.DEVNULL,
                                 stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                 env=script_env(**(env or {})), timeout=timeout)
            out = res.stdout.decode("utf-8", "replace")
            if res.returncode == 0 and len(args) == 1 and not env:
                data_cache_write(args[0], out)
            once(callback, res.returncode, out)
        except Exception as exc:  # noqa: BLE001 - cualquier fallo se muestra como error
            once(callback, 1, "ERROR|%s" % exc)
    threading.Thread(target=work, daemon=True).start()


def run_quick_input(args, text, callback, timeout=60):
    """Como run_quick, con text por la entrada del comando (un token: en la línea de órdenes se vería
    con ps)."""
    def work():
        try:
            res = subprocess.run(script_cmd(*args), input=text.encode(), stdout=subprocess.PIPE,
                                 stderr=subprocess.STDOUT, env=script_env(), timeout=timeout)
            once(callback, res.returncode, res.stdout.decode("utf-8", "replace"))
        except Exception as exc:  # noqa: BLE001 - cualquier fallo se muestra como error
            once(callback, 1, "ERROR|%s" % exc)
    threading.Thread(target=work, daemon=True).start()


# Botones del visor de un proyecto (el cargado y los de Docker) que se pueden ocultar y ordenar:
# clave, nombre e icono. ⋮ (el último) y los propios de Docker (Versiones de PHP, Arrancar o Parar) se ven siempre.
# Unlink, solo en el proyecto cargado. Correo y Terminal no son de ningún proyecto: van en el menú lateral. Los iconos
# de Actualizar, Log y Unlink, los elegidos en Apariencia (visor_spec)
VISOR_BUTTONS = [("web", "Abrir web", ("logo", "globo")), ("vscode", "VS Code", ("vscode", "text-editor-symbolic")),
                 ("repo", "Repositorio", ("logo", "github")),
                 ("filezilla", "FileZilla", ("logo", "filezilla")),
                 ("pma", "phpMyAdmin", ("logo", "phpmyadmin")), ("panel", "Panel", ("logo", "wordpress")),
                 ("docker", "Docker", ("logo", "docker")), ("compartir", "Compartir", ("logo", "cloudflare")),
                 ("log", "Log", ("logo", "log")), ("actualizar", "Actualizar", ("logo", "actualizar")),
                 ("imagenes", "Imágenes de producción", ("logo", "imagenes")),
                 ("carpeta", "Abrir carpeta", ("icono", "nexum-carpeta-symbolic")),
                 ("exportar", "Exportar", ("icono", "nexum-exportar-symbolic")),
                 ("limpiar", "Limpiar caché", ("icono", "nexum-limpiar-symbolic")),
                 ("unlink", "Unlink", ("icono", "nexum-unlink-1-symbolic"))]
# Las opciones del menú ⋮ que hacen lo mismo que un botón: con él a la vista, no salen en el menú (nv_visible_options)
VISOR_MENU = {"carpeta": ("Abrir la carpeta",), "exportar": ("Exportar proyecto…",), "limpiar": ("Limpiar caché…",),
              "imagenes": ("Imágenes de producción…", "Descargar de producción las imágenes que faltan…")}
# (los que de partida no se ven: se añaden al visor en Personalizar los botones)
VISOR_HIDDEN_NEW = {"carpeta", "exportar", "limpiar"}
# Los visores, cada uno con sus botones (cuáles se ven y en qué orden): el de la barra de arriba (con el visor arriba de
# Apariencia), el de Proyectos y el de cada proyecto de Docker. El estilo y los tamaños son de todos
VISORS = [("arriba", "Arriba"), ("proyectos", "Proyectos"), ("docker", "Docker")]
# (los que solo tiene el proyecto cargado: el visor de Docker no los lleva)
LOADED_ONLY = {"docker", "actualizar", "unlink", "exportar"}
# Apariencia: dos iconos a elegir (de Reicon) para Actualizar, Log y Unlink
VISOR_ICON_CHOICES = {"actualizar": ("nexum-actualizar-1-symbolic", "nexum-actualizar-2-symbolic"),
                      "log": ("nexum-log-1-symbolic", "nexum-log-2-symbolic"),
                      "unlink": ("nexum-unlink-1-symbolic", "nexum-unlink-2-symbolic")}


def db_name_guess(folder):
    """El nombre que se propone para la BBDD nueva de un proyecto: el último tramo de su carpeta, lo que va después del
    último «_» (los guiones y los puntos cuentan como «_»): dob-wordpress-panaderia → panaderia."""
    base = re.sub(r"[^a-z0-9_]", "_", folder.strip().lower()).strip("_")
    return (base.rsplit("_", 1)[-1] or base)[:40]


def visor_icon(key):
    """El icono elegido en Apariencia para Actualizar, Log o Unlink."""
    return VISOR_ICON_CHOICES[key][look_conf()["iconos"].get(key, 1) - 1]


def visor_spec(key):
    """El icono de un botón del visor (VISOR_BUTTONS), con el elegido en Apariencia para los que se pueden cambiar."""
    if key in VISOR_ICON_CHOICES:
        return ("icono", visor_icon(key))
    return next(i for k, _n, i in VISOR_BUTTONS if k == key)
# Configuración, Seguridad entre webs: qué es, en cinco puntos (el mismo texto en el Mac)
CROSS_SITE_HELP = [
    ("dialog-warning-symbolic", "El problema",
     "Mientras trabajas, el navegador tiene abierta tu sesión en tus proyectos (el panel de WordPress, el de "
     "PrestaShop…). Cualquier otra web que abras a la vez podría mandarles a escondidas un formulario o una "
     "petición, y el navegador la enviaría con tu sesión: crear un administrador, cambiar una contraseña, borrar "
     "productos…"),
    ("security-high-symbolic", "Lo que hace la barrera",
     "Apache rechaza lo que llega a tus proyectos desde otra web, salvo abrir una página con un enlace normal. Lo "
     "que hagas dentro del propio proyecto, o escribiendo su dirección, funciona igual."),
    ("dialog-information-symbolic", "Cuándo apagarla",
     "Al probar una pasarela de pago (Redsys, PayPal, Stripe…): al acabar el pago, el banco te devuelve a la "
     "tienda mandando un formulario desde su web, y la barrera lo para (sale «Otra web ha intentado mandar algo a "
     "esta»). Apágala mientras pruebas los pagos y vuelve a encenderla al acabar."),
    ("emblem-ok-symbolic", "Webs permitidas",
     "Las de confianza, como el ERP de tu empresa, que te lleva a tu back office o a tu tienda con un formulario: "
     "añádelas en «Webs permitidas» y la barrera las deja pasar (también sus iframes y sus peticiones) sin "
     "apagarla. *.empresa.com vale para todos sus subdominios. Pon solo webs tuyas o de confianza."),
    ("network-workgroup-symbolic", "Dónde se aplica",
     "En todas tus versiones de PHP (localhost, web.local, los dominios falseados y los vhosts de los proyectos) y en "
     "el Apache de Docker. Al cambiarla se recargan, si están en marcha."),
]

BUTTON_STYLES = [("nombre", "Icono y nombre en horizontal (solo en el visor clásico)"),
                 ("icono", "Solo el icono (cuadrado)"), ("grande", "Icono y nombre (cuadrado)")]
# Lado del cuadrado (px) de los estilos icono y grande: el de cada uno si no se ha elegido otro
BUTTON_SIZES = {"icono": 44, "grande": 88}
BUTTON_SIZE_MIN, BUTTON_SIZE_MAX = 32, 128
# (con el nombre debajo hace falta algo más de sitio)
BUTTON_SIZE_NAMED = 72
BUTTONS_FILE = os.path.join(LOG_DIR, "botones-visor")
# Visor arriba (Apariencia): sus botones, cuadrados y con el nombre debajo, siempre de este lado (px) y con el
# icono de este tamaño, para que no crezcan con el tamaño elegido para el visor de Proyectos. Se pueden agrandar
# hasta TOP_VISOR_MAX (Personalizar los botones: «Tamaño arriba»), con el icono y el nombre a la par (top_visor_sizes)
TOP_VISOR_SIDE, TOP_VISOR_ICON = 56, 20
TOP_VISOR_MAX = 80
# Al abrir la ventana se busca una versión nueva el primer arranque de cada día y, después, cada tantos
UPDATE_EVERY = 4
# Versión nueva del programa: otra búsqueda al volver a la ventana si hace más de esto (s) de la última, y
# cada tanto con el programa abierto (s)
UPDATE_RECHECK = 30 * 60
UPDATE_RECHECK_OPEN = 4 * 3600
# (en la simulacion no se escribe nada: lo elegido vale mientras la ventana siga abierta)
_buttons_sim = {}


def _buttons_pick(raw):
    """order (todas las claves, en su orden) y hidden (las que no se ven) de lo guardado de un visor."""
    keys = [k for k, _n, _i in VISOR_BUTTONS]
    raw = raw if isinstance(raw, dict) else {}
    order = []
    for k in raw.get("order", []) if isinstance(raw.get("order"), list) else []:
        if k in keys and k not in order:
            order.append(k)
    # (los que no estaban en lo guardado, como un botón nuevo: detrás del que les precede en VISOR_BUTTONS; Unlink, que
    # antes no se elegía e iba al final, al final. Los de VISOR_HIDDEN_NEW, nuevos, sin verse: se añaden si se quiere)
    hidden_new = {k for k in VISOR_HIDDEN_NEW if k not in order}
    for i, k in enumerate(keys):
        if k not in order and k == "unlink":
            order.append(k)
        elif k not in order:
            before = [b for b in keys[:i] if b in order]
            order.insert(order.index(before[-1]) + 1 if before else 0, k)
    hidden = {k for k in raw.get("hidden", []) if k in keys} if isinstance(raw.get("hidden"), list) else set()
    return order, hidden | hidden_new


def buttons_conf(visor=None):
    """style (BUTTON_STYLES), size, arriba y, en visores, order y hidden de cada visor (VISORS). Con visor, además
    order y hidden de ese, arriba del todo (lo que lee nv_place_buttons). En el fichero, order y hidden de arriba del
    todo son los de Proyectos (los de antes, que valían para todos: son los de partida de los demás)."""
    conf = dict(_buttons_sim)
    if not conf:
        try:
            with open(BUTTONS_FILE, encoding="utf-8") as fh:
                conf = json.loads(fh.read(8000))
        except (OSError, ValueError):
            conf = {}
    if not isinstance(conf, dict):
        conf = {}
    saved = conf.get("visores") if isinstance(conf.get("visores"), dict) else {}
    visors = {}
    for key, _name in VISORS:
        order, hidden = _buttons_pick(saved.get(key) if key != "proyectos" and key in saved else conf)
        visors[key] = {"order": order, "hidden": hidden}
    style = conf.get("style") if conf.get("style") in [k for k, _t in BUTTON_STYLES] else "nombre"
    size = conf.get("size")
    if not isinstance(size, int) or not BUTTON_SIZE_MIN <= size <= BUTTON_SIZE_MAX:
        size = BUTTON_SIZES.get(style, BUTTON_SIZES["icono"])
    top = conf.get("arriba")
    if not isinstance(top, int) or not TOP_VISOR_SIDE <= top <= TOP_VISOR_MAX:
        top = TOP_VISOR_SIDE
    out = {"style": style, "size": size, "arriba": top, "visores": visors}
    if visor is not None:
        out.update(visors[visor])
    return out


def top_visor_sizes(side):
    """Visor arriba de side px de lado: (tamaño del icono, letras del nombre que caben)."""
    grow = max(0, side - TOP_VISOR_SIDE)
    return TOP_VISOR_ICON + grow // 2, 9 + grow // 6


def buttons_save(conf):
    v = conf["visores"]
    data = {"order": v["proyectos"]["order"], "hidden": sorted(v["proyectos"]["hidden"]), "style": conf["style"],
            "size": conf["size"], "arriba": conf.get("arriba", TOP_VISOR_SIDE),
            "visores": {k: {"order": v[k]["order"], "hidden": sorted(v[k]["hidden"])} for k, _n in VISORS if k != "proyectos"}}
    if SIMULATE:
        _buttons_sim.clear()
        _buttons_sim.update(data)
        return
    os.makedirs(LOG_DIR, mode=0o700, exist_ok=True)
    with open(BUTTONS_FILE + ".nuevo", "w", encoding="utf-8") as fh:
        json.dump(data, fh)
    os.replace(BUTTONS_FILE + ".nuevo", BUTTONS_FILE)


def project_repo_url(folder):
    """La web del repositorio de la carpeta (su remote origin, de .git/config, sin ejecutar git): (dirección,
    servidor) o None. Solo https o ssh, sin usuario ni contraseña en la dirección (nunca se enseña un token)."""
    git = os.path.join(folder, ".git")
    try:
        if os.path.isfile(git):
            # (un worktree o un submódulo: .git es un fichero con «gitdir: <carpeta>»)
            with open(git, encoding="utf-8", errors="replace") as fh:
                m = re.match(r"gitdir:\s*(.+)", fh.read(4096).strip())
            if not m:
                return None
            git = os.path.join(folder, m.group(1).strip())
        with open(os.path.join(git, "config"), encoding="utf-8", errors="replace") as fh:
            text = fh.read(200000)
    except OSError:
        return None
    url, inside = "", False
    for line in text.splitlines():
        line = line.strip()
        if line.startswith("["):
            inside = re.fullmatch(r'\[\s*remote\s+"origin"\s*\]', line) is not None
        elif inside:
            m = re.fullmatch(r"url\s*=\s*(.+)", line)
            if m:
                url = m.group(1).strip().strip('"')
                break
    m = (re.fullmatch(r"(?:https?|ssh|git\+ssh)://(?:[^@/]*@)?([A-Za-z0-9.-]+)(?::\d+)?/(.+?)(?:\.git)?/?", url)
         or re.fullmatch(r"(?:[A-Za-z0-9._-]+@)?([A-Za-z0-9.-]+):(?!/)(.+?)(?:\.git)?/?", url))
    if not m or not re.fullmatch(r"[A-Za-z0-9._~/-]+", m.group(2)) or ".." in m.group(2).split("/"):
        return None
    host = m.group(1).lower()
    return "https://%s/%s" % (host, m.group(2)), host


def repo_button(folder, opener, cls="nv-proyecto-btn"):
    """Botón del visor que abre el repositorio del proyecto en el navegador, con opener (la ventana: open_uri).
    None si no tiene repositorio: el botón ni sale."""
    got = project_repo_url(folder)
    if not got:
        return None
    url, host = got
    github = host == "github.com" or host.endswith(".github.com")
    b = nv_button(logo("github" if github else "globo", 18), "GitHub" if github else "Repositorio",
                  "Abrir el repositorio: %s" % url, lambda *_: opener(url), cls)
    b.nv_logo = "github" if github else "globo"
    return b


# FileZilla: el botón del visor abre FileZilla con el sitio de su Gestor de sitios elegido para cada proyecto (y la
# carpeta del proyecto a la izquierda). Nexum solo lee el Gestor de sitios (sin las contraseñas, que se quedan en
# FileZilla) y apunta qué sitio es de cada proyecto en FILEZILLA_FILE ({proyecto: ruta del sitio, «0/Carpeta/Sitio»})
FILEZILLA_FILE = os.path.join(LOG_DIR, "filezilla-sitios")
# (el de apt y el de Flatpak, cada uno con su configuración)
FILEZILLA_FLATPAK = "org.filezillaproject.Filezilla"
_filezilla_sim = {}


def filezilla_cmd():
    """Cómo se abre FileZilla y dónde está su Gestor de sitios: (orden, sitemanager.xml), o None si no está."""
    exe = shutil.which("filezilla")
    if exe:
        return [exe], os.path.join(GLib.get_user_config_dir(), "filezilla", "sitemanager.xml")
    for base in ("/var/lib/flatpak", os.path.expanduser("~/.local/share/flatpak")):
        if os.path.exists(os.path.join(base, "exports", "bin", FILEZILLA_FLATPAK)):
            return (["flatpak", "run", FILEZILLA_FLATPAK],
                    os.path.expanduser("~/.var/app/%s/config/filezilla/sitemanager.xml" % FILEZILLA_FLATPAK))
    return None


def filezilla_sites(path):
    """Los sitios del Gestor de sitios de FileZilla: [{path, name, folder, host, user, proto}], en su orden. path
    es lo que entiende «filezilla -c»: «0/» y las carpetas y el nombre, con «/» y «\\» escapados. Sin contraseñas."""
    import xml.etree.ElementTree as ET
    try:
        if os.path.islink(path) or os.path.getsize(path) > 8 * 1024 * 1024:
            return []
        root = ET.parse(path).getroot().find("Servers")
    except (OSError, ET.ParseError):
        return []
    protos = {"0": "FTP", "1": "SFTP", "3": "FTPS", "4": "FTPES", "6": "FTP"}
    out = []

    def esc(text):
        return text.replace("\\", "\\\\").replace("/", "\\/")

    def walk(node, folders):
        for child in node if node is not None else []:
            if child.tag == "Folder":
                walk(child, folders + [(child.text or "").strip()])
            elif child.tag == "Server":
                name = (child.findtext("Name") or "").strip()
                if not name:
                    continue
                out.append({"path": "0/" + "/".join(esc(f) for f in folders + [name]), "name": name,
                            "folder": "/".join(folders), "host": (child.findtext("Host") or "").strip(),
                            "user": (child.findtext("User") or "").strip(),
                            "proto": protos.get((child.findtext("Protocol") or "0").strip(), "FTP")})
    walk(root, [])
    return out


def filezilla_links():
    """{proyecto: ruta del sitio} de FILEZILLA_FILE."""
    if SIMULATE:
        return dict(_filezilla_sim)
    data = _json_file(FILEZILLA_FILE)
    return {k: v for k, v in data.items() if isinstance(k, str) and isinstance(v, str)} if isinstance(data, dict) else {}


def filezilla_link_save(project, site_path):
    """Apunta (o con None, olvida) el sitio de FileZilla de un proyecto."""
    links = filezilla_links()
    if site_path:
        links[project] = site_path
    else:
        links.pop(project, None)
    if SIMULATE:
        _filezilla_sim.clear()
        _filezilla_sim.update(links)
        return
    os.makedirs(LOG_DIR, mode=0o700, exist_ok=True)
    with open(FILEZILLA_FILE + ".nuevo", "w", encoding="utf-8") as fh:
        json.dump(links, fh)
    os.replace(FILEZILLA_FILE + ".nuevo", FILEZILLA_FILE)


def filezilla_guess(project, sites):
    """El sitio que más se parece al proyecto por su nombre (o su servidor), o None: el mismo nombre, uno que
    contiene al otro o el que comparte más palabras (de 3 letras o más)."""
    import unicodedata

    def plain(text):
        # (sin tildes: «Panadería» es «panaderia»)
        return "".join(c for c in unicodedata.normalize("NFKD", text.lower()) if not unicodedata.combining(c))

    def norm(text):
        return re.sub(r"[^a-z0-9]+", "", plain(text))

    def words(text):
        return {w for w in re.split(r"[^a-z0-9]+", plain(text)) if len(w) >= 3}
    short = short_project_name(project)
    me, mine = norm(short), words(short) - {"www", "com", "es", "dev", "wordpress", "prestashop"}
    if not me:
        return None
    best, score = None, 0
    for s in sites:
        them = norm(s["name"])
        if them == me:
            return s["path"]
        n = 3 if them and (me in them or them in me) else 0
        n = max(n, 2 if me in norm(s["host"]) else 0)
        n = max(n, len(mine & words(s["name"] + " " + s["host"])) and 1)
        if n > score:
            best, score = s["path"], n
    return best


# Nombres que no caben debajo del icono en los botones cuadrados: su forma corta
SQUARE_SHORT_NAMES = {"phpMyAdmin": "PMA", "Imágenes de producción": "Imágenes", "Abrir carpeta": "Carpeta",
                      "Limpiar caché": "Caché"}


def square_name(name, avail, max_chars, *classes):
    """El nombre de un botón cuadrado (debajo de su icono): entero si cabe (en avail píxeles con esa letra y en las
    max_chars letras de su etiqueta, que corta lo que pasa) y, si no, su forma corta (SQUARE_SHORT_NAMES), si tiene."""
    if name in SQUARE_SHORT_NAMES and (len(name) > max_chars
                                       or label(name, *classes).get_preferred_width()[1] > avail):
        return SQUARE_SHORT_NAMES[name]
    return name


# Iconos en color (Apariencia): los de los botones de acción, del color de lo que hacen; los demás que no tienen color
# propio, uno de los del logotipo de Nexum, al azar (el mismo icono, el mismo color mientras la ventana está abierta)
ICON_TINTS = {}
for _tint, _names in (
        ("verde", ("media-playback-start", "system-run", "emblem-ok", "object-select", "list-add", "folder-new")),
        ("rojo", ("media-playback-stop", "process-stop", "user-trash", "user-trash-full", "window-close", "dialog-error",
                  "list-remove", "nexum-unlink-1", "nexum-unlink-2", "media-eject")),
        ("azul", ("view-refresh", "software-update-available", "system-software-install", "document-send", "go-up",
                  "go-down", "nexum-actualizar-1", "nexum-actualizar-2", "document-save", "folder-download")),
        ("naranja", ("document-edit", "text-editor", "edit-clear-all", "edit-undo")),
        ("amarillo", ("dialog-password", "starred", "dialog-warning", "channel-insecure")),
        ("morado", ("insert-link", "web-browser", "network-workgroup", "network-wired", "network-server",
                    "network-transmit-receive", "folder-remote")),
        ("turquesa", ("utilities-terminal", "edit-copy", "nexum-log-1", "nexum-log-2", "text-x-generic",
                      "document-open-recent", "drive-multidisk", "drive-harddisk"))):
    for _n in _names:
        ICON_TINTS[_n + "-symbolic"] = _tint
_nexum_tints = {}


def php_tint(php, installed):
    """(1.60.19) El color de la etiqueta de una versión de PHP en Proyectos: uno de los 5 del logotipo de Nexum, por
    su puesto entre las versiones que tienen algún proyecto (installed), de menor a mayor (la misma versión, siempre
    el mismo color; con 5 o menos, cada una el suyo)."""
    def key(v):
        return tuple(int(p) if p.isdigit() else 0 for p in v.split("."))
    order = sorted(set(installed) | {php}, key=key)
    return "nv-php-%d" % (order.index(php) % 5)


def tint_icon(img, name):
    """Con los iconos en color (Apariencia), el icono de un botón en el color de su función o, si no tiene, en uno
    de los colores del logotipo de Nexum."""
    if not isinstance(name, str) or not look_conf()["color"]:
        return img
    t = ICON_TINTS.get(name)
    if t is None:
        import random
        t = _nexum_tints.setdefault(name, "nexum-%d" % random.randrange(5))
    return css(img, "nv-tinta-" + t)


def button_icon(spec, size):
    if spec[0] == "logo":
        return logo(spec[1], size)
    if spec[0] == "vscode":
        code = vscode_app()
        if code is not None and code.get_icon() is not None:
            img = Gtk.Image.new_from_gicon(code.get_icon(), Gtk.IconSize.BUTTON)
            img.set_pixel_size(size)
            return img
    return tint_icon(icon(spec[1], size), spec[1])


# Consumo de Nexum y sus servicios (el visor de arriba): los procesos de cada parte, leídos de /proc
USAGE_GROUPS = [("ventana", "Nexum Dev Stack (la ventana y sus tareas)"), ("lampp", "LAMPP (Apache, MariaDB y PHP-FPM)"),
                ("docker", "Docker sin root y sus contenedores"), ("mailpit", "Mailpit (correo de pruebas)"),
                ("tunel", "Túnel de Cloudflare")]


def usage_group(pid, argv, cgroup, own):
    """A qué parte de Nexum es un proceso (None: a ninguna). Sin los hijos: esos van con su padre."""
    first = argv[0] if argv else ""
    if pid == own:
        return "ventana"
    if first.startswith("/opt/lampp") or (first in ("/bin/sh", "sh") and len(argv) > 1 and argv[1].startswith("/opt/lampp")):
        return "lampp"
    if os.path.basename(first) == "mailpit" and "/mailpit/" in first:
        return "mailpit"
    if "nexum-tunel" in argv or first in (os.path.join(LOG_DIR, "tunel", "cloudflared"),
                                          os.path.join(LOG_DIR_OLD, "tunel", "cloudflared")):
        return "tunel"
    # Docker sin root: dockerd y los suyos en su servicio de usuario y cada contenedor en su scope
    if "user@%d.service" % os.getuid() in cgroup and ("/docker.service" in cgroup or "/docker-" in cgroup):
        return "docker"
    return None


class UsageMeter:
    """CPU y memoria de Nexum y sus servicios juntos: la CPU, en % de todo el equipo (todos los núcleos
    son el 100 %), entre una lectura y la anterior; la memoria, la PSS de cada proceso (lo que de verdad
    ocupa, sin contar dos veces lo compartido) o, si no se puede leer (los de root), lo suyo sin lo
    compartido."""

    def __init__(self):
        self.prev, self.when, self.known = {}, None, {}
        self.tick = os.sysconf("SC_CLK_TCK")
        self.page = os.sysconf("SC_PAGE_SIZE")
        self.cpus = os.cpu_count() or 1
        self.total = 0
        try:
            with open("/proc/meminfo") as fh:
                self.total = int(next(l for l in fh if l.startswith("MemTotal:")).split()[1]) * 1024
        except (OSError, StopIteration, ValueError):
            pass

    @staticmethod
    def read(path, mode="r"):
        try:
            with open(path, mode) as fh:
                return fh.read()
        except OSError:
            return None

    def sample(self):
        own = os.getpid()
        procs, known, seen = {}, self.known, {}
        for name in os.listdir("/proc"):
            if not name.isdigit():
                continue
            pid = int(name)
            stat = self.read("/proc/%d/stat" % pid)
            if stat is None:
                continue
            f = stat[stat.rfind(")") + 2:].split()
            # (su orden y su parte no cambian: se leen una vez por proceso, con su hora de inicio)
            key = (pid, f[19])
            if key not in known:
                raw = self.read("/proc/%d/cmdline" % pid, "rb")
                if raw is None:
                    continue
                argv = [a.decode("utf-8", "replace") for a in raw.split(b"\0") if a]
                known[key] = (argv, usage_group(pid, argv, self.read("/proc/%d/cgroup" % pid) or "", own))
            argv, group = known[key]
            seen[key] = known[key]
            procs[pid] = {"ppid": int(f[1]), "cpu": int(f[11]) + int(f[12]), "argv": argv, "group": group}
        self.known = seen
        # Los hijos van con su padre (los PHP-FPM de LAMPP, las tareas de la ventana: solo las suyas)
        for _pid, pr in procs.items():
            q, depth = pr["ppid"], 0
            while pr["group"] is None and q in procs and depth < 6:
                g = procs[q]["group"]
                if g and (g != "ventana" or any("nexum.sh" in a or "lvm-instalador" in a for a in pr["argv"])):
                    pr["group"] = g
                q, depth = procs[q]["ppid"], depth + 1
        now = time.monotonic()
        out = {k: [0.0, 0] for k, _t in USAGE_GROUPS}
        for pid, pr in procs.items():
            if not pr["group"]:
                continue
            if self.when is not None and pid in self.prev:
                out[pr["group"]][0] += max(0, pr["cpu"] - self.prev[pid])
            mem = None
            roll = self.read("/proc/%d/smaps_rollup" % pid)
            if roll:
                m = re.search(r"^Pss:\s+(\d+) kB", roll, re.M)
                mem = int(m.group(1)) * 1024 if m else None
            if mem is None:
                # (residente sin lo compartido: los hijos de Apache comparten casi todo con su padre)
                statm = self.read("/proc/%d/statm" % pid)
                mem = max(0, int(statm.split()[1]) - int(statm.split()[2])) * self.page if statm else 0
            out[pr["group"]][1] += mem
        span = (now - self.when) if self.when else 0
        self.prev = {pid: pr["cpu"] for pid, pr in procs.items() if pr["group"]}
        self.when = now
        for k in out:
            out[k][0] = 100.0 * out[k][0] / self.tick / span / self.cpus if span > 0 else None
        return out


def docker_own(name):
    """¿Es un contenedor de Nexum (los que acepta docker-contenedor)? Los de los proyectos (de antes y
    del Apache de Docker), las MariaDB comunes, el Apache de Docker y su phpMyAdmin."""
    return bool(re.fullmatch(r"nexum-[a-z0-9]([a-z0-9-]{0,38}[a-z0-9])?-((php|db|pma)-\d{1,3}|php\d{2})", name)
                or re.fullmatch(r"nexum-(web|pma|mariadb-\d{1,2}-\d{1,2})", name))


def smooth_scroll(sw, target=0.0, ms=320):
    """Lleva una ventana con desplazamiento a esa altura poco a poco (como al deslizar)."""
    adj = sw.get_vadjustment()
    start, t0 = adj.get_value(), time.monotonic()
    if abs(start - target) < 1:
        return

    def step():
        k = min(1.0, (time.monotonic() - t0) * 1000 / ms)
        adj.set_value(start + (target - start) * (1 - (1 - k) ** 3))
        return k < 1.0
    GLib.timeout_add(15, step)


def tunnel_state():
    """El túnel de Cloudflare abierto (tunel-abrir): url, target (la dirección local), folder y expires.
    None si no hay ninguno o su proceso ya no está."""
    try:
        with open(os.path.join(LOG_DIR, "tunel", "estado"), encoding="utf-8") as fh:
            st = json.load(fh)
        pid = int(st["pid"])
        with open("/proc/%d/cmdline" % pid, "rb") as fh:
            if b"nexum-tunel" not in fh.read():
                return None
        return st if st.get("url") and int(st.get("expires", 0)) > time.time() else None
    except (OSError, ValueError, KeyError, TypeError):
        return None


def project_admin(folder):
    """(tipo, carpeta del panel) de un proyecto: wp-admin en WordPress y, en PrestaShop, su carpeta de
    administración (cada tienda la llama de una forma; se reconoce por lo que tiene)."""
    if os.path.isfile(os.path.join(folder, "wp-config.php")) and os.path.isdir(os.path.join(folder, "wp-admin")):
        return "wp", "wp-admin"
    try:
        names = sorted(os.listdir(folder), key=lambda n: (not n.lower().startswith("admin"), n))
    except OSError:
        return "", ""
    for n in names:
        d = os.path.join(folder, n)
        if re.fullmatch(r"[A-Za-z0-9_-]+", n) and not os.path.islink(d) and os.path.isdir(d) \
                and os.path.isfile(os.path.join(d, "index.php")) \
                and any(os.path.isfile(os.path.join(d, f)) for f in ("ajax-tab.php", "get-file-admin.php")):
            return "ps", n
    return "", ""


# Administrador de pruebas de los paneles (Configuración, nexum admin-pruebas): su correo, que es también el
# usuario, y su contraseña, en ~/.nexum/admin-pruebas; sin ellos, local@local.test con la contraseña local. Lo
# mismo que comprueba el script: un correo solo ASCII de hasta 60 caracteres y una contraseña de 4 a 64 de
# TEST_ADMIN_PASS_CHARS (sin comillas, barra invertida, espacios, $ ni `)
TEST_ADMIN_FILE = os.path.join(DEMO, "admin-pruebas") if DEMO else os.path.join(LOG_DIR, "admin-pruebas")
TEST_ADMIN_MAIL_RX = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}", re.ASCII)
TEST_ADMIN_PASS_RX = re.compile(r"[A-Za-z0-9._@%+=:,!#*?-]{4,64}", re.ASCII)
TEST_ADMIN_PASS_CHARS = ". _ - @ % + = : , ! # * ?"


def test_admin_mail_ok(mail):
    return len(mail) <= 60 and TEST_ADMIN_MAIL_RX.fullmatch(mail) is not None


def test_admin_pass_ok(password):
    return TEST_ADMIN_PASS_RX.fullmatch(password) is not None


def test_admin_conf():
    """El administrador de pruebas de ahora: (correo, contraseña, si es uno propio). Solo del fichero si es
    normal y tuyo (sin seguir enlaces) y si lo que lleva vale; si no, local@local.test con local."""
    mail = password = ""
    try:
        fd = os.open(TEST_ADMIN_FILE, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        with os.fdopen(fd, encoding="utf-8", errors="replace") as f:
            st = os.fstat(f.fileno())
            if stat.S_ISREG(st.st_mode) and st.st_uid == os.getuid():
                for line in f.read(65536).splitlines():
                    k, _, v = line.partition("=")
                    if k == "correo":
                        mail = v
                    elif k == "clave":
                        password = v
    except OSError:
        pass
    if test_admin_mail_ok(mail) and test_admin_pass_ok(password):
        return mail, password, True
    return "local@local.test", "local", False


def nexum_icon_uri():
    """El icono de Nexum (el de tu carpeta o el del paquete) como data: para una página; "" sin él."""
    for path in (os.path.expanduser("~/.local/share/icons/nexum.png"), "/usr/share/icons/hicolor/256x256/apps/nexum.png"):
        try:
            with open(path, "rb") as fh:
                data = fh.read(2 * 1024 * 1024)
        except OSError:
            continue
        if data.startswith(b"\x89PNG"):
            return "data:image/png;base64," + base64.b64encode(data).decode()
    return ""


def login_page(title, project, action, fields, panel, kind=None):
    """Página de acceso al panel de un proyecto con el administrador de pruebas ya escrito: un
    formulario que va a la pantalla de acceso del proyecto; solo hay que pulsar Entrar. Con el logo
    de Nexum encima del cuadro y el de WordPress o PrestaShop (kind wp o ps) junto al título."""
    e = html.escape
    icon = nexum_icon_uri()
    top = '<img class="nexum" src="%s" alt="Nexum">' % icon if icon else ""
    brand = {"wp": "wordpress", "ps": "prestashop"}.get(kind)
    mark = ('<svg class="marca" viewBox="0 0 24 24" aria-hidden="true"><path fill="%s" d="%s"/></svg>'
            % (LOGO_COLORS[brand][0], LOGO_PATHS[brand])) if brand else ""
    rows, hidden = "", ""
    for name, value, text in fields:
        if text:
            kind = "password" if name in ("pwd", "passwd") else "text"
            rows += ('<label>%s<input type="%s" name="%s" value="%s" autocomplete="off"></label>'
                     % (e(text), kind, e(name), e(value)))
        else:
            hidden += '<input type="hidden" name="%s" value="%s">' % (e(name), e(value))
    return """<!doctype html><html lang="es"><head><meta charset="utf-8">
<meta name="referrer" content="no-referrer"><title>%(title)s · %(project)s</title>
<style>
:root { color-scheme: light dark; --bg: #f4f4f6; --card: #fff; --line: #d8d8dc; --muted: #6b6b72; --accent: #2a7ae2; }
@media (prefers-color-scheme: dark) { :root { --bg: #1e1e20; --card: #2a2a2d; --line: #444; --muted: #a0a0a6; } }
body { margin: 0; min-height: 100vh; display: flex; flex-direction: column; align-items: center; justify-content: center;
       gap: 18px; padding: 16px; box-sizing: border-box; background: var(--bg); font: 15px/1.45 system-ui, "Ubuntu", sans-serif; }
img.nexum { width: 72px; height: 72px; }
h1 { display: flex; align-items: center; gap: 9px; }
svg.marca { width: 24px; height: 24px; flex: none; }
form { background: var(--card); border: 1px solid var(--line); border-radius: 12px; padding: 28px 32px;
       width: min(380px, calc(100vw - 32px)); box-sizing: border-box; }
h1 { font-size: 19px; margin: 0 0 4px; } p { margin: 0 0 18px; color: var(--muted); font-size: 13px; }
label { display: block; font-size: 13px; color: var(--muted); margin-bottom: 14px; }
input[type=text], input[type=password] { display: block; width: 100%%; box-sizing: border-box; margin-top: 4px;
       padding: 8px 10px; font: inherit; border: 1px solid var(--line); border-radius: 8px; background: transparent; }
button { width: 100%%; margin-top: 6px; padding: 10px; font: inherit; font-weight: 600; color: #fff;
         background: var(--accent); border: 0; border-radius: 8px; cursor: pointer; }
small { display: block; margin-top: 14px; color: var(--muted); font-size: 12px; }
</style></head><body>
%(top)s<form method="post" action="%(action)s">
<h1>%(mark)s%(title)s</h1><p>%(project)s · administrador de pruebas de este equipo</p>
%(rows)s%(hidden)s<button type="submit" autofocus>Entrar</button>
<small>Si no entra, el panel normal está en <a href="%(panel)s">%(panel)s</a>.</small>
</form></body></html>""" % {"title": e(title), "project": e(project or "proyecto"), "action": e(action),
                            "rows": rows, "hidden": hidden, "panel": e(panel),
                            "top": top, "mark": mark}


def serve_once(page, seconds=20):
    """Sirve una página en 127.0.0.1 (puerto libre y ruta al azar) y la devuelve: una sola vez (tras la primera
    respuesta, se cierra) y como mucho 20 s, para que nadie más del equipo la pueda pedir después. Por http y no
    como fichero: el Firefox de snap no puede abrir ficheros de /tmp ni de las carpetas ocultas. None si no se
    puede."""
    body = page.encode("utf-8")
    path = "/acceso-%s" % os.urandom(8).hex()
    served = threading.Event()

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path != path or served.is_set():
                self.send_error(404)
                return
            served.set()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("Referrer-Policy", "no-referrer")
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *_):
            pass
    try:
        srv = http.server.HTTPServer(("127.0.0.1", 0), Handler)
    except OSError:
        return None
    srv.timeout = 1
    end = time.time() + min(seconds, 20)

    def work():
        while time.time() < end and not served.is_set():
            srv.handle_request()
        srv.server_close()
    threading.Thread(target=work, daemon=True).start()
    return "http://127.0.0.1:%d%s" % (srv.server_address[1], path)


def parse_lines(out):
    return [line.split("|") for line in out.splitlines() if "|" in line]


def read_progress(path):
    """Como _read_progress, pero una línea rara (un nombre de fichero con |) no rompe la tarea."""
    try:
        return _read_progress(path)
    except (ValueError, IndexError):
        return None


def _read_progress(path):
    """Interpreta el archivo de progreso del script (mismo calculo que progress_screen).
    Devuelve dict o None si aun no ha empezado."""
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            lines = f.read().splitlines()
    except OSError:
        return None
    starts = [i for i, l in enumerate(lines) if l.startswith("I|")]
    if not starts:
        return None
    first = lines[starts[-1]].split("|")
    k, n, name, started = (rec(first, "progreso", x) for x in ("k", "n", "name", "started"))
    section = lines[starts[-1]:]
    parts = [l.split("|", 1)[1] for l in section if l.startswith("C|")]
    parts = parts[-1].split(";") if parts else []
    steps = [l for l in section if l.startswith("S|")]
    pct, cur, what, mode, done, total = 0, 0, "", "", 0, 0
    if steps:
        f = steps[-1].split("|")
        cur, frm, to, what, mode, file, total, t0 = (rec(f, "progreso", x) for x in
                                                     ("step", "from", "to", "what", "mode", "file", "total", "started"))
        cur, frm, to = int(cur or 0), int(frm or 0), int(to or 0)
        done = 0
        try:
            if mode == "lines":
                done = count_lines(file)
            elif mode == "bytes":
                done = os.path.getsize(file)
            elif mode == "time":
                done = int(time.time()) - int(t0 or 0)
            elif mode == "fdpos":
                with open(file, encoding="ascii", errors="replace") as fh:
                    done = next((int(l.split()[1]) for l in fh if l.startswith("pos:")), 0)
            elif mode == "percent":
                # (solo los últimos 8000 bytes: el registro de una compilación crece hasta varios MB)
                with open(file, "rb") as fh:
                    fh.seek(max(0, os.fstat(fh.fileno()).st_size - 8000))
                    tail = fh.read()[-8000:].decode("utf-8", "replace").splitlines()[-40:]
                found = [m.group(1) for m in (re.match(r"^\[ *(\d+)%\]", t) for t in tail) if m]
                done = int(found[-1]) if found else 0
        except (OSError, ValueError):
            done = 0
        frac = 0
        if mode and int(total or 0) > 0:
            frac = min(done * 1000 // int(total), 990)
        pct = frm + (to - frm) * frac // 1000
    results = [l.split("|") for l in lines if l.startswith("R|")]
    finished = any(l.startswith("R|") for l in section)
    if finished:
        pct, cur = 100, 999
    return {"k": int(k or 1), "n": int(n or 1), "name": name, "started": int(started or 0),
            "parts": parts, "cur": cur, "what": what, "pct": pct, "mode": mode,
            "done": done, "total": int(total or 0),
            "results": [(rec(r, "progreso", "what"), rec(r, "progreso", "rc")) for r in results if len(r) > 2]}


# (count_lines: de cada fichero, lo ya contado: su inodo, hasta dónde, cuántos saltos de línea y si acababa en uno)
_LINES_SEEN = {}


def count_lines(file):
    """Líneas de un fichero como «sum(1 for _ in fh)» (la última, aunque no acabe en salto), contando solo lo que
    ha crecido desde la vez anterior: la tarea lo mira cada segundo y el fichero (un SQL que se carga, una lista)
    puede ser muy grande. Si encoge o es otro fichero, desde el principio."""
    with open(file, "rb") as fh:
        st = os.fstat(fh.fileno())
        ino, pos, nl, ends = _LINES_SEEN.get(file, (None, 0, 0, True))
        if ino != (st.st_dev, st.st_ino) or st.st_size < pos:
            pos, nl, ends = 0, 0, True
        fh.seek(pos)
        while True:
            chunk = fh.read(1 << 20)
            if not chunk:
                break
            nl += chunk.count(b"\n")
            pos += len(chunk)
            ends = chunk.endswith(b"\n")
    _LINES_SEEN[file] = ((st.st_dev, st.st_ino), pos, nl, ends)
    return nl + (0 if ends else 1)


def item_folder(item):
    """Carpeta (lampp-<carpeta>) de un elemento del plan, como item_folder del script."""
    kind, _, name = item.partition(":")
    return name.rsplit(".", 1)[0] if kind == "rehacer" else name


# Caché de descargas de las pilas propias (nexum descargas)
DL_CACHE_DIR = "/var/cache/nexum-stack"


def downloads_cache_size():
    """Ficheros de la caché de descargas y lo que ocupan (sin sus .sha256)."""
    n = size = 0
    try:
        with os.scandir(DL_CACHE_DIR) as it:
            for e in it:
                if e.is_file(follow_symlinks=False) and not e.name.endswith(".sha256"):
                    n += 1
                    size += e.stat(follow_symlinks=False).st_size
    except OSError:
        pass
    return n, size


def copies_size():
    """Ficheros de las copias de seguridad (~/nexum-backups, con sus subcarpetas) y lo que ocupan. Las de
    root que no se pueden leer no cuentan."""
    n = size = 0
    for root, _dirs, files in os.walk(COPIES_DIR):
        for name in files:
            try:
                st = os.lstat(os.path.join(root, name))
            except OSError:
                continue
            n += 1
            size += st.st_size
    return n, size


def fmt_size(n):
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1024 or unit == "GB":
            return ("%d %s" % (n, unit)) if unit == "B" else \
                ("%.1f %s" % (n, unit)).replace(".", ",")
        n /= 1024


MONTHS = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto",
          "septiembre", "octubre", "noviembre", "diciembre"]


def fmt_month(date):
    """2026-12-31 -> diciembre de 2026"""
    try:
        y, m = date.split("-")[:2]
        return "%s de %s" % (MONTHS[int(m) - 1], y)
    except (ValueError, IndexError):
        return date


def fmt_day(date):
    """2026-10-21 -> 21 de octubre de 2026"""
    try:
        y, m, d = date.split("-")[:3]
        return "%d de %s de %s" % (int(d), MONTHS[int(m) - 1], y)
    except (ValueError, IndexError):
        return date


def release_tag(sec):
    """Etiqueta de un parche de PHP: de seguridad (php.net lo marca así: corrige vulnerabilidades)
    o solo de errores"""
    if sec == "1":
        tag = label("Parche de seguridad", "etiqueta-parche", "seguridad-parche")
        tag.set_tooltip_text("Parche de seguridad")
    else:
        tag = label("Corrección de errores", "etiqueta-parche", "dim-label")
        tag.set_tooltip_text("Corrige errores")
    return tag


def branch_release(f):
    """Fecha y marca de seguridad del último parche de una línea B"""
    return rec(f, "gui-ramas", "date"), rec(f, "gui-ramas", "security")


def branch_state(f):
    """Estado en php.net de una linea B: (estado, fin del soporte activo, fin de seguridad)"""
    state, active_end, security_end = (rec(f, "gui-ramas", k) for k in ("php_state", "active_end", "security_end"))
    if not state:
        state = "stable" if rec(f, "gui-ramas", "supported") == "1" else "eol"
    return state, active_end, security_end


def state_pill(state, active_end, security_end):
    """Estado de una rama en su color (sin fondo): Estable, Solo seguridad o Sin soporte"""
    if state == "stable":
        pill = label("Estable", "estado", "estable")
        pill.set_tooltip_text("Con soporte completo"
                              + (" (hasta %s)" % fmt_month(active_end) if active_end else "")
                              + ". Es la mejor opción para proyectos nuevos.")
    elif state == "security":
        pill = label("Solo seguridad", "estado", "seguridad")
        pill.set_tooltip_text("Solo parches de seguridad"
                              + (" hasta %s" % fmt_month(security_end) if security_end else "")
                              + ". Sirve para proyectos que aún no funcionan con las estables.")
    else:
        pill = label("Sin soporte", "estado", "soporte-no")
        pill.set_tooltip_text("Sin parches"
                              + (" (desde %s)" % fmt_month(security_end) if security_end else "")
                              + ". Solo para proyectos antiguos.")
    return pill


def fmt_minutes(secs):
    return "menos de 1 min" if secs < 60 else "%d min" % ((secs + 30) // 60)


def fmt_clock(secs):
    """Tiempo transcurrido como un reloj: 0:42, 3:05, 1:02:10"""
    secs = int(secs)
    return ("%d:%02d:%02d" % (secs // 3600, secs // 60 % 60, secs % 60)) if secs >= 3600 else \
        "%d:%02d" % (secs // 60, secs % 60)


def time_left(elapsed, done, left):
    """Lo que queda, al ritmo de hasta ahora (done % en elapsed segundos; quedan left %)."""
    if done < 3 or elapsed < 3:
        return "calculando lo que queda…"
    secs = int(elapsed * left / done)
    if secs < 60:
        return "quedan unos %d s" % max(5, (secs + 4) // 5 * 5)
    if secs < 90:
        return "queda 1 min"
    if secs < 3600:
        return "quedan unos %d min" % ((secs + 30) // 60)
    return "quedan unas %d h %02d min" % (secs // 3600, secs // 60 % 60)


class Console:
    """El registro de una tarea como lo pinta una terminal: \r vuelve al principio de la línea (las
    barras de las descargas se quedan en una línea que avanza), ESC[nA sube n líneas y ESC[K / ESC[2K
    las borran (docker pull), y las líneas seguidas que solo cambian en sus números y llevan un % se
    quedan en una sola, que va subiendo. Solo las últimas líneas se pueden reescribir: las de antes
    pasan al texto fijo."""
    LIVE = 80
    TOKEN = re.compile(r"\x1b\[([0-9;?]*)([A-Za-z])|\x1b[78()][0-9A-Za-z]?|\r\n|\r|\n|\x08")

    def __init__(self, buf):
        self.buf = buf
        self.fixed = 0            # caracteres del texto fijo (al principio del buffer)
        self.lines, self.row, self.col = [""], 0, 0

    def put(self, s):
        line = self.lines[self.row]
        if len(line) < self.col:
            line += " " * (self.col - len(line))
        self.lines[self.row] = line[:self.col] + s + line[self.col + len(s):]
        self.col += len(s)

    def newline(self):
        # Un contador (12 %, 13 %, …) en líneas seguidas: se queda la última
        if self.row > 0 and "%" in self.lines[self.row]:
            shape = re.sub(r"\d+(?:[.,]\d+)?", "#", self.lines[self.row].strip())
            if shape == re.sub(r"\d+(?:[.,]\d+)?", "#", self.lines[self.row - 1].strip()):
                del self.lines[self.row - 1]
                self.row -= 1
        self.row += 1
        self.col = 0
        if self.row == len(self.lines):
            self.lines.append("")

    def write(self, text):
        pos = 0
        for m in self.TOKEN.finditer(text):
            if m.start() > pos:
                self.put(text[pos:m.start()])
            pos = m.end()
            tok = m.group(0)
            if tok in ("\n", "\r\n"):
                self.newline()
            elif tok == "\r":
                self.col = 0
            elif tok == "\x08":
                self.col = max(0, self.col - 1)
            elif m.group(2):
                arg, cmd = m.group(1), m.group(2)
                n = int(arg) if arg.isdigit() else 1
                if cmd == "A":
                    self.row = max(0, self.row - n)
                elif cmd == "B":
                    self.row = min(len(self.lines) - 1, self.row + n)
                elif cmd == "G":
                    self.col = max(0, n - 1)
                elif cmd == "K":
                    line = self.lines[self.row]
                    self.lines[self.row] = "" if arg == "2" else " " * min(self.col, len(line)) + \
                        line[self.col:] if arg == "1" else line[:self.col]
        if pos < len(text):
            self.put(text[pos:])
        self.show()

    def show(self):
        frozen = []
        while self.row > self.LIVE:
            frozen.append(self.lines.pop(0))
            self.row -= 1
        live = "\n".join(self.lines)
        self.buf.delete(self.buf.get_iter_at_offset(self.fixed), self.buf.get_end_iter())
        # (los números con su lista ⟦ruta⟧ se escriben solo con el número, que lleva la ruta en su etiqueta)
        if frozen:
            self.fixed += lists_insert(self.buf, self.buf.get_end_iter(), "\n".join(frozen) + "\n")
        lists_insert(self.buf, self.buf.get_end_iter(), live)

    def text(self):
        return self.buf.get_text(self.buf.get_start_iter(), self.buf.get_end_iter(), False)


def fmt_age(secs):
    """Antigüedad aproximada: hace 5 min, hace 3 h, hace 12 días, hace 4 meses, hace 2 años."""
    if secs < 3600:
        return "hace %s" % plural(max(1, secs // 60), "min", "min")
    if secs < 86400:
        return "hace %s" % plural(secs // 3600, "hora", "horas")
    if secs < 60 * 86400:
        return "hace %s" % plural(secs // 86400, "día", "días")
    if secs < 365 * 86400:
        return "hace %s" % plural(secs // (30 * 86400), "mes", "meses")
    return "hace %s" % plural(secs // (365 * 86400), "año", "años")


# Tipo c de la fecha de una base: no se ha importado con nexum
DB_DATE_HELP = ("Fecha en la que cambiaron por última vez las tablas de la BBDD (al importarla "
                "desde phpMyAdmin, por ejemplo). Las que se suben desde esta versión guardan la "
                "fecha exacta de la importación.")


def db_date_text(when, kind):
    """Fecha de una base para su fila: la de su importación o la del último cambio de sus tablas."""
    if not when:
        return ""
    stamp = time.strftime("%d/%m/%Y a las %H:%M", time.localtime(when))
    age = fmt_age(max(0, int(time.time()) - when))
    return ("Importada el %s  ·  %s" if kind == "i" else
            "Tablas cambiadas el %s  ·  %s") % (stamp, age)
