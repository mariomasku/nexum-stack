// MARK: - Tareas (acciones del script en una pseudoterminal)

// Registro de tareas (como en Linux): cada tarea de la ventana deja el suyo en TASKS_DIR (la carpeta y sus
// ficheros, solo tuyos), con su fecha, su título, la orden de nexum, toda su salida y cómo acabó. Se guardan
// las TASKS_KEEP últimas
let TASKS_DIR = LOG_DIR + "/tareas"
let TASKS_KEEP = 200
let TASK_LOG_RX = try! NSRegularExpression(pattern: "^\\d{8}-\\d{6}-\\d+\\.txt$")
/// El registro de una tarea muy larga, como mucho esto (en caracteres): se guarda el final
let TASK_LOG_MAX = 8 * 1024 * 1024
let TASK_LOG_SEP = String(repeating: "=", count: 72)
/// Resultado de una tarea que no ha acabado: su registro se va guardando mientras tanto (cada
/// TASK_LOG_LIVE segundos, con lo que lleva escrito la consola), para revisar qué está haciendo
let TASK_RUNNING = "En marcha (o la ventana se cerró antes de que acabara)"
let TASK_LOG_LIVE: TimeInterval = 3
let HIDDEN = "••••••"
// Nada de secretos en el registro: el valor de las variables de la tarea que lo parecen (MYSQL_PWD…), lo que
// va detrás de «contraseña:», «token=»…, los tokens de GitHub y la contraseña de una dirección
let SECRET_NAME_RX = try! NSRegularExpression(pattern: "pass|pwd|token|secret|clave|key|auth", options: [.caseInsensitive])
let SECRET_RX = try! NSRegularExpression(
    pattern: "((?:contraseña|password|passwd|pwd|token|secret|clave)[\\w ]{0,16}?[ \\t]*[:=][ \\t]*)(?!••••••)[^\\s'\"]+",
    options: [.caseInsensitive])
let SECRET_TOKEN_RX = try! NSRegularExpression(pattern: "\\b(?:gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,})")
let SECRET_URL_RX = try! NSRegularExpression(pattern: "(://[^/\\s:@]+:)[^@\\s/]+@")

func isSecretName(_ name: String) -> Bool {
    return SECRET_NAME_RX.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)) != nil
}

func taskLogRedact(_ text: String, env: [String: String]) -> String {
    var t = text
    for (k, v) in env where v.count >= 3 && isSecretName(k) {
        t = t.replacingOccurrences(of: v, with: HIDDEN)
    }
    t = SECRET_RX.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: "$1" + HIDDEN)
    t = SECRET_TOKEN_RX.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: HIDDEN)
    return SECRET_URL_RX.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: "$1" + HIDDEN + "@")
}

/// Un argumento como se escribiría en la terminal (entre comillas si hace falta)
func shellQuote(_ s: String) -> String {
    if !s.isEmpty && s.range(of: "^[A-Za-z0-9_@%+=:,./-]+$", options: .regularExpression) != nil { return s }
    return "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
}

/// La orden de una tarea como se escribiría en la terminal
func taskLogCommand(_ args: [String]) -> String {
    return (["nexum"] + (SIMULATE ? ["--simular"] : []) + args.map { shellQuote($0) }).joined(separator: " ")
}

/// La carpeta del registro de tareas, creada y solo tuya (false si no se puede o es un enlace)
func taskLogDir() -> Bool {
    let fm = FileManager.default
    if let attrs = try? fm.attributesOfItem(atPath: TASKS_DIR),
       (attrs[.type] as? FileAttributeType) == .typeSymbolicLink { return false }
    do {
        try fm.createDirectory(atPath: TASKS_DIR, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: TASKS_DIR)
    } catch {
        return false
    }
    return true
}

/// Escribe el registro de una tarea (solo tuyo, 600; sin seguir enlaces)
func taskLogWrite(_ path: String, _ text: String) {
    let fd = open(path, O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW, mode_t(0o600))
    guard fd >= 0 else { return }
    _ = fchmod(fd, mode_t(0o600))
    let h = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    h.write(Data(text.utf8))
}

/// Se quedan las TASKS_KEEP últimas: las más viejas se borran
func taskLogNames() -> [String] {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: TASKS_DIR)) ?? []
    return names.filter { TASK_LOG_RX.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil }.sorted()
}

func taskLogPrune() {
    let names = taskLogNames()
    guard names.count > TASKS_KEEP else { return }
    for n in names.prefix(names.count - TASKS_KEEP) {
        try? FileManager.default.removeItem(atPath: TASKS_DIR + "/" + n)
    }
}

/// Una tarea del registro: su cabecera (título, orden, fecha, cómo acabó) y su texto entero
struct TaskLogEntry: Identifiable {
    let path: String
    let title: String
    let when: String
    let result: String
    let command: String
    var id: String { return path }
    /// ok, error, cancel o run (en marcha)
    var state: String {
        if result.hasPrefix("Terminada") { return "ok" }
        if result.hasPrefix("Cancelada") { return "cancel" }
        if result.hasPrefix("En marcha") { return "run" }
        return "error"
    }
}

