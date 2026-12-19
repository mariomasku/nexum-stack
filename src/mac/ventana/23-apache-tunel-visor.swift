// MARK: - Apache de Docker, túnel de Cloudflare, botones del visor y consumo (1.40)

/// El Apache de Docker (gui-docker, W): su dirección, sus puertos, su estado (marcha, parado o nuevo) y
/// si la dirección ya está en este Mac
struct DockerWeb: Equatable {
    var ip = "127.0.0.2", http = "80", https = "443", state = ""
    var ok = false
    /// Final de sus dominios (docker.local o, con el DNS comodín, docker.test) y si va el DNS
    var tld = "docker.local"
    var dns = false
}

/// Final de los dominios del Apache de Docker
func dockerTLD(_ k: DockerData?) -> String {
    return k?.web?.tld ?? "docker.local"
}

/// Dirección https de un dominio del Apache de Docker (con el puerto si no es el 443)
func dockerWebURL(_ k: DockerData?, _ domain: String) -> String {
    let port = k?.web?.https ?? "443"
    return "https://" + domain + (port == "443" ? "" : ":" + port)
}

/// Dominio de una versión de PHP de un proyecto del Apache de Docker (una tienda va con uno solo)
func dockerWebDomain(_ p: DockerProject, _ v: String, _ tld: String) -> String {
    if p.kind == "ps" { return p.slug + "." + tld }
    return p.slug + "-php" + v.replacingOccurrences(of: ".", with: "") + "." + tld
}

/// Contenedor de PHP de una versión de un proyecto del Apache de Docker
func dockerWebContainer(_ p: DockerProject, _ v: String) -> String {
    return "nexum-\(p.slug)-php" + v.replacingOccurrences(of: ".", with: "")
}

func copyText(_ text: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
}

/// El tipo con que los gestores de portapapeles saben que lo copiado es secreto y no lo guardan (nspasteboard.org)
let PASTEBOARD_CONCEALED = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")

/// Una contraseña al portapapeles: marcada como secreta y borrada a los 60 s si no se ha copiado nada después
func copySecret(_ text: String) {
    let pb = NSPasteboard.general
    pb.clearContents()
    pb.setString(text, forType: .string)
    pb.setString("", forType: PASTEBOARD_CONCEALED)
    let mine: Int = pb.changeCount
    DispatchQueue.main.asyncAfter(deadline: .now() + 60) {
        if NSPasteboard.general.changeCount == mine { NSPasteboard.general.clearContents() }
    }
}

/// Destino de las opciones de un menú hecho a mano (popMenu)
final class MenuTarget: NSObject {
    var actions: [() -> Void] = []
    @objc func run(_ sender: NSMenuItem) {
        if sender.tag >= 0 && sender.tag < actions.count { actions[sender.tag]() }
    }
}

