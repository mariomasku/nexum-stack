/// El nombre que se propone para la BBDD nueva de un proyecto: el último tramo de su carpeta, lo que va después del
/// último «_» (los guiones y los puntos cuentan como «_»): dob-wordpress-panaderia → panaderia (como db_name_guess de
/// Linux)
func dbNameGuess(_ folder: String) -> String {
    let base: String = folder.lowercased()
        .replacingOccurrences(of: "[^a-z0-9_]", with: "_", options: .regularExpression)
        .trimmingCharacters(in: CharacterSet(charactersIn: "_"))
    let last: String = base.components(separatedBy: "_").last ?? ""
    return String((last.isEmpty ? base : last).prefix(40))
}

extension AppModel {
    // MARK: Actualizar proyecto

    /// Abre el diálogo para actualizar el proyecto cargado con lo de producción
    func upOpen(_ x: Project) {
        upCodeOnly = false
        upFolder = x.name
        upSql = ""
        upCode = ""
        upMode = "fusionar"
        upDb = loadedDb(x)
        // ¿Tiene BBDD? La suya (vinculada o de su configuración) y que exista en la versión activa
        var activeDbs: [String] = []
        if let d = data { activeDbs = d.dbs[d.active] ?? [] }
        let named: Bool = validDbName(upDb)
        upNoDb = !named || !activeDbs.contains(upDb)
        upCreateDb = upNoDb
        upDbGone = (upNoDb && named) ? upDb : ""
        upDbKnown = !upNoDb
        if upNoDb && upDb.isEmpty {
            // (se propone un nombre, como en Nuevo proyecto: el último tramo de su carpeta)
            upDb = dbNameGuess(x.name)
        }
        upSqlError = ""
        upCodeError = ""
        upShown = true
    }

    /// ⋮ de una fila de la lista, «Actualizar código…»: solo el código de producción, sin cargar el proyecto ni tocar
    /// su BBDD (como en Linux). El mismo diálogo y el mismo camino que el código de Actualizar proyecto (upAsk: el git
    /// pull si es un repositorio), sin --bd ni --base
    func upOpenCode(_ x: Project) {
        upCodeOnly = true
        upFolder = x.name
        upSql = ""
        upCode = ""
        upMode = "fusionar"
        upDb = ""
        upNoDb = false
        upCreateDb = false
        upDbGone = ""
        upDbKnown = false
        upSqlError = ""
        upCodeError = ""
        upShown = true
    }

