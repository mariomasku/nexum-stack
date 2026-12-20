// MARK: - Pestaña Bases de datos

struct DatabasesView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        WidePage {
            if let d = model.data {
                head(d)
                cards(d)
                HStack(spacing: 10) {
                    SearchField(text: $model.dbQuery, placeholder: "Buscar una BBDD o su proyecto", strong: true).frame(width: 420)
                    Spacer(minLength: 8)
                    Text("Solo la versión activa").font(.caption).foregroundColor(.secondary)
                    Toggle("", isOn: $model.dbOnlyActive).toggleStyle(SwitchToggleStyle()).labelsHidden().controlSize(.small)
                }
                dbTable(d)
            } else {
                Loading()
            }
        }
        .sheet(item: $model.projectReq) { req in
            ProjectSheet(req: req).environmentObject(model).buttonStyle(PointerButtonStyle())
        }
        .onAppear {
            // (desde la 1.39.5 ninguna versión se ve desplegada al entrar, tampoco la activa)
            if model.backups == nil { model.refreshBackups() }
        }
    }

    func head(_ d: AppData) -> some View {
        let act = d.installs.first(where: { $0.folder == d.active })
        return HStack(spacing: 10) {
            PageTitle(title: "Bases de datos", sub: "Cada versión con su MariaDB y sus BBDD (sin las del sistema)")
            Spacer(minLength: 8)
            Button(action: { openURL("http://127.0.0.1/phpmyadmin/") }) {
                HStack(spacing: 6) {
                    BrandLogo(name: "phpmyadmin", size: 15)
                    Text("phpMyAdmin")
                }
            }
            .buttonStyle(OutlineButton())
            .disabled(act == nil || !d.running)
            .tip("phpMyAdmin de la versión activa")
            Button(action: { model.createDb() }) { Label { Text("Nueva BBDD…") } icon: { TintIcon("plus") } }
                .buttonStyle(OutlineButton(kind: "primary"))
                .disabled(act == nil).busyGuard(model.busy)
                .tip("Crear una BBDD vacía")
        }
    }

    /// Cuántas hay, en la activa, la última que ha cambiado y lo que ocupan (y lo libre del disco). Las
    /// copias de seguridad, en Configuración
    func cards(_ d: AppData) -> some View {
        let act = d.installs.first(where: { $0.folder == d.active })
        let all = d.installs.flatMap { i in (d.dbs[i.folder] ?? []).map { (i.folder, $0) } }
        let latest = all.max { (d.dbDates[$0.0 + "|" + $0.1]?.when ?? 0) < (d.dbDates[$1.0 + "|" + $1.1]?.when ?? 0) }
        let latestWhen = latest.flatMap { d.dbDates[$0.0 + "|" + $0.1]?.when } ?? 0
        let now = Int(Date().timeIntervalSince1970)
        let dbTotal = all.compactMap { model.dbSizes[$0.0 + "|" + $0.1]?.first }
        let disk = diskSpace("/Applications")
        return HStack(spacing: 12) {
            StatCard(title: "BBDD", value: "\(all.count)",
                     sub: "en " + plural(Set(all.map { $0.0 }).count, "versión", "versiones"))
            StatCard(title: "En la versión activa", value: act == nil ? "—" : "\((d.dbs[d.active] ?? []).count)",
                     sub: act.map { "XAMPP-\($0.folder) · MariaDB \($0.mariadb)" } ?? "ninguna activa")
            StatCard(title: "La última que ha cambiado", value: latestWhen > 0 ? (latest?.1 ?? "—") : "—",
                     sub: latestWhen > 0 ? "XAMPP-\(latest?.0 ?? "") · \(fmtAge(max(0, now - latestWhen)))" : "")
            // Lo que ocupan las BBDD de todas las versiones y lo que queda libre en el disco de /Applications
            StatCard(title: "Ocupan las BBDD", value: dbTotal.isEmpty ? "—" : fmtSize(dbTotal.reduce(0, +)),
                     sub: disk.map { "Disco: \(fmtSize($0.free)) libres de \(fmtSize($0.total))" } ?? "",
                     progress: disk.map { 1 - Double($0.free) / Double($0.total) })
                .tip(dbTotal.count < all.count
                      ? plural(all.count - dbTotal.count, "BBDD", "BBDD") + " sin medir"
                      : "Tamaño de las BBDD de todas las versiones")
        }
        // (la fila, tan alta como la tarjeta más alta, y cada tarjeta, de ese alto: todas iguales)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Una fila por versión (se pliega al pulsarla) y, debajo, sus BBDD con su proyecto, la fecha
    /// exacta del último cambio y sus acciones
    func dbTable(_ d: AppData) -> some View {
        let q = model.dbQuery.trimmingCharacters(in: .whitespaces).lowercased()
        let insts = d.installs.sorted { verParts($1.php).lexicographicallyPrecedes(verParts($0.php)) }
            .filter { !model.dbOnlyActive || $0.folder == d.active }
        var groups: [(Install, [(String, String)])] = []
        for inst in model.sortedDbInstalls(insts, d) {
            let rows = (d.dbs[inst.folder] ?? []).map { ($0, model.dbProject($0, inst.folder)) }
                .filter { q.isEmpty || $0.0.lowercased().contains(q) || $0.1.lowercased().contains(q) }
            if !q.isEmpty && rows.isEmpty { continue }
            groups.append((inst, model.sortedDbs(rows, inst.folder, d)))
        }
        return TableBox {
            TableHead(cols: [("Nombre", 270), ("Proyecto", 180), ("Tamaño", 90), ("Cambiada", 160), ("Acciones", 0)], table: "bbdd")
            ForEach(Array(groups.enumerated()), id: \.element.0.folder) { _, g in
                Divider()
                versionRow(g.0, g.1.count, d)
                if !q.isEmpty || model.expanded.contains("@db" + g.0.folder) {
                    ForEach(Array(g.1.enumerated()), id: \.element.0) { _, r in
                        Divider()
                        dbRow(r.0, r.1, g.0, d)
                    }
                }
            }
            if groups.isEmpty {
                Divider()
                Text(q.isEmpty ? "No hay versiones con BBDD" : "Ninguna BBDD con «\(q)»")
                    .foregroundColor(.secondary).padding(14).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    func versionRow(_ inst: Install, _ n: Int, _ d: AppData) -> some View {
        let key = "@db" + inst.folder
        let open = model.expanded.contains(key) || !model.dbQuery.trimmingCharacters(in: .whitespaces).isEmpty
        let active = inst.folder == d.active
        // Lo que ocupan todas sus BBDD (las que se han medido)
        let total = (d.dbs[inst.folder] ?? []).reduce(Int64(0)) { $0 + (model.dbSizes[inst.folder + "|" + $1]?.first ?? 0) }
        let marked: Int = (d.dbs[inst.folder] ?? []).filter { d.marks.contains(inst.folder + "|" + $0) }.count
        let count: String = plural(n, "BBDD", "BBDD") + (marked > 0 ? " · \(marked) para borrar" : "")
        // (una versión abierta cada vez: abrir otra cierra la que estaba; pulsar la abierta la cierra)
        return HoverRow(action: {
            if model.expanded.contains(key) {
                model.expanded.remove(key)
            } else {
                model.expanded = model.expanded.filter { !$0.hasPrefix("@db") }
                model.expanded.insert(key)
            }
        }) { _ in
            HStack(spacing: 8) {
                UIIcon(open ? "chevron.down" : "chevron.right", size: 10, weight: .semibold).foregroundColor(.secondary).frame(width: 10)
                LogoIcon("mariadb", size: 18)
                Text("XAMPP-\(inst.folder)").font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                if active { SmallTag(text: "Activa", blue: true) }
            }
            .col(270)
            Text("PHP \(inst.php) · MariaDB \(inst.mariadb)").font(.caption).foregroundColor(.secondary)
                .lineLimit(1).col(180)
            Text(total > 0 ? fmtSize(total) : "—").font(.system(size: 11.5, design: .monospaced))
                .foregroundColor(.secondary).col(90)
            Text(count).font(.caption).foregroundColor(.secondary).col(160)
            HStack(spacing: 6) {
                if active && marked > 0 {
                    iconAction("trash.circle", "Borrar las " + plural(marked, "BBDD", "BBDD") + " marcadas") { model.dbMarksAsk() }
                        .disabled(!d.running).busyGuard(model.busy)
                }
                if active {
                    logoAction("phpmyadmin", "Abrir phpMyAdmin") { openURL("http://127.0.0.1/phpmyadmin/") }
                        .disabled(!d.running)
                    iconAction("plus", "Crear una BBDD vacía aquí") { model.createDb() }
                        .busyGuard(model.busy)
                }
            }
            .col(0)
        }
    }

    func dbRow(_ db: String, _ proj: String, _ inst: Install, _ d: AppData) -> some View {
        let folder = inst.folder
        let active = folder == d.active
        let loaded = model.loadedEntry()
        let isUsed = active && loaded != nil && db == model.loadedProjectDb()
        let date = d.dbDates[folder + "|" + db]
        let isMarked: Bool = d.marks.contains(folder + "|" + db)
        let markTip: String = isMarked ? "Desmarcar: ya no se borra al cargar XAMPP-" + folder
            : "Marcar para borrar al cargar XAMPP-" + folder
        return HoverRow { _ in
            HStack(spacing: 8) {
                // Punto verde: la usa el proyecto cargado (invisible en las demás: así quedan alineadas)
                Circle().fill(GREEN).frame(width: 7, height: 7).opacity(isUsed ? 1 : 0)
                    .tip(isUsed ? "La usa el proyecto cargado (\(loaded?.name ?? ""))" : "")
                if isPsDb(db) {
                    BrandLogo(name: "prestashop", size: 13)
                } else if db.lowercased().hasPrefix("wp_") {
                    BrandLogo(name: "wordpress", size: 13)
                }
                Text(db).font(.system(size: 12, design: .monospaced)).lineLimit(1).truncationMode(.middle).tip(db)
                if isMarked {
                    SmallTag(text: "Para borrar", red: true).tip("Marcada para borrar: se pregunta al cargar XAMPP-" + folder)
                }
            }
            .padding(.leading, 26)
            .col(270)
            Text(proj.isEmpty ? "—" : proj).font(.caption).foregroundColor(proj.isEmpty ? Color.secondary : Color.primary)
                .lineLimit(1).truncationMode(.middle).col(180)
            sizeCell(db, folder).col(90)
            changed(date).col(160)
            HStack(spacing: 6) {
                if isPsDb(db) {
                    iconAction("sparkles", "Vaciar la caché (var/cache) de la tienda de \(db)") { model.clearCache(db) }
                        .busyGuard(model.busy)
                }
                if !model.copyTargets(db, folder).isEmpty {
                    iconAction("doc.on.doc", "Copiar \(db) a otra versión de PHP (para probar el proyecto con ella)") {
                        model.copyDb(db, folder)
                    }
                    .busyGuard(model.busy)
                }
                iconAction("square.and.arrow.down", "Descargar una copia de \(db) (.zip)") { model.downloadDb(db, folder) }
                    .busyGuard(model.busy)
                iconAction("folder", "Cargar su proyecto (en XAMPP-\(folder))") { model.openProject(db, inst) }
                    .busyGuard(model.busy)
                if active {
                    iconAction("trash", "Borrar la BBDD \(db)") { model.dropDb(db) }
                        .busyGuard(model.busy)
                }
                // (en las otras versiones no se puede borrar ya: se marca y se pregunta al cargarla)
                if !active || isMarked {
                    iconAction(isMarked ? "arrow.uturn.backward" : "trash.slash", markTip) {
                        model.markDb(folder, db, !isMarked)
                    }
                }
            }
            .col(0)
        }
    }

    /// Lo que ocupa (datos e índices), medido la última vez que su versión estuvo activa y en marcha
    @ViewBuilder
    func sizeCell(_ db: String, _ folder: String) -> some View {
        if let z = model.dbSizes[folder + "|" + db], z.count >= 2 {
            Text(fmtSize(z[0])).font(.system(size: 11.5, design: .monospaced))
                .tip("Datos e índices, medido el " + fmtMeasured(Int(z[1])))
        } else {
            Text("—").foregroundColor(.secondary).tip("Se mide con su versión en marcha")
        }
    }

    func fmtMeasured(_ when: Int) -> String {
        let f = DateFormatter()
        f.dateFormat = "dd/MM/yyyy 'a las' HH:mm"
        return f.string(from: Date(timeIntervalSince1970: TimeInterval(when)))
    }

    /// La fecha del cambio: la de su carga con el gestor o la del último cambio de sus tablas
    @ViewBuilder
    func changed(_ date: DbDate?) -> some View {
        if let dt = date, dt.when > 0 {
            Text(fmtStamp(dt.when) + (dt.imported ? " · importada" : ""))
                .font(.system(size: 11.5, design: .monospaced))
                .tip((dbDateText(dt) ?? "") + (dt.imported ? "" : "\n\n" + DB_DATE_HELP))
        } else {
            Text("—").foregroundColor(.secondary)
        }
    }

    func fmtStamp(_ when: Int) -> String {
        let f = DateFormatter()
        f.dateFormat = "dd/MM/yyyy HH:mm"
        return f.string(from: Date(timeIntervalSince1970: TimeInterval(when)))
    }
}
