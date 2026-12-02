#!/bin/bash
# Construye los dos scripts que se instalan y se publican a partir de sus fuentes, en src/:
#
#   src/linux/bash/NN-*.sh  ->  lvm-instalador.sh          (con src/linux/ventana/ y tunel.py)
#   src/mac/bash/NN-*.sh    ->  macos/lvm-instalador.sh    (con src/mac/ventana/ y tunel.py)
#
# El bash va por secciones, en el orden de su número. Una línea «#@incluir <fichero>» se cambia por ese
# fichero entero: de la carpeta del sistema (dentro de un heredoc: la ventana de Linux en Python, la del
# Mac en Swift y el proxy del túnel) o, con «comun/…», de src/comun: las funciones que son iguales en
# Linux y en Mac, una sola vez (cada una tiene que usarse en los dos). «#@incluir <carpeta>/» junta sus
# ficheros NN-*, en el orden de su número y con dos líneas en blanco entre uno y otro: las ventanas,
# en src/linux/ventana/ (cada apartado, una clase en su fichero) y src/mac/ventana/ (cada apartado en
# su fichero; AppModel, en una clase con sus propiedades y extensiones). El resultado sigue siendo un
# solo fichero, como siempre. «#@manual linux|mac», la última línea, pone detrás un exit y el manual
# (ayuda/: la página, su estilo, su código, la tipografía y las capturas de ese sistema; en el Mac, las de
# Linux que aún no tengan la suya) en un tar en base64, siempre igual para lo mismo (sin fechas ni dueños):
# lo saca «nexum manual».
#
# Uso: ./construir.sh                      rehace los dos scripts
#      ./construir.sh --comprobar          no escribe nada: falla si los scripts no son los de src/
#      ./construir.sh --ventana <fichero>  escribe en <fichero> la ventana de Linux entera (para
#                                          revisarla con ruff o comprobar que es Python válido)
#      ./construir.sh --ventana-mac <fich>  la del Mac entera (para compilarla con swiftc)
#
# Se edita en src/ y se construye. Los dos scripts siguen en el repositorio (los usan el paquete,
# publicar.sh y las pruebas), pero no se tocan a mano: la comprobación de GitHub lo detecta.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
mode=${1:-} out=${2:-}
case "$mode" in
    ""|--comprobar) ;;
    --ventana|--ventana-mac) [ -n "$out" ] || { echo "Uso: $0 $mode <fichero>" >&2; exit 2; } ;;
    *) echo "Uso: $0 [--comprobar | --ventana <fichero> | --ventana-mac <fichero>]" >&2; exit 2 ;;
esac

python3 -I - "$HERE" "$mode" "$out" << 'PY'
import glob, os, re, sys

root, mode, out_file = sys.argv[1:4]
TARGETS = [("src/linux", "lvm-instalador.sh"), ("src/mac", "macos/lvm-instalador.sh")]
INCLUDE = re.compile(r"#@incluir ((?:comun/[A-Za-z0-9_-]+/)?[A-Za-z0-9_.-]+/?)")
MANUAL = re.compile(r"#@manual (linux|mac)")
ORDERS_LINE = "#@ordenes"
NEWS_FILE = "src/comun/version/novedades.txt"
NEWS_HEADER = re.compile(r"^(?:\[(linux|mac)\] )?(\d+\.\d+(?:\.\d+)?) \(")
ORDERS_FILE = "src/comun/ordenes/ordenes.txt"
common_used = {}  # comun/… -> sistemas que lo incluyen


def news():
    """Las entradas de src/comun/version/novedades.txt, sin sus comentarios."""
    lines = [l for l in read(os.path.join(root, NEWS_FILE))[:-1].split("\n") if not l.startswith("#")]
    text = "\n".join(lines).strip("\n")
    entries = re.split(r"\n\n(?=(?:\[(?:linux|mac)\] )?\d+\.\d+(?:\.\d+)? \()", text)
    for e in entries:
        if not NEWS_HEADER.match(e):
            sys.exit("construir: %s: una entrada no empieza por «X.Y.Z (fecha)»: %s" % (NEWS_FILE, e.split("\n")[0]))
    m = NEWS_HEADER.match(entries[0])
    if m.group(1) or not re.fullmatch(r"\d+\.\d+\.\d+", m.group(2)):
        sys.exit("construir: %s: la primera entrada tiene que ser de los dos sistemas y con su X.Y.Z" % NEWS_FILE)
    return entries


def app_version():
    return NEWS_HEADER.match(news()[0]).group(2)


