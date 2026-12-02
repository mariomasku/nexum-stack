# Para la ventana: E|enlace|carpeta a la que apunta, W|direccion con la que se abre el proyecto
# cargado (project_web_url), P|carpeta|base de datos|.php-version|tipo|tecnologia por cada proyecto (base
# leida de wp-config.php, PrestaShop o .env; tipo ps o wp; tecnologia, la de su logotipo: tech) y
# R|base|carpeta recordadas (los campos, por su nombre: src/comun/ordenes/registros.txt)
function gui_projects() {
    local link=$(project_link) cur url

    # Sin vhost: se creara web.local al cargar el primer proyecto (cuarto campo N)
    if [ -z "$link" ]; then
        echo "E|$PROJECT_VHOST||N"
    else
        # (sin proyecto cargado, el enlace apunta a la pagina vacia: carpeta vacia para la ventana)
        cur=$(readlink "$HTDOCS_DIR/$link" | sed 's:/*$::' | grep -vxF "$EMPTY_PROJECT")
        echo "E|$link|$cur"
        url=$([ -n "$cur" ] && project_web_url "${cur##*/}")
        [ -n "$url" ] && echo "W|$url/"
    fi
    [ -d "$HTDOCS_DIR" ] || return 1
    python3 -I - "$HTDOCS_DIR" <<'EOF'
import json, os, re, sys
root = sys.argv[1]


def tech(path, kind):
    """Con qué está hecho (su logotipo en las ventanas): WordPress y PrestaShop (su tipo); con composer.json, Laravel,
    Drupal, Magento, Joomla, Symfony, CodeIgniter o CakePHP; con package.json, el marco que traiga (Astro, Next.js,
    Nuxt, Gatsby, Remix, Angular, Svelte, Solid, Qwik, NestJS, Vue, Preact, React, Express o Vite) o Node; si no,
    PHP o HTML por sus ficheros. Vacío si no se sabe. Solo lee ficheros: no ejecuta nada"""
    if kind in ("wp", "ps"):
        return {"wp": "wordpress", "ps": "prestashop"}[kind]
    isf = lambda rel: os.path.isfile(os.path.join(path, rel))
    isd = lambda rel: os.path.isdir(os.path.join(path, rel))
    def keys(rel, sections):
        try:
            if not isf(rel) or os.path.getsize(os.path.join(path, rel)) > 2000000:
                return set()
            with open(os.path.join(path, rel), encoding="utf-8", errors="replace") as f:
                data = json.loads(f.read(400000))
        except (OSError, ValueError):
            return set()
        out = set()
        for s in sections:
            if isinstance(data, dict) and isinstance(data.get(s), dict):
                out |= set(data[s])
        return out
    req = keys("composer.json", ("require", "require-dev"))
    if isf("artisan") or "laravel/framework" in req:
        return "laravel"
    if "drupal/core" in req or "drupal/core-recommended" in req or isf("core/lib/Drupal.php"):
        return "drupal"
    if any(k.startswith("magento/") for k in req) or isf("app/etc/env.php"):
        return "magento"
    if isf("libraries/src/Version.php") and isd("administrator"):
        return "joomla"
    if "symfony/framework-bundle" in req or (isf("bin/console") and isf("symfony.lock")):
        return "symfony"
    if "codeigniter4/framework" in req or isf("system/CodeIgniter.php") or isf("system/core/CodeIgniter.php"):
        return "codeigniter"
    if "cakephp/cakephp" in req or isf("bin/cake.php"):
        return "cakephp"
    if isf("package.json"):
        deps = keys("package.json", ("dependencies", "devDependencies"))
        for dep, name in (("astro", "astro"), ("next", "nextdotjs"), ("nuxt", "nuxtdotjs"), ("gatsby", "gatsby"),
                          ("@remix-run/react", "remix"), ("@remix-run/node", "remix"), ("@angular/core", "angular"),
                          ("@sveltejs/kit", "svelte"), ("svelte", "svelte"), ("solid-js", "solid"),
                          ("@builder.io/qwik", "qwik"), ("@nestjs/core", "nestjs"), ("vue", "vuedotjs"),
                          ("preact", "preact"), ("react", "react"), ("express", "express"), ("vite", "vite")):
            if dep in deps:
                return name
        return "node"
    try:
        names = os.listdir(path)
    except OSError:
        return ""
    if isf("composer.json") or any(n.endswith(".php") for n in names):
        return "php"
    if any(n.endswith((".html", ".htm")) for n in names):
        return "html5"
    return ""


rules = [
    ("wp-config.php", r"""^[ \t]*define\(\s*['"]DB_NAME['"]\s*,\s*['"]([^'"]+)"""),
    ("app/config/parameters.php", r"""['"]database_name['"]\s*=>\s*['"]([^'"]+)"""),
    ("config/settings.inc.php", r"""define\(\s*['"]_DB_NAME_['"]\s*,\s*['"]([^'"]+)"""),
    (".env", r"""^\s*DB_DATABASE\s*=\s*["']?([^"'\s#]+)"""),
]
for name in sorted(os.listdir(root), key=str.lower):
    path = os.path.join(root, name)
    # Un nombre con | o saltos de linea romperia las lineas que lee la ventana
    if name.startswith(".") or re.search(r"[|\x00-\x1f]", name) or os.path.islink(path) \
            or not os.path.isdir(path):
        continue
    db = ""
    for rel, rx in rules:
        try:
            if not os.path.isfile(os.path.join(path, rel)) or os.path.getsize(os.path.join(path, rel)) > 2000000:
                raise OSError("no es un fichero normal")
            with open(os.path.join(path, rel), errors="replace") as f:
                m = re.search(rx, f.read(), re.M)
        except OSError:
            continue
        if m:
            db = m.group(1)
            break
    # Solo nombres de base validos (la configuracion la trae el proyecto)
    if not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_-]{0,63}", db):
        db = ""
    ver = ""
    try:
        if not os.path.isfile(os.path.join(path, ".php-version")) or os.path.getsize(os.path.join(path, ".php-version")) > 2000000:
            raise OSError("no es un fichero normal")
        with open(os.path.join(path, ".php-version")) as f:
            ver = re.sub(r"[^0-9.]", "", f.read().strip())[:16]
    except OSError:
        pass
    # Tipo: ps (tienda PrestaShop, como is_prestashop) o wp (WordPress)
    kind = ""
    if "prestashop" in name.lower() or os.path.isdir(os.path.join(path, "src/PrestaShopBundle")) \
            or os.path.isfile(os.path.join(path, "classes/PrestaShopAutoload.php")):
        kind = "ps"
    elif os.path.isfile(os.path.join(path, "wp-config.php")) or \
            os.path.isdir(os.path.join(path, "wp-includes")):
        kind = "wp"
    print("P|%s|%s|%s|%s|%s" % (name, db, ver, kind, tech(path, kind)))
EOF
    [ -f "$PROJECTS_FILE" ] && grep -E '^[A-Za-z0-9_][A-Za-z0-9_-]*=[^|]+$' "$PROJECTS_FILE" | sed 's/^\([^=]*\)=/R|\1|/'
    # V|base|version|carpeta: los vinculos de una version (sin carpeta: desvinculada en esa version)
    [ -f "$PROJECTS_FILE" ] && grep -E '^[A-Za-z0-9_][A-Za-z0-9_-]*@[A-Za-z0-9._-]+=[^|]*$' "$PROJECTS_FILE" \
        | sed 's/^\([^@]*\)@\([^=]*\)=/V|\1|\2|/'
    return 0
}
