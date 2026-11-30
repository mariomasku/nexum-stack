#!/bin/bash
# FileZilla en el visor del proyecto: el botón abre FileZilla con el sitio del Gestor de sitios elegido para el
# proyecto (-c) y su carpeta (-a). Nexum solo lee el Gestor de sitios (sin contraseñas) y apunta en
# ~/.nexum/filezilla-sitios qué sitio es de cada proyecto. Uso: filezilla.sh <script>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
if grep -q "^let ERROR_LOG = " "$SRC"; then
    check "Mac: «filezilla» en la lista de botones, detrás de «repo», con su logotipo" 'grep -qF "(\"vscode\", \"VS Code\"), (\"repo\", \"Repositorio\")," "$SRC" && [ "$(grep -A1 "^let VISOR_BUTTONS:" "$SRC" | tail -1 | tr -d " ")" == "(\"filezilla\",\"FileZilla\")," ] && grep -qF "    case \"filezilla\": return .logo(\"filezilla\")" "$SRC"'
    check "Mac: con un orden guardado de antes, sale detrás de su anterior (no al final)" '! grep "^let VISOR_LATE_KEYS" "$SRC" | grep -q filezilla && grep -qF "if let before = keys[..<i].last(where: { order.contains(\$0) }), let at = order.firstIndex(of: before) {" "$SRC"'
    check "Mac: el logotipo (Simple Icons, CC0) en trazos que entiende LogoShape (M, L, C y Z), su color y su contorno" 'grep -qF "    \"filezilla\": \"M 23.999 1.861 L 23.999 0.803 C " "$SRC" && grep -qF "\"filezilla\": hexColor(0xBF0000)," "$SRC" && grep -qF "    \"filezilla\": (0, 0, 24, 24)," "$SRC" && grep -oP "^    \"filezilla\": \"\K[^\"]+" "$SRC" | python3 -I -c "