def news_for(so):
    """Las novedades de ese sistema, escapadas para ir dentro de las comillas de ABOUT_TEXT."""
    out = []
    for e in news():
        m = re.match(r"^\[(linux|mac)\] ", e)
        if m and m.group(1) != so:
            continue
        lines = []
        for line in e[len(m.group(0)) if m else 0:].split("\n"):
            mm = re.match(r"^\[(linux|mac)\] ", line)
            if mm and mm.group(1) != so:
                continue
            lines.append(line[len(mm.group(0)):] if mm else line)
        out.append("\n".join(lines))
    text = "\n\n".join(out)
    for a, b in (("\\", "\\\\"), ('"', '\\"'), ("$", "\\$"), ("`", "\\`")):
        text = text.replace(a, b)
    return text


def changes_markdown(text):
    """CHANGELOG.md: su cabecera y lo que da «novedades» con el script de Linux ya construido (solo ABOUT_TEXT,
    CHANGES_MD_PY y changes_text, en un bash aparte: el script entero tocaría ~/.nexum al arrancar)."""
    import subprocess
    about = re.search(r'^ABOUT_TEXT=".*?(?<!\\)"$', text, re.S | re.M)
    md_py = re.search(r"^CHANGES_MD_PY='.*?^'$", text, re.S | re.M)
    fn = re.search(r"^function changes_text\(\) \{\n.*?^\}$", text, re.S | re.M)
    if not (about and md_py and fn):
        sys.exit("construir: no se encuentran ABOUT_TEXT, CHANGES_MD_PY o changes_text en el script de Linux")
    res = subprocess.run(["bash", "-s"], input="\n".join((about.group(0), md_py.group(0), fn.group(0), "changes_text")) + "\n",
                         capture_output=True, text=True, encoding="utf-8", env={"PATH": os.environ.get("PATH", "/usr/bin:/bin"),
                                                                                  "LC_ALL": "C.UTF-8"})
    if res.returncode != 0 or not res.stdout.strip():
        sys.exit("construir: no se ha podido sacar CHANGELOG.md: %s" % res.stderr.strip()[-300:])
    head = read(os.path.join(root, "CHANGELOG.md")).split("\n")[:6]
    return "\n".join(head) + "\n" + res.stdout


def docs(version):
    """Los ficheros con la versión: (ruta, patrón, cambio, cuántas veces tiene que estar)."""
    return [("README.md", r"\*\*Versión actual: [0-9.]+\*\*", "**Versión actual: %s**" % version, 1),
            ("macos/README.md", r"\*\*Versión [0-9.]+\*\* \(la misma que la de Linux\)",
             "**Versión %s** (la misma que la de Linux)" % version, 1),
            ("macos/PRUEBA-VENTANA.md", r"(?<=versión )[0-9]+\.[0-9]+\.[0-9]+(?=\))|(?<=Instala la )[0-9]+\.[0-9]+\.[0-9]+"
             r"|(?<=nexum-mac-)[0-9]+\.[0-9]+\.[0-9]+(?=/)|(?<=# Nexum Dev Stack )[0-9]+\.[0-9]+\.[0-9]+", version, 4)]


def orders_table():
    """Las filas de src/comun/ordenes/ordenes.txt: (nombres, sistemas, contraseña, líneas de lo que hace)."""
    rows = []
    for n, line in enumerate(read(os.path.join(root, ORDERS_FILE))[:-1].split("\n"), 1):
        if line.startswith("#") or not line.strip():
            if rows and not line.strip():
                rows[-1][3].append("")
            continue
        if line.startswith("    "):
            if not rows:
                sys.exit("construir: %s:%d: lo que hace, sin orden encima" % (ORDERS_FILE, n))
            rows[-1][3].append(line[4:])
            continue
        parts = line.split(None, 2)
        if len(parts) != 3 or parts[1] not in ("ambos", "linux", "mac") \
                or not re.fullmatch(r"no|si|(cuando|salvo) .+", parts[2]):
            sys.exit("construir: %s:%d: no se entiende la orden: %s" % (ORDERS_FILE, n, line))
        rows.append((parts[0], parts[1], parts[2], []))
    for r in rows:
        while r[3] and not r[3][-1]:
            r[3].pop()
        if not r[3]:
            sys.exit("construir: %s: la orden %s no hace nada" % (ORDERS_FILE, r[0]))
    return rows