/// Lee un registro de tareas (solo un fichero normal, sin enlaces): su cabecera y su texto
func taskLogRead(_ path: String, limit: Int = TASK_LOG_MAX + 65536) -> ([String: String], String)? {
    let fd = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
    guard fd >= 0 else { return nil }
    let h = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    var st = stat()
    guard fstat(fd, &st) == 0, (Int(st.st_mode) & Int(S_IFMT)) == Int(S_IFREG) else { return nil }
    let text = String(decoding: h.readData(ofLength: limit), as: UTF8.self)
    var head: [String: String] = [:]
    let top = text.components(separatedBy: "\n" + TASK_LOG_SEP).first ?? ""
    for line in top.components(separatedBy: "\n") {
        if let r = line.range(of: ": ") {
            head[String(line[..<r.lowerBound]).trimmingCharacters(in: .whitespaces)] =
                String(line[r.upperBound...]).trimmingCharacters(in: .whitespaces)
        }
    }
    return (head, text)
}

/// Los registros de tareas, el más nuevo primero
func taskLogs() -> [TaskLogEntry] {
    var out: [TaskLogEntry] = []
    for n in taskLogNames().reversed().prefix(TASKS_KEEP) {
        let path = TASKS_DIR + "/" + n
        guard let got = taskLogRead(path, limit: 4096) else { continue }
        let h = got.0
        out.append(TaskLogEntry(path: path, title: h["Tarea"] ?? n, when: h["Fecha"] ?? "",
                                result: h["Resultado"] ?? "", command: h["Orden"] ?? ""))
    }
    return out
}

// MARK: listas que se pueden pulsar

/// Las rutas de las listas que dejan las tareas (las de Actualizar proyecto: «La lista entera, fichero a fichero»,
/// «Todos los cambiados», «Solo los de git»), en ~/nexum-listas (LISTS_DIR del script; a la vista desde la 1.60.20):
/// en los registros, subrayadas y en azul, y al pulsarlas se abren (como LISTS_LINK_RE y link_lists de Linux)
let LISTS_DIR = NSHomeDirectory() + "/nexum-listas"
let LISTS_LINK_PATTERN: String = NSRegularExpression.escapedPattern(for: LISTS_DIR) + "/[^\\s/\u{27E6}\u{27E7}]+\\.txt"
let LISTS_LINK_RX = try! NSRegularExpression(pattern: LISTS_LINK_PATTERN)
/// (desde la 1.60.10, en la ventana cada número, o el nombre de su lista (nuevos-ignorados, se_quedan-git…), lleva
/// detrás la ruta de su lista entre ⟦ y ⟧: la ruta no se enseña y el enlace es el número o el nombre, como
/// LISTS_NUM_RE de Linux)
let LISTS_NUM_RX = try! NSRegularExpression(pattern: "(\\d[\\d.]*(?: ficheros?)?|[a-z]+(?:[-_][a-z]+)+)\u{27E6}(" + LISTS_LINK_PATTERN + ")\u{27E7}")

/// Si el texto acaba con la ruta de una lista a medias (un ⟦ sin su ⟧): lo que sigue no se puede añadir suelto
func listsMarkOpen(_ text: String) -> Bool {
    guard let open = text.range(of: "\u{27E6}", options: .backwards) else { return false }
    return text.range(of: "\u{27E7}", range: open.upperBound..<text.endIndex) == nil
}

/// El texto de un registro con las rutas de las listas como enlaces (file://), con su letra y su color. Los números
/// con su lista detrás, sin la ruta y como enlace
func listsAttributed(_ text: String, font: NSFont, color: NSColor, lineSpacing: CGFloat = 0) -> NSAttributedString {
    let para = NSMutableParagraphStyle()
    para.lineSpacing = lineSpacing
    let src = text as NSString
    let plain = NSMutableString()
    var numLinks: [(NSRange, String)] = []
    var last: Int = 0
    for m in LISTS_NUM_RX.matches(in: text, range: NSRange(location: 0, length: src.length)) {
        plain.append(src.substring(with: NSRange(location: last, length: m.range.location - last)))
        let numRange: NSRange = m.range(at: 1)
        numLinks.append((NSRange(location: plain.length, length: numRange.length), src.substring(with: m.range(at: 2))))
        plain.append(src.substring(with: numRange))
        last = m.range.location + m.range.length
    }
    plain.append(src.substring(from: last))
    let shown: String = plain as String
    let out = NSMutableAttributedString(string: shown, attributes: [.font: font, .foregroundColor: color,
                                                                      .paragraphStyle: para])
    let ns = shown as NSString
    for m in LISTS_LINK_RX.matches(in: shown, range: NSRange(location: 0, length: ns.length)) {
        out.addAttribute(.link, value: URL(fileURLWithPath: ns.substring(with: m.range)), range: m.range)
    }
    for (range, path) in numLinks {
        out.addAttribute(.link, value: URL(fileURLWithPath: path), range: range)
    }
    return out
}

/// Abre una lista pulsada en un registro: solo si es un fichero de verdad dentro de ~/nexum-listas (su ruta real,
/// sin enlaces que lleven fuera)
func openListFile(_ url: URL) -> Bool {
    guard url.isFileURL else { return false }
    let real = url.resolvingSymlinksInPath().path
    let dir = URL(fileURLWithPath: LISTS_DIR).resolvingSymlinksInPath().path
    guard real.hasPrefix(dir + "/"), real.hasSuffix(".txt"),
          let attrs = try? FileManager.default.attributesOfItem(atPath: real),
          (attrs[.type] as? FileAttributeType) == .typeRegular else { return false }
    NSWorkspace.shared.open(URL(fileURLWithPath: real))
    return true
}

/// El delegado de los registros con listas: al pulsar un enlace, openListFile (cualquier otro no se abre)
final class ListLinkDelegate: NSObject, NSTextViewDelegate {
    static let shared = ListLinkDelegate()
    func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
        if let u = link as? URL { _ = openListFile(u) }
        // (true: ya está atendido; el sistema no abre nada por su cuenta)
        return true
    }
}