/// Menú en el sitio del ratón: el botón que lo abre lleva un logotipo, y los menús de SwiftUI solo
/// enseñan texto e iconos del sistema
func popMenu(_ items: [(String, () -> Void)]) {
    let menu = NSMenu()
    let target = MenuTarget()
    for (i, it) in items.enumerated() {
        let m = NSMenuItem(title: it.0, action: #selector(MenuTarget.run(_:)), keyEquivalent: "")
        m.target = target
        m.tag = i
        menu.addItem(m)
        target.actions.append(it.1)
    }
    menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    withExtendedLifetime(target) {}
}

// MARK: túnel de Cloudflare

let TUNNEL_DIR = LOG_DIR + "/tunel"
let CLOUDFLARE = hexColor(0xF38020)

/// El túnel abierto (tunel-abrir): su dirección, la web de este Mac que enseña, su carpeta, su hora de
/// cierre y lo suyo: su contraseña, sus horas y si bloquea el panel de administración
struct TunnelState: Equatable {
    let url, target, folder: String
    let expires: Int
    var password = ""
    var hours = 2
    var block = true
}

/// El túnel abierto, o nil si no hay ninguno, si su proceso ya no está o si ha pasado su hora
func readTunnel() -> TunnelState? {
    guard let data = FileManager.default.contents(atPath: TUNNEL_DIR + "/estado"),
          let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
          let pid = o["pid"] as? Int, let url = o["url"] as? String, let target = o["target"] as? String else { return nil }
    let expires = o["expires"] as? Int ?? 0
    guard pid > 1, kill(pid_t(pid), 0) == 0, expires > Int(Date().timeIntervalSince1970) else { return nil }
    return TunnelState(url: url, target: target, folder: o["folder"] as? String ?? "", expires: expires,
                       password: o["password"] as? String ?? "", hours: o["hours"] as? Int ?? 2,
                       block: (o["admin"] as? String ?? "bloquear") != "permitir")
}

/// Hora (HH:mm) de un instante en segundos
func clockTime(_ t: Int) -> String {
    let f = DateFormatter()
    f.dateFormat = "HH:mm"
    return f.string(from: Date(timeIntervalSince1970: TimeInterval(t)))
}

// MARK: botones del visor

/// Botones del visor de un proyecto (el cargado y los de Docker) que se pueden ocultar y ordenar: clave y
/// nombre. ⋮ (el último) y los propios de Docker (Versiones de PHP, Arrancar o Parar) se ven siempre. Unlink es solo
/// del proyecto cargado. Correo y Terminal no son de ningún proyecto: van abajo del menú lateral
let VISOR_BUTTONS: [(String, String)] = [("web", "Abrir web"), ("vscode", "VS Code"), ("repo", "Repositorio"),
                                         ("filezilla", "FileZilla"),
                                         ("pma", "phpMyAdmin"),
                                         ("panel", "Panel"), ("docker", "Docker"), ("compartir", "Compartir"),
                                         ("log", "Log"), ("actualizar", "Actualizar"),
                                         ("imagenes", "Imágenes de producción"),
                                         ("carpeta", "Abrir carpeta"), ("exportar", "Exportar"), ("limpiar", "Limpiar caché"),
                                         ("unlink", "Unlink")]
/// (los que de partida no se ven: se añaden al visor en Personalizar los botones, como VISOR_HIDDEN_NEW de Linux)
let VISOR_HIDDEN_NEW: Set<String> = ["carpeta", "exportar", "limpiar"]
/// (los que antes no se elegían e iban al final: en una configuración guardada sin ellos, al final)
let VISOR_LATE_KEYS: Set<String> = ["unlink"]
/// Los visores, cada uno con sus botones (cuáles se ven y en qué orden), como VISORS de Linux: el de la barra de
/// arriba (con el visor arriba de Apariencia), el de Proyectos y el de cada proyecto de Docker. El estilo y los
/// tamaños son de todos
let VISORS: [(String, String)] = [("arriba", "Arriba"), ("proyectos", "Proyectos"), ("docker", "Docker")]
/// Las opciones del menú ⋮ que hacen lo mismo que un botón: con él a la vista, no salen en el menú (visibleOptions)
let VISOR_MENU: [String: [String]] = [
    "carpeta": ["Abrir la carpeta"], "exportar": ["Exportar proyecto…"], "limpiar": ["Limpiar caché…"],
    "imagenes": ["Imágenes de producción…", "Descargar de producción las imágenes que faltan…"]]
/// (los que solo tiene el proyecto cargado: el visor de Docker no los lleva)
let LOADED_ONLY: Set<String> = ["docker", "actualizar", "unlink", "exportar"]
let VISOR_STYLES: [(String, String)] = [("nombre", "Icono y nombre en horizontal (solo en el visor clásico)"),
                                        ("icono", "Solo el icono (cuadrado)"), ("grande", "Icono y nombre (cuadrado)")]
/// Apariencia: dos iconos a elegir (de Reicon) para Actualizar, Log y Unlink (~/.nexum/apariencia, «iconos»)
let VISOR_ICON_CHOICES: [String: (String, String)] = ["actualizar": ("upload", "refresh-circle"),
                                                      "log": ("file-text", "code-file"),
                                                      "unlink": ("link-broken", "logout")]

/// El icono elegido en Apariencia para Actualizar, Log o Unlink (1 si no se ha elegido)
func visorChoice(_ key: String, _ iconos: [String: Int]) -> VisorIcon {
    let pair = VISOR_ICON_CHOICES[key] ?? ("file-text", "file-text")
    return .reicon(iconos[key] == 2 ? pair.1 : pair.0, Color.primary)
}
/// Lado del cuadrado de cada estilo si no se ha elegido otro, y lo que deja el deslizador (con el nombre
/// debajo hace falta algo más de sitio)
let VISOR_SIZES: [String: Int] = ["icono": 44, "grande": 88]
let VISOR_SIZE_MIN = 32
let VISOR_SIZE_MAX = 128
let VISOR_SIZE_NAMED = 72
/// El mismo fichero que en Linux (JSON con order, hidden, style y size)
let VISOR_FILE = LOG_DIR + "/botones-visor"
/// Visor arriba (Apariencia): sus botones, cuadrados y con el nombre debajo, de este lado (pt), con el icono de
/// este tamaño y el nombre en letra pequeña (como en Linux: 56 y 20, el nombre a 0,7 del tamaño normal), para que
/// no crezcan con el tamaño elegido para el visor de Proyectos. Se pueden agrandar hasta TOP_VISOR_MAX
/// (Personalizar los botones: «Tamaño arriba»), con el icono y el nombre a la par (topVisorSizes)
let TOP_VISOR_SIDE: CGFloat = 56
let TOP_VISOR_ICON: CGFloat = 20
let TOP_VISOR_NAME: CGFloat = 9.5
let TOP_VISOR_MAX: CGFloat = 80

/// Visor arriba de side puntos de lado: el tamaño del icono y las letras del nombre que caben (como
/// top_visor_sizes de Linux)
func topVisorSizes(_ side: CGFloat) -> (icon: CGFloat, chars: Int) {
    let grow: Int = Swift.max(0, Int(side) - Int(TOP_VISOR_SIDE))
    return (icon: TOP_VISOR_ICON + CGFloat(grow / 2), chars: 9 + grow / 6)
}
/// «Unlink»: el botón de desmontar el proyecto cargado (el de expulsar)
let UNLINK_TIP = "Unlink: desmontar el proyecto (web.local deja de apuntar a él)"

/// Los botones de un visor: todos, en su orden, y los que no se ven
struct VisorPick: Equatable {
    var order: [String] = VISOR_BUTTONS.map { $0.0 }
    var hidden: Set<String> = VISOR_HIDDEN_NEW
}

struct VisorConf: Equatable {
    /// Los botones del visor de of(_:) (lo que leen los visores); los de cada uno, en visores
    var order: [String] = VISOR_BUTTONS.map { $0.0 }
    var hidden: Set<String> = VISOR_HIDDEN_NEW
    var visores: [String: VisorPick] = Dictionary(uniqueKeysWithValues: VISORS.map { ($0.0, VisorPick()) })
    var style = "nombre"
    var size = 44
    /// Lado de los botones del visor de arriba («Tamaño arriba»: de TOP_VISOR_SIDE a TOP_VISOR_MAX), con la clave
    /// «arriba» del fichero, como en Linux
    var top: Int = Int(TOP_VISOR_SIDE)
    /// Los del visor de arriba (TopVisorBar): cuadrados de top, con el nombre debajo en letra pequeña.
    /// No se guarda: lo pone la barra de arriba sobre lo elegido (el orden y los ocultos)
    var compact = false
    var square: Bool { return compact || style != "nombre" }
    /// Lado del cuadrado: sin nombre, igual de alto que de ancho; con el nombre, al menos VISOR_SIZE_NAMED
    var side: CGFloat {
        if compact { return CGFloat(top) }
        return CGFloat(style == "grande" ? Swift.max(size, VISOR_SIZE_NAMED) : size)
    }

    /// Lo de un visor («arriba», «proyectos» o «docker»): sus botones, con el estilo y los tamaños de todos
    func of(_ visor: String) -> VisorConf {
        var c: VisorConf = self
        let p: VisorPick = visores[visor] ?? VisorPick()
        c.order = p.order
        c.hidden = p.hidden
        return c
    }
}

/// Los botones de un visor, de lo guardado (su order y su hidden), como _buttons_pick de Linux
func visorPick(_ o: [String: Any]) -> VisorPick {
    var p = VisorPick()
    let keys = VISOR_BUTTONS.map { $0.0 }
    var seen = Set<String>()
    var order: [String] = []
    for k in (o["order"] as? [String] ?? []) where keys.contains(k) && !seen.contains(k) {
        seen.insert(k)
        order.append(k)
    }
    // (los que no estaban en lo guardado, como un botón nuevo: detrás del que les precede en VISOR_BUTTONS; Unlink,
    // que antes no se elegía e iba al final, al final. Los de VISOR_HIDDEN_NEW, nuevos, sin verse: se añaden si se quiere)
    let hiddenNew: Set<String> = VISOR_HIDDEN_NEW.subtracting(seen)
    for (i, k) in keys.enumerated() where !seen.contains(k) {
        if VISOR_LATE_KEYS.contains(k) {
            order.append(k)
        } else if let before = keys[..<i].last(where: { order.contains($0) }), let at = order.firstIndex(of: before) {
            order.insert(k, at: at + 1)
        } else {
            order.insert(k, at: 0)
        }
        seen.insert(k)
    }
    p.order = order
    p.hidden = Set((o["hidden"] as? [String] ?? []).filter { keys.contains($0) }).union(hiddenNew)
    return p
}

/// order y hidden de arriba del todo son los de Proyectos (los de antes, que valían para todos: son los de partida
/// de los demás); los del visor de arriba y los de Docker, en «visores», como en Linux
func loadVisorConf() -> VisorConf {
    var c = VisorConf()
    guard let data = FileManager.default.contents(atPath: VISOR_FILE),
          let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return c }
    let saved: [String: Any] = o["visores"] as? [String: Any] ?? [:]
    for (k, _) in VISORS {
        let own: [String: Any]? = k == "proyectos" ? nil : saved[k] as? [String: Any]
        c.visores[k] = visorPick(own ?? o)
    }
    let mine: VisorPick = c.visores["proyectos"] ?? VisorPick()
    c.order = mine.order
    c.hidden = mine.hidden
    if let s = o["style"] as? String, VISOR_STYLES.contains(where: { $0.0 == s }) { c.style = s }
    if let n = o["size"] as? Int, n >= VISOR_SIZE_MIN, n <= VISOR_SIZE_MAX {
        c.size = n
    } else {
        c.size = VISOR_SIZES[c.style] ?? 44
    }
    // (el del visor de arriba: fuera de lo que deja el deslizador o sin guardar, el de siempre)
    if let n = o["arriba"] as? Int, CGFloat(n) >= TOP_VISOR_SIDE, CGFloat(n) <= TOP_VISOR_MAX {
        c.top = n
    }
    return c
}