def orders(so):
    """Los dos case de ese sistema: el que pide antes la contraseña (tareas de la ventana) y el de las órdenes."""
    rows = [r for r in orders_table() if r[1] in ("ambos", so)]
    seen = {}
    for r in rows:
        for name in r[0].split("|"):
            if name in seen:
                sys.exit("construir: %s: %s está dos veces para %s" % (ORDERS_FILE, name, so))
            seen[name] = r
    if rows[-1][0] != "*":
        sys.exit("construir: %s: la última orden tiene que ser * (la que no se conoce)" % ORDERS_FILE)
    sudo = "{ sudo_first || exit 130; }"
    out = ["# Tareas de la ventana (LVM_TAREA=1): lo que cambia algo pide la contraseña de administrador antes de",
           "# empezar, no a mitad (si se cancela, no se ha hecho nada). Lo que nunca la necesita, sin pedirla.",
           "# (los dos case salen de src/comun/ordenes/ordenes.txt, con construir.sh: se cambian allí)",
           'if [ "${LVM_TAREA:-}" == 1 ]; then', '    case "$1" in']
    free = [name for r in rows if r[2] == "no" for name in r[0].split("|")]
    line = ""
    for name in free:
        if line and len(line) + len(name) > 100:
            out.append("        %s) ;;" % line)
            line = ""
        line += ("|" if line else "") + name
    if line:
        out.append("        %s) ;;" % line)
    for r in rows:
        if r[2].startswith("cuando "):
            out.append("        %s) %s && %s ;;" % (r[0], r[2][7:], sudo))
        elif r[2].startswith("salvo "):
            out.append("        %s) %s || %s ;;" % (r[0], r[2][6:], sudo))
    out += ["        *) sudo_first || exit 130 ;;", "    esac", "fi", "", 'case "$1" in']
    for r in rows:
        if len(r[3]) == 1:
            out.append("    %s) %s ;;" % (r[0], r[3][0]))
        else:
            out.append("    %s)" % r[0])
            out += [("        " + b) if b else "" for b in r[3]]
            out.append("        ;;")
    out.append("esac")
    return "\n".join(out)


def orders_check(so, text):
    """Cada función que llama una orden de ese sistema tiene que estar en su script."""
    defined = set(re.findall(r"^\s*function ([A-Za-z_][A-Za-z0-9_]*)\(\)", text, re.M))
    missing = set()
    for r in orders_table():
        if r[1] not in ("ambos", so):
            continue
        for b in r[3]:
            if b.lstrip().startswith("#"):
                continue
            code = re.sub(r"\"[^\"]*\"|'[^']*'", " ", b)
            missing |= {w for w in re.findall(r"(?<![\w$.-])[a-z][a-z0-9]*(?:_[a-z0-9]+)+(?![\w-])", code) if w not in defined}
    if missing:
        sys.exit("construir: en %s, órdenes de %s llaman a lo que no hay: %s" % (ORDERS_FILE, so, ", ".join(sorted(missing))))


def read(path):
    body = open(path, encoding="utf-8", newline="").read()
    if not body.endswith("\n"):
        sys.exit("construir: %s no acaba en salto de línea" % path)
    return body


def read_folder(path):
    """Los NN-* de una carpeta, en orden, con dos líneas en blanco entre uno y otro (sin el último salto). Una
    línea «# @registros» (Python) o «// @registros» (Swift) se cambia por los campos de registros.txt."""
    names = sorted(os.listdir(path))
    pieces = [n for n in names if re.fullmatch(r"[0-9][0-9]-[A-Za-z0-9_.-]+", n)]
    if not pieces or len(pieces) != len(names):
        sys.exit("construir: en %s solo van ficheros NN-*: %s" % (path, ", ".join(sorted(set(names) - set(pieces))) or "no hay"))
    text = "\n\n\n".join(read(os.path.join(path, n))[:-1] for n in pieces)
    lines = text.split("\n")
    for marker, gen in (("# @registros", records_python), ("// @registros", records_swift)):
        if lines.count(marker) > 1:
            sys.exit("construir: en %s, «%s» más de una vez" % (path, marker))
        if marker in lines:
            lines[lines.index(marker)] = gen()
    return "\n".join(lines)


RECORDS_FILE = "src/comun/ordenes/registros.txt"