/// Prepara un NSTextView de registro para enseñar las listas como enlaces (subrayados, en azul, con la mano)
func setupListLinks(_ tv: NSTextView) {
    tv.delegate = ListLinkDelegate.shared
    tv.isSelectable = true
    tv.linkTextAttributes = [.foregroundColor: NSColor(srgbRed: 0x4C / 255.0, green: 0x8D / 255.0, blue: 1, alpha: 1),
                             .underlineStyle: NSUnderlineStyle.single.rawValue,
                             .cursor: NSCursor.pointingHand]
}

/// Una tarea del registro, entera (su orden y toda su salida), con «Copiar» y «Abrir la carpeta»
func showTaskLog(_ path: String) {
    guard let got = taskLogRead(path) else {
        showLongText("No se ha podido leer el registro de la tarea", path)
        return
    }
    let alert = NSAlert()
    alert.messageText = got.0["Tarea"] ?? "Tarea"
    alert.informativeText = (got.0["Fecha"] ?? "") + "  ·  " + (got.0["Resultado"] ?? "")
    alert.addButton(withTitle: "Cerrar")
    alert.addButton(withTitle: "Copiar")
    alert.addButton(withTitle: "Abrir la carpeta")
    let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: dialogWidth(760) - 40, height: dialogHeight(560, extra: 200)))
    scroll.hasVerticalScroller = true
    let tv = NSTextView(frame: scroll.bounds)
    tv.isEditable = false
    tv.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
    tv.textContainerInset = NSSize(width: 10, height: 10)
    // (las listas de ficheros que deja la tarea, como las de Actualizar proyecto, se pueden pulsar)
    let logFont = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
    setupListLinks(tv)
    tv.textStorage?.setAttributedString(listsAttributed(got.1, font: logFont, color: NSColor.textColor))
    tv.autoresizingMask = [.width]
    scroll.documentView = tv
    alert.accessoryView = scroll
    var shown = got.1
    // Una tarea en marcha va guardando su salida: se vuelve a leer cada pocos segundos (abajo del todo si
    // se estaba viendo el final) hasta que acaba o se cierra este aviso. (En .common también corre con el
    // aviso abierto, que es modal)
    var refresh: Timer? = nil
    if (got.0["Resultado"] ?? "").hasPrefix("En marcha") {
        let t = Timer(timeInterval: TASK_LOG_LIVE, repeats: true) { timer in
            guard let now = taskLogRead(path) else { timer.invalidate(); return }
            alert.informativeText = (now.0["Fecha"] ?? "") + "  ·  " + (now.0["Resultado"] ?? "")
            if now.1 != shown {
                let visible = scroll.contentView.documentVisibleRect
                let atEnd = visible.maxY >= tv.bounds.height - 40
                shown = now.1
                tv.textStorage?.setAttributedString(listsAttributed(now.1, font: logFont, color: NSColor.textColor))
                if atEnd { tv.scrollToEndOfDocument(nil) }
            }
            if !(now.0["Resultado"] ?? "").hasPrefix("En marcha") { timer.invalidate() }
        }
        RunLoop.main.add(t, forMode: .common)
        refresh = t
    }
    let r = alert.runStyled()
    refresh?.invalidate()
    if r == .alertSecondButtonReturn {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(shown, forType: .string)
    } else if r == .alertThirdButtonReturn {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}

/// Contraseña de administrador recordada (SUDO_KEEP): solo en la memoria de la ventana (sin depuradores:
/// PT_DENY_ATTACH), nunca en un fichero, en UserDefaults ni en el llavero. Se usa sola únicamente cuando la pide el
/// sudo de verdad de una tarea (las mismas comprobaciones que al escribirla: sudoAsking). Se olvida al pasar el plazo
/// sin usarla (cada uso lo renueva; se mira al usarla y cada medio minuto), si deja de valer, al salir del programa o
/// con «Olvidarla»; con un plazo, también al bloquear la pantalla y al dormir el Mac. «Mientras el programa esté
/// abierto»: aunque se bloquee la pantalla o la ventana esté escondida, hasta salir. En la simulación no se recuerda
/// Lo que dice sudo cuando la contraseña no vale (en inglés y en español), como SUDO_FAILED_RE de Linux
let SUDO_FAILED_RX = try! NSRegularExpression(pattern: "(?im)^\\s*(sorry, try again|lo siento, (pruebe|inténtelo|intente)[^\\n]*otra vez|sudo: \\d+ incorrect password|sudo: \\d+ intentos? de contraseña incorrectos?)")

final class SudoKeep: ObservableObject {
    static let shared = SudoKeep()
    /// ¿Hay una recordada? («Olvidarla» en Ajustes)
    @Published private(set) var kept = false
    private var secret: String? = nil
    /// Hasta cuándo vale (nil: mientras el programa esté abierto)
    private var until: Date? = nil
    private var timer: Timer? = nil
    private var observers: [Any] = []