import sys
t = sys.stdin.read().split()
n = {\"M\": 2, \"L\": 2, \"C\": 6, \"Z\": 0}
i = 0
while i < len(t):
    c = t[i]
    assert c in n, c
    [float(x) for x in t[i + 1:i + 1 + n[c]]]
    i += 1 + n[c]
assert t.count(\"Z\") >= 2
"'
    check "Mac: el mismo fichero que Linux, y en la simulación no se escribe" 'grep -qF "let FILEZILLA_FILE = LOG_DIR + \"/filezilla-sitios\"" "$SRC" && grep -qF "    if SIMULATE { return true }" "$SRC" && grep -qF "    if !SIMULATE, let data = FileManager.default.contents(atPath: FILEZILLA_FILE)," "$SRC" && grep -qF "try data.write(to: URL(fileURLWithPath: FILEZILLA_FILE), options: .atomic)" "$SRC"'
    check "Mac: FileZilla.app en /Applications o ~/Applications; el Gestor de sitios en ~/.config o Application Support" 'grep -qF "let FILEZILLA_APPS: [String] = [\"/Applications/FileZilla.app\", NSHomeDirectory() + \"/Applications/FileZilla.app\"]" "$SRC" && grep -qF "app + \"/Contents/MacOS/filezilla\"" "$SRC" && grep -qF "NSHomeDirectory() + \"/.config/filezilla/sitemanager.xml\"," "$SRC" && grep -qF "NSHomeDirectory() + \"/Library/Application Support/FileZilla/sitemanager.xml\"]" "$SRC"'
    check "Mac: el XML, con XMLDocument sin entidades externas; ni enlaces ni más de 8 MB; sin leer contraseñas" 'grep -qF "XMLDocument(data: data, options: [.nodeLoadExternalEntitiesNever])" "$SRC" && grep -qF "!= FileAttributeType.typeSymbolicLink," "$SRC" && grep -qF "size.intValue <= 8 * 1024 * 1024," "$SRC" && ! sed -n "/^func filezillaSites(/,/^func filezillaShown(/p" "$SRC" | grep -q "Pass"'
    check "Mac: la ruta del sitio como la de -c: «0/», carpetas y nombre, con «\\» y «/» escapados; los protocolos de Linux" 'grep -qF "out.append(FileZillaSite(path: \"0/\" + parts.joined(separator: \"/\"), name: name," "$SRC" && grep -qF "return s.replacingOccurrences(of: \"\\\\\", with: \"\\\\\\\\\").replacingOccurrences(of: \"/\", with: \"\\\\/\")" "$SRC" && grep -qF "[\"0\": \"FTP\", \"1\": \"SFTP\", \"3\": \"FTPS\", \"4\": \"FTPES\", \"6\": \"FTP\"]" "$SRC"'
    check "Mac: adivina el sitio como Linux (sin tildes, nombre corto, mismas palabras de 3 letras, sin www/com/es/dev…)" 'grep -qF "s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()" "$SRC" && grep -qF "let short: String = shortProjectName(project)" "$SRC" && grep -qF "words(short).subtracting([\"www\", \"com\", \"es\", \"dev\", \"wordpress\", \"prestashop\"])" "$SRC" && grep -qF "if them == me { return s.path }" "$SRC"'
    check "Mac: se abre por Launch Services (open -n): instancia nueva, sin esperar, con -c, -a y -s" 'grep -qF "conf.createsNewApplicationInstance = true" "$SRC" && grep -qF "NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: app), configuration: conf)" "$SRC" && grep -qF "var args: [String] = [\"-c\", s]" "$SRC" && grep -qF "if hasFolder { args += [\"-a\", folder] }" "$SRC" && grep -qF "filezillaOpen(app, [\"-s\"])" "$SRC"'
    check "Mac: en la simulación, solo un aviso (no se abre nada)" 'sed -n "/^    func filezilla(_ name: String, folder: String, choose: Bool = false) {/,/^    }/p" "$SRC" > "$TMPBASE/fz.$$"; a=$(grep -n "if SIMULATE {" "$TMPBASE/fz.$$" | cut -d: -f1); b=$(grep -n "filezillaOpen(app, args)" "$TMPBASE/fz.$$" | cut -d: -f1); grep -q "toast(\"Simulación: open -n -a FileZilla --args " "$TMPBASE/fz.$$"; r=$?; rm -f "$TMPBASE/fz.$$"; [ $r -eq 0 ] && [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ]'
    check "Mac: sin sitio, o si ya no está, o desde ⋮: se elige antes" 'grep -qF "        if choose || !known {" "$SRC" && grep -qF "alert.messageText = \"Sitio de FileZilla de \\(shortProjectName(name))\"" "$SRC" && grep -qF "alert.addButton(withTitle: \"Abrir FileZilla\")" "$SRC" && grep -qF "alert.addButton(withTitle: \"Quitar el sitio\")" "$SRC" && grep -qF "Button(\"Abrir el Gestor de sitios\", action: manager)" "$SRC" && grep -qF "Button(\"Volver a leer\", action: reread)" "$SRC" && grep -qF "KeySearchField(text: \$st.query, placeholder: \"Buscar por nombre, servidor o usuario\"," "$SRC"'
    check "Mac: sin FileZilla, la orden de Homebrew para copiar y su descarga" 'grep -qF "let FILEZILLA_BREW = \"brew install --cask filezilla\"" "$SRC" && grep -qF "let FILEZILLA_DOWNLOAD = \"https://filezilla-project.org/download.php?type=client\"" "$SRC" && grep -qF "alert.addButton(withTitle: \"Copiar la orden\")" "$SRC" && grep -qF "copyText(FILEZILLA_BREW)" "$SRC"'
    check "Mac: en el visor del cargado (y arriba), en el de Docker y «Sitio de FileZilla…» en ⋮ antes de «Limpiar proyecto…»" 'grep -qF "items[\"filezilla\"] = AnyView(self.filezillaButton(x.name, folder: HTDOCS + \"/\" + x.name, conf: c))" "$SRC" && grep -qF "items[\"filezilla\"] = AnyView(model.filezillaButton(p.folder, folder: folder, conf: c))" "$SRC" && [ "$(grep -A1 "items.append((\"Sitio de FileZilla…\"" "$SRC" | tail -1 | tr -d " ")" == "items.append((\"Limpiarproyecto…\",{self.cleanProject(x)}))" ]'
else
    check "Linux: «filezilla» en la lista de botones, detrás de «repo», con su logotipo y su color" 'grep -qF "                 (\"filezilla\", \"FileZilla\", (\"logo\", \"filezilla\"))," "$SRC" && grep -qF "    # FileZilla (Simple Icons 13.21.0, CC0)" "$SRC" && grep -qF "\"filezilla\": (\"#BF0000\", \"#E35050\")," "$SRC"'
    check "Linux: el botón en los dos visores y «Sitio de FileZilla…» en el menú ⋮" 'grep -qF "btns[\"filezilla\"] = self.nv_filezilla_button(x[\"name\"], os.path.join(HTDOCS, x[\"name\"]))" "$SRC" && grep -qF "btns[\"filezilla\"] = self.nv_filezilla_button(p[\"folder\"], folder)" "$SRC" && grep -qF "items.append((\"Sitio de FileZilla…\"" "$SRC"'
    check "Linux: se abre con el sitio (-c) y la carpeta (-a), sin esperar ni heredar la salida" 'grep -qF "args = cmd + [\"-c\", site] + ([\"-a\", folder] if os.path.isdir(folder) else [])" "$SRC" && grep -qF "stderr=subprocess.DEVNULL,
                             start_new_session=True)" "$SRC"'
    W=$(mktemp -d "$TMPBASE/filezilla.XXXXXX") || exit 1
    trap 'rm -rf "${W:?}"' EXIT
    awk '/cat <<.LVM_GUI_PY.$/{f=1;next} /^LVM_GUI_PY$/{f=0} f' "$SRC" > "$W/gui.py"
    cat > "$W/sitios.xml" << 'XML'
<?xml version="1.0" encoding="UTF-8"?>
<FileZilla3 version="3.66.5"><Servers>
<Server><Host>ftp.panaderia-luna.test</Host><Protocol>0</Protocol><User>luna</User><Pass encoding="base64">c2VjcmV0YQ==</Pass><Name>Panadería Luna</Name></Server>
<Folder expanded="1">Clientes<Server><Host>sftp.floristeria-sol.test</Host><Protocol>1</Protocol><User>sol</User><Name>floristeria sol / prod</Name></Server></Folder>
<Server><Host>ftp.taller-norte.test</Host><Protocol>3</Protocol><User>norte</User><Name>Taller \ Norte</Name></Server>
<Server><Host>sin-nombre.test</Host></Server>
</Servers></FileZilla3>
XML
    out=$(python3 -I - "$W/gui.py" "$W" << 'PY'
import json, os, re, sys
src, w = sys.argv[1:3]
text = open(src, encoding="utf-8").read()
def fn(n):
    return re.search(r"^def %s\(.*?(?=^\S)" % n, text, re.S | re.M).group(0)
g = {"re": re, "os": os, "json": json, "LOG_DIR": w, "SIMULATE": False, "_filezilla_sim": {},
     "FILEZILLA_FILE": os.path.join(w, "filezilla-sitios"), "PROJECT_NAME_PREFIXES": ("dob-prestashop-", "dob-wordpress-")}
exec("".join(fn(n) for n in ("short_project_name", "_json_file", "filezilla_sites", "filezilla_links",
                             "filezilla_link_save", "filezilla_guess")), g)
def say(name, ok):
    print("%s|%s" % ("ok" if ok else "FALLA", name))
sites = g["filezilla_sites"](os.path.join(w, "sitios.xml"))
say("los sitios, con sus carpetas y «/» y «\\» escapados (los sin nombre no)",
    [s["path"] for s in sites] == ["0/Panadería Luna", "0/Clientes/floristeria sol \\/ prod", "0/Taller \\\\ Norte"])
say("protocolo, usuario y servidor, y nunca la contraseña",
    sites[1]["proto"] == "SFTP" and sites[2]["proto"] == "FTPS" and sites[0]["user"] == "luna"
    and "secreta" not in repr(sites) and "c2VjcmV0YQ" not in repr(sites))
say("un Gestor de sitios que no existe o roto: sin sitios", g["filezilla_sites"](os.path.join(w, "no")) == []
    and (open(os.path.join(w, "roto.xml"), "w").write("<a>") and g["filezilla_sites"](os.path.join(w, "roto.xml")) == []))
guess = g["filezilla_guess"]
say("adivina el del proyecto: sin tildes ni prefijo, por nombre o por servidor",
    guess("dob-wordpress-panaderia-luna", sites) == "0/Panadería Luna"
    and guess("floristeria-sol", sites) == "0/Clientes/floristeria sol \\/ prod"
    and guess("taller-norte", sites) == "0/Taller \\\\ Norte")
say("y ninguno si no se parece", guess("ferreteria-este", sites) is None and guess("www", sites) is None)
g["filezilla_link_save"]("panaderia-luna", "0/Panadería Luna")
say("se apunta el de cada proyecto", g["filezilla_links"]() == {"panaderia-luna": "0/Panadería Luna"}
    and oct(os.stat(os.path.join(w, "filezilla-sitios")).st_mode & 0o777) in ("0o600", "0o644", "0o664"))
g["filezilla_link_save"]("panaderia-luna", None)
say("y se quita", g["filezilla_links"]() == {})
g["SIMULATE"] = True
g["filezilla_link_save"]("otro", "0/Taller")
say("en la simulación no se escribe el fichero", g["filezilla_links"]() == {"otro": "0/Taller"}
    and json.load(open(os.path.join(w, "filezilla-sitios"))) == {})
PY
)
    while IFS='|' read -r st name; do
        [ "$st" == ok ] && ok "Linux: $name" || bad "Linux: $name"
    done <<< "$out"
fi
exit $fail