def records():
    """{orden: {letra: [campos]}} de src/comun/ordenes/registros.txt"""
    out = {}
    for n, line in enumerate(read(os.path.join(root, RECORDS_FILE))[:-1].split("\n"), 1):
        if not line.strip() or line.startswith("#"):
            continue
        parts = line.split()
        if len(parts) < 3 or not re.fullmatch(r"[a-z][a-z0-9-]*", parts[0]) or not re.fullmatch(r"[A-Z]", parts[1]) \
                or not all(re.fullmatch(r"[a-z][a-z0-9_]*", f) for f in parts[2:]) or len(set(parts[2:])) != len(parts) - 2:
            sys.exit("construir: %s:%d: no se entiende: %s" % (RECORDS_FILE, n, line))
        if parts[1] in out.setdefault(parts[0], {}):
            sys.exit("construir: %s:%d: %s %s dos veces" % (RECORDS_FILE, n, parts[0], parts[1]))
        out[parts[0]][parts[1]] = parts[2:]
    return out


def records_python():
    out = ["# Los campos de las líneas del script, por su nombre (de src/comun/ordenes/registros.txt, con",
           "# construir.sh: se cambian allí). rec(f, orden, nombre): ese campo de la línea f, «» si no viene", "REC = {"]
    for cmd, letters in records().items():
        out.append("    %r: {" % cmd)
        for letter, fields in letters.items():
            out.append("        %r: {%s}," % (letter, ", ".join("%r: %d" % (f, i) for i, f in enumerate(fields, 1))))
        out.append("    },")
    out += ["}", "", "", "def rec(f, orden, name):",
            '    """El campo <name> de la línea f (ya partida por |) de <orden>; «» si la línea no lo trae"""',
            "    i = REC[orden][f[0]][name]", '    return f[i] if i < len(f) else ""']
    return "\n".join(out)


def records_swift():
    camel = lambda s, up: "".join(w.capitalize() if (k or up) else w for k, w in enumerate(re.split(r"[-_]", s)))
    out = ["/// Los campos de las líneas del script, por su nombre (de src/comun/ordenes/registros.txt, con",
           "/// construir.sh: se cambian allí): field(f, Rec.GuiDocker.P.slug)", "enum Rec {"]
    for cmd, letters in records().items():
        out.append("    enum %s {" % camel(cmd, True))
        for letter, fields in letters.items():
            out.append("        enum %s { static let %s }" % (letter, ", ".join("%s = %d" % (camel(f, False), i)
                                                                         for i, f in enumerate(fields, 1))))
        out.append("    }")
    out.append("}")
    return "\n".join(out)


def manual(so):
    """El manual de ese sistema, después de un exit: un tar sin fechas ni dueños, en base64 dentro de un heredoc."""
    import base64, io, tarfile
    base = os.path.join(root, "ayuda")
    names = ["index.html", "estilo.css", "manual.js", "img/nexum.png"]
    names += sorted("fuentes/" + n for n in os.listdir(os.path.join(base, "fuentes")))
    linux = sorted(os.listdir(os.path.join(base, "img", "linux")))
    if so == "linux":
        names += ["img/linux/" + n for n in linux]
    else:
        mac = sorted(os.listdir(os.path.join(base, "img", "mac"))) if os.path.isdir(os.path.join(base, "img", "mac")) else []
        names += ["img/mac/" + n for n in mac] + ["img/linux/" + n for n in linux if n not in mac]
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w", format=tarfile.USTAR_FORMAT) as tar:
        dirs = set()
        for name in names:
            parts = name.split("/")[:-1]
            for i in range(1, len(parts) + 1):
                d = "/".join(parts[:i])
                if d not in dirs:
                    dirs.add(d)
                    info = tarfile.TarInfo(d)
                    info.type, info.mode, info.mtime = tarfile.DIRTYPE, 0o755, 0
                    tar.addfile(info)
            data = open(os.path.join(base, name), "rb").read()
            info = tarfile.TarInfo(name)
            info.size, info.mode, info.mtime = len(data), 0o644, 0
            tar.addfile(info, io.BytesIO(data))
    b64 = base64.b64encode(buf.getvalue()).decode()
    body = "\n".join(b64[i:i + 76] for i in range(0, len(b64), 76))
    return ("# (el script acaba aquí: lo de abajo es el manual, que saca «nexum manual»)\nexit\n"
            ": <<'NEXUM_MANUAL'\n" + body + "\nNEXUM_MANUAL")