    init() {
        // Al bloquear la pantalla (y al dormir el Mac), con un plazo, se olvida; «mientras el programa esté abierto»,
        // no (como en Linux). Con la ventana escondida en la barra de menús se sigue recordando; al salir del
        // programa, se pierde con él
        let locked = NSNotification.Name("com.apple.screenIsLocked")
        observers.append(DistributedNotificationCenter.default().addObserver(forName: locked, object: nil, queue: .main) {
            [weak self] (_: Notification) in self?.forgetIfTimed()
        })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification,
                                                                            object: nil, queue: .main) {
            [weak self] (_: Notification) in self?.forgetIfTimed()
        })
    }

    /// La recordada, si sigue en plazo (si no, se olvida), o nil
    func get() -> String? {
        guard let pw = secret else { return nil }
        if let u = until, Date() > u {
            forget()
            return nil
        }
        return pw
    }

    /// La recuerda lo elegido en Ajustes (minutes, SUDO_KEEP; 0 o en la simulación, nada), con el plazo desde ahora
    func keep(_ password: String, minutes: Int) {
        if minutes == 0 || SIMULATE {
            forget()
            return
        }
        secret = password
        until = minutes > 0 ? Date().addingTimeInterval(TimeInterval(minutes * 60)) : nil
        if !kept { kept = true }
        // (se mira cada medio minuto si ha pasado el plazo: así no se queda en memoria más de la cuenta)
        if minutes > 0 && timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] (_: Timer) in
                self?.tick()
            }
        }
    }

    private func tick() {
        if get() == nil || until == nil {
            timer?.invalidate()
            timer = nil
        }
    }

    /// (al bloquear la pantalla o dormir el Mac: solo si se recuerda con un plazo)
    func forgetIfTimed() {
        if until != nil { forget() }
    }

    func forget() {
        secret = nil
        until = nil
        timer?.invalidate()
        timer = nil
        if kept { kept = false }
    }

    /// Lo que dice el diálogo de la contraseña de cuánto se va a recordar ("" si no se recuerda)
    static func note(minutes: Int) -> String {
        if minutes == 0 || SIMULATE { return "" }
        let hours: String = minutes == 60 ? "1 hora" : "\(minutes) minutos"
        let when: String = minutes < 0 ? "mientras el programa esté abierto" : hours + " sin usarla"
        return "Nexum la recordará " + when + " para no pedírtela en cada tarea (Ajustes → General)."
    }
}

/// Una tarea de la cola (runTask con otra en marcha): lo que hace falta para lanzarla cuando le toque
struct QueuedTask: Identifiable {
    let id = UUID()
    let title: String
    let args: [String]
    let progress: Bool
    let doneText: String
    let autoClose: Bool
    let env: [String: String]
    let cancelText: (String, String, String)?
    let reloadBranches: Bool
    let onDone: ((Bool, TaskRunner, InstallProgress?) -> Void)?
    /// Dentro de otra vista (el asistente de Nuevo proyecto), sin su hoja
    var embedded: Bool = false
}

final class TaskRunner: ObservableObject, Identifiable {
    let id = UUID()
    /// El título con que se lanzó (head cambia al acabar)
    let title: String
    let args: [String]
    let withProgress: Bool
    let doneText: String
    let autoClose: Bool
    let env: [String: String]
    let cancelText: (String, String, String)?
    weak var model: AppModel?
    var onDone: ((Bool, TaskRunner, InstallProgress?) -> Void)?
    /// Dentro de otra vista (el asistente de Nuevo proyecto, que lleva todos sus pasos en una), sin su hoja: sin
    /// «Seguir en segundo plano» ni «Cerrar» al acabar (lo siguiente lo pone ella)
    var embedded = false

    @Published var head: String
    @Published var fraction: Double? = nil
    // Encima de la barra: lo que se hace (a la izquierda) y el porcentaje con lo que queda (a la derecha)
    @Published var barText = "Preparando…"
    @Published var pctText = ""
    @Published var info = ""
    @Published var log = ""
    @Published var parts: [String] = []
    @Published var cur = 0
    @Published var failedPart = 0
    @Published var finished = false
    @Published var showLog: Bool
    @Published var extraLabel: String? = nil
    var extraDestructive = false
    var extraAction: (() -> Void)? = nil
    // Si falla: botón para ver el informe del error (o el registro) y copiarlo
    @Published var failed = false
    @Published var showReport = false
    // Al terminar bien: check verde grande en la ventana de la tarea
    @Published var succeeded = false

    private var proc: Process?
    private var input: FileHandle?
    private var outPipe: Pipe?
    private var pfile: String?
    private var timer: Timer?
    private var pending = ""
    private var finSeen = false
    private var sincePrompt = ""
    private var prompts = 0
    private var askingPassword = false
    private var cancelled = false
    private let started = Date()
    private let console = Console()
    // Porcentaje que se lee en la salida (tareas sin progreso propio): primero, último y cuándo empezó
    private var seenPct: (Int, Int, Date)? = nil
    /// Su fichero del registro de tareas (TASKS_DIR)
    private var logPath: String? = nil
    /// Cuándo se guardó el registro con la tarea en marcha y cuánto llevaba la consola
    private var liveSaved = Date.distantPast
    private var liveCount = 0
    /// La consola ha cambiado y aún no se ha publicado en log (se publica en tick: cada 0,15 s, o 1 s con progreso;
    /// publicarla con cada trozo que llega rehacía todo el texto cada vez)
    private var logDirty = false
    /// Lo último que ha llegado (512 caracteres), donde se busca la marca de fin sin recorrer todo el registro
    private var finTail = ""
    /// Se está leyendo el progreso (fuera del hilo principal: lsof y el registro pueden tardar)
    private var progressBusy = false
    /// Los registros de la tarea se escriben en orden, en una cola propia: uno en vivo atrasado no pisa el final
    private let logQueue = DispatchQueue(label: "nexum.tarea.registro")

