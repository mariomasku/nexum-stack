// MARK: - Progreso (mismo calculo que progress_screen del script)

struct InstallProgress {
    var k = 1, n = 1, started = 0, cur = 0, pct = 0
    var name = "", what = "", mode = ""
    var parts: [String] = []
    var done: Int64 = 0, total: Int64 = 0
    var results: [(String, String)] = []
}

/// Explicación del aviso de certificados (lo que tienen mal y qué hace Arreglarlos)
func certsText(_ d: AppData) -> String {
    var why: [String] = []
    if d.certs.contains(where: { $0.why == "falta" }) {
        why.append("no tienen el certificado (Apache no arrancaría)")
    }
    if d.certs.contains(where: { $0.why == "ca" }) {
        why.append("son de CA (con su clave se puede firmar cualquier web)")
    }
    if !d.cas.isEmpty {
        why.append("los firma una CA de confianza sin límite de dominios (\(d.cas.joined(separator: ", "))) cuya clave puede leer cualquier programa tuyo, como el PHP de una web")
    }
    if d.certs.contains(where: { $0.why == "doble" }) {
        why.append("están mal hechos (tienen una extensión repetida) y Chrome no los abre: dice «La conexión no es privada» (ERR_CERT_INVALID)")
    }
    if certsOnlyBroken(d) {
        return "Los certificados https de estos proyectos " + why.joined(separator: "; ")
            + ". Arreglarlos les hace uno nuevo, bien hecho, y el navegador lo acepta. Pide la contraseña de administrador."
    }
    return "Los certificados https de estos proyectos " + why.joined(separator: "; ")
        + ". Arreglarlos les pone uno propio, que solo vale para su dominio, y quita esa confianza. Después el navegador avisará una vez en cada proyecto: acepta el aviso. Pide la contraseña de administrador."
}

/// Solo hay certificados mal hechos (con una extensión repetida), ninguno en el que confíe todo el Mac
func certsOnlyBroken(_ d: AppData) -> Bool {
    return d.cas.isEmpty && !d.certs.isEmpty && d.certs.allSatisfy { $0.why == "doble" }
}

/// Título del aviso de certificados
func certsTitle(_ d: AppData) -> String {
    return certsOnlyBroken(d) ? "Certificados que Chrome rechaza" : "Certificados en los que confía todo el Mac"
}

/// Dominios del aviso de certificados (los seis primeros)
func certsNames(_ d: AppData) -> String {
    let names = d.certs.map { $0.domain }
    if names.isEmpty { return "Ninguno: solo la CA" }
    return names.prefix(6).joined(separator: ", ") + (names.count > 6 ? " y \(names.count - 6) más" : "")
}

/// Cierra la aplicación y la vuelve a abrir con el script nuevo («nexum ventana» la rehace
/// y la abre cuando esta ya se ha cerrado)
func relaunchApp() {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/bash")
    p.arguments = ["-c", "sleep 2; exec /bin/bash \"$0\" ventana", SCRIPT]
    p.environment = scriptEnv()
    p.standardInput = FileHandle.nullDevice
    p.standardOutput = FileHandle.nullDevice
    p.standardError = FileHandle.nullDevice
    do { try p.run() } catch { message("Vuelve a abrir Nexum Dev Stack", "La versión nueva está instalada."); return }
    NSApp.terminate(nil)
}

/// Muestra una carpeta en el Finder (NSWorkspace.open ejecutaría una carpeta que se llame .app)
func showFolder(_ path: String) {
    NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: path)
}

/// Salida de un programa (vacía si falla o no termina bien)
func captureOutput(_ path: String, _ args: [String]) -> String {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = FileHandle.nullDevice
    do { try p.run() } catch { return "" }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return p.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : ""
}

/// Posicion de lectura de un descriptor ("pid:fd") con lsof: 0t<decimal> o 0x<hexadecimal>
func fdOffset(_ spec: String) -> Int64 {
    let parts = spec.components(separatedBy: ":")
    if parts.count != 2 { return 0 }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
    p.arguments = ["-a", "-p", parts[0], "-d", parts[1], "-o", "-Fo"]
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = FileHandle.nullDevice
    do { try p.run() } catch { return 0 }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    for line in String(decoding: data, as: UTF8.self).components(separatedBy: "\n") where line.hasPrefix("o") {
        let v = String(line.dropFirst())
        if v.hasPrefix("0t") { return Int64(v.dropFirst(2)) ?? 0 }
        if v.hasPrefix("0x") { return Int64(v.dropFirst(2), radix: 16) ?? 0 }
    }
    return 0
}