/// Guarda los botones (en la simulación no se escribe nada: valen mientras la ventana siga abierta)
func saveVisorConf(_ c: VisorConf) -> Bool {
    if SIMULATE { return true }
    let mine: VisorPick = c.visores["proyectos"] ?? VisorPick()
    var others: [String: Any] = [:]
    for (k, _) in VISORS where k != "proyectos" {
        let v: VisorPick = c.visores[k] ?? VisorPick()
        others[k] = ["order": v.order, "hidden": v.hidden.sorted()] as [String: Any]
    }
    let o: [String: Any] = ["order": mine.order, "hidden": mine.hidden.sorted(), "style": c.style, "size": c.size,
                            "arriba": c.top, "visores": others]
    guard let data = try? JSONSerialization.data(withJSONObject: o) else { return false }
    try? FileManager.default.createDirectory(atPath: LOG_DIR, withIntermediateDirectories: true,
                                             attributes: [.posixPermissions: 0o700])
    // (de una vez: a un fichero aparte y renombrado, nunca a medio escribir)
    do {
        try data.write(to: URL(fileURLWithPath: VISOR_FILE), options: .atomic)
        return true
    } catch {
        return false
    }
}

/// La web del repositorio de una carpeta (su remote origin, de .git/config, sin ejecutar git): (dirección,
/// servidor) o nil. Solo https o ssh, sin usuario ni contraseña en la dirección (nunca se enseña un token)
func projectRepoURL(_ folder: String) -> (String, String)? {
    // (la ventana se redibuja a menudo, y cada fila de Proyectos lo pide: lo leído vale medio minuto)
    if let c = repoURLCache[folder], Date().timeIntervalSince(c.0) < 30 { return c.1 }
    let found = projectRepoURLRead(folder)
    repoURLCache[folder] = (Date(), found)
    return found
}

private var repoURLCache: [String: (Date, (String, String)?)] = [:]