def build(src):
    parts = sorted(glob.glob(os.path.join(root, src, "bash", "[0-9][0-9]-*.sh")))
    if not parts:
        sys.exit("construir: no hay secciones en %s/bash" % src)
    out = []
    used = set()
    glue = False
    for path in parts:
        text = open(path, encoding="utf-8", newline="").read()
        if not text.endswith("\n"):
            sys.exit("construir: %s no acaba en salto de línea" % path)
        for line in text[:-1].split("\n"):
            if line == ORDERS_LINE:
                out.append(orders(os.path.basename(src)))
                continue
            if line == "#@version":
                out.append('APP_VERSION="%s"' % app_version())
                continue
            if line == "#@novedades":
                glue = True
                out.append(news_for(os.path.basename(src)))
                continue
            if glue:
                # (las novedades acaban justo antes de la comilla que cierra ABOUT_TEXT, sin salto de línea)
                if line != '"':
                    sys.exit("construir: en %s, detrás de #@novedades tiene que ir la comilla que cierra ABOUT_TEXT" % path)
                out[-1] += '"'
                glue = False
                continue
            mm = MANUAL.fullmatch(line)
            if mm:
                out.append(manual(mm.group(1)))
                continue
            m = INCLUDE.fullmatch(line)
            if m:
                name = m.group(1)
                if name.startswith("comun/"):
                    inc = os.path.join(root, "src", name)
                    common_used.setdefault(name, set()).add(src)
                else:
                    inc = os.path.join(root, src, name)
                out.append(read_folder(inc) if name.endswith("/") else read(inc)[:-1])
                used.add(name.rstrip("/"))
            else:
                out.append(line)
    # (un fichero que no se incluye en ningún sitio es un error: se habría perdido sin avisar)
    loose = {os.path.basename(p) for p in glob.glob(os.path.join(root, src, "*")) if os.path.basename(p) != "bash"} - used
    if loose:
        sys.exit("construir: en %s hay ficheros que no se incluyen: %s" % (src, ", ".join(sorted(loose))))
    return "\n".join(out) + "\n"


if mode in ("--ventana", "--ventana-mac"):
    text = read_folder(os.path.join(root, "src", "linux" if mode == "--ventana" else "mac", "ventana")) + "\n"
    with open(out_file, "w", encoding="utf-8", newline="") as f:
        f.write(text)
    sys.exit(0)

bad = []
built = {}
for src, dst in TARGETS:
    built[dst] = build(src)
# Lo de src/comun, en los dos sistemas: si solo lo usa uno, va en la carpeta de ese sistema
common = {os.path.relpath(p, os.path.join(root, "src")) for p in glob.glob(os.path.join(root, "src", "comun", "*", "*.sh"))}
for name in sorted(common | set(common_used)):
    users = common_used.get(name, set())
    if len(users) != len(TARGETS):
        sys.exit("construir: %s se usa en %s: lo común tiene que ir en Linux y en Mac"
                 % (name, " y ".join(sorted(users)) or "ningún sistema"))
# (después de lo común: si falta una pieza, ese es el aviso que sirve)
for src, dst in TARGETS:
    orders_check(os.path.basename(src), built[dst])
for src, dst in TARGETS:
    text = built[dst]
    path = os.path.join(root, dst)
    try:
        old = open(path, encoding="utf-8", newline="").read()
    except FileNotFoundError:
        old = None
    if mode == "--comprobar":
        if old != text:
            bad.append(dst)
        continue
    if old != text:
        tmp = path + ".nuevo"
        with open(tmp, "w", encoding="utf-8", newline="") as f:
            f.write(text)
        os.chmod(tmp, 0o755)
        os.replace(tmp, path)
        print("construido: %s" % dst)
    else:
        print("sin cambios: %s" % dst)
# Los ficheros con la versión y CHANGELOG.md, como los de src/comun/version/novedades.txt
version = app_version()
expected = {}
for name, pattern, repl, count in docs(version):
    text = read(os.path.join(root, name))
    new, n = re.subn(pattern, repl, text)
    if n != count:
        sys.exit("construir: en %s se esperaba la versión %d veces y está %d" % (name, count, n))
    expected[name] = new
expected["CHANGELOG.md"] = changes_markdown(built["lvm-instalador.sh"])
for name, text in expected.items():
    path = os.path.join(root, name)
    old = read(path)
    if mode == "--comprobar":
        if old != text:
            bad.append(name)
    elif old != text:
        with open(path + ".nuevo", "w", encoding="utf-8", newline="") as f:
            f.write(text)
        os.replace(path + ".nuevo", path)
        print("al día: %s" % name)
if bad:
    print("construir: %s no %s lo de src/ (edita en src/ y ejecuta ./construir.sh)"
          % (" y ".join(bad), "es" if len(bad) == 1 else "son"), file=sys.stderr)
    sys.exit(1)
if mode == "--comprobar":
    print("Los dos scripts son los de src/")
PY