    init(title: String, args: [String], withProgress: Bool, doneText: String, autoClose: Bool,
         env: [String: String], cancelText: (String, String, String)?) {
        self.head = title
        self.title = title
        self.args = args
        self.withProgress = withProgress
        self.doneText = doneText
        self.autoClose = autoClose
        self.env = env
        self.cancelText = cancelText
        self.showLog = !withProgress
    }

    func start() {
        var extra = env
        if withProgress {
            let path = NSTemporaryDirectory() + "lvm-progreso-" + UUID().uuidString
            FileManager.default.createFile(atPath: path, contents: nil)
            pfile = path
            extra["LVM_PROGRESO"] = path
        }
        let p = Process()
        // script crea la pseudoterminal; bash -c deja al final el codigo de salida del instalador
        p.executableURL = URL(fileURLWithPath: "/usr/bin/script")
        // La marca de fin va en el entorno, no en los argumentos: estos los ve cualquier usuario del
        // Mac con ps (el entorno, solo tu usuario)
        p.arguments = ["-q", "/dev/null", "/bin/bash", "-c",
                       // Lo primero, la terminal exclusiva (TIOCEXCL): ningun otro programa de tu
                       // usuario puede abrirla para leer la contraseña o escribir la marca de sudo
                       // Si no se puede, la tarea no sigue (la contraseña iria por una terminal abierta)
                       "/usr/bin/python3 -I -c 'import fcntl, termios; fcntl.ioctl(0, termios.TIOCEXCL)' 2> /dev/null "
                       + "|| { echo 'No se ha podido reservar la terminal de la tarea (python3 de Xcode)'; "
                       + "echo \"@@LVM-FIN-$LVM_FIN 97@@\"; exit 97; }; "
                       + "/bin/bash \"$0\" \"$@\"; echo \"@@LVM-FIN-$LVM_FIN $?@@\""] + scriptArgs(args)
        extra["LVM_FIN"] = FIN_TOKEN
        // (lo que cambia algo pide la contraseña al empezar: cancelarla no deja nada a medias)
        extra["LVM_TAREA"] = "1"
        p.environment = scriptEnv(extra)
        p.currentDirectoryURL = URL(fileURLWithPath: NSHomeDirectory())
        let inPipe = Pipe(), out = Pipe()
        p.standardInput = inPipe
        p.standardOutput = out
        p.standardError = out
        input = inPipe.fileHandleForWriting
        outPipe = out
        out.fileHandleForReading.readabilityHandler = { [weak self] h in
            let data = h.availableData
            if data.isEmpty {
                h.readabilityHandler = nil
                return
            }
            let text = String(decoding: data, as: UTF8.self)
            DispatchQueue.main.async { self?.feed(text) }
        }
        p.terminationHandler = { [weak self] proc in
            let rc = proc.terminationStatus
            // Lo que quede por leer llega antes que el final
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self?.finish(rc) }
        }
        do {
            try p.run()
        } catch {
            append("No se ha podido ejecutar el instalador: \(error.localizedDescription)\n")
            finish(1)
            return
        }
        proc = p
        timer = Timer.scheduledTimer(withTimeInterval: withProgress ? 1 : 0.15, repeats: true) { [weak self] _ in
            self?.tick()
        }
        tick()
        // (su registro, desde que empieza: si la ventana se cierra a medias, queda al menos qué se lanzó)
        if taskLogDir() {
            let fmt = DateFormatter()
            fmt.dateFormat = "yyyyMMdd-HHmmss"
            let ms = Int(started.timeIntervalSince1970 * 1000) % 1000
            logPath = TASKS_DIR + "/" + fmt.string(from: started) + "-" + String(ProcessInfo.processInfo.processIdentifier)
                + String(format: "%03d", ms) + ".txt"
            let owner = model
            saveLog(TASK_RUNNING) { owner?.taskLogsChanged += 1 }
            taskLogPrune()
        }
    }

    /// El registro de la tarea en TASKS_DIR: la cabecera (título, orden, fecha, cómo acabó) y su salida, la
    /// misma de su ventana, sin secretos
    /// (se escribe en logQueue, por orden; then, al acabar, en el hilo principal)
    private func saveLog(_ result: String, _ text: String = "", then: (() -> Void)? = nil) {
        guard let path = logPath else { return }
        let fmt = DateFormatter()
        fmt.dateFormat = "dd/MM/yyyy HH:mm:ss"
        var head = ["Tarea: " + title.replacingOccurrences(of: "\n", with: " "),
                    "Orden: " + taskLogCommand(args),
                    "Fecha: " + fmt.string(from: started),
                    "Resultado: " + result]
        if !text.isEmpty { head.append("Duración: " + fmtClock(Int(Date().timeIntervalSince(started)))) }
        if !env.isEmpty {
            head.append("Variables: " + env.keys.sorted().map { k in k + "=" + (isSecretName(k) ? HIDDEN : (env[k] ?? "")) }
                .joined(separator: " "))
        }
        var body = text
        if body.count > TASK_LOG_MAX {
            body = "(…se ha cortado el principio: solo se guarda el final)\n" + String(body.suffix(TASK_LOG_MAX))
        }
        let all: String = head.joined(separator: "\n") + "\n" + TASK_LOG_SEP + "\n"
            + body.trimmingCharacters(in: .whitespacesAndNewlines) + "\n"
        let vars: [String: String] = env
        logQueue.async {
            taskLogWrite(path, taskLogRedact(all, env: vars))
            if let done = then { DispatchQueue.main.async { done() } }
        }
    }

    private func feed(_ text: String) {
        pending += text
        while let r = pending.range(of: SUDO_MARK) {
            let before = String(pending[..<r.lowerBound])
            pending = String(pending[r.upperBound...])
            append(before)
            sincePrompt += before
            askPassword()
        }
        // Se guarda un trozo que pueda ser el principio de la marca
        var keep = 0
        for i in 1..<SUDO_MARK.count where pending.hasSuffix(String(SUDO_MARK.prefix(i))) { keep = i }
        let out = String(pending.dropLast(keep))
        pending = String(pending.suffix(keep))
        sincePrompt += out
        append(out)
        // La marca de fin la escribe bash al acabar el instalador: la tarea ha terminado aunque
        // script siga abierto (un servicio arrancado por la tarea puede seguir con su terminal)
        // (finish saca el código de salida de la propia marca)
        finTail = String((finTail + text).suffix(512))
        if !finished && !finSeen, FIN.firstMatch(in: finTail, range: NSRange(finTail.startIndex..., in: finTail)) != nil {
            finSeen = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.finish(0) }
        }
    }

    private func append(_ text: String) {
        if text.isEmpty { return }
        // El registro, como lo pintaría una terminal (las barras de las descargas en una línea)
        console.write(text)
        logDirty = true
        if !withProgress {
            let plain = ANSI.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "")
            let ns = plain as NSString
            let found = SEEN_PCT.matches(in: plain, range: NSRange(location: 0, length: ns.length))
                .compactMap { Int(ns.substring(with: $0.range(at: 1))) }
                .filter { $0 <= 100 }
            if let last = found.last {
                // (si baja mucho, es otra descarga: se empieza a contar de nuevo)
                if let s = seenPct, last >= s.1 - 30 {
                    seenPct = (s.0, last, s.2)
                } else {
                    seenPct = (last, last, Date())
                }
            }
        }
    }

    private func askPassword() {
        // Un panel cada vez: mientras esta abierto, la tarea sigue escribiendo y otra marca (que
        // puede poner cualquier programa de la tarea) abriria otro encima
        if askingPassword { return }
        askingPassword = true
        defer { askingPassword = false }
        // (la anterior ha fallado solo si lo dice el propio sudo, como en Linux: un texto de la tarea con «incorrect»
        // no es un fallo y hacía olvidar la contraseña recordada y pedirla otra vez)
        let ns = sincePrompt as NSString
        let retry = prompts > 0 && SUDO_FAILED_RX.firstMatch(in: sincePrompt, range: NSRange(location: 0, length: ns.length)) != nil
        prompts += 1
        sincePrompt = ""
        // La marca la puede escribir cualquier programa de la tarea: la contraseña solo se envía si
        // hay un sudo de esta tarea esperando, con el eco de su terminal apagado (como en Linux)
        guard sudoAsking() else {
            append("\nAviso: se ha pedido la contraseña, pero no la pide sudo. No se ha enviado y se cancela la tarea.\n")
            cancel()
            return
        }
        // La recordada, si la hay y no acaba de fallar (si ha fallado, se olvida y se pide)
        let keep = SudoKeep.shared
        let minutes: Int = model?.look.clave ?? loadLook().clave
        if retry { keep.forget() }
        var password: String? = keep.get()
        if password == nil {
            let user = ProcessInfo.processInfo.environment["USER"] ?? NSUserName()
            guard let typed = PasswordPanel.ask(user: user, retry: retry, note: SudoKeep.note(minutes: minutes)) else {
                cancel()
                return
            }
            // Mientras el panel estaba abierto, sudo ha podido dejar de esperar (o la tarea acabar):
            // se vuelve a comprobar antes de escribirla
            guard !finished, sudoAsking() else {
                append("\nAviso: sudo ya no esperaba la contraseña. No se ha enviado.\n")
                cancel()
                return
            }
            password = typed
        }
        guard let pass = password else { return }
        input?.write((pass + "\n").data(using: .utf8) ?? Data())
        // (recordada, o con su plazo renovado; si no valiera, la siguiente petición lo dice y se olvida)
        keep.keep(pass, minutes: minutes)
    }

    /// ¿Hay un sudo de root de esta tarea (descendiente de su proceso, en su misma terminal y sin hijos: si ya tiene
    /// hijos, está ejecutando la orden y la contraseña iría a ella) que puede estar esperando la contraseña? El eco
    /// apagado no se comprueba: se mira dónde espera (wchan), y macOS casi nunca lo dice («-»), así que entonces se
    /// da por bueno
    private func sudoAsking() -> Bool {
        guard let root = proc?.processIdentifier else { return false }
        var children: [Int32: [Int32]] = [:]
        var info: [Int32: (String, String)] = [:]
        var ttys: [Int32: String] = [:]
        // Solo cuenta un sudo de root (el de verdad es setuid): un programa de tu usuario que se
        // llame sudo no vale
        for line in captureOutput("/bin/ps", ["-axo", "pid=,ppid=,uid=,tty=,comm="]).components(separatedBy: "\n") {
            let f = line.split(separator: " ", omittingEmptySubsequences: true)
            guard f.count >= 5, let pid = Int32(f[0]), let ppid = Int32(f[1]) else { continue }
            children[ppid, default: []].append(pid)
            ttys[pid] = String(f[3])
            let path = f[4...].joined(separator: " ")
            if f[2] == "0" && (path == "sudo" || path == "/usr/bin/sudo") {
                info[pid] = (String(f[3]), "sudo")
            }
        }
        var stack = [root]
        var sudoPid: Int32? = nil
        var found = false
        var seen = Set<Int32>()
        while let p = stack.popLast() {
            guard !seen.contains(p) else { continue }
            seen.insert(p)
            for c in children[p] ?? [] {
                stack.append(c)
                if let i = info[c], i.1 == "sudo" {
                    found = true
                    sudoPid = c
                }
            }
        }
        // Mientras pide la contraseña, sudo no tiene hijos: los tiene cuando ya esta ejecutando la
        // orden (entonces la contraseña iria a esa orden, no a sudo)
        guard found, let pid = sudoPid, (children[pid] ?? []).isEmpty else { return false }
        // Y en la terminal de la tarea (la del bash que lanza script): un programa de la tarea que
        // abriera otra terminal con su propio sudo no recibe la contraseña
        guard let first = children[root]?.first, let taskTty = ttys[first], taskTty != "??",
              info[pid]?.0 == taskTty else { return false }
        // Con la terminal exclusiva (TIOCEXCL) stty ya no puede abrirla; ps dice donde espera el
        // proceso: «ttyin» es leyendo de la terminal. macOS suele dar «-» (sin dato): se acepta
        let wchan = captureOutput("/bin/ps", ["-o", "wchan=", "-p", String(pid)])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return wchan.isEmpty || wchan == "-" || wchan.hasPrefix("ttyin")
    }

    private func tick() {
        if finished { return }
        if logDirty {
            logDirty = false
            log = console.text
        }
        let clock = fmtClock(Int(Date().timeIntervalSince(started)))
        if withProgress {
            if let path = pfile {
                // (fuera del hilo principal: lsof y la lectura del registro; de vuelta, se pinta)
                if !progressBusy {
                    progressBusy = true
                    DispatchQueue.global(qos: .utility).async { [weak self] in
                        let p: InstallProgress? = readProgress(path)
                        DispatchQueue.main.async {
                            guard let self = self else { return }
                            self.progressBusy = false
                            if self.finished { return }
                            if let pr = p {
                                self.show(pr)
                            } else {
                                let now = fmtClock(Int(Date().timeIntervalSince(self.started)))
                                self.update(nil, "Preparando…", "0 %", "Tiempo: \(now)")
                            }
                        }
                    }
                }
            } else {
                update(nil, "Preparando…", "0 %", "Tiempo: \(clock)")
            }
        } else if let s = seenPct {
            // Sin progreso propio, pero la salida da un porcentaje (una descarga, por ejemplo)
            update(Double(s.1) / 100, "Trabajando…",
                   pctLine(s.1, timeLeft(Date().timeIntervalSince(s.2), s.1 - s.0, 100 - s.1)), "Tiempo: \(clock)")
        } else {
            update(nil, "Trabajando…", "", "Tiempo: \(clock)  ·  sin porcentaje: esta tarea no dice cuánto le queda")
        }
        saveLive()
    }

    /// Mientras la tarea sigue, su registro con lo que lleva la consola (cada TASK_LOG_LIVE s y solo si ha
    /// cambiado): en Configuración se ve qué está haciendo sin esperar a que acabe
    private func saveLive() {
        guard logPath != nil, Date().timeIntervalSince(liveSaved) >= TASK_LOG_LIVE else { return }
        liveSaved = Date()
        let count = log.utf8.count
        if count > 0 && count != liveCount {
            liveCount = count
            saveLog(TASK_RUNNING, log)
        }
    }

    /// La barra y sus textos (solo lo que cambia: el reloj va cada 0,15 s y redibujaría el registro)
    private func update(_ f: Double?, _ what: String, _ pct: String, _ text: String) {
        if fraction != f { fraction = f }
        if barText != what { barText = what }
        if pctText != pct { pctText = pct }
        if info != text { info = text }
    }

    /// «45 %   ·   quedan unos 3 min»
    private func pctLine(_ pct: Int, _ left: String) -> String {
        return "\(pct) %" + (left.isEmpty ? "" : "   ·   " + left)
    }

    private func show(_ p: InstallProgress) {
        let total = ((p.k - 1) * 100 + p.pct) / max(p.n, 1)
        let name = p.name + (p.n > 1 ? "   (\(p.k) de \(p.n))" : "")
        if head != name { head = name }
        let what = p.what.isEmpty ? (p.pct >= 100 ? "terminado" : "") : p.what
        let since = Int(Date().timeIntervalSince1970) - (p.started > 0 ? p.started : Int(started.timeIntervalSince1970))
        var text = "Tiempo: \(fmtClock(since))"
        if p.mode == "lsof" && p.total > 0 {
            text = "\(fmtSize(min(p.done, p.total))) de \(fmtSize(p.total))   ·   " + text
        }
        update(Double(total) / 100, String(what.prefix(1)).uppercased() + String(what.dropFirst()),
               pctLine(total, p.pct < 100 ? timeLeft(Double(since), p.pct, 100 - p.pct) : ""), text)
        if !p.parts.isEmpty && p.parts != parts { parts = p.parts }
        if cur != p.cur { cur = p.cur }
    }

    private func finish(_ status: Int32) {
        if finished { return }
        finished = true
        timer?.invalidate()
        outPipe?.fileHandleForReading.readabilityHandler = nil
        append(pending)
        pending = ""
        // Codigo de salida del instalador (el de script no siempre es el del comando)
        var rc = status
        let text = console.text
        logDirty = false
        let range = NSRange(text.startIndex..., in: text)
        if let m = FIN.matches(in: text, range: range).last, let r = Range(m.range(at: 1), in: text) {
            rc = Int32(text[r]) ?? status
        }
        log = FIN.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "")

        let p = pfile.flatMap { readProgress($0) }
        if let path = pfile { try? FileManager.default.removeItem(atPath: path) }
        let ok = rc == 0 && !cancelled
        // (Sistema, Registro de tareas, con esta ya acabada: cuando su registro está escrito)
        let result: String = cancelled ? "Cancelada" : (ok ? "Terminada bien" : "Ha fallado (código \(rc))")
        let owner = model
        saveLog(result, log.isEmpty ? "(sin salida)" : log) { owner?.taskLogsChanged += 1 }
        info = "Tiempo total: \(fmtClock(Int(Date().timeIntervalSince(started))))"
        if cancelled {
            head = "Cancelado"
            barText = "Cancelado"
            pctText = ""
        } else if ok {
            head = doneText
            barText = "Terminado"
            pctText = "100 %"
            fraction = 1
            cur = 999
            succeeded = true
        } else {
            head = "No se ha podido completar"
            barText = "Error"
            pctText = ""
            if fraction == nil { fraction = 0 }
            showLog = true
            failed = true
            if let pr = p { failedPart = pr.cur }
        }
        if let pr = p { showResults(pr, ok) }
        // (la que se cierra sola, fuera antes de lo que venga después, como en Linux: si lo siguiente abre otra
        // ventana, como la de la dirección y la contraseña de un túnel, no se queda debajo de esta)
        if ok && autoClose { model?.task = nil }
        onDone?(ok, self, p)
        if ok && autoClose {
            model?.toast(doneText)
        } else if model?.taskHidden == true {
            // (en segundo plano: vuelve para enseñar cómo ha ido; si ha fallado, con su registro)
            model?.taskHidden = false
        }
    }

    private func showResults(_ p: InstallProgress, _ ok: Bool) {
        let res = p.results.filter { !$0.0.hasPrefix("bd:") }
        if res.count > 1 || (!res.isEmpty && !ok) {
            let good = res.filter { $0.1 == "0" }.map { "XAMPP-" + itemFolder($0.0) }
            let bad = res.filter { $0.1 != "0" }.map { "XAMPP-" + itemFolder($0.0) }
            var lines: [String] = []
            if !good.isEmpty { lines.append("Instaladas: " + good.joined(separator: ", ")) }
            if !bad.isEmpty { lines.append("Con error: " + bad.joined(separator: ", ") + ". No se ha instalado nada de ellas; mira el registro.") }
            info = lines.joined(separator: "\n")
            if !res.isEmpty && bad.isEmpty { head = doneText }
        }
    }

    // El informe que deja el script al fallar una instalación (uno por versión con error) o, si no
    // lo hay, el final del registro. Devuelve el texto, la carpeta de los logs y si es un informe
    func report() -> (String, String, Bool) {
        var paths: [String] = []
        // Solo los informes de la carpeta de registros: la línea podría escribirla otro programa para
        // mostrar (y copiar) cualquier fichero
        let logs = URL(fileURLWithPath: LOG_DIR).resolvingSymlinksInPath().path + "/"
        for m in REPORT.matches(in: log, range: NSRange(log.startIndex..., in: log)) {
            guard let r = Range(m.range(at: 1), in: log) else { continue }
            let path = String(log[r])
            let real = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
            if real.hasPrefix(logs) && (path as NSString).lastPathComponent == "informe-error.txt"
                && !paths.contains(path) {
                paths.append(path)
            }
        }
        let parts = paths.compactMap { try? String(contentsOfFile: $0, encoding: .utf8) }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        if parts.isEmpty {
            return (String(log.trimmingCharacters(in: .whitespacesAndNewlines).suffix(60_000)), LOG_DIR, false)
        }
        let sep = "\n\n" + String(repeating: "=", count: 70) + "\n\n"
        return (parts.joined(separator: sep), (paths.last! as NSString).deletingLastPathComponent, true)
    }

    /// El botón de la que ha terminado (lo siguiente que se puede hacer). destructive: en rojo (lo que borra)
    func offer(_ label: String, destructive: Bool = false, _ action: @escaping () -> Void) {
        extraDestructive = destructive
        extraLabel = label
        extraAction = action
    }

    func cancel() {
        guard !finished, let p = proc else { return }
        cancelled = true
        // El instalador va en su propia sesion (la de la pseudoterminal): se para su grupo de procesos
        let pg = Process()
        pg.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        pg.arguments = ["-P", String(p.processIdentifier)]
        let pipe = Pipe()
        pg.standardOutput = pipe
        if (try? pg.run()) != nil {
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            pg.waitUntilExit()
            for s in String(decoding: data, as: UTF8.self).components(separatedBy: "\n") {
                if let pid = Int32(s.trimmingCharacters(in: .whitespaces)) {
                    kill(-pid, SIGTERM)
                    kill(pid, SIGTERM)
                }
            }
        }
        p.terminate()
    }

    func closeTapped() {
        if finished {
            model?.task = nil
            return
        }
        if withProgress {
            let t = cancelText ?? ("¿Cancelar la instalación?",
                                   "Se pierde lo descargado y compilado hasta ahora. Las versiones instaladas no se tocan.",
                                   "Cancelar la instalación")
            if !runDialog(title: t.0, text: t.1, okLabel: t.2, style: .warning, destructive: true,
                          cancelLabel: "Seguir").ok { return }
        }
        cancel()
    }
}