func projectRepoURLRead(_ folder: String) -> (String, String)? {
    func match(_ pattern: String, _ s: String) -> [String]? {
        guard let rx = try? NSRegularExpression(pattern: "^(?:" + pattern + ")$"),
              let m = rx.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        return (0..<m.numberOfRanges).map { i in
            Range(m.range(at: i), in: s).map { String(s[$0]) } ?? ""
        }
    }
    var git = folder + "/.git"
    var isDir: ObjCBool = false
    guard FileManager.default.fileExists(atPath: git, isDirectory: &isDir) else { return nil }
    if !isDir.boolValue {
        // (un worktree o un submódulo: .git es un fichero con «gitdir: <carpeta>»)
        guard let t = try? String(contentsOfFile: git, encoding: .utf8),
              let m = match("gitdir:\\s*(.+)", t.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        let dir = m[1].trimmingCharacters(in: .whitespaces)
        git = dir.hasPrefix("/") ? dir : folder + "/" + dir
    }
    guard let data = FileManager.default.contents(atPath: git + "/config"), data.count < 200_000 else { return nil }
    var url = ""
    var inside = false
    for raw in String(decoding: data, as: UTF8.self).components(separatedBy: "\n") {
        let line = raw.trimmingCharacters(in: .whitespaces)
        if line.hasPrefix("[") {
            inside = match("\\[\\s*remote\\s+\"origin\"\\s*\\]", line) != nil
        } else if inside, let m = match("url\\s*=\\s*(.+)", line) {
            url = m[1].trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            break
        }
    }
    guard let m = match("(?:https?|ssh|git\\+ssh)://(?:[^@/]*@)?([A-Za-z0-9.-]+)(?::\\d+)?/(.+?)(?:\\.git)?/?", url)
            ?? match("(?:[A-Za-z0-9._-]+@)?([A-Za-z0-9.-]+):(?!/)(.+?)(?:\\.git)?/?", url),
          match("[A-Za-z0-9._~/-]+", m[2]) != nil, !m[2].split(separator: "/").contains("..") else { return nil }
    let host = m[1].lowercased()
    return ("https://\(host)/\(m[2])", host)
}

// MARK: FileZilla

/// FileZilla: el botón del visor abre FileZilla con el sitio de su Gestor de sitios elegido para cada proyecto (y la
/// carpeta del proyecto a la izquierda). Nexum solo lee el Gestor de sitios (sin las contraseñas, que se quedan en
/// FileZilla) y apunta qué sitio es de cada proyecto en FILEZILLA_FILE ({proyecto: ruta del sitio, «0/Carpeta/Sitio»},
/// el mismo fichero que en Linux)
let FILEZILLA_FILE = LOG_DIR + "/filezilla-sitios"
/// Dónde puede estar FileZilla (el de su web y el de Homebrew van a Aplicaciones)
let FILEZILLA_APPS: [String] = ["/Applications/FileZilla.app", NSHomeDirectory() + "/Applications/FileZilla.app"]
/// Su Gestor de sitios: el de siempre (~/.config/filezilla, también en el Mac) o, por si acaso, el de Application
/// Support. Se usa el que exista
let FILEZILLA_XMLS: [String] = [NSHomeDirectory() + "/.config/filezilla/sitemanager.xml",
                                NSHomeDirectory() + "/Library/Application Support/FileZilla/sitemanager.xml"]
/// Sin FileZilla: su descarga y la orden de Homebrew, para copiar
let FILEZILLA_DOWNLOAD = "https://filezilla-project.org/download.php?type=client"
let FILEZILLA_BREW = "brew install --cask filezilla"

/// Un sitio del Gestor de sitios. path es lo que entiende «filezilla -c»: «0/», las carpetas y el nombre, con «/» y
/// «\» escapados con «\»
struct FileZillaSite {
    let path: String
    let name: String
    let folder: String
    let host: String
    let user: String
    let proto: String
}

/// FileZilla.app, si está instalado (nil si no)
func filezillaApp() -> String? {
    for app in FILEZILLA_APPS where FileManager.default.isExecutableFile(atPath: app + "/Contents/MacOS/filezilla") {
        return app
    }
    return nil
}

/// El sitemanager.xml de FileZilla: el primero de FILEZILLA_XMLS que exista (sin ninguno, el de siempre)
func filezillaXML() -> String {
    return FILEZILLA_XMLS.first(where: { FileManager.default.fileExists(atPath: $0) }) ?? FILEZILLA_XMLS[0]
}

/// Los sitios del Gestor de sitios de FileZilla, en su orden. Sin contraseñas (no se leen). Un enlace o uno de más de
/// 8 MB no se lee
func filezillaSites(_ path: String) -> [FileZillaSite] {
    guard let attrs = try? FileManager.default.attributesOfItem(atPath: path),
          (attrs[.type] as? FileAttributeType) != FileAttributeType.typeSymbolicLink,
          let size = attrs[.size] as? NSNumber, size.intValue <= 8 * 1024 * 1024,
          let data = FileManager.default.contents(atPath: path),
          let doc = try? XMLDocument(data: data, options: [.nodeLoadExternalEntitiesNever]),
          let servers = doc.rootElement()?.elements(forName: "Servers").first else { return [] }
    var out: [FileZillaSite] = []
    filezillaWalk(servers, [], &out)
    return out
}

/// (los sitios de una carpeta y los de las que tiene dentro)
private func filezillaWalk(_ node: XMLElement, _ folders: [String], _ out: inout [FileZillaSite]) {
    let protos: [String: String] = ["0": "FTP", "1": "SFTP", "3": "FTPS", "4": "FTPES", "6": "FTP"]
    for child in node.children ?? [] {
        guard let el = child as? XMLElement else { continue }
        if el.name == "Folder" {
            filezillaWalk(el, folders + [filezillaFolderName(el)], &out)
        } else if el.name == "Server" {
            let name: String = filezillaText(el, "Name")
            if name.isEmpty { continue }
            let parts: [String] = (folders + [name]).map { (s: String) -> String in filezillaEscape(s) }
            let proto: String = protos[filezillaText(el, "Protocol")] ?? "FTP"
            out.append(FileZillaSite(path: "0/" + parts.joined(separator: "/"), name: name,
                                     folder: folders.joined(separator: "/"), host: filezillaText(el, "Host"),
                                     user: filezillaText(el, "User"), proto: proto))
        }
    }
}

/// (el texto de una etiqueta de un sitio, sin espacios alrededor; "" si no la tiene)
private func filezillaText(_ el: XMLElement, _ tag: String) -> String {
    let s: String = el.elements(forName: tag).first?.stringValue ?? ""
    return s.trimmingCharacters(in: .whitespacesAndNewlines)
}

/// (el nombre de una carpeta: el texto que va antes de lo que tiene dentro)
private func filezillaFolderName(_ el: XMLElement) -> String {
    var text = ""
    for c in el.children ?? [] {
        if c.kind == .element { break }
        if c.kind == .text { text += c.stringValue ?? "" }
    }
    return text.trimmingCharacters(in: .whitespacesAndNewlines)
}

/// (cada parte de la ruta de un sitio, con «\» y «/» escapados, como los escribe FileZilla)
private func filezillaEscape(_ s: String) -> String {
    return s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "/", with: "\\/")
}

/// La ruta de un sitio como se lee: sin el «0/» y con las «/» de los nombres sin escapar
func filezillaShown(_ site: String) -> String {
    return String(site.dropFirst(2)).replacingOccurrences(of: "\\/", with: "/")
}

