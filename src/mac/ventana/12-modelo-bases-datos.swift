extension AppModel {
    // MARK: bases de datos (siempre en la version activa)

    func dbEnv() -> [String: String] {
        if let d = data, let pwd = dbPwd[d.active] { return ["MYSQL_PWD": pwd] }
        return [:]
    }

    /// Comprueba que se puede entrar en el MariaDB activo; si root tiene contraseña la pide
    func checkDbAccess(_ then: @escaping () -> Void) {
        guard let d = data else { return }
        let folder = d.active
        runQuick(["gui-bd-comprobar"], env: dbEnv()) { _, out in
            let last = out.components(separatedBy: "\n").filter { !$0.isEmpty }.last ?? "no|Sin respuesta del instalador"
            let res = last.components(separatedBy: "|")
            switch res[0] {
            case "ok":
                then()
            case "clave":
                let retry = self.dbPwd[folder] != nil
                let r = runDialog(title: "Contraseña de MariaDB",
                                  text: "root del MariaDB de XAMPP-\(folder) tiene contraseña: escríbela para seguir."
                                      + (retry ? "\n\nContraseña incorrecta. Vuelve a intentarlo." : ""),
                                  okLabel: "Entrar en MariaDB", hasField: true, secure: true)
                if r.ok {
                    self.dbPwd[folder] = r.text
                    self.checkDbAccess(then)
                }
            default:
                message("No se puede usar la BBDD", res.dropFirst().joined(separator: "|"), error: true)
            }
        }
    }

    func createDb() {
        checkDbAccess { self.askNewDb() }
    }

    private func askNewDb() {
        guard let d = data else { return }
        let existing = d.dbs[d.active] ?? []
        let hint = "Letras sin acentos, números, _ y -"
        let r = runDialog(title: "Crear BBDD",
                          text: "Se crea vacía en XAMPP-\(d.active) (utf8mb4_general_ci).",
                          okLabel: "Crear la BBDD", hasField: true, fieldLabel: hint, placeholder: "nombre_de_la_base",
                          validate: { _, typed in
                              let name = typed.trimmingCharacters(in: .whitespaces)
                              if existing.contains(name) || SYSTEM_DBS.contains(name.lowercased()) {
                                  return (false, "Ya hay una BBDD con ese nombre.", true)
                              }
                              let valid = validDbName(name)
                              return (valid, hint, !valid && !name.isEmpty)
                          })
        if !r.ok { return }
        let name = r.text
        // (con una tarea en marcha, no: puede estar reiniciando MariaDB; espera a que acabe)
        if let cur = runningTask {
            refuseTask(cur)
            return
        }
        runQuick(["crear-bd", name], env: dbEnv()) { rc, out in
            if rc == 0 {
                self.toast("BBDD «\(name)» creada")
                self.reload()
            } else {
                message("No se ha podido crear la BBDD", String(out.suffix(600)), error: true)
            }
        }
    }

    /// Marca (o desmarca) una BBDD para borrarla al cargar su versión (marcar-bd)
    func markDb(_ folder: String, _ db: String, _ on: Bool, _ then: (() -> Void)? = nil) {
        if var d = data {
            if on { d.marks.insert(folder + "|" + db) } else { d.marks.remove(folder + "|" + db) }
            data = d
        }
        runQuick(["marcar-bd", folder, db] + (on ? [] : ["--quitar"])) { rc, out in
            if rc != 0 {
                message("No se ha podido " + (on ? "marcar " : "desmarcar ") + db, String(out.suffix(600)), error: true)
            }
            if let next = then { next() } else { self.reload() }
        }
    }

    /// Al cargar una versión (o arrancar su MariaDB) con BBDD marcadas para borrar: se pregunta una vez
    func dbMarksCheck() {
        guard let d = data, d.running, !d.active.isEmpty else {
            marksAsked = nil
            return
        }
        let act: String = d.active
        let marked: [String] = (d.dbs[act] ?? []).filter { d.marks.contains(act + "|" + $0) }
        if marked.isEmpty || marksAsked == act || busy { return }
        marksAsked = act
        DispatchQueue.main.async { self.dbMarksAsk() }
    }

    func dbMarksAsk() {
        guard let d = data, d.running else { return }
        let act: String = d.active
        let marked: [String] = (d.dbs[act] ?? []).filter { d.marks.contains(act + "|" + $0) }
        if marked.isEmpty { return }
        let alert = NSAlert()
        alert.messageText = "XAMPP-" + act + " tiene " + plural(marked.count, "BBDD marcada", "BBDD marcadas") + " para borrar"
        alert.informativeText = "Las marcaste para borrarlas al cargar esta versión. ¿Se borran ahora? No se puede deshacer, salvo que guardes antes una copia."
        let go = alert.addButton(withTitle: marked.count == 1 ? "Borrar la BBDD" : "Borrar las \(marked.count) BBDD")
        go.hasDestructiveAction = true
        alert.addButton(withTitle: "Desmarcarlas")
        alert.addButton(withTitle: "Más tarde")
        let names: String = marked.map { "•  " + $0 }.joined(separator: "\n")
        let list = dialogLabel(names, font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular), align: .left)
        let box = NSButton(checkboxWithTitle: "Guardar antes una copia de cada una en ~/nexum-backups", target: nil, action: nil)
        box.state = .off
        alert.accessoryView = dialogStack([dialogScroll(list), box], spacing: 12)
        let resp = alert.runStyled()
        let copy: Bool = box.state == .on
        if resp == .alertFirstButtonReturn {
            checkDbAccess {
                self.runTask("Borrando las BBDD marcadas de XAMPP-" + act, ["borrar-bd-marcadas"] + (copy ? ["--copia"] : []),
                             doneText: "BBDD marcadas borradas" + (copy ? " (con copia en ~/nexum-backups)" : ""),
                             autoClose: true, env: self.dbEnv())
            }
        } else if resp == .alertSecondButtonReturn {
            // (una detrás de otra: todas escriben en el mismo fichero)
            var left: [String] = marked
            func nextOne() {
                if left.isEmpty {
                    reload()
                    return
                }
                let db = left.removeFirst()
                markDb(act, db, false) { nextOne() }
            }
            nextOne()
        }
    }

    func dropDb(_ db: String) {
        checkDbAccess {
            runQuick(["gui-bd-info", db], env: self.dbEnv()) { rc, out in
                guard rc == 0, let info = parseLines(out).first(where: { $0[0] == "I" && $0.count >= 3 }) else {
                    message("No se puede borrar la BBDD", String(out.suffix(600)), error: true)
                    return
                }
                self.confirmDrop(db, Int(info[1]) ?? 0, Int64(info[2]) ?? 0)
            }
        }
    }

    private func confirmDrop(_ db: String, _ tables: Int, _ size: Int64) {
        let folder = data?.active ?? ""
        var copy = false
        if tables > 0 {
            let r = runDialog(title: "¿Borrar la BBDD «\(db)»?",
                              text: "Está en XAMPP-\(folder) y tiene \(plural(tables, "tabla", "tablas")) (\(fmtSize(size))). Se borra todo su contenido y no se puede deshacer.",
                              okLabel: "Borrar la BBDD", style: .critical, destructive: true,
                              checkbox: "Guardar antes una copia en ~/nexum-backups (se puede volver a cargar)", checked: false,
                              hasField: true,
                              fieldLabel: "Sin copia, el contenido no se podrá recuperar. Escribe \(db) para confirmar:",
                              validate: { checked, typed in (checked || typed.trimmingCharacters(in: .whitespaces) == db, nil, false) })
            if !r.ok { return }
            copy = r.checked
        } else {
            if !confirm("¿Borrar la BBDD «\(db)»?",
                        "Está en XAMPP-\(folder) y está vacía (sin tablas). No se puede deshacer.",
                        "Borrar la BBDD", destructive: true) { return }
        }
        runTask("Borrando la BBDD \(db)", ["borrar-bd", db] + (copy ? ["--copia"] : []),
                doneText: "BBDD «\(db)» borrada" + (copy ? " (copia en ~/nexum-backups)" : ""),
                autoClose: true, env: dbEnv())
    }

    // MARK: menu

    // MARK: cargar el proyecto de una base

    func openProject(_ db: String, _ inst: Install) {
        runQuick(["gui-proyectos"]) { rc, out in
            var link = "", current = ""
            var create = false
            var projects: [Project] = []
            var saved: [String: String] = [:]
            for f in parseLines(out) {
                switch f[0] {
                case "E" where f.count >= 3:
                    link = f[1]
                    current = f[2]
                    create = f.count >= 4 && f[3] == "N"
                case "P" where f.count >= 4:
                    projects.append(Project(name: f[1], db: f[2], php: f[3]))
                case "R" where f.count >= 3:
                    saved[f[1]] = f[2]
                case "V" where f.count >= 4 && f[1] == db && f[2] == inst.folder:
                    // (el vínculo de la versión manda sobre el de todas; "" = desvinculada en ella.
                    // gui-proyectos saca las V después de las R)
                    saved[db] = f[3...].joined(separator: "|")
                default:
                    break
                }
            }
            if rc != 0 || projects.isEmpty {
                message("No se han podido leer los proyectos",
                        "No se ha podido leer la carpeta \(HTDOCS).", error: true)
            } else if link.isEmpty {
                message("No hay un vhost para cargar proyectos",
                        "Ningún vhost compartido tiene como DocumentRoot un enlace de htdocs (como web.local).",
                        error: true)
            } else {
                let req = ProjectRequest(db: db, inst: inst, link: link, current: current, create: create,
                                         projects: projects, saved: saved)
                let matches = projects.filter { $0.db == db }.map { $0.name }
                // Carpeta conocida (elegida antes o la unica que usa la base): se carga sin preguntar
                if let s = saved[db], projects.contains(where: { $0.name == s }) {
                    self.loadProject(req, folder: s, version: inst.folder, manual: false)
                } else if matches.count == 1 && saved[db] != "" {
                    self.loadProject(req, folder: matches[0], version: inst.folder, manual: false)
                } else {
                    self.projectReq = req
                }
            }
        }
    }

    /// Guarda en ~/.nexum/proyectos la carpeta elegida a mano para una base en una versión
    func rememberProject(_ db: String, _ folder: String, _ version: String) {
        if SIMULATE { return }
        if let err = writeLinks([(db, version, folder)]) {
            toast("No se ha podido recordar la carpeta: \(err)")
        }
    }

    /// Elige con qué BBDD va la carpeta en cada versión (o con ninguna): Cargar proyecto monta la
    /// versión con esa BBDD. Cada BBDD es de un solo proyecto en cada versión
    func linkProject(_ x: Project) {
        let d = data ?? AppData()
        let installs = d.installs.sorted { $0.php.compare($1.php, options: .numeric) == .orderedDescending }
        guard !installs.isEmpty else { return }
        let pairs = projectPairs(x)
        let alert = NSAlert()
        alert.messageText = "Opciones de la BBDD de \(x.name)"
        alert.addButton(withTitle: "Guardar los vínculos")
        alert.addButton(withTitle: "Cancelar")
        var views: [NSView] = [dialogLabel("En cada versión de PHP le puedes asignar una BBDD al proyecto, o cambiar la que usa por otra: por ejemplo, otra copia de esa misma BBDD con otros datos."),
                               dialogLabel("Cargar proyecto monta cada versión con la BBDD que elijas. «Ninguna»: la carpeta deja de ir con esa versión (la BBDD no se toca). Cada BBDD es de un solo proyecto por versión.", color: .secondaryLabelColor)]
        var popups: [(Install, NSPopUpButton, [String], [String])] = []
        for i in installs {
            let dbs = (d.dbs[i.folder] ?? []).sorted { $0.lowercased() < $1.lowercased() }
            let mine = pairs.filter { $0.0.folder == i.folder }.map { $0.1 }
            let pop = DropDownButton(frame: NSRect(x: 0, y: 0, width: 260, height: 26), pullsDown: false)
            pop.addItem(withTitle: "— Ninguna —")
            for db in dbs {
                let other = linkOf(db, i.folder)
                pop.addItem(withTitle: other == nil || other == "" || other == x.name ? db : "\(db)  (de \(other!))")
            }
            if let m = mine.first, let n = dbs.firstIndex(of: m) { pop.selectItem(at: n + 1) } else { pop.selectItem(at: 0) }
            pop.isEnabled = !dbs.isEmpty
            let title = NSTextField(labelWithString: "PHP \(i.php)  (XAMPP-\(i.folder))")
            title.translatesAutoresizingMaskIntoConstraints = false
            title.widthAnchor.constraint(equalToConstant: 190).isActive = true
            let row = NSStackView(views: [title, pop])
            row.orientation = .horizontal
            row.spacing = 10
            views.append(row)
            popups.append((i, pop, dbs, mine))
        }
        alert.accessoryView = dialogStack(views, spacing: 10)
        guard alert.runStyled() == .alertFirstButtonReturn else { return }
        var changes: [(String, String, String)] = []
        for (i, pop, dbs, mine) in popups {
            let idx = pop.indexOfSelectedItem
            let new = idx >= 1 && idx <= dbs.count ? dbs[idx - 1] : ""
            for db in mine where db != new { changes.append((db, i.folder, "")) }
            // (también la que solo venía de su configuración: así queda fija)
            if !new.isEmpty && linkOf(new, i.folder) != x.name { changes.append((new, i.folder, x.name)) }
        }
        if changes.isEmpty { return }
        if SIMULATE { toast("[simulación] no se cambian los vínculos"); return }
        if let err = writeLinks(changes) {
            message("No se han podido guardar los vínculos", err, error: true)
            return
        }
        toast("Vínculos de \(x.name) guardados")
        reloadProjects()
    }

    /// Carga el proyecto en la versión del resultado pulsado. Solo pregunta si hay que cambiar de
    /// versión de PHP o crear el vhost
    func loadProject(_ req: ProjectRequest, folder: String, version: String, manual: Bool,
                     confirmSwitch: Bool = true) {
        let php = data?.installs.first(where: { $0.folder == version })?.php ?? req.inst.php
        let wasSheet = projectReq != nil
        projectReq = nil
        // Se espera a que se cierre la hoja antes de abrir la de la tarea
        DispatchQueue.main.asyncAfter(deadline: .now() + (wasSheet ? 0.4 : 0)) {
            let d = self.data ?? AppData()
            var notes: [String] = []
            let place = !req.db.isEmpty && (d.dbs[version] ?? []).contains(req.db) ? ", donde está la BBDD \(req.db)" : ""
            if version != d.active && confirmSwitch {
                if let act = d.installs.first(where: { $0.folder == d.active }) {
                    notes.append("Se va a cambiar de versión de PHP: se para XAMPP-\(act.folder) (PHP \(act.php)) y se activa XAMPP-\(version) (PHP \(php))\(place).")
                } else {
                    notes.append("Se activa XAMPP-\(version) (PHP \(php))\(place).")
                }
            }
            if req.create {
                notes.append("Todavía no hay un vhost para cargar proyectos: se crea \(req.link) (http y https, con su certificado y sus líneas en /etc/hosts).")
            }
            let st = d.php2shell[version] ?? "ok"
            if version != d.active && php2shellVulnerable(st) {
                notes.append("Ojo: " + php2shellText(st, php))
            }
            if !notes.isEmpty {
                let title = version != d.active && confirmSwitch ? "¿Cambiar a PHP \(php)?" : "¿Crear \(req.link)?"
                if !confirm(title, "Se pide la contraseña de administrador.", "Cargar proyecto",
                            steps: notes + ["\(req.link) apuntará a \(folder)."]) { return }
            }
            if manual { self.rememberProject(req.db, folder, version) }
            var env: [String: String] = [:]
            if let pwd = self.dbPwd[version] { env["MYSQL_PWD"] = pwd }
            self.runTask("Cargando el proyecto \(folder)", ["cargar-proyecto", folder, version, req.db],
                         doneText: "\(req.link) apunta a \(folder) (PHP \(php))", autoClose: true, env: env) { ok, _, _ in
                guard ok else { return }
                // El visor pasa al proyecto nuevo al momento, con sus botones: lo que se acaba de hacer
                // se sabe sin preguntarlo (gui-datos tarda unos segundos; la lectura completa sigue detrás)
                self.projects?.link = req.link
                self.projects?.current = folder
                self.projects?.create = false
                // (la página sube sola hasta el visor, arriba: sin desplazarla a mano)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self.scrollTop += 1 }
                if let a = self.data?.active, a != version { self.data?.active = version }
                // Con dominio propio (tienda PrestaShop, proyecto de Dominios y hosts): se carga sin
                // falsear, y se dice dónde se falsea
                runQuick(["gui-hosts"]) { rc, out in
                    self.onHosts(rc, out)
                    let own = (self.hosts ?? []).filter { $0.folder == folder }
                    let fake = own.first { $0.fake }, plain = own.first { !$0.fake }
                    self.toast("Proyecto cargado: \(req.link) → \(folder) (PHP \(php))"
                               + (fake.map { "  ·  \($0.name) falseado (Dominios y hosts)" }
                                  ?? plain.map { "  ·  \($0.name) sin falsear: se falsea en Dominios y hosts" } ?? ""))
                }
            }
        }
    }

    /// Descarga una copia .zip de una base de cualquier versión (exportar-bd). Si no es la activa en
    /// marcha, el script arranca un MariaDB temporal y pide la contraseña de administrador
    /// Desmonta el proyecto cargado: el vhost (web.local) deja de apuntar a él y enseña una página vacía
    func unloadProject() {
        guard let p = projects, !p.current.isEmpty else { return }
        let name = (p.current as NSString).lastPathComponent
        runTask("Desmontando el proyecto \(name)", ["desmontar-proyecto"],
                doneText: "\(p.link) ya no apunta a \(name)", autoClose: true)
    }

    /// Abre (vacío) o cierra el asistente de Montar nuevo proyecto
    func newProject(_ show: Bool) {
        // (con la copia de un proyecto a otra versión en marcha, esa: solo va una tarea a la vez)
        if show, rv != nil, let t = task, t.embedded, !t.finished {
            rvOpen = true
            return
        }
        // (con un proyecto montándose o a medias, al volver a abrirlo sigue donde estaba)
        if show && npFlow {
            npOpen = true
            return
        }
        if show {
            npUrl = ""
            npFolder = ""
            npFolderAuto = true
            npVersion = data?.active ?? ""
            npDb = ""
            npFile = nil
            npCode = ""
            npFailed = false
            npFolderDone = ""
            npDomainDone = ""
            npBranchDone = ""
            npExtraDb = ""
            npExtraCode = ""
            npSqlError = ""
            npCodeError = ""
            npDbAuto = true
            npStep = 1
            projQuery = ""
            npRepoQuery = ""
            npRepoNote = ""
            npFake = false
            npDomain = ""
            // (la lista ya está en memoria: loadNpRepos, al abrir el programa. Si hace rato que no se
            // pregunta a GitHub, se pone al día por detrás)
            showNpReposNote()
            if !npReposLoaded { loadNpRepos(cache: true) }
            if Date().timeIntervalSince(npReposWhen) > NP_REPOS_FRESH { loadNpRepos() }
        }
        npOpen = show
    }

    /// Los repositorios para el buscador de Nuevo proyecto, en segundo plano: los de la última vez (cache:
    /// al momento) o los de GitHub. Sin conexión, se queda la lista que había
    func loadNpRepos(cache: Bool = false) {
        if cache && npReposWhen != .distantPast { return }
        if !cache {
            if npReposBusy { return }
            npReposBusy = true
        }
        runQuick(["repos", "--todos"] + (cache ? ["--cache"] : [])) { _, out in
            let rows = parseRepos(out).items
            if !cache {
                self.npReposBusy = false
                if !rows.isEmpty { self.npReposWhen = Date() }
            }
            // (una respuesta de la última vez que llega tarde no pisa la de GitHub)
            if !rows.isEmpty && !(cache && self.npReposWhen != .distantPast) { self.npRepos = rows }
            self.npReposLoaded = true
            self.showNpReposNote()
        }
    }

    /// Debajo del buscador, cuántos hay (con uno ya elegido, sigue lo que se va a clonar)
    func showNpReposNote() {
        if !npReposLoaded || !npUrl.isEmpty { return }
        npRepoNote = npRepos.isEmpty ? "Sin la lista de GitHub (conéctalo en Ajustes, GitHub): escribe la dirección abajo"
            : "\(npRepos.count) repositorios de GitHub"
    }
}