func readProgress(_ path: String) -> InstallProgress? {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return nil }
    let lines = text.components(separatedBy: "\n")
    guard let start = lines.lastIndex(where: { $0.hasPrefix("I|") }) else { return nil }
    var p = InstallProgress()
    // (cada campo por su nombre: src/comun/ordenes/registros.txt)
    typealias R = Rec.Progreso
    let f = lines[start].components(separatedBy: "|")
    p.k = Int(field(f, R.I.k)) ?? 1
    p.n = Int(field(f, R.I.n)) ?? 1
    p.name = field(f, R.I.name)
    p.started = Int(field(f, R.I.started)) ?? 0
    let section = Array(lines[start...])
    if let c = section.last(where: { $0.hasPrefix("C|") }) {
        p.parts = String(c.dropFirst(2)).components(separatedBy: ";")
    }
    if let s = section.last(where: { $0.hasPrefix("S|") }) {
        let g = s.components(separatedBy: "|")
        p.cur = Int(field(g, R.S.step)) ?? 0
        let from = Int(field(g, R.S.from)) ?? 0, to = Int(field(g, R.S.to)) ?? 0
        p.what = field(g, R.S.what)
        p.mode = field(g, R.S.mode)
        let file = field(g, R.S.file)
        p.total = Int64(field(g, R.S.total)) ?? 0
        let t0 = Int(field(g, R.S.started)) ?? 0
        var done: Int64 = 0
        switch p.mode {
        case "lines":
            if let d = FileManager.default.contents(atPath: file) {
                done = Int64(d.reduce(0) { $1 == 10 ? $0 + 1 : $0 })
            }
        case "bytes":
            if let attrs = try? FileManager.default.attributesOfItem(atPath: file),
               let size = attrs[.size] as? NSNumber {
                done = size.int64Value
            }
        case "time":
            done = Int64(Int(Date().timeIntervalSince1970) - t0)
        case "percent":
            if let h = FileHandle(forReadingAtPath: file) {
                let end = h.seekToEndOfFile()
                h.seek(toFileOffset: end > 8000 ? end - 8000 : 0)
                let tail = String(decoding: h.readDataToEndOfFile(), as: UTF8.self).components(separatedBy: "\n")
                h.closeFile()
                for t in tail.suffix(40) {
                    if let m = PERCENT.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)),
                       let r = Range(m.range(at: 1), in: t) {
                        done = Int64(t[r]) ?? done
                    }
                }
            }
        case "lsof":
            done = fdOffset(file)
        default:
            break
        }
        p.done = done
        var frac: Int64 = 0
        if !p.mode.isEmpty && p.total > 0 { frac = min(done * 1000 / p.total, 990) }
        p.pct = from + (to - from) * Int(frac) / 1000
    }
    p.results = lines.filter { $0.hasPrefix("R|") }
        .map { $0.components(separatedBy: "|") }
        .filter { $0.count > 2 }
        .map { (field($0, R.R.what), field($0, R.R.rc)) }
    if section.contains(where: { $0.hasPrefix("R|") }) {
        p.pct = 100
        p.cur = 999
    }
    return p
}

/// Carpeta (XAMPP-<version>) de un elemento del plan, como en install_stack: php:8.4.26 -> 8.4.26 (desde
/// la 1.38, cada versión en su carpeta con la versión entera; también un parche concreto, php:8.3.10, y
/// parchear:7.4.33); rehacer:8.4.26 -> 8.4 (rehace una XAMPP-X.Y de antes de la 1.38, la de su rama)
func itemFolder(_ item: String) -> String {
    let name = item.components(separatedBy: ":").last ?? item
    if !item.hasPrefix("rehacer:") { return name }
    var parts = name.components(separatedBy: ".")
    if parts.count > 2 { parts.removeLast() }
    return parts.joined(separator: ".")
}