/// (lo leído de FILEZILLA_FILE: se lee una vez y lo cambia filezillaLinkSave. En la simulación no se lee ni se
/// escribe nada: lo elegido vale mientras la ventana siga abierta)
private var filezillaCache: [String: String]? = nil

/// {proyecto: ruta del sitio} de FILEZILLA_FILE
func filezillaLinks() -> [String: String] {
    if let c = filezillaCache { return c }
    var out: [String: String] = [:]
    if !SIMULATE, let data = FileManager.default.contents(atPath: FILEZILLA_FILE),
       let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
        for (k, v) in o {
            if let s = v as? String { out[k] = s }
        }
    }
    filezillaCache = out
    return out
}

/// Apunta (o con nil, olvida) el sitio de FileZilla de un proyecto. false si no se ha podido guardar
@discardableResult
func filezillaLinkSave(_ project: String, _ site: String?) -> Bool {
    var links = filezillaLinks()
    if let s = site {
        links[project] = s
    } else {
        links.removeValue(forKey: project)
    }
    filezillaCache = links
    if SIMULATE { return true }
    guard let data = try? JSONSerialization.data(withJSONObject: links) else { return false }
    try? FileManager.default.createDirectory(atPath: LOG_DIR, withIntermediateDirectories: true,
                                             attributes: [.posixPermissions: 0o700])
    // (de una vez: a un fichero aparte y renombrado, nunca a medio escribir)
    do {
        try data.write(to: URL(fileURLWithPath: FILEZILLA_FILE), options: .atomic)
        return true
    } catch {
        return false
    }
}

/// El sitio que más se parece al proyecto por su nombre (o su servidor), o nil: el mismo nombre, uno que contiene al
/// otro, uno cuyo servidor lo contiene o el que comparte palabras (de 3 letras o más), como filezilla_guess de Linux
func filezillaGuess(_ project: String, _ sites: [FileZillaSite]) -> String? {
    let notAlnum: CharacterSet = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789").inverted
    // (sin tildes: «Panadería» es «panaderia»)
    func plain(_ s: String) -> String {
        return s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
    }
    func norm(_ s: String) -> String {
        return plain(s).components(separatedBy: notAlnum).joined()
    }
    func words(_ s: String) -> Set<String> {
        return Set(plain(s).components(separatedBy: notAlnum).filter { (w: String) -> Bool in w.count >= 3 })
    }
    let short: String = shortProjectName(project)
    let me: String = norm(short)
    let mine: Set<String> = words(short).subtracting(["www", "com", "es", "dev", "wordpress", "prestashop"])
    if me.isEmpty { return nil }
    var best: String? = nil
    var score = 0
    for s in sites {
        let them: String = norm(s.name)
        if them == me { return s.path }
        var n = 0
        if !them.isEmpty && (them.contains(me) || me.contains(them)) { n = 3 }
        if n < 2 && norm(s.host).contains(me) { n = 2 }
        if n == 0 && !mine.intersection(words(s.name + " " + s.host)).isEmpty { n = 1 }
        if n > score {
            best = s.path
            score = n
        }
    }
    return best
}

/// Abre FileZilla con esos argumentos (-c, -a, -s) por Launch Services, como «open -n -a FileZilla --args …»: una
/// ventana nueva aunque ya estuviera abierto (si no, no le llegarían), sin esperar y sin heredar nada de la ventana
func filezillaOpen(_ app: String, _ args: [String]) {
    let conf = NSWorkspace.OpenConfiguration()
    conf.arguments = args
    conf.createsNewApplicationInstance = true
    conf.activates = true
    NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: app), configuration: conf) { (_: NSRunningApplication?, err: Error?) in
        guard let e = err else { return }
        DispatchQueue.main.async { message("No se ha podido abrir FileZilla", e.localizedDescription, error: true) }
    }
}

/// Icono de un botón del visor: un símbolo del sistema con su color, un logotipo o una imagen (VS Code)
enum VisorIcon {
    case symbol(String, Color)
    case logo(String)
    case image(NSImage)
    /// (un icono de Reicon por su nombre, de ese color)
    case reicon(String, Color)
}

/// Icono de cada botón que se puede ordenar (el del diálogo de los botones y su vista previa)
func visorIcon(_ key: String, _ iconos: [String: Int] = [:]) -> VisorIcon {
    switch key {
    case "actualizar", "log", "unlink": return visorChoice(key, iconos)
    case "carpeta": return .reicon("folder", Color.primary)
    case "exportar": return .reicon("download", Color.primary)
    case "limpiar": return .reicon("broom", Color.primary)
    case "web": return .symbol("globe", Color.blue)
    case "vscode":
        if let code = vscodeURL() { return .image(vscodeIcon(code)) }
        return .symbol("chevron.left.forwardslash.chevron.right", Color.primary)
    case "repo": return .logo("github")
    case "filezilla": return .logo("filezilla")
    case "pma": return .logo("phpmyadmin")
    case "panel": return .logo("wordpress")
    case "docker": return .logo("docker")
    case "compartir": return .logo("cloudflare")
    case "imagenes": return .logo("imagenes")
    default: return .logo("log")
    }
}

struct VisorIconView: View {
    let icon: VisorIcon
    let size: CGFloat
    @Environment(\.iconsTinted) var tinted
    @Environment(\.colorScheme) var scheme

    /// (con los iconos en color, los que no tienen color propio: los de Reicon y los símbolos del color del texto)
    func iconColor(_ name: String, _ c: Color) -> Color {
        guard tinted, c == Color.primary || c == Color.secondary else { return c }
        return iconTint(name, dark: scheme == .dark)
    }

    var body: some View {
        switch icon {
        case .symbol(let s, let c):
            // (casi todo el recuadro, como los logotipos, que llenan el suyo: más pequeño, la bola del mundo no
            // tenía el tamaño del círculo de WordPress)
            UIIcon(s, size: size * 0.77).foregroundColor(iconColor(s, c)).frame(width: size, height: size)
        case .logo(let l):
            if LOGO_STROKED.contains(l) {
                LogoShape(d: LOGO_PATHS[l] ?? "")
                    .stroke(brand(l), style: StrokeStyle(lineWidth: size * 1.5 / 24, lineCap: .round, lineJoin: .round))
                    .frame(width: size, height: size)
            } else {
                BrandLogo(name: l, size: size)
            }
        case .image(let i):
            Image(nsImage: i).resizable().frame(width: size, height: size)
        case .reicon(let n, let c):
            ReiconImage(name: n, size: size).foregroundColor(iconColor(n, c))
        }
    }
}