    /// Fichero o carpeta elegidos o arrastrados (ruta vacía: quitarlo). Lo que no vale se dice en su zona
    func upSet(code: Bool, _ path: String) {
        var isDir: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDir)
        let low = path.lowercased()
        if code {
            let ok = path.isEmpty || (exists && (isDir.boolValue || [".zip", ".tar", ".tgz", ".tar.gz", ".tar.bz2", ".tar.xz"].contains(where: { low.hasSuffix($0) })))
            upCodeError = ok ? "" : "Tiene que ser un .zip, un .tar.gz o una carpeta"
            upCode = ok ? path : ""
        } else {
            let ok = path.isEmpty || (exists && !isDir.boolValue && [".sql", ".gz", ".zip"].contains(where: { low.hasSuffix($0) }))
            upSqlError = ok ? "" : "Tiene que ser .sql, .gz o .zip"
            upSql = ok ? path : ""
        }
    }

    func upPick(code: Bool, folder: Bool) {
        let panel = NSOpenPanel()
        panel.title = code ? "Código de producción" : "Base de datos de producción"
        panel.prompt = "Elegir"
        panel.canChooseFiles = !folder
        panel.canChooseDirectories = folder
        panel.allowsMultipleSelection = false
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        if modalFront({ panel.runModal() }) == .OK, let url = panel.url { upSet(code: code, url.path) }
    }

    /// Antes de copiar: si es un repositorio, ¿git pull antes?, avisando de lo que no se ha subido
    func upAsk() {
        upShown = false
        let only = upCodeOnly
        let folder = upFolder, sql = only ? "" : upSql, db = only ? "" : upDb.trimmingCharacters(in: .whitespaces)
        let code = upCode, mode = upMode
        let making = !only && upNoDb && upCreateDb
        var what: [String] = []
        if making {
            let how: String = sql.isEmpty ? ", vacía," : " con el volcado"
            what.append("Se crea la BBDD " + db + how + " y queda como la de " + folder + ".")
        }
        if !code.isEmpty {
            let name = (code as NSString).lastPathComponent
            what.append(mode == "fusionar" ? "Se fusiona «\(name)» con \(HTDOCS)/\(folder)."
                        : "Se sobrescribe la carpeta con «\(name)» en \(HTDOCS)/\(folder): se borra lo que no traiga.")
        }
        if !sql.isEmpty {
            what.append(making ? "Se carga «\((sql as NSString).lastPathComponent)» en ella."
                        : "La BBDD \(db) se vacía y se carga «\((sql as NSString).lastPathComponent)».")
        }
        runQuick(["gui-proyecto-git", folder]) { _, out in
            let f = parseLines(out).first(where: { $0.first == "G" && $0.count >= 6 })
            guard !code.isEmpty, let g = f, g[1] == "1" else {
                // (con un volcado, la casilla de cargarlo como root)
                let c = confirmCopy("¿Actualizar \(folder)?", "", "Actualizar", steps: what, rootCheck: !sql.isEmpty)
                if c.ok {
                    self.upStart(folder, sql, db, code, mode, pull: false, copy: c.copy, create: making, root: c.root)
                }
                return
            }
            let dirty = Int(g[3]) ?? 0, ahead = Int(g[4]) ?? 0
            var state = ["Rama " + (g[2].isEmpty ? "sin rama (HEAD suelto)" : g[2])]
            if dirty > 0 { state.append(plural(dirty, "cambio", "cambios") + " sin commit") }
            if ahead > 0 { state.append(plural(ahead, "commit", "commits") + " sin subir") }
            var text = [state.joined(separator: "  ·  ")]
            if dirty > 0 || ahead > 0 { text.append("Revisa antes lo que estás trabajando: lo sustituido no queda en git (solo en la copia, si la guardas).") }
            let canPull = g[5] == "1" && !g[2].isEmpty
            text.append(canPull ? "Con el pull, la carpeta se equipara antes al repositorio. Si choca con tus cambios, se para sin tocar nada."
                        : "No se puede hacer pull: no tiene origin o no está en una rama.")
            let alert = NSAlert()
            alert.messageText = "¿Hacer git pull antes de copiar?"
            let steps = dialogSteps(what)
            let note = dialogLabel(text.joined(separator: "\n\n"), color: .secondaryLabelColor, align: .left)
            let cc = copyCheckViews()
            let rc = rootCheckViews()
            let parts: [NSView] = sql.isEmpty ? [steps, note, cc.box, cc.note] : [steps, note, cc.box, cc.note, rc.box, rc.note]
            alert.accessoryView = dialogStack(parts)
            if canPull { alert.addButton(withTitle: "Hacer pull y copiar") }
            alert.addButton(withTitle: "Copiar sin pull")
            alert.addButton(withTitle: "Cancelar")
            let resp = withExtendedLifetime(cc.validator) { modalFront({ alert.runModal() }) }
            let copy = cc.box.state == .on
            let root: Bool = !sql.isEmpty && rc.box.state == .on
            if canPull && resp == .alertFirstButtonReturn {
                self.upStart(folder, sql, db, code, mode, pull: true, copy: copy, create: making, root: root)
            } else if resp == (canPull ? .alertSecondButtonReturn : .alertFirstButtonReturn) {
                self.upStart(folder, sql, db, code, mode, pull: false, copy: copy, create: making, root: root)
            }
        }
    }

    /// create: el proyecto no tiene BBDD y se crea (--crear-base)
    /// root: el volcado, como root (--como-root; sin él, con el usuario de su BBDD)
    func upStart(_ folder: String, _ sql: String, _ db: String, _ code: String, _ mode: String, pull: Bool, copy: Bool,
                 create: Bool = false, root: Bool = false) {
        var args = ["actualizar-proyecto", folder] + (copy ? ["--copia"] : []) + (create ? ["--crear-base"] : [])
        if !code.isEmpty { args += ["--codigo", code, "--modo", mode] + (pull ? ["--pull"] : []) }
        if !sql.isEmpty { args += ["--bd", sql] + (root ? ["--como-root"] : []) }
        // (también solo con el código: al volver a cargarlo, su configuración vuelve a esta BBDD)
        if !db.isEmpty { args += ["--base", db] }
        let go = {
            _ = self.runTask("Actualizando \(folder)", args, progress: true, doneText: "\(folder) actualizado", env: self.dbEnv(),
                             cancelText: ("¿Cancelar la actualización?",
                                          "El proyecto se queda a medias, con lo hecho hasta ahora."
                                              + (copy ? " Lo sustituido sigue en ~/nexum-backups." : ""),
                                          "Cancelar la actualización"))
        }
        if sql.isEmpty && !create { go() } else { checkDbAccess { go() } }
    }

    /// Al escribir en el buscador: un repositorio pegado (botón de copiar de Repositorios) o escrito entero
    /// queda elegido
    func npRepoTyped(_ text: String) {
        npRepoQuery = text
        let q = repoQuery(text)
        if let r = npRepos.first(where: { $0.full.lowercased() == q }), npUrl != "git@github.com:\(r.full).git" {
            npPickRepo(r)
        }
    }

    /// Repositorio elegido de la lista de GitHub: su dirección SSH (con tu clave), su carpeta y, si su web es
    /// la de producción, su dominio para el paso 4 (en una tienda, falsearlo)
    func npPickRepo(_ r: RepoItem) {
        npRepoQuery = r.full
        npUrl = "git@github.com:\(r.full).git"
        if npFolderAuto { npFolder = folderFromGitURL(npUrl) }
        npFolderChanged()
        var dom = r.web.lowercased().replacingOccurrences(of: "^https?://", with: "", options: .regularExpression)
        dom = String(dom.split(separator: "/").first ?? "").components(separatedBy: ":").first ?? ""
        if matches(DOMAIN_RX, dom) {
            npDomain = dom
            npFake = r.prefix.contains("prestashop") || r.name.contains("prestashop")
        }
        npRepoNote = "Se clona por SSH, con tu clave: \(npUrl)" + (dom.isEmpty ? "" : "  ·  web: \(dom)")
    }

    /// ¿Se puede seguir desde el paso del asistente? (y, si no, por qué: vacío si solo falta escribirlo)
    func npCheck() -> (Bool, String) {
        let d = data ?? AppData()
        switch npStep {
        case 1:
            let url = npUrl.trimmingCharacters(in: .whitespaces)
            let folder = npFolder.trimmingCharacters(in: .whitespaces)
            if url.isEmpty { return (false, "") }
            if !matches(GIT_URL_RX, url) {
                return (false, "La dirección no es válida: usa https://… o git@servidor:usuario/repositorio.git")
            }
            if folder.isEmpty { return (false, "") }
            if !matches(NEW_FOLDER_RX, folder) || folder == ".lvm-sin-proyecto" {
                return (false, "Pon un nombre de carpeta: letras sin acentos, números, punto, _ y -")
            }
            if (try? FileManager.default.attributesOfItem(atPath: HTDOCS + "/" + folder)) != nil {
                return (false, "Ya existe htdocs/\(folder): elige otro nombre")
            }
            return (true, "")
        case 2:
            return (d.installs.contains { $0.folder == npVersion }, "")
        case 4, 7:
            return (true, "")
        case 5:
            // (lo que no vale de la rama nueva; si no, el fallo de rama-proyecto, si lo ha habido)
            if let p = npBranchChoice().2 { return (false, p) }
            return (!npBranchBusy, npBranchErr)
        case 6:
            // (la BBDD y el código: alguno de los dos; con volcado, el nombre de su BBDD nueva, que no esté ya)
            if npFile == nil && npCode.isEmpty { return (false, "") }
            if npFile != nil {
                let db = npDb.trimmingCharacters(in: .whitespaces)
                if db.isEmpty { return (false, "Pon el nombre de la BBDD nueva") }
                if cleanDbName(db).isEmpty {
                    return (false, "El nombre de la BBDD solo puede llevar letras sin acentos, números, _ y -")
                }
                if (d.dbs[npVersion] ?? []).contains(where: { $0.lowercased() == db.lowercased() }) {
                    return (false, "XAMPP-\(npVersion) ya tiene una BBDD \(db): elige otro nombre")
                }
            }
            return (true, "")
        default:
            let dom = npDomain.trimmingCharacters(in: .whitespaces).lowercased()
            if npFake && !matches(DOMAIN_RX, dom) {
                return (false, dom.isEmpty ? "" : "Dominio no válido (por ejemplo: midominio.com)")
            }
            // (un vhost de ese dominio que lleva a otra carpeta: nuevo-dominio no lo toca y pararía a mitad;
            // uno que ya lleva a esta, se usa)
            let folder: String = npFolder.trimmingCharacters(in: .whitespaces)
            if npFake, let other = (hosts ?? []).first(where: { (h: HostEntry) -> Bool in
                h.folder != folder && ([h.name.lowercased()] + h.alias.lowercased().split(separator: " ").map(String.init)).contains(dom)
            }) {
                let to: String = other.folder.isEmpty ? "una carpeta de fuera de htdocs" : "htdocs/\(other.folder)"
                return (false, "Ya hay un vhost para \(dom) que lleva a \(to), no a esta carpeta: no se puede falsear para este proyecto. Apágalo aquí o cambia ese vhost («Editar vhosts»).")
            }
            return (true, "")
        }
    }

    func npGo(_ step: Int) {
        switch npStep {
        case 5: npBranchGo(); return
        case 6: npExtraGo(); return
        case 7: npClose(); return
        default: break
        }
        let next = npStep + step
        if next >= 4 {
            mountProject()
            return
        }
        if next == 2 && !(data?.installs ?? []).contains(where: { $0.folder == npVersion }) {
            npVersion = data?.active ?? data?.installs.first?.folder ?? ""
        }
        npStep = max(1, next)
    }

    func npPickDump() {
        let panel = NSOpenPanel()
        panel.title = "Elegir el volcado de la BBDD"
        panel.prompt = "Elegir"
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = fileTypes(["sql", "gz", "zip"])
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        if modalFront({ panel.runModal() }) == .OK, let url = panel.url { npSet(code: false, url.path) }
    }

    /// Paso 1 del asistente: el volcado (con el nombre de su BBDD nueva) o el código de producción, elegidos o arrastrados (ruta
    /// vacía: quitarlo). Lo que no vale se dice en su zona
    func npSet(code: Bool, _ path: String) {
        var isDir: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDir)
        let low = path.lowercased()
        if code {
            let ok = path.isEmpty || (exists && (isDir.boolValue || [".zip", ".tar", ".tgz", ".tar.gz", ".tar.bz2", ".tar.xz"].contains(where: { low.hasSuffix($0) })))
            npCodeError = ok ? "" : "Tiene que ser un .zip, un .tar.gz o una carpeta"
            npCode = ok ? path : ""
        } else {
            let ok = path.isEmpty || (exists && !isDir.boolValue && [".sql", ".gz", ".zip"].contains(where: { low.hasSuffix($0) }))
            npSqlError = ok ? "" : "Tiene que ser .sql, .gz o .zip"
            npFile = ok && !path.isEmpty ? path : nil
            // (con el volcado, el nombre de su BBDD nueva: propuesto por la carpeta)
            if npFile != nil && (npDbAuto || npDb.isEmpty) { npDbGuess() }
        }
    }

    /// El nombre propuesto para la BBDD nueva: el último tramo de la carpeta
    func npDbGuess() {
        let f = npFolder.trimmingCharacters(in: .whitespaces)
        npDb = f.isEmpty ? "" : dbNameGuess(f)
        npDbAuto = true
    }

    /// La carpeta ha cambiado: con volcado y el nombre propuesto, se propone el de la nueva
    func npFolderChanged() {
        if npFile != nil && npDbAuto { npDbGuess() }
    }

    func npPick(code: Bool, folder: Bool) {
        if !code && !folder { npPickDump(); return }
        let panel = NSOpenPanel()
        panel.title = "Código de producción"
        panel.prompt = "Elegir"
        panel.canChooseFiles = !folder
        panel.canChooseDirectories = folder
        panel.allowsMultipleSelection = false
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        if modalFront({ panel.runModal() }) == .OK, let url = panel.url { npSet(code: true, url.path) }
    }

    /// Sin BBDD: lo que pasa con la web (por el nombre del repositorio y de la carpeta, si es un WordPress o una
    /// tienda; si no se sabe, los dos casos)
    func npNoDbNote() -> String {
        let name = (npUrl + " " + npFolder).lowercased()
        let then = "Pásasela cuando quieras con «Actualizar», en el visor del proyecto."
        if name.contains("prestashop") {
            return "Es una tienda PrestaShop: la web no funcionará hasta que tenga su BBDD. " + then
        }
        if name.contains("wordpress") || name.range(of: "(^|[^a-z0-9])wp[-_]", options: .regularExpression) != nil {
            return "Es un WordPress: la web no funcionará hasta que tenga su BBDD. " + then
        }
        return "Sin BBDD vinculada. Si es un WordPress o una tienda PrestaShop, la web no funcionará hasta que tenga la suya. " + then
    }

    /// Las tareas del asistente que ya han acabado, cerradas: hasta que se cierra una, la cola no lanza la siguiente
    func npFree() {
        if let t = task, t.embedded, t.finished { task = nil }
    }

    /// Una tarea con su avance dentro del asistente (sin hoja). done(bien) al acabar
    func npTask(_ title: String, _ args: [String], progress: Bool = false, doneText: String, env: [String: String] = [:],
                _ done: @escaping (Bool) -> Void) {
        npFree()
        DispatchQueue.main.async {
            _ = self.runTask(title, args, progress: progress, doneText: doneText, env: env, embedded: true) { ok, _, _ in
                DispatchQueue.main.async { done(ok) }
            }
        }
    }

    /// Paso 4: se clona y se carga sin BBDD (la BBDD, si se quiere, en el paso 6) y, si se ha pedido, se falsea su
    /// dominio; con el avance aquí dentro. Al acabar bien, la rama
    func mountProject() {
        let url = npUrl.trimmingCharacters(in: .whitespaces)
        let folder = npFolder.trimmingCharacters(in: .whitespaces)
        let version = npVersion
        let domain = npFake ? npDomain.trimmingCharacters(in: .whitespaces).lowercased() : ""
        npFlow = true
        npFailed = false
        npFolderDone = folder
        npDomainDone = domain
        npStep = 4
        npTask("Montando el proyecto \(folder)", ["montar-proyecto", url, folder, version, "--sin-bd"], progress: true,
               doneText: "\(folder) está clonado y cargado en XAMPP-\(version)") { ok in
            guard ok else { self.npFailed = true; return }
            self.toast("Proyecto nuevo montado: \(folder) en XAMPP-\(version)")
            if domain.isEmpty {
                self.askBranch(folder)
                return
            }
            self.npTask("Falseando \(domain) para \(folder)", ["nuevo-dominio", domain, folder],
                        doneText: "\(domain) falseado: se abre en local") { faked in
                if !faked { self.npDomainDone = "" }
                self.askBranch(folder)
            }
        }
    }

    /// Paso 5: la rama elegida (rama-proyecto, con tu usuario) y VS Code; después, la BBDD y el código
    func npBranchChoice() -> (String?, Bool, String?) {
        let g = npBranchG["G"] ?? ["G", "2"]
        let current = field(npBranchG["A"] ?? [], 1)
        let changes = Int(field(npBranchG["N"] ?? [], 1)) ?? 0
        if field(g, 1) != "1" || changes > 0 { return (nil, false, nil) }
        if npBranchNew {
            let name = npBranchName.trimmingCharacters(in: .whitespaces)
            if name.isEmpty { return (nil, true, "") }
            if !branchNameOK(name) {
                return (name, true, "«\(name)» no vale como nombre de rama: sin espacios ni ~ ^ : ? * [ \\, sin .. y sin - ni / al principio ni / o punto al final")
            }
            if npBranches.contains(where: { $0[1] == name }) { return (name, true, "Ya hay una rama \(name): elígela de la lista de arriba") }
            return (name, true, nil)
        }
        return (npBranchPick.isEmpty || npBranchPick == current ? nil : npBranchPick, false, nil)
    }

    func npBranchGo() {
        let (branch, isNew, problem) = npBranchChoice()
        if problem != nil { return }
        let folder = npFolderDone, path = HTDOCS + "/" + npFolderDone, open = npOpenCode && vscodeURL() != nil
        guard let b = branch else {
            if open { openInVSCode(path) }
            npStep = 6
            return
        }
        npBranchBusy = true
        npBranchErr = ""
        runQuick(["rama-proyecto", folder, b] + (isNew ? ["--nueva"] : [])) { rc, out in
            self.npBranchBusy = false
            if rc == 0 {
                self.npBranchDone = b
                if open { openInVSCode(path) }
                self.npStep = 6
            } else {
                let last = out.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.last ?? "sin respuesta"
                self.npBranchErr = "No se ha podido cambiar de rama: " + last
            }
        }
    }

    /// Paso 6, «Actualizar el proyecto»: actualizar-proyecto con la BBDD nueva (creada con el volcado, como root) y el
    /// código fusionado sobre el clon, con su avance aquí dentro. Después, cómo ha quedado
    func npExtraGo() {
        let folder = npFolderDone, db = npDb.trimmingCharacters(in: .whitespaces), code = npCode
        var args = ["actualizar-proyecto", folder]
        if !code.isEmpty { args += ["--codigo", code, "--modo", "fusionar"] }
        if let f = npFile { args += ["--bd", f, "--base", db, "--crear-base", "--como-root"] }
        npExtraDb = npFile != nil ? db : ""
        npExtraCode = code
        let withDb = npFile != nil
        let go: () -> Void = {
            self.npTask("Actualizando \(folder)", args, progress: true, doneText: "\(folder) actualizado",
                        env: withDb ? self.dbEnv() : [:]) { ok in
                if ok { self.npDone() }
            }
        }
        if withDb { checkDbAccess { go() } } else { go() }
    }

    /// Paso 7: cómo ha quedado
    func npDone() {
        npFree()
        npFlow = false
        npStep = 7
    }

    /// El botón de la izquierda: Cancelar (pasos 1 a 3), Más tarde (la rama), Saltar (la BBDD y el código) o Cerrar
    func npSkip() {
        switch npStep {
        case 5: npStep = 6
        case 6: npDone()
        default: npClose()
        }
    }

    /// Cerrar el asistente: con una tarea suya en marcha, solo se esconde (al volver a abrirlo, donde estaba)
    func npClose() {
        if let t = task, t.embedded, !t.finished {
            npOpen = false
            return
        }
        npFree()
        npFlow = false
        newProject(false)
    }

    /// Proyecto recién montado: sus ramas (gui-ramas-proyecto, solo lee) y el diálogo «¿En qué rama empiezas a
    /// trabajar?»
    func askBranch(_ folder: String) {
        runQuick(["gui-ramas-proyecto", folder]) { _, out in
            let lines = parseLines(out)
            var f: [String: [String]] = [:]
            for l in lines where !l.isEmpty && f[l[0]] == nil { f[l[0]] = l }
            let found: [[String]] = lines.filter { $0.count >= 4 && $0[0] == "R" && !$0[1].isEmpty }
            // (en el asistente de Nuevo proyecto, su paso 5; si no, su diálogo)
            if self.npFlow && self.npFolderDone == folder {
                self.npBranchStep(f, found)
            } else {
                self.branchDialog(folder, f, found)
            }
        }
    }

    /// Paso 5 del asistente: la rama en la que ha quedado el clon (la primera) y las demás, para elegir
    func npBranchStep(_ f: [String: [String]], _ found: [[String]]) {
        npFree()
        let current = field(f["A"] ?? [], 1)
        var all = found
        if !current.isEmpty && !all.contains(where: { $0[1] == current }) { all.insert(["R", current, "1", "0"], at: 0) }
        npBranchG = f
        npBranches = all.filter { $0[1] == current } + all.filter { $0[1] != current }
        npBranchNew = npBranches.isEmpty
        npBranchPick = npBranches.first?[1] ?? ""
        npBranchName = ""
        npBranchErr = ""
        npOpenCode = vscodeURL() != nil
        npStep = 5
    }

    /// La rama en la que ha quedado el clon (la predeterminada) y las demás, locales y de origin: elegir una que ya
    /// existe o crear una nueva a partir de la actual, y la casilla de abrirlo en Visual Studio Code (marcada si está
    /// instalado). «Empezar a trabajar»: rama-proyecto (con tu usuario) y, después, VS Code. «Más tarde»: se queda en
    /// la predeterminada y no se hace nada más
    private func branchDialog(_ folder: String, _ f: [String: [String]], _ found: [[String]]) {
        let path: String = HTDOCS + "/" + folder
        let g: [String] = f["G"] ?? ["G", "2", "sin respuesta del instalador"]
        let isGit: Bool = field(g, 1) == "1"
        let current: String = field(f["A"] ?? [], 1)
        let changes: Int = Int(field(f["N"] ?? [], 1)) ?? 0
        let hasCode: Bool = vscodeURL() != nil
        var all: [[String]] = found
        if !current.isEmpty && !all.contains(where: { $0[1] == current }) {
            all.insert(["R", current, "1", "0"], at: 0)
        }
        // (la actual, la primera)
        let branches: [[String]] = all.filter { $0[1] == current } + all.filter { $0[1] != current }
        let names: [String] = branches.map { $0[1] }

        let alert = NSAlert()
        alert.messageText = "¿En qué rama empiezas a trabajar?"
        alert.alertStyle = .informational
        let ok = alert.addButton(withTitle: "Empezar a trabajar")
        let later = alert.addButton(withTitle: "Más tarde")
        later.keyEquivalent = "\u{1b}"
        let validator = DialogValidator()
        let group = RadioGroup()
        let small = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        var views: [NSView] = []
        if isGit {
            let at: String = current.isEmpty ? ", sin ninguna rama elegida" : " en la rama \(current) (la predeterminada del repositorio)"
            views.append(dialogLabel("«\(folder)» está montado\(at). Sigue en ella, elige otra del repositorio o crea una rama nueva a partir de ella para empezar a trabajar."))
        } else {
            let why: String = field(g, 1) == "2" ? field(g, 2) : ""
            views.append(dialogLabel("«\(folder)» está montado, pero no es un repositorio git\(why.isEmpty ? "" : " (\(why))"): no tiene ramas. Puedes abrirlo ya en Visual Studio Code."))
        }
        let exist = NSButton(radioButtonWithTitle: "Una rama que ya existe:", target: group, action: #selector(RadioGroup.pick(_:)))
        let new = NSButton(radioButtonWithTitle: current.isEmpty ? "Una rama nueva:" : "Una rama nueva a partir de \(current):",
                           target: group, action: #selector(RadioGroup.pick(_:)))
        group.buttons = [exist, new]
        group.onPick = { _ in validator.update() }
        let pop = DropDownButton(frame: NSRect(x: 0, y: 0, width: 360, height: 26), pullsDown: false)
        for b in branches {
            let place: String = b[1] == current ? "la actual"
                : field(b, 2) != "1" ? "de origin: se crea en local siguiendo a origin"
                : field(b, 3) != "1" ? "local" : "local y en origin"
            pop.addItem(withTitle: "\(b[1])  (\(place))")
        }
        if !branches.isEmpty { pop.selectItem(at: 0) }
        pop.target = validator
        pop.action = #selector(DialogValidator.changed(_:))
        let entry = NSTextField(string: "")
        entry.placeholderString = "nombre-de-la-rama"
        entry.delegate = validator
        entry.translatesAutoresizingMaskIntoConstraints = false
        entry.widthAnchor.constraint(equalToConstant: 360).isActive = true
        let err = NSTextField(wrappingLabelWithString: " ")
        err.font = small
        err.textColor = WARN_NS
        err.preferredMaxLayoutWidth = DIALOG_WIDTH - 40
        func indented(_ v: NSView) -> NSView {
            let row = NSStackView(views: [v])
            row.orientation = .horizontal
            row.edgeInsets = NSEdgeInsets(top: 0, left: 20, bottom: 0, right: 0)
            return row
        }
        if isGit {
            if branches.isEmpty {
                exist.isEnabled = false
                exist.state = .off
                new.state = .on
            } else {
                exist.state = .on
                new.state = .off
            }
            views.append(dialogOptions([exist, indented(pop), new, indented(entry), indented(err)], spacing: 8))
            if changes > 0 {
                let w = NSTextField(wrappingLabelWithString: "Tiene \(plural(changes, "cambio", "cambios")) sin commit: no se puede cambiar de rama hasta hacer commit o descartarlos (se queda en \(current.isEmpty ? "la que está" : current)).")
                w.font = small
                w.textColor = WARN_NS
                w.preferredMaxLayoutWidth = DIALOG_WIDTH
                views.append(w)
                let controls: [NSControl] = [exist, new, pop, entry]
                for c in controls { c.isEnabled = false }
            }
        }
        let vsc = NSButton(checkboxWithTitle: "Abrir en Visual Studio Code", target: validator, action: #selector(DialogValidator.changed(_:)))
        vsc.state = hasCode ? .on : .off
        vsc.isEnabled = hasCode
        var codeViews: [NSView] = [vsc]
        if !hasCode {
            let n = NSTextField(wrappingLabelWithString: "Visual Studio Code no está instalado: descárgalo de code.visualstudio.com y muévelo a Aplicaciones.")
            n.font = small
            n.textColor = .secondaryLabelColor
            n.preferredMaxLayoutWidth = DIALOG_WIDTH - 40
            codeViews.append(indented(n))
        }
        views.append(dialogOptions(codeViews, spacing: 4))

        /// (rama, es nueva, problema): la rama a la que se cambia (nil si se queda en la actual); el problema, nil si
        /// se puede, "" si falta escribirla o lo que no vale
        func choice() -> (String?, Bool, String?) {
            if !isGit || changes > 0 { return (nil, false, nil) }
            if new.state == .on {
                let name: String = entry.stringValue.trimmingCharacters(in: .whitespaces)
                if name.isEmpty { return (nil, true, "") }
                if !branchNameOK(name) {
                    return (name, true, "«\(name)» no vale como nombre de rama: sin espacios ni ~ ^ : ? * [ \\, sin .. y sin - ni / al principio ni / o punto al final")
                }
                if names.contains(name) { return (name, true, "Ya hay una rama \(name): elígela de la lista de arriba") }
                return (name, true, nil)
            }
            let i: Int = pop.indexOfSelectedItem
            let chosen: String = i >= 0 && i < names.count ? names[i] : ""
            return (chosen.isEmpty || chosen == current ? nil : chosen, false, nil)
        }
        func steps(_ branch: String?, _ isNew: Bool, _ code: Bool) -> [String] {
            var out: [String] = []
            if let b = branch, isNew {
                out.append("Se crea la rama \(b) a partir de \(current.isEmpty ? "la actual" : current) y se cambia a ella (git switch -c, con tu usuario).")
            } else if let b = branch {
                let remoteOnly: Bool = branches.contains { $0[1] == b && field($0, 2) != "1" }
                out.append("Se cambia a la rama \(b) (git switch, con tu usuario)" + (remoteOnly ? ": como solo está en origin, se crea en local siguiendo a origin/\(b)." : "."))
            } else if isGit {
                out.append(current.isEmpty ? "Se queda como está." : "Se queda en la rama \(current).")
            }
            if code { out.append("Se abre \(path) en Visual Studio Code.") }
            return out
        }
        // (con el paso más largo, el diálogo ya tiene su alto mayor: luego los pasos solo se acortan)
        let stepsLabel = dialogSteps(steps("una-rama-de-origin-con-nombre-largo", false, true) + [" "])
        stepsLabel.translatesAutoresizingMaskIntoConstraints = false
        stepsLabel.widthAnchor.constraint(equalToConstant: DIALOG_WIDTH).isActive = true
        views.append(stepsLabel)
        validator.update = {
            let (branch, isNew, problem) = choice()
            if isGit && changes == 0 {
                pop.isEnabled = exist.state == .on
                entry.isEnabled = new.state == .on
            }
            err.stringValue = problem.map { $0.isEmpty ? " " : $0 } ?? " "
            stepsLabel.attributedStringValue = dialogSteps(steps(branch, isNew, vsc.state == .on)).attributedStringValue
            ok.isEnabled = problem == nil && (branch != nil || vsc.state == .on)
        }
        validator.update()
        alert.accessoryView = dialogStack(views, spacing: 12)
        // (el validador y el grupo, vivos mientras se ve el diálogo: los controles no los retienen)
        let resp = withExtendedLifetime((validator, group)) { alert.runStyled() }
        let (chosen, isNew, problem) = choice()
        let code: Bool = vsc.state == .on
        guard resp == .alertFirstButtonReturn, problem == nil else { return }
        guard let branch = chosen else {
            if code { openInVSCode(path) }
            return
        }
        var args: [String] = ["rama-proyecto", folder, branch]
        if isNew { args.append("--nueva") }
        _ = runTask("Rama de trabajo de \(folder): \(branch)", args,
                    doneText: "\(folder), en la rama \(branch)" + (isNew ? " (nueva)" : ""), autoClose: true) { done, _, _ in
            guard done else { return }
            if code { openInVSCode(path) }
        }
    }

    /// Vaciar var/cache de la tienda PrestaShop de la base (la carpeta la busca el script)
    func clearCache(_ db: String) {
        runTask("Vaciando la caché de la tienda de \(db)", ["vaciar-cache", "--bd", db],
                doneText: "Caché vaciada", autoClose: true)
    }

    /// Menú ⋮ de un proyecto: vaciar var/cache de esa tienda (por su carpeta: varias pueden usar la misma base)
    func clearCache(folder: String, db: String) {
        runTask("Vaciando la caché de la tienda de \(db)", ["vaciar-cache", folder],
                doneText: "Caché vaciada", autoClose: true)
    }

    /// ⋮ o su botón del visor, Limpiar caché…: lo que tiene de caché, registros y restos de actualizaciones (gui-limpiar-proyecto),
    /// cada cosa con sus carpetas, lo que ocupa y su casilla (marcada); se confirma con lo que se va a hacer y se
    /// lanza limpiar-proyecto con lo marcado. Si no tiene nada, se dice
    func cleanProject(_ x: Project) {
        let name = x.name
        runQuick(["gui-limpiar-proyecto", name]) { _, out in
            var found: [(key: String, size: CleanSize, paths: String)] = []
            for f in parseLines(out) where f.count >= 5 && f[0] == "P" {
                if let b = Int64(f[2]), let n = Int(f[3]), n > 0 {
                    found.append((key: f[1], size: CleanSize(bytes: b, files: n), paths: f[4]))
                }
            }
            guard !found.isEmpty else {
                message("Nada que limpiar", "No hay cachés ni registros que limpiar en \(name).")
                return
            }
            // Una casilla por cosa (marcadas), con sus carpetas debajo, y el aviso en rojo
            let alert = NSAlert()
            alert.messageText = "Limpiar la caché de «\(name)»"
            alert.informativeText = "Marca lo que quieres limpiar. Las carpetas se quedan, vacías; nada de las imágenes ni de lo que se sube a la web."
            alert.alertStyle = .informational
            let ok = alert.addButton(withTitle: "Limpiar lo marcado…")
            ok.hasDestructiveAction = true
            ok.keyEquivalent = ""
            let cancel = alert.addButton(withTitle: "Cancelar")
            cancel.keyEquivalent = "\u{1b}"
            let validator = DialogValidator()
            let stack = NSStackView()
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 4
            var made: [NSButton] = []
            for it in found {
                let title = PROJECT_CLEAN_ITEMS.first(where: { $0.key == it.key })?.title ?? it.key
                let b = NSButton(checkboxWithTitle: "\(title) · \(cleanSizeText(it.size))", target: validator,
                                 action: #selector(DialogValidator.changed(_:)))
                b.state = .on
                stack.addArrangedSubview(b)
                let p = NSTextField(wrappingLabelWithString: it.paths.split(separator: ",").joined(separator: ", "))
                p.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
                p.textColor = .secondaryLabelColor
                p.preferredMaxLayoutWidth = DIALOG_WIDTH - 22
                let row = NSStackView(views: [p])
                row.edgeInsets = NSEdgeInsets(top: 0, left: 22, bottom: 6, right: 0)
                stack.addArrangedSubview(row)
                made.append(b)
            }
            let boxes = made
            let w = NSTextField(wrappingLabelWithString: CLEAN_WARNING)
            w.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
            w.textColor = WARN_NS
            w.preferredMaxLayoutWidth = DIALOG_WIDTH
            stack.addArrangedSubview(w)
            validator.update = { ok.isEnabled = boxes.contains { $0.state == .on } }
            validator.update()
            stack.layoutSubtreeIfNeeded()
            stack.frame = NSRect(x: 0, y: 0, width: DIALOG_WIDTH, height: max(stack.fittingSize.height, 24))
            alert.accessoryView = stack
            // (el validador, vivo mientras se ve el diálogo: el botón no lo retiene)
            let resp = withExtendedLifetime(validator) { alert.runStyled() }
            guard resp == .alertFirstButtonReturn else { return }
            let chosen = zip(found, boxes).filter { $0.1.state == .on }.map { $0.0 }
            guard !chosen.isEmpty else { return }
            let steps = chosen.map { it -> String in
                let info = PROJECT_CLEAN_ITEMS.first(where: { $0.key == it.key })
                return "\(info?.title ?? it.key) (\(cleanSizeText(it.size))): \(info?.step ?? "se limpia") (\(it.paths.split(separator: ",").joined(separator: ", ")))."
            }
            guard confirm("¿Limpiar la caché de «\(name)»?", "Si algo es del administrador (lo que creó Apache), se pide su contraseña.",
                          "Limpiar", destructive: true, steps: steps, warning: CLEAN_WARNING) else { return }
            self.runTask("Limpiando \(name)", ["limpiar-proyecto", name] + chosen.map { $0.key },
                         doneText: "\(name) limpio", autoClose: true)
        }
    }

    /// ⋮, Exportar proyecto… (del cargado): primero se mira su código en git (gui-exportar-proyecto). Con cambios
    /// sin commit no se deja exportar (se dice cuáles); si no, el diálogo con lo que se exporta
    func exportProject(_ x: Project) {
        let name = x.name
        runQuick(["gui-exportar-proyecto", name]) { _, out in
            let lines = parseLines(out)
            var f: [String: [String]] = [:]
            for l in lines where !l.isEmpty && f[l[0]] == nil { f[l[0]] = l }
            guard let g = f["G"], g.count >= 6, let v = f["V"], v.count >= 5 else {
                let text = out.trimmingCharacters(in: .whitespacesAndNewlines)
                message("No se puede exportar «\(name)»", text.isEmpty ? "Sin respuesta del instalador." : String(text.suffix(400)),
                        error: true)
                return
            }
            if v[1].isEmpty {
                message("No hay ninguna versión activa",
                        "Para exportar un proyecto hace falta la versión de PHP donde está cargado.", error: true)
                return
            }
            if g[1] == "2" {
                message("No se puede comprobar el código de «\(name)»",
                        "git no ha podido leer la carpeta: \(g[2])\n\nArréglalo antes de exportar.", error: true)
                return
            }
            let changes = Int(g[3]) ?? 0
            if g[1] == "1" && changes > 0 {
                let shown: [String] = lines.filter { $0.count >= 2 && $0[0] == "C" }.map { "  " + $0[1] }
                let more = changes > shown.count ? "\n  y \(changes - shown.count) más" : ""
                message("«\(name)» tiene cambios sin commit",
                        "Tiene \(plural(changes, "cambio", "cambios")) sin commit en git:\n\n\(shown.joined(separator: "\n"))\(more)\n\nHaz commit antes de exportar (o descarta esos cambios): el zip tiene que llevar lo mismo que el repositorio.",
                        error: true)
                return
            }
            self.exportDialog(name, f)
        }
    }

    /// «Exportar «carpeta»»: de qué versión de PHP, las casillas del código y de su BBDD (marcadas) y los pasos,
    /// que cambian con ellas. Al aceptar, la tarea exportar-proyecto
    private func exportDialog(_ name: String, _ f: [String: [String]]) {
        guard let g = f["G"], let v = f["V"] else { return }
        let active: String = data?.active ?? ""
        // (la BBDD del proyecto cargado, como la ve la ventana; si no está en esta versión, la del script)
        let loaded: String = loadedProjectDb()
        let db: String = loaded.isEmpty || !(data?.dbs[active] ?? []).contains(loaded) ? field(f["B"] ?? [], 1) : loaded
        let downloads: String = field(f["D"] ?? [], 1)
        let dest: String = downloads.isEmpty ? NSHomeDirectory() + "/Downloads" : downloads
        let shownName: String = field(f["N"] ?? [], 1)
        let zipName: String = shownName.isEmpty ? "\(name)_php…_nexum.zip" : shownName
        let size: Int64 = Int64(field(f["S"] ?? [], 1)) ?? 0
        let ahead: Int = Int(g[4]) ?? 0
        let verLabel: String = v[2]
        let git: String = g[1] == "1"
            ? "El código está en git, sin cambios sin commit\(g[2].isEmpty ? "" : " (rama \(g[2]))")."
            : "No es un repositorio git: no se puede comprobar si tiene cambios sin commit."

        let alert = NSAlert()
        alert.messageText = "Exportar «\(name)»"
        alert.informativeText = "Se exporta de la versión activa, donde está cargado: \(verLabel) · PHP \(v[3].isEmpty ? "?" : v[3]).\n\(git)"
        alert.alertStyle = .informational
        let ok = alert.addButton(withTitle: "Exportar")
        let cancel = alert.addButton(withTitle: "Cancelar")
        cancel.keyEquivalent = "\u{1b}"
        let validator = DialogValidator()
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        let code = NSButton(checkboxWithTitle: "Código: \(HTDOCS)/\(name) · \(fmtSize(size)) (sin la carpeta .git)",
                            target: validator, action: #selector(DialogValidator.changed(_:)))
        code.state = .on
        stack.addArrangedSubview(code)
        let base = NSButton(checkboxWithTitle: db.isEmpty ? "Base de datos: Sin BBDD vinculada" : "Base de datos: \(db) (\(verLabel))",
                            target: validator, action: #selector(DialogValidator.changed(_:)))
        base.state = db.isEmpty ? .off : .on
        base.isEnabled = !db.isEmpty
        stack.addArrangedSubview(base)
        if ahead > 0 {
            let w = NSTextField(wrappingLabelWithString: "Tiene \(plural(ahead, "commit", "commits")) sin subir a su rama remota: el zip los lleva, pero el repositorio remoto no.")
            w.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
            w.textColor = WARN_NS
            w.preferredMaxLayoutWidth = DIALOG_WIDTH
            stack.addArrangedSubview(w)
        }
        func steps(_ withCode: Bool, _ withDb: Bool) -> [String] {
            var out: [String] = []
            if withCode {
                out.append("Se copia el código de \(HTDOCS)/\(name) en \(name)/, sin .git (los enlaces que salen de la carpeta no van).")
            }
            if withDb {
                out.append("Se descarga la BBDD \(db) de \(verLabel) en \(db).sql, como «Descargar»: sin el administrador de pruebas ni los cambios del correo de pruebas.")
            }
            out.append("Se escribe el zip con un LEEME-nexum.txt donde elijas (al pulsar «Exportar», la ventana de guardar, en \(dest) y con el nombre \(zipName), que puedes cambiar). Si falla o lo cancelas, no queda nada.")
            return out
        }
        // (con todo marcado, el diálogo ya tiene su alto mayor: al desmarcar, los pasos solo se acortan)
        let stepsLabel = dialogSteps(steps(true, !db.isEmpty))
        stepsLabel.translatesAutoresizingMaskIntoConstraints = false
        stepsLabel.widthAnchor.constraint(equalToConstant: DIALOG_WIDTH).isActive = true
        let spacer = NSView(frame: NSRect(x: 0, y: 0, width: 1, height: 4))
        stack.addArrangedSubview(spacer)
        stack.addArrangedSubview(stepsLabel)
        validator.update = {
            let withCode = code.state == .on
            let withDb = base.state == .on && !db.isEmpty
            stepsLabel.attributedStringValue = dialogSteps(steps(withCode, withDb)).attributedStringValue
            ok.isEnabled = withCode || withDb
        }
        validator.update()
        stack.layoutSubtreeIfNeeded()
        stack.frame = NSRect(x: 0, y: 0, width: DIALOG_WIDTH, height: max(stack.fittingSize.height, 24))
        alert.accessoryView = stack
        // (el validador, vivo mientras se ve el diálogo: las casillas no lo retienen)
        let resp = withExtendedLifetime(validator) { alert.runStyled() }
        let withCode = code.state == .on
        let withDb = base.state == .on && !db.isEmpty
        guard resp == .alertFirstButtonReturn, withCode || withDb else { return }
        // La ventana de guardar del sistema: dónde va el zip y con qué nombre (de partida, en descargas y con su
        // nombre de siempre). Con el tipo zip, el panel le pone .zip y pregunta si reemplazar uno que ya existe
        let panel = NSSavePanel()
        panel.title = "Guardar el proyecto exportado «\(name)»"
        panel.prompt = "Guardar"
        panel.allowedContentTypes = fileTypes(["zip"])
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = shownName.isEmpty ? "\(name)_nexum.zip" : shownName
        panel.directoryURL = URL(fileURLWithPath: dest, isDirectory: true)
        guard modalFront({ panel.runModal() }) == .OK, let url = panel.url else { return }
        var path: String = url.path
        if !path.lowercased().hasSuffix(".zip") { path += ".zip" }
        let zipURL = URL(fileURLWithPath: path)
        var args: [String] = ["exportar-proyecto", name, "--zip", path]
        // (si ya existía, el panel ya ha preguntado si se reemplaza)
        if FileManager.default.fileExists(atPath: path) { args.append("--sobrescribir") }
        if !withCode { args.append("--sin-codigo") }
        args += withDb ? ["--bd", db] : ["--sin-bd"]
        let start = {
            _ = self.runTask("Exportando \(name)", args, progress: true, doneText: "«\(name)» exportado en \(path)",
                             env: withDb ? self.dbEnv() : [:],
                             cancelText: ("¿Cancelar la exportación?", "No se guarda nada: el zip a medias se borra.",
                                          "Cancelar la exportación")) { done, task, _ in
                if done { task.offer("Mostrar en Finder") { NSWorkspace.shared.activateFileViewerSelecting([zipURL]) } }
            }
        }
        if withDb { checkDbAccess(start) } else { start() }
    }

    /// Dominio de producción para las imágenes que faltan: el campo con el que había o el propuesto;
    /// vacío (si ya había uno), deja de pedirlas. done(dominio o "" para quitar)
    /// (paused: con la casilla «Traer de producción las imágenes que falten», marcada si no está en pausa;
    /// done recibe el dominio y si queda marcada)
    private func askMedia(_ title: String, _ text: String, saved: String, value: String, paused: Bool? = nil,
                          _ done: (String, Bool) -> Void) {
        func clean(_ s: String) -> String {
            var d = s.trimmingCharacters(in: .whitespaces).lowercased()
            for p in ["https://", "http://"] where d.hasPrefix(p) { d = String(d.dropFirst(p.count)) }
            while d.hasSuffix("/") { d = String(d.dropLast()) }
            return d
        }
        let r = runDialog(title: title, text: text, okLabel: "Guardar",
                          checkbox: paused == nil ? nil : "Traer de producción las imágenes que falten (sin marcar: no se pide nada a la web real)",
                          checked: !(paused ?? false), hasField: true,
                          fieldLabel: "Dominio de la web real (ejemplo.com)", placeholder: "ejemplo.com", value: value,
                          checkboxLocksField: false,
                          validate: { _, typed in
                              let d = clean(typed)
                              if d.isEmpty {
                                  return (!saved.isEmpty, saved.isEmpty ? "Dominio de la web real (ejemplo.com)"
                                          : "Vacío: deja de pedir nada a producción", false)
                              }
                              // (el mismo de antes también: se vuelve a aplicar, en web.local y en el Apache de Docker)
                              let ok = matches(DOMAIN_RX, d) && !d.hasSuffix(".local") && !d.hasSuffix(".test")
                              return (ok, ok ? "Dominio de la web real (ejemplo.com)" : "No es un dominio de la web real", !ok)
                          })
        if r.ok { done(clean(r.text), paused == nil ? true : r.checked) }
    }

    /// media-produccion: lo que falte en un .local de wp-content/uploads o img se pide a la web real
    /// (uploads e img no van en git). Se propone el dominio real del vhost de su carpeta
    func mediaProxy(_ h: HostEntry) {
        if busy { return }
        let guess = h.media.isEmpty
            ? ((hosts ?? []).first(where: { !h.folder.isEmpty && $0.folder == h.folder
                                            && !$0.name.lowercased().hasSuffix(".local") })?.name ?? "")
            : h.media
        askMedia("Imágenes de producción en \(h.name)",
                 "Las imágenes, vídeos y PDF de wp-content/uploads o img que no estén en la carpeta se piden a la web real (redirección 302): no hace falta descargarlas. Solo en los .local; lo que ya está en local se sigue sirviendo desde aquí.",
                 saved: h.media, value: guess) { prod, _ in
            if prod.isEmpty {
                runTask("Quitando las imágenes de producción de \(h.name)", ["media-produccion", h.name, "quitar"],
                        doneText: "\(h.name) ya no pide nada a producción", autoClose: true)
            } else {
                runTask("Imágenes de producción en \(h.name)", ["media-produccion", h.name, prod],
                        doneText: "\(h.name) pide a \(prod) las imágenes que faltan", autoClose: true)
            }
        }
    }

    /// media-proyecto: las imágenes que le falten a un WordPress (wp-content/uploads) o a una tienda (img) se
    /// traen de su web real al pedirlas la página, por el intermediario de imágenes, reducidas y a una caché de la
    /// sesión del navegador (no a su carpeta).
    /// Se propone el dominio de su base (home o siteurl; en una tienda, su shop_url)
    func wpMedia(_ x: Project) {
        if busy { return }
        runQuick(["gui-wp-produccion", x.name], env: dbEnv()) { _, out in
            var f: [String: String] = [:]
            for l in parseLines(out) where l.count >= 2 { f[l[0]] = l[1] }
            let saved = f["G"] ?? "", guess = f["D"] ?? "", wasPaused = f["P"] == "1"
            let text = x.kind == "ps"
                ? "No se descarga nada por adelantado. Cuando la tienda pide una imagen que no está en su carpeta img, Nexum la trae en ese momento de su web real, reducida, y te la enseña. No va a tu carpeta: se queda en una caché que se pierde al cerrar el navegador. Mientras siga abierto, cada imagen se pide una sola vez. Funciona aunque su dominio esté falseado en este Mac (pregunta su dirección al DNS cifrado y comprueba su certificado real). Con XAMPP; en el Apache de Docker, no. Para tenerlas todas de una vez: menú ⋮ → «Descargar de producción las imágenes que faltan…»."
                : "No se descarga nada por adelantado. Cuando la web pide una imagen de wp-content/uploads que no está en tu carpeta, Nexum la trae en ese momento de su web real, reducida, y te la enseña. No va a tu carpeta: se queda en una caché que se pierde al cerrar el navegador. Mientras siga abierto, cada imagen se pide una sola vez. Funciona aunque su dominio esté falseado en este Mac. Los vídeos y los PDF no se guardan: se piden a la web real con una redirección (mientras esté cargado y en el Apache de Docker, donde las imágenes también van así)."
            self.askMedia("Imágenes de producción de \(x.name)", text
                              + (saved.isEmpty && !guess.isEmpty ? "\n\n\(guess) es el dominio de su BBDD: compruébalo antes de guardar." : ""),
                          saved: saved, value: saved.isEmpty ? guess : saved, paused: wasPaused) { prod, on in
                if prod.isEmpty {
                    self.runTask("Quitando las imágenes de producción de \(x.name)", ["media-proyecto", x.name, "quitar"],
                                 doneText: "\(x.name) ya no pide nada a producción", autoClose: true)
                } else {
                    if !saved.isEmpty && prod == saved && on == wasPaused {
                        // (solo la casilla)
                        self.runTask("Imágenes de producción de \(x.name)", ["media-proyecto", x.name, on ? "reanudar" : "pausar"],
                                     doneText: on ? "\(x.name) vuelve a traer de \(prod) las imágenes que le faltan"
                                         : "\(x.name) no pide nada a producción (en pausa)", autoClose: true)
                    } else {
                        self.runTask("Imágenes de producción de \(x.name)", ["media-proyecto", x.name, prod, on ? "activo" : "pausado"],
                                     doneText: on ? "\(x.name) trae de \(prod) las imágenes que le faltan"
                                         : "\(x.name) guarda \(prod), en pausa: no pide nada a producción", autoClose: true)
                    }
                }
            }
        }
    }

    /// ps-imagenes: una tienda se ve con su dominio real falseado (una redirección volvería aquí), así
    /// que las imágenes que faltan se descargan de la web real, con la lista de su BBDD
    func psImages(_ x: Project) {
        if busy { return }
        guard confirm("¿Descargar las imágenes que le faltan a \(x.name)?",
                      "Se descargan de su web real las imágenes de productos, categorías y marcas que no están en su carpeta img (la lista sale de su BBDD: la de la versión activa o, si no está allí, la de su proyecto del Apache de Docker). Van a su carpeta img, la misma con XAMPP-X y con Docker. Lo que ya está en local no se toca. Con muchos productos puede tardar y ocupar bastante.\n\nSu dominio está falseado en este Mac: se busca con DNS cifrado (Cloudflare) y se comprueba su certificado real.",
                      "Descargar") else { return }
        checkDbAccess {
            _ = self.runTask("Descargando las imágenes de \(x.name)", ["ps-imagenes", x.name],
                             doneText: "Imágenes de \(x.name) descargadas", env: self.dbEnv())
        }
    }

    /// Importar imágenes de producción: las que falten se traen al pedirlas la página (WordPress y tiendas con
    /// XAMPP). Una tienda en el Apache de Docker, que no pasa por el intermediario, las descarga
    func importImages(_ x: Project, docker: Bool = false) {
        if docker && x.kind == "ps" { psImages(x) } else { wpMedia(x) }
    }

    /// borrar-proyecto: su carpeta, sus vhosts y dominios y lo de Docker. Hay que escribir el nombre de la carpeta
    /// para confirmar: la carpeta no se puede recuperar. Después, sus BBDD en cada versión (ninguna marcada): la de la
    /// activa (la de phpMyAdmin) se borra ya, con copia si se marca; las de otras versiones se marcan (marcar-bd) y se
    /// borran la próxima vez que se cargue su versión
    func deleteProject(_ x: Project) {
        guard let d = data, !busy else { return }
        // (la de la activa, la primera)
        let pairs = projectPairs(x).map { ($0.0.folder, $0.1) }.sorted { a, b in a.0 == d.active && b.0 != d.active }
        let docker = dockerOf(x.name)
        var what = ["su carpeta \(HTDOCS)/\(x.name)", "sus vhosts y las líneas de sus dominios en /etc/hosts"]
        if !docker.isEmpty {
            what.append("sus contenedores de Docker (\(docker.map { $0.domain }.joined(separator: ", ")))")
        }
        let r = runDialog(title: "¿Borrar el proyecto «\(x.name)»?",
                          text: "Se borran " + what.dropLast().joined(separator: ", ") + " y " + (what.last ?? "")
                              + ". La carpeta no se puede recuperar.",
                          okLabel: "Borrar el proyecto", style: .critical, destructive: true, hasField: true,
                          fieldLabel: "Escribe \(x.name) para confirmar:",
                          validate: { _, typed in (typed.trimmingCharacters(in: .whitespaces) == x.name, nil, false) })
        if !r.ok { return }
        var chosen: [(String, String)] = []
        var copy = false
        if !pairs.isEmpty {
            let alert = NSAlert()
            alert.alertStyle = .critical
            alert.messageText = pairs.count == 1 ? "¿Borrar también su BBDD?" : "¿Borrar también sus BBDD? Elige cuáles:"
            alert.informativeText = "La de XAMPP-\(d.active) (la activa) se borra ya; las de otras versiones se marcan y se borran al cargar esa versión. Si no marcas ninguna, solo se borra el proyecto."
            let stack = NSStackView()
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.spacing = 6
            var boxes: [(NSButton, String, String)] = []
            var copyBox: NSButton? = nil
            for (folder, db) in pairs {
                let now = folder == d.active
                let b = NSButton(checkboxWithTitle: "\(db)  (XAMPP-\(folder)" + (now ? ", la activa: se borra ya)" : ": se borra al cargar esa versión)"),
                                 target: nil, action: nil)
                b.state = .off
                boxes.append((b, folder, db))
                stack.addArrangedSubview(b)
                if now {
                    let c = NSButton(checkboxWithTitle: "    Guardar antes una copia en ~/nexum-backups (se puede volver a cargar)",
                                     target: nil, action: nil)
                    c.state = .off
                    copyBox = c
                    stack.addArrangedSubview(c)
                }
            }
            stack.setFrameSize(stack.fittingSize)
            alert.accessoryView = stack
            alert.addButton(withTitle: "Continuar")
            alert.addButton(withTitle: "Cancelar")
            if alert.runStyled() != .alertFirstButtonReturn { return }
            chosen = boxes.filter { $0.0.state == .on }.map { ($0.1, $0.2) }
            copy = copyBox?.state == .on
        }
        let db = chosen.first(where: { $0.0 == d.active })?.1
        let later = chosen.filter { $0.0 != d.active }
        var args = ["borrar-proyecto", x.name]
        if let db = db { args += ["--bd", db] + (copy ? ["--copia"] : []) }
        let finalArgs = args, useDb = db != nil, withCopy = copy
        let done = "Proyecto «\(x.name)» borrado" + (useDb ? " con su BBDD" : "") + (useDb && withCopy ? " (copia en ~/nexum-backups)" : "")
        let go: () -> Void = {
            _ = self.runTask("Borrando el proyecto \(x.name)", finalArgs, doneText: done,
                             env: useDb ? self.dbEnv() : [:]) { ok, _, _ in
                // (las de otras versiones, marcadas al acabar bien: se borran al cargar su versión)
                guard ok, !later.isEmpty else { return }
                for (f, b) in later { runQuick(["marcar-bd", f, b]) { _, _ in } }
                self.toast(plural(later.count, "BBDD marcada", "BBDD marcadas") + " para borrar al cargar su versión: "
                           + later.map { "\($0.1) (XAMPP-\($0.0))" }.joined(separator: ", "))
            }
        }
        if useDb { checkDbAccess { go() } } else { go() }
    }

    /// Versiones a las que se puede copiar una base: las que no la tienen
    /// Versiones a las que se puede copiar la base: todas las demás (las que ya la tienen también:
    /// se sustituye, con copia antes)
    func copyTargets(_ db: String, _ folder: String) -> [Install] {
        guard let d = data else { return [] }
        return d.installs.filter { $0.folder != folder }
    }

    func hasDb(_ folder: String, _ db: String) -> Bool {
        return (data?.dbs[folder] ?? []).contains(db)
    }

    /// Copia la base, con el mismo nombre, de la versión pulsada a otra (copiar-bd). Siempre se
    /// avisa antes. (Con otro nombre o con otra carpeta: Replicar, en Cargar proyecto)
    func copyDb(_ db: String, _ folder: String) {
        // (primero las que no la tienen; dentro, de la más nueva a la más antigua)
        let targets = copyTargets(db, folder).sorted { a, b in
            let ha = hasDb(a.folder, db), hb = hasDb(b.folder, db)
            if ha != hb { return !ha }
            return a.php.compare(b.php, options: .numeric) == .orderedDescending
        }
        guard !targets.isEmpty, let src = data?.installs.first(where: { $0.folder == folder }) else { return }
        let alert = NSAlert()
        alert.messageText = "¿A qué versión de PHP copias \(db)?"
        alert.addButton(withTitle: "Copiar la BBDD")
        alert.addButton(withTitle: "Cancelar")
        let group = RadioGroup()
        var options: [NSView] = []
        var views: [NSView] = [dialogLabel("Se copia con el mismo nombre; la de XAMPP-\(folder) no se toca. Con otro nombre o carpeta: Replicar (Proyectos, Añadir entorno).", color: .secondaryLabelColor)]
        for (n, i) in targets.enumerated() {
            let active = i.folder == data?.active ? "  ·  la activa" : ""
            let has = hasDb(i.folder, db) ? "  ·  ya la tiene: se sustituye" : ""
            let b = NSButton(radioButtonWithTitle: "PHP \(i.php)  (XAMPP-\(i.folder))" + active + has,
                             target: group, action: #selector(RadioGroup.pick(_:)))
            b.state = n == 0 ? .on : .off
            group.buttons.append(b)
            options.append(b)
        }
        // (con muchas versiones, la lista va con scroll: el aviso no crece hasta salirse de la pantalla)
        views.append(dialogScroll(dialogOptions(options)))
        alert.accessoryView = dialogStack(views, spacing: 14)
        guard alert.runStyled() == .alertFirstButtonReturn else { return }
        let chosen = targets[group.buttons.firstIndex(where: { $0.state == .on }) ?? 0]
        let dst = chosen.folder
        // (tu propia BBDD local, de confianza: como root, como hasta ahora)
        var args = ["copiar-bd", db, folder, dst, "--como-root"]
        var notes = ["De XAMPP-\(folder) (PHP \(src.php)) a XAMPP-\(dst) (PHP \(chosen.php)), con el mismo nombre. La de XAMPP-\(folder) no se toca."]
        if dst != data?.active {
            notes.append("XAMPP-\(dst) no es la activa: su MariaDB se arranca solo para la copia (pide la contraseña de administrador).")
        }
        let replace = hasDb(dst, db)
        if replace {
            notes.append("XAMPP-\(dst) ya tiene \(db): se sustituye. Lo que tenía se pierde, salvo que guardes antes una copia.")
            args.append("--sustituir")
        }
        if replace {
            let c = confirmCopy("¿Sustituir \(db) en XAMPP-\(dst)?", "", "Sustituir \(db)", destructive: true, steps: notes)
            if !c.ok { return }
            if c.copy { args.append("--copia") }
        } else {
            guard confirm("¿Copiar \(db) a XAMPP-\(dst)?", "", "Copiar a XAMPP-\(dst)", steps: notes) else { return }
        }
        runTask("Copiando \(db) a XAMPP-\(dst)", args, doneText: "\(db) copiada a XAMPP-\(dst)", autoClose: true)
    }

    // MARK: Llevar un proyecto a otra versión de PHP: en una sola ventana con sus pasos, como Nuevo proyecto

    /// Abre el asistente (VersionWizard). Paso 1: de qué versión a cuál, el nombre de su BBDD allí (se propone el de la de
    /// destino: wp_x_8_4 → wp_x_8_5) y la carpeta a la que se vincula. Paso 2, opcional: una BBDD de producción más nueva
    /// (se carga esa en lugar de copiar la de ahora) y el código. Paso 3: la copia, con su avance dentro
    func replicate(_ project: Project? = nil) {
        guard let d = data else { return }
        // (con una tarea de un asistente en marcha, ese asistente, donde estaba)
        if let t = task, t.embedded, !t.finished {
            if rv != nil { rvOpen = true } else { npOpen = true }
            return
        }
        if let cur = runningTask {
            refuseTask(cur)
            return
        }
        let x = project ?? loadedEntry()
        let pairs = (x.map { projectPairs($0) } ?? []).sorted { $0.0.php.compare($1.0.php, options: .numeric) == .orderedDescending }
        guard let p = x, !pairs.isEmpty else {
            message("No hay BBDD que copiar", "\(x?.name ?? "El proyecto") no tiene su BBDD en ninguna versión instalada.")
            return
        }
        if d.installs.count < 2 {
            message("No hay otra versión de PHP", "Instala otra versión de PHP para llevar el proyecto a ella.")
            return
        }
        var v = VersionCopy(project: p, pairs: pairs)
        // (la de la versión activa, si la tiene)
        v.from = String(pairs.firstIndex(where: { $0.0.folder == d.active }) ?? 0)
        v.folder = p.name
        rv = v
        rvSource()
        rvOpen = true
    }

    /// Las versiones a las que se puede llevar: todas menos la de origen, de la más nueva a la más antigua
    func rvTargets() -> [Install] {
        guard let d = data, let v = rv else { return [] }
        return d.installs.filter { $0.folder != v.source.0.folder }
            .sorted { $0.php.compare($1.php, options: .numeric) == .orderedDescending }
    }

    func rvTarget() -> Install? {
        return rvTargets().first(where: { $0.folder == rv?.to })
    }

    /// Otra versión de origen: la de destino, la más nueva de las demás (si la elegida ya no vale)
    func rvSource() {
        if rvTarget() == nil { rv?.to = rvTargets().first?.folder ?? "" }
        rvRename()
    }

    /// Mientras no se escriba otro, el nombre de la BBDD sigue a la versión elegida
    func rvRename() {
        guard let v = rv, v.auto, let t = rvTarget() else { return }
        rv?.name = copyName(v.source.1, t.php)
    }

    /// ¿La de destino ya tiene una BBDD con ese nombre? (se sustituye)
    func rvReplace() -> Bool {
        guard let v = rv, let t = rvTarget() else { return false }
        return hasDb(t.folder, v.cleanName)
    }

    /// El paso 1: si se puede seguir
    func rvReady() -> Bool {
        guard let v = rv, rvTarget() != nil else { return false }
        let n = v.cleanName
        return !n.isEmpty && cleanDbName(n) == n && !SYSTEM_DBS.contains(n.lowercased())
    }

    /// El volcado o el código del paso 2 (ruta vacía: quitarlo). Lo que no vale se dice en su zona
    func rvSet(code: Bool, _ path: String) {
        var isDir: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDir)
        let low = path.lowercased()
        if code {
            let pack = [".zip", ".tar", ".tgz", ".tar.gz", ".tar.bz2", ".tar.xz"].contains(where: { low.hasSuffix($0) })
            let ok = path.isEmpty || (exists && (isDir.boolValue || pack))
            rv?.codeError = ok ? "" : "Tiene que ser un .zip, un .tar.gz o una carpeta"
            rv?.code = ok ? path : ""
        } else {
            let dump = [".sql", ".gz", ".zip"].contains(where: { low.hasSuffix($0) })
            let ok = path.isEmpty || (exists && !isDir.boolValue && dump)
            rv?.sqlError = ok ? "" : "Tiene que ser .sql, .gz o .zip"
            rv?.sql = ok ? path : ""
        }
    }

    func rvPick(code: Bool, folder: Bool) {
        let panel = NSOpenPanel()
        panel.title = code ? "Código de producción" : "BBDD de producción más nueva"
        panel.prompt = "Elegir"
        panel.canChooseFiles = !folder
        panel.canChooseDirectories = folder
        panel.allowsMultipleSelection = false
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        if modalFront({ panel.runModal() }) == .OK, let url = panel.url { rvSet(code: code, url.path) }
    }

    /// Si la carpeta es un repositorio: su rama, lo que hay sin commit o sin subir y si se puede hacer pull
    func rvGit() {
        rv?.git = ""
        rv?.canPull = false
        guard let folder = rv?.folder, !folder.isEmpty else { return }
        runQuick(["gui-proyecto-git", folder]) { _, out in
            guard self.rv?.folder == folder,
                  let g = parseLines(out).first(where: { $0.first == "G" && $0.count >= 6 }), g[1] == "1" else { return }
            let dirty = Int(g[3]) ?? 0, ahead = Int(g[4]) ?? 0
            var state = ["Rama " + (g[2].isEmpty ? "sin rama (HEAD suelto)" : g[2])]
            if dirty > 0 { state.append(plural(dirty, "cambio", "cambios") + " sin commit") }
            if ahead > 0 { state.append(plural(ahead, "commit", "commits") + " sin subir") }
            self.rv?.git = state.joined(separator: "  ·  ")
            self.rv?.canPull = g[5] == "1" && !g[2].isEmpty
        }
    }

    /// Lo que se va a hacer, paso a paso
    func rvPlan() -> [String] {
        guard let v = rv, let t = rvTarget() else { return [] }
        let (src, db) = v.source
        let place: String = v.folder.isEmpty ? "sin vincular a ninguna carpeta" : "y queda como la de \(v.folder)"
        var first: String
        if v.sql.isEmpty {
            first = "Se copia \(db) de XAMPP-\(src.folder) a XAMPP-\(t.folder) como \(v.cleanName), \(place)."
        } else {
            let file: String = (v.sql as NSString).lastPathComponent
            first = "Se carga «\(file)» en XAMPP-\(t.folder) como \(v.cleanName), \(place). La de XAMPP-\(src.folder) no se toca."
        }
        if rvReplace() { first += " Sustituye a la \(v.cleanName) que ya tiene." }
        var steps: [String] = [first]
        if t.folder != data?.active { steps.append("XAMPP-\(t.folder) no es la activa: se arranca su MariaDB solo para la copia.") }
        if !v.usedCode.isEmpty {
            let file: String = (v.usedCode as NSString).lastPathComponent
            steps.append((v.over ? "Se sobrescribe la carpeta con" : "Se fusiona") + " «\(file)» en \(HTDOCS)/\(v.folder)"
                         + (v.pull && v.canPull ? ", después de un git pull." : "."))
        }
        return steps
    }

    /// Siguiente, Copiar o Cerrar (1) y Atrás (-1)
    func rvGo(_ step: Int) {
        guard let v = rv else { return }
        switch v.step {
        case 4: rvClose()
        case 3:
            // (Atrás, si ha fallado: la tarea, cerrada, para que la cola siga)
            npFree()
            rv?.failed = false
            rv?.step = 2
        case 2 where step > 0: rvRun()
        case 2: rv?.step = 1
        default:
            rvGit()
            rv?.step = 2
        }
    }

    /// Paso 3: copiar-bd y, con código, actualizar-proyecto solo con él; con el avance aquí dentro
    func rvRun() {
        guard let v = rv, let t = rvTarget() else { return }
        let (src, db) = v.source
        let name = v.cleanName, code = v.usedCode, folder = v.folder
        // (tu propia BBDD local, de confianza: como root, como siempre; un volcado de fuera, con el usuario de su BBDD
        // salvo que se marque «Cargar como root»)
        var args: [String] = ["copiar-bd", db, src.folder, t.folder, "--como", name, "--carpeta", folder.isEmpty ? "-" : folder]
        if !v.sql.isEmpty { args += ["--desde-fichero", v.sql] }
        if v.sql.isEmpty || v.root { args.append("--como-root") }
        if rvReplace() {
            args.append("--sustituir")
            if v.keep { args.append("--copia") }
        }
        var codeArgs: [String] = ["actualizar-proyecto", folder]
        if v.keep { codeArgs.append("--copia") }
        codeArgs += ["--codigo", code, "--modo", v.over ? "sobrescribir" : "fusionar"]
        if v.pull && v.canPull { codeArgs.append("--pull") }
        let what: String = v.sql.isEmpty ? db : "«" + (v.sql as NSString).lastPathComponent + "»"
        var lines: [String] = ["\(what) está en XAMPP-\(t.folder) (PHP \(t.php)) como \(name)"
                               + (folder.isEmpty ? "." : ", la BBDD de \(folder).")]
        let finish: () -> Void = {
            self.npFree()
            if !folder.isEmpty { lines.append("Para trabajar con ella, elige PHP \(t.php) en «Entorno», en el visor del proyecto.") }
            self.rv?.lines = lines
            self.rv?.step = 4
            if !self.rvOpen { self.toast(lines[0]) }
        }
        rv?.failed = false
        rv?.step = 3
        npTask("Copiando a XAMPP-\(t.folder)", args, doneText: "\(db), en XAMPP-\(t.folder) como \(name)") { ok in
            if !ok {
                self.rv?.failed = true
            } else if code.isEmpty {
                finish()
            } else {
                self.npTask("Actualizando el código de \(folder)", codeArgs, progress: true, doneText: "\(folder) actualizado",
                            env: self.dbEnv()) { done in
                    if !done {
                        self.rv?.failed = true
                        return
                    }
                    lines.append("Con el código de producción en \(HTDOCS)/\(folder).")
                    finish()
                }
            }
        }
    }

    /// Cerrarlo: con la copia en marcha sigue, escondido (se vuelve a abrir desde el mismo botón); si no, se acaba
    func rvClose() {
        rvOpen = false
        if let t = task, t.embedded, !t.finished {
            toast("La copia sigue: vuelve a pulsar «Nueva versión» para verla")
            return
        }
        npFree()
        rv = nil
    }

    func downloadDb(_ db: String, _ folder: String) {
        guard let d = data else { return }
        let running = d.running && folder == d.active
        let panel = NSSavePanel()
        panel.title = "Descargar la BBDD \(db)"
        panel.prompt = "Descargar"
        panel.allowedContentTypes = fileTypes(["zip"])
        let stamp = DateFormatter()
        stamp.dateFormat = "yyyyMMdd-HHmm"
        panel.nameFieldStringValue = "\(db)-XAMPP-\(folder)-\(stamp.string(from: Date())).zip"
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        if !running {
            panel.message = "XAMPP-\(folder) no está en marcha: se arranca un MariaDB temporal solo para la copia (pide la contraseña de administrador)."
        }
        if modalFront({ panel.runModal() }) != .OK { return }
        guard let url = panel.url else { return }
        let start = {
            _ = self.runTask("Descargando \(db)", ["exportar-bd", db, url.path, folder],
                             doneText: "Copia de «\(db)» guardada: \(url.lastPathComponent)",
                             env: running ? self.dbEnv() : [:],
                             cancelText: ("¿Cancelar la descarga?", "No se guarda nada.", "Cancelar la descarga")) { ok, task, _ in
                if ok { task.offer("Mostrar en Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) } }
            }
        }
        if running { checkDbAccess(start) } else { start() }
    }

    /// /etc/hosts es de root: se edita una copia en ~/.nexum y, al pulsar Aplicar, el script
    /// la escribe encima con sudo (guardando antes el anterior en ~/nexum-backups, si está el ajuste)
    func editHosts() {
        let src = (data ?? AppData()).hosts
        let copy = LOG_DIR + "/hosts"
        do {
            try FileManager.default.createDirectory(atPath: LOG_DIR, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: copy) { try FileManager.default.removeItem(atPath: copy) }
            try FileManager.default.copyItem(atPath: src, toPath: copy)
        } catch {
            message("No se ha podido leer \(src)", error.localizedDescription, error: true)
            return
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        p.arguments = ["-t", copy]
        try? p.run()
        guard confirm("Editar hosts",
                      "\(src) es del administrador: se ha abierto una copia en el editor. Guarda los cambios y pulsa «Aplicar los cambios»"
                          + (FileManager.default.fileExists(atPath: COPIES_FILES_FLAG) ? ": el anterior queda en ~/nexum-backups" : "")
                          + ". Pide la contraseña de administrador.",
                      "Aplicar los cambios") else { return }
        if FileManager.default.contentsEqual(atPath: src, andPath: copy) {
            toast("No has cambiado nada en \(src) (¿guardaste los cambios?)")
            return
        }
        _ = runTask("Guardando \(src)", ["hosts", "--aplicar", copy], doneText: "\(src) actualizado", autoClose: true)
    }

    /// Los vhosts son del administrador (Apache los lee como root al arrancar): se edita una copia en
    /// ~/.nexum y, al pulsar Aplicar, el script la comprueba, la escribe con sudo (guardando
    /// antes la anterior en ~/nexum-backups, si está el ajuste) y recarga Apache. Si Apache no la acepta, se deja como estaba
    func editVhosts() {
        let path = (data ?? AppData()).vhosts
        let real = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        guard FileManager.default.fileExists(atPath: real) else {
            message("No se encuentra el fichero de vhosts", "\(path) no existe. Se crea al instalar la primera versión de PHP.", error: true)
            return
        }
        let copy = LOG_DIR + "/httpd-vhosts.conf"
        do {
            try FileManager.default.createDirectory(atPath: LOG_DIR, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: copy) { try FileManager.default.removeItem(atPath: copy) }
            try FileManager.default.copyItem(atPath: real, toPath: copy)
        } catch {
            message("No se ha podido leer \(real)", error.localizedDescription, error: true)
            return
        }
        openInEditor(copy)
        guard confirm("Editar vhosts",
                      "Son del administrador (Apache los lee como root): se ha abierto una copia en el editor. Guarda los cambios y pulsa «Aplicar los cambios»: se comprueban, "
                          + (FileManager.default.fileExists(atPath: COPIES_FILES_FLAG) ? "los de ahora quedan en ~/nexum-backups " : "se escriben ")
                          + "y se recarga Apache. Si Apache no los acepta, se quedan como estaban. Pide la contraseña de administrador.",
                      "Aplicar los cambios") else { return }
        if FileManager.default.contentsEqual(atPath: real, andPath: copy) {
            toast("No has cambiado nada en los vhosts (¿guardaste los cambios?)")
            return
        }
        runTask("Guardando los vhosts", ["vhosts", "--aplicar", copy], doneText: "Vhosts actualizados", autoClose: true)
    }

    func openTerminal() {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        p.arguments = ["-a", "Terminal", LOG_DIR + "/abrir.command"]
        try? p.run()
    }

    /// Ayuda (menú ☰): el manual, que va dentro del script, en el navegador; en el capítulo de la pestaña abierta
    /// (en Configuración, el de su apartado). Los capítulos son los id de ayuda/index.html
    func showHelp() {
        let tabs = ["proyectos": "proyectos", "repos": "repositorios", "versiones": "versiones", "bbdd": "bbdd",
                    "docker": "docker", "node": "node", "nginx": "nginx", "dominios": "dominios", "ajustes": "configuracion",
                    "sistema": "configuracion", "correo": "correo"]
        let sections = ["general": "general", "mantenimiento": "general", "errores": "general", "tareas": "tareas", "hosts": "vhosts", "seguridad": "seguridad-webs", "correo": "correo", "admin": "admin-pruebas-config",
                        "docker": "docker-config", "tunel": "tunel-config", "apariencia": "apariencia",
                        "github": "github-config", "limpieza": "limpieza", "carpetas": "carpetas",
                        "oficial": "configuracion-xampp-oficial", "info": "informacion"]
        var chapter = tabs[tab] ?? "ventana"
        if CONFIG_TABS.contains(tab) { chapter = sections[toolsSection] ?? chapter }
        runQuick(["manual", "--ruta", chapter]) { code, out in
            let path = out.split(separator: "\n").last.map(String.init) ?? ""
            if code == 0 && path.hasPrefix("/") && FileManager.default.fileExists(atPath: path) {
                NSWorkspace.shared.open(URL(fileURLWithPath: path))
            } else {
                showLongText("No se ha podido abrir el manual", out.isEmpty ? "Error al sacar el manual." : out)
            }
        }
    }

    func showChanges() {
        runQuick(["novedades"]) { _, out in showLongText("Novedades", out, markdown: true) }
    }

    func showAbout() {
        let d = data ?? AppData()
        let alert = NSAlert()
        alert.messageText = d.name
        alert.addButton(withTitle: "Cerrar")
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        let lines: [(String, NSFont, NSColor)] = [
            ("Versión \(d.version)", NSFont.systemFont(ofSize: NSFont.systemFontSize), .secondaryLabelColor),
            ("Herramientas de desarrollo web en local.",
             NSFont.systemFont(ofSize: NSFont.systemFontSize + 1), .labelColor),
            ("\(d.signature)\n© \(Calendar.current.component(.year, from: Date()))",
             NSFont.systemFont(ofSize: NSFont.systemFontSize), .secondaryLabelColor),
        ]
        for (text, font, color) in lines {
            let l = dialogLabel(text, font: font, color: color)
            l.translatesAutoresizingMaskIntoConstraints = false
            l.widthAnchor.constraint(equalToConstant: DIALOG_WIDTH).isActive = true
            stack.addArrangedSubview(l)
        }
        stack.layoutSubtreeIfNeeded()
        stack.frame = NSRect(x: 0, y: 0, width: DIALOG_WIDTH, height: stack.fittingSize.height)
        alert.accessoryView = stack
        NSApp.activate(ignoringOtherApps: true)
        alert.runStyled()
    }
}