/// Lo de dentro de un botón cuadrado: solo el icono, o el icono con el nombre debajo
struct VisorSquareLabel: View {
    let conf: VisorConf
    let name: String
    let icon: VisorIcon
    /// (el icono del visor de arriba, a la par de su lado)
    var topIcon: CGFloat { return topVisorSizes(conf.side).icon }
    var body: some View {
        if conf.compact {
            // (el visor de arriba: pequeños, todos del mismo lado, con el nombre en letra pequeña; ⋮, solo el icono.
            // Con «Solo el icono» en Personalizar los botones, sin el nombre y con el icono algo mayor)
            VStack(spacing: 3) {
                VisorIconView(icon: icon, size: conf.style == "icono" ? topIcon + 4 : topIcon)
                if name != "Más" && conf.style != "icono" {
                    // (si no cabe entero: «PMA», «Imágenes»)
                    Text(squareName(name, conf.side - 6, TOP_VISOR_NAME, topVisorSizes(conf.side).chars)).font(.system(size: TOP_VISOR_NAME)).lineLimit(1).truncationMode(.tail).frame(maxWidth: conf.side - 6)
                }
            }
        } else if conf.style == "grande" {
            VStack(spacing: 4) {
                VisorIconView(icon: icon, size: Swift.max(18, conf.side * 2 / 5))
                // (⋮, solo el icono)
                if name != "Más" {
                    Text(squareName(name, conf.side - 8, 11)).font(.system(size: 11)).lineLimit(1).truncationMode(.tail).frame(maxWidth: conf.side - 8)
                }
            }
        } else {
            VisorIconView(icon: icon, size: Swift.max(16, conf.side / 2))
        }
    }
}

/// Botón cuadrado del visor: el lado que se haya elegido, igual de alto que de ancho
struct SquareButton: ButtonStyle {
    let side: CGFloat
    var kind = ""
    func makeBody(configuration: Configuration) -> some View {
        SquareBody(configuration: configuration, side: side, kind: kind)
    }
}

struct SquareBody: View {
    let configuration: ButtonStyleConfiguration
    let side: CGFloat
    let kind: String
    @Environment(\.isEnabled) var enabled
    @State private var hover = false

    var body: some View {
        let on = hover && enabled
        let share = kind == "compartiendo"
        let tint: Color = kind == "stop" ? RED : (kind == "play" ? GREEN : (share ? CLOUDFLARE : ACCENT))
        let shape = RoundedRectangle(cornerRadius: 12)
        let fill: Color = share ? CLOUDFLARE.opacity(0.10) : Color.primary.opacity(configuration.isPressed ? 0.10 : 0.03)
        let border: Color = on ? tint : (share ? CLOUDFLARE : Color.primary.opacity(0.16))
        return configuration.label
            .foregroundColor(on ? ACCENT : Color.primary)
            .frame(width: side, height: side)
            .background(shape.fill(fill))
            .overlay(shape.strokeBorder(border, lineWidth: 1))
            .opacity(enabled ? 1 : 0.45)
            .contentShape(shape)
            // (sin transición de color: al momento)
            .onHover { hover = $0 }
            .hoverPointer()
    }
}

/// Botón del visor de un proyecto con el estilo elegido: con su nombre (como siempre), solo el icono o el
/// icono con el nombre debajo, en un cuadrado del tamaño elegido
struct VisorButton: View {
    let conf: VisorConf
    let name: String
    let icon: VisorIcon
    let tip: String
    var kind = ""
    let action: () -> Void

    /// El mensaje al pasar el ratón por un botón cuadrado (en una función: la expresión, con todo seguido, tardaba en
    /// comprobarse al compilar)
    func tipText() -> String {
        if name == "Más" { return "" }
        if conf.compact && conf.style != "icono" { return tip.isEmpty ? name : tip }
        if conf.style == "icono" { return tip.isEmpty ? name : (tip.hasPrefix(name) ? tip : name + ": " + tip) }
        return tip
    }

    var body: some View {
        if conf.square {
            // (⋮ «Más», sin mensaje: solo despliega su menú)
            Button(action: action) { VisorSquareLabel(conf: conf, name: name, icon: icon) }
                .buttonStyle(SquareButton(side: conf.side, kind: kind))
                .tip(tipText())
        } else {
            Button(action: action) {
                HStack(spacing: 6) {
                    VisorIconView(icon: icon, size: 16)
                    Text(name)
                }
            }
            .buttonStyle(OutlineButton(kind: kind))
            .tip(tip)
        }
    }
}

/// «Botones del proyecto»: cuáles se ven en cada visor (el de arriba, el de Proyectos y el de Docker) y en qué orden, y
/// cómo (el estilo y los tamaños, de todos). En la vista previa salen todos los del visor elegido (los ocultos,
/// apagados): el orden se cambia arrastrándolos y, al pulsar uno, se oculta o se vuelve a ver (como en Linux)
struct ButtonsPanel: View {
    @EnvironmentObject var model: AppModel
    @State private var conf = VisorConf()
    /// El visor que se está eligiendo (al abrir, el de donde se ha pedido)
    @State private var visor = "proyectos"
    @State private var loaded = false
    @State private var sizeTouched = false
    /// Arrastre en la vista previa: el botón que se arrastra, sobre cuál caería ("" es ⋮) y si detrás de él
    @State private var dragging: String? = nil
    @State private var dropOn: String? = nil
    @State private var dropAfter = false
    /// (el ancho de cada botón de la vista previa, medido al dibujarse: con «Icono y nombre en horizontal» cada uno
    /// tiene el suyo, y hace falta para saber en qué mitad cae lo que se suelta)
    @State private var widths: [String: CGFloat] = [:]

    var body: some View {
        let names: [String: String] = Dictionary(uniqueKeysWithValues: VISOR_BUTTONS)
        // (con el visor arriba, dos tamaños: el de arriba y el de los botones de Proyectos y Docker; la vista previa del
        // de arriba, como en la barra)
        let up: Bool = model.look.visor != "clasico"
        let top: Bool = visor == "arriba"
        let labelWidth: CGFloat = up ? 200 : 70
        let wheres: [String: String] = ["arriba": "en el visor de arriba", "proyectos": "en Proyectos", "docker": "en Docker"]
        let hint: String = "Así quedan " + (wheres[visor] ?? "") + ". Arrastra un botón para cambiarlo de sitio; púlsalo para ocultarlo o volver a verlo (los ocultos, apagados)."
        let intro: String = "Cada visor, con los suyos: el " + (up ? "de arriba, el " : "") + "de Proyectos (el proyecto cargado) y el de cada proyecto de Docker. ⋮, el último, y los propios de Docker (Versiones de PHP, Arrancar o Parar) se ven siempre; Docker, Actualizar y Unlink son solo del proyecto cargado. El estilo y los tamaños valen para todos. «Icono y nombre en horizontal», solo en Proyectos y Docker: arriba van siempre cuadrados."
        return VStack(alignment: .leading, spacing: 14) {
            Text(intro)
                .font(.callout).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            // (qué visor se está eligiendo: los botones de uno no cambian los de los otros)
            HStack(spacing: 12) {
                Text("Visor").frame(width: labelWidth, alignment: .leading)
                HStack(spacing: 6) {
                    ForEach(VISORS.filter { $0.0 != "arriba" || up }, id: \.0) { (v: (String, String)) in
                        Button(v.1) { visor = v.0 }
                            .buttonStyle(OutlineButton(kind: visor == v.0 ? "primary" : ""))
                    }
                }
            }
            HStack(spacing: 12) {
                Text("Estilo").frame(width: labelWidth, alignment: .leading)
                SearchPicker(selection: Binding(get: { conf.style }, set: { (s: String) in
                    conf.style = s
                    if !sizeTouched { conf.size = VISOR_SIZES[s] ?? conf.size }
                }), items: VISOR_STYLES, width: 220)
            }
            if up {
                topSizeRow(labelWidth)
                sizeRow("Tamaño en Proyectos y Docker", labelWidth)
            } else {
                sizeRow("Tamaño", labelWidth)
            }
            Text(hint)
                .font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            preview(names, top)
            HStack {
                    Button("Como al principio") {
                        // (todos los visores con todos sus botones, en el orden de siempre, y el tamaño de arriba, el de
                        // siempre)
                        conf = VisorConf()
                        sizeTouched = false
                    }
                    .buttonStyle(OutlineButton())
                    .tip("Volver a los botones de siempre")
                    Spacer()
                    Button("Cancelar") { model.panel = nil }.buttonStyle(OutlineButton())
                    Button("Guardar") { model.saveVisor(conf) }.buttonStyle(OutlineButton(kind: "primary"))
            }
        }
        .onAppear {
            if !loaded {
                conf = model.visorConf
                visor = (model.buttonsVisor == "arriba" && !up) ? "proyectos" : model.buttonsVisor
                loaded = true
            }
        }
    }

    /// Los botones del visor elegido: todos, en su orden (Docker, Actualizar y Unlink, solo en el del proyecto cargado)
    var keys: [String] {
        let order: [String] = conf.visores[visor]?.order ?? VISOR_BUTTONS.map { $0.0 }
        return order.filter { !LOADED_ONLY.contains($0) || visor != "docker" }
    }

    /// El orden del visor elegido, para el arrastre
    var orderBinding: Binding<[String]> {
        let v: String = visor
        return Binding(get: { conf.visores[v]?.order ?? VISOR_BUTTONS.map { $0.0 } },
                       set: { (o: [String]) in conf.visores[v, default: VisorPick()].order = o })
    }

    /// El tamaño de los botones cuadrados de Proyectos y Docker (y, en el visor clásico, también el del cargado)
    func sizeRow(_ title: String, _ labelWidth: CGFloat) -> some View {
        let text: String = conf.square ? "\(Int(conf.side))×\(Int(conf.side)) px" : "—"
        return HStack(spacing: 12) {
            Text(title).frame(width: labelWidth, alignment: .leading)
            Slider(value: Binding(get: { Double(conf.size) }, set: { (v: Double) in
                conf.size = Int(v)
                sizeTouched = true
            }), in: Double(VISOR_SIZE_MIN)...Double(VISOR_SIZE_MAX), step: 4)
            .disabled(!conf.square)
            Text(text)
                .font(.system(size: 11.5, design: .monospaced)).foregroundColor(.secondary)
                .frame(width: 90, alignment: .trailing)
        }
    }

    /// «Tamaño arriba»: el lado de los botones del visor de arriba, de su tamaño de siempre a un poco más grande
    func topSizeRow(_ labelWidth: CGFloat) -> some View {
        let text: String = "\(conf.top)×\(conf.top) px"
        return HStack(spacing: 12) {
            Text("Tamaño arriba").frame(width: labelWidth, alignment: .leading)
            Slider(value: Binding(get: { Double(conf.top) }, set: { (v: Double) in
                conf.top = Int(v)
            }), in: Double(TOP_VISOR_SIDE)...Double(TOP_VISOR_MAX), step: 4)
            Text(text)
                .font(.system(size: 11.5, design: .monospaced)).foregroundColor(.secondary)
                .frame(width: 90, alignment: .trailing)
        }
    }

    /// Todos los botones del visor elegido, como quedarán (los ocultos, apagados; ⋮, el último), en varias filas si
    /// no caben
    func preview(_ names: [String: String], _ top: Bool) -> some View {
        var look: VisorConf = conf
        look.compact = top
        // (salen todos, también los ocultos: apagados, para poder volver a verlos)
        look.hidden = []
        let shown: VisorConf = look
        let width: CGFloat = shown.square ? shown.side : 120
        let widest: CGFloat = shown.square ? width : width + 40
        let columns: [GridItem] = [GridItem(.adaptive(minimum: width, maximum: widest), spacing: 8, alignment: .leading)]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(keys, id: \.self) { (k: String) in
                previewItem(k, names[k] ?? k, shown)
            }
            moreItem(shown)
        }
        .padding(4)
    }

    /// Un botón de la vista previa: el de verdad, pero sin hacer nada; la pulsación (ocultarlo o volver a verlo) y el
    /// arrastre son del recuadro que lo envuelve (un Button de macOS se queda con el ratón y no deja arrastrar)
    func previewItem(_ k: String, _ name: String, _ look: VisorConf) -> some View {
        let hidden: Bool = conf.visores[visor]?.hidden.contains(k) ?? false
        let tip: String = hidden ? name + " (oculto): púlsalo para verlo; arrástralo para cambiarlo de sitio"
                                 : name + ": arrástralo para cambiarlo de sitio; púlsalo para ocultarlo"
        let delegate: ButtonDrop = ButtonDrop(key: k, width: widths[k] ?? look.side, order: orderBinding,
                                              dragging: $dragging, dropOn: $dropOn, dropAfter: $dropAfter)
        return VisorButton(conf: look, name: name, icon: visorIcon(k, model.look.iconos), tip: "", action: {})
            .allowsHitTesting(false)
            .opacity(hidden ? 0.35 : 1)
            .background(GeometryReader { (g: GeometryProxy) in
                Color.clear
                    .onAppear { widths[k] = g.size.width }
                    .onChange(of: g.size.width) { (w: CGFloat) in widths[k] = w }
            })
            .overlay(dropMark(k))
            // (una capa casi transparente recoge el ratón: el botón de debajo no lo recibe)
            .overlay(Color.white.opacity(0.001))
            .contentShape(Rectangle())
            .onTapGesture { toggle(k) }
            .onDrag { () -> NSItemProvider in
                dragging = k
                return NSItemProvider(object: k as NSString)
            }
            .onDrop(of: [UTType.text], delegate: delegate)
            .hoverPointer()
            .tip(tip)
    }

    /// ⋮, siempre el último: soltar encima de él lleva al final
    func moreItem(_ look: VisorConf) -> some View {
        let delegate: ButtonDrop = ButtonDrop(key: "", width: look.side, order: orderBinding,
                                              dragging: $dragging, dropOn: $dropOn, dropAfter: $dropAfter)
        // (arriba, como en la barra: sin recuadro, con los tres puntos blancos)
        return Group {
            if look.compact {
                TopMoreDots(side: look.side)
            } else {
                VisorButton(conf: look, name: "Más", icon: .symbol("ellipsis", Color.primary), tip: "", action: {})
            }
        }
            .allowsHitTesting(false)
            .overlay(dropMark(""))
            // (una capa casi transparente recoge el ratón: el botón de debajo no lo recibe)
            .overlay(Color.white.opacity(0.001))
            .contentShape(Rectangle())
            .onDrop(of: [UTType.text], delegate: delegate)
            .tip("Siempre el último: suelta aquí un botón para llevarlo al final")
    }

    /// La raya del color de acento en el lado del botón (delante o detrás) donde caerá lo que se arrastra, en el
    /// hueco entre los botones
    func dropMark(_ k: String) -> some View {
        let on: Bool = dropOn == k
        let after: Bool = on && dropAfter
        let shift: CGFloat = after ? 5.5 : -5.5
        return HStack(spacing: 0) {
            if after { Spacer(minLength: 0) }
            RoundedRectangle(cornerRadius: 1.5).fill(on ? ACCENT : Color.clear).frame(width: 3)
            if !after { Spacer(minLength: 0) }
        }
        .offset(x: shift)
        .allowsHitTesting(false)
    }

    /// Al pulsar un botón de la vista previa: se oculta o se vuelve a ver
    func toggle(_ k: String) {
        if conf.visores[visor, default: VisorPick()].hidden.contains(k) {
            conf.visores[visor, default: VisorPick()].hidden.remove(k)
        } else {
            conf.visores[visor, default: VisorPick()].hidden.insert(k)
        }
    }
}

/// Soltar un botón de la vista previa de «Botones del proyecto» sobre otro: delante o detrás de él según la mitad
/// donde cae; sobre ⋮ (key ""), al final. Mientras se arrastra, dropOn y dropAfter dicen dónde va la raya
struct ButtonDrop: DropDelegate {
    let key: String
    let width: CGFloat
    @Binding var order: [String]
    @Binding var dragging: String?
    @Binding var dropOn: String?
    @Binding var dropAfter: Bool

    /// (detrás si cae en la mitad de la derecha; sobre ⋮, siempre delante de él, que es el final)
    func after(_ info: DropInfo) -> Bool {
        return !key.isEmpty && info.location.x >= width / 2
    }

    func validateDrop(info: DropInfo) -> Bool {
        return info.hasItemsConforming(to: [UTType.text])
    }

    func dropEntered(info: DropInfo) {
        dropOn = key
        dropAfter = after(info)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        let a: Bool = after(info)
        if dropOn != key { dropOn = key }
        if dropAfter != a { dropAfter = a }
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        if dropOn == key { dropOn = nil }
    }

    func performDrop(info: DropInfo) -> Bool {
        let a: Bool = after(info)
        dropOn = nil
        if let k = dragging {
            dragging = nil
            move(k, a)
            return true
        }
        // (si no se sabe cuál, se lee del propio arrastre: su clave, en texto)
        guard let item = info.itemProviders(for: [UTType.text]).first else { return false }
        let target: ButtonDrop = self
        _ = item.loadObject(ofClass: NSString.self) { (obj: NSItemProviderReading?, _: Error?) -> Void in
            guard let s = obj as? NSString else { return }
            let k: String = s as String
            DispatchQueue.main.async { target.move(k, a) }
        }
        return true
    }

    /// Lleva k delante (o detrás) de este botón; sobre ⋮, al final
    func move(_ k: String, _ after: Bool) {
        guard k != key, let from = order.firstIndex(of: k) else { return }
        var o: [String] = order
        o.remove(at: from)
        if key.isEmpty {
            o.append(k)
        } else if let at = o.firstIndex(of: key) {
            o.insert(k, at: after ? at + 1 : at)
        } else {
            return
        }
        order = o
    }
}
