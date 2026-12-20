// MARK: - Versiones de PHP

/// Por qué cabecera se ordena una tabla ("": como la da el script) y si va de mayor a menor
struct TableOrder {
    var col = ""
    var desc = true
}

/// Lo guardado en orden-tablas
func sortsRead() -> [String: TableOrder] {
    var out: [String: TableOrder] = ["proyectos": TableOrder(col: "nombre", desc: false)]
    let text: String = (try? String(contentsOfFile: SORT_FILE, encoding: .utf8)) ?? ""
    for line in text.components(separatedBy: "\n") {
        let f: [String] = line.components(separatedBy: "|")
        guard f.count == 3, !f[1].isEmpty, (SORT_COLS[f[0]] ?? []).contains(f[1]) else { continue }
        out[f[0]] = TableOrder(col: f[1], desc: f[2] == "1")
    }
    return out
}

/// items por su clave; los que no la tienen (nil: sin medir, sin proyecto…), siempre al final. A igualdad, como venían
func sortedByKey<T, K: Comparable>(_ items: [T], desc: Bool, _ key: (T) -> K?) -> [T] {
    var have: [(Int, K, T)] = []
    var rest: [T] = []
    for (n, x) in items.enumerated() {
        if let k = key(x) { have.append((n, k, x)) } else { rest.append(x) }
    }
    have.sort { a, b in
        if a.1 != b.1 { return desc ? a.1 > b.1 : a.1 < b.1 }
        return a.0 < b.0
    }
    return have.map { $0.2 } + rest
}

/// Una versión como texto que se puede comparar (8.10 detrás de 8.9)
func verKey(_ v: String) -> String {
    verParts(v).map { String(format: "%06d", $0) }.joined(separator: ".")
}

extension AppModel {
    func sortOf(_ table: String) -> TableOrder { sorts[table] ?? TableOrder() }

    /// Al pulsar una cabecera: se ordena por ella; otra vez, al revés. Se recuerda.
    func sortBy(_ table: String, _ col: String) {
        let now = sortOf(table)
        sorts[table] = TableOrder(col: col, desc: now.col == col ? !now.desc : !SORT_UP.contains(table + "|" + col))
        if SIMULATE { return }
        let lines: [String] = sorts.keys.sorted().map { k in
            let o = sortOf(k)
            return "\(k)|\(o.col)|\(o.desc ? 1 : 0)\n"
        }
        try? lines.joined().write(toFile: SORT_FILE, atomically: true, encoding: .utf8)
    }

    /// Los proyectos, en el orden elegido (a igualdad, por su nombre)
    func sortedProjects(_ list: [Project]) -> [Project] {
        let o = sortOf("proyectos")
        let byName: [Project] = list.sorted { $0.name.lowercased() < $1.name.lowercased() }
        switch o.col {
        case "tamano":
            return sortedByKey(byName, desc: o.desc) { self.projectSizes[$0.name]?.first }
        case "bbdd":
            return sortedByKey(byName, desc: o.desc) { x -> String? in
                let db: String = self.projectPairs(x).first?.1 ?? self.projectBase(x)
                return db.isEmpty ? nil : db.lowercased()
            }
        case "versiones":
            return sortedByKey(byName, desc: o.desc) { x -> String? in
                self.projectPairs(x).map { verKey($0.0.php) }.max()
            }
        default:
            return o.desc ? Array(byName.reversed()) : byName
        }
    }

    /// Las versiones de Bases de datos, en el orden elegido (llegan por su PHP, la más nueva primero)
    func sortedDbInstalls(_ insts: [Install], _ d: AppData) -> [Install] {
        let o = sortOf("bbdd")
        switch o.col {
        case "": return insts
        case "tamano":
            return sortedByKey(insts, desc: o.desc) { i -> Int64? in
                let total: Int64 = (d.dbs[i.folder] ?? []).reduce(Int64(0)) { $0 + (self.dbSizes[i.folder + "|" + $1]?.first ?? 0) }
                return total > 0 ? total : nil
            }
        case "cambiada":
            return sortedByKey(insts, desc: o.desc) { i -> Int? in
                let last: Int = (d.dbs[i.folder] ?? []).map { d.dbDates[i.folder + "|" + $0]?.when ?? 0 }.max() ?? 0
                return last > 0 ? last : nil
            }
        default:
            return sortedByKey(insts, desc: o.desc) { verKey($0.php) }
        }
    }

    /// Las BBDD (con su proyecto) de una versión, en el orden elegido
    func sortedDbs(_ rows: [(String, String)], _ folder: String, _ d: AppData) -> [(String, String)] {
        let o = sortOf("bbdd")
        if o.col.isEmpty { return rows }
        let byName: [(String, String)] = rows.sorted { $0.0.lowercased() < $1.0.lowercased() }
        switch o.col {
        case "proyecto":
            return sortedByKey(byName, desc: o.desc) { r -> String? in r.1.isEmpty ? nil : r.1.lowercased() }
        case "tamano":
            return sortedByKey(byName, desc: o.desc) { self.dbSizes[folder + "|" + $0.0]?.first }
        case "cambiada":
            return sortedByKey(byName, desc: o.desc) { r -> Int? in
                let when: Int = d.dbDates[folder + "|" + r.0]?.when ?? 0
                return when > 0 ? when : nil
            }
        default:
            return o.desc ? Array(byName.reversed()) : byName
        }
    }

    /// Las versiones, en el orden elegido (a igualdad, la de PHP más nuevo primero)
    func sortedVersions(_ d: AppData) -> [Install] {
        let order = sortOf("versiones")
        if order.col.isEmpty { return d.installs }
        let rows: [(Install, [Int])] = d.installs.map { ($0, sortKey($0, d)) }
        return rows.sorted { a, b in
            if a.1 != b.1 { return order.desc ? b.1.lexicographicallyPrecedes(a.1) : a.1.lexicographicallyPrecedes(b.1) }
            return verParts(b.0.php).lexicographicallyPrecedes(verParts(a.0.php))
        }.map { $0.0 }
    }

    private func sortKey(_ i: Install, _ d: AppData) -> [Int] {
        let b = branch(i.php)
        switch sortOf("versiones").col {
        case "version": return verParts(i.folder)
        case "php": return verParts(i.php)
        case "bbdd": return [(d.dbs[i.folder] ?? []).count]
        case "soporte":
            // (hasta cuándo la mantiene php.net: sin soporte o sin datos, lo último)
            let st: String = b?.phpState ?? ""
            let end: String = (b?.securityEnd ?? "").isEmpty ? (b?.activeEnd ?? "") : (b?.securityEnd ?? "")
            return [st == "stable" || st == "security" ? 1 : 0, Int(end.filter { $0.isNumber }) ?? 0]
        default:
            // Último parche: dañada o vulnerable, con uno nuevo, al día y sin datos
            if !(broken[i.folder] ?? []).isEmpty || php2shellVulnerable(d.php2shell[i.folder] ?? "ok") { return [0] }
            if b == nil || (b?.latest ?? "").isEmpty { return [3] }
            return [newerPatch(i) != nil ? 1 : 2]
        }
    }
}

struct VersionsView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        WidePage {
            if let d = model.data {
                HStack(spacing: 10) {
                    PageTitle(title: "Versiones de PHP",
                              sub: "Cada versión con su Apache, MariaDB y sus propias BBDD. Soporte y parches, según php.net",
                              logo: "php")
                    Spacer(minLength: 8)
                    Button(action: { model.panel = .components("") }) {
                        HStack(spacing: 6) {
                            BrandLogo(name: "apache", size: 15)
                            Text("Componentes")
                        }
                    }
                    .buttonStyle(OutlineButton())
                    .tip("Componentes de cada versión")
                    Button(action: { model.panel = .install }) { Label { Text("Instalar versión…") } icon: { TintIcon("plus") } }
                        .buttonStyle(OutlineButton(kind: "primary"))
                        .busyGuard(model.busy)
                }
                TableBox {
                    TableHead(cols: [("Versión", 200), ("PHP", 70), ("Soporte", 170), ("Último parche", 160), ("BBDD", 52), ("", 0)],
                              table: "versiones")
                    ForEach(model.sortedVersions(d)) { inst in
                        Divider()
                        versionRow(inst, d)
                    }
                    if d.installs.isEmpty {
                        Divider()
                        Text("Ninguna versión instalada: instala la primera con «Instalar versión…».")
                            .foregroundColor(.secondary).padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                if let e = model.branchesError {
                    Text("No se ha podido consultar php.net: \(e)").font(.caption).foregroundColor(.secondary)
                }
            } else if let e = model.loadError {
                Card("No se han podido leer las versiones instaladas") {
                    Row(e) { Button("Reintentar") { model.reload(branches: true) } }
                }
            } else {
                Loading()
            }
        }
        // (las piezas dañadas de cada versión: se miran al entrar)
        .onAppear { model.loadBroken() }
    }

    func versionRow(_ inst: Install, _ d: AppData) -> some View {
        let act = inst.folder == d.active
        let b = model.branch(inst.php)
        let newer = model.newerPatch(inst)
        let pd = model.phpDates[inst.folder]
        let date: String? = (pd?.count ?? 0) >= 2 && pd?[0] == inst.php ? pd?[1] : nil
        return HoverRow { hover in
            HStack(spacing: 8) {
                StatusDot(on: act && d.running)
                VStack(alignment: .leading, spacing: 1) {
                    Text("XAMPP-\(inst.folder)").font(.system(size: 12.5, design: .monospaced))
                    Text(date.map { "publicada el \(fmtDay($0))" } ?? "/Library/Nexum/XAMPP-\(inst.folder)")
                        .font(.caption).foregroundColor(.secondary)
                }
            }
            .col(200)
            .tip("/Library/Nexum/XAMPP-\(inst.folder)")
            Text(inst.php).font(.system(size: 12.5, design: .monospaced)).col(70)
            supportCell(b).col(170)
            patchCell(inst, b, newer).col(160)
            Text("\((d.dbs[inst.folder] ?? []).count)").font(.system(size: 12.5, design: .monospaced))
                .foregroundColor(.secondary).col(52)
            HStack(spacing: 4) {
                Spacer(minLength: 0)
                if act {
                    // (del mismo tamaño que «Activar»)
                    Text("Activa").font(.system(size: 12.5, weight: .semibold)).foregroundColor(ACCENT)
                        .frame(width: 64)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 7).fill(ACCENT.opacity(0.13)))
                } else {
                    // (como «Cargar» en Proyectos: solo en la versión con el ratón encima)
                    Button(action: { model.activate(inst.folder) }) { Text("Activar").frame(width: 64) }
                        .buttonStyle(OutlineButton(kind: "primary"))
                        .disabled(d.official).busyGuard(model.busy)
                        .opacity(hover ? 1 : 0)
                        .allowsHitTesting(hover)
                }
                versionMenu(inst, newer)
            }
            .col(0)
        }
    }

    @ViewBuilder
    func supportCell(_ b: Branch?) -> some View {
        if let b = b {
            let when = b.phpState == "security" ? b.securityEnd : (b.phpState == "stable" ? b.activeEnd : "")
            VStack(alignment: .leading, spacing: 1) {
                StatePill(b: b)
                if !when.isEmpty {
                    Text((b.phpState == "security" ? "seguridad hasta " : "hasta ") + fmtMonth(when))
                        .font(.caption).foregroundColor(.secondary)
                }
            }
        } else {
            Text(model.branches == nil && model.branchesError == nil ? "consultando php.net…" : "—")
                .font(.caption).foregroundColor(.secondary)
        }
    }

    /// Último parche: «Actualizado» en verde o el parche nuevo que hay; encima, en rojo, si es
    /// vulnerable a PHP2Shell (con la explicación al pasar el ratón)
    @ViewBuilder
    func patchCell(_ inst: Install, _ b: Branch?, _ newer: String?) -> some View {
        let st = model.data?.php2shell[inst.folder] ?? "ok"
        let bad = model.broken[inst.folder] ?? []
        VStack(alignment: .leading, spacing: 1) {
            // (una pieza dañada, en rojo, como PHP2Shell: se repara en su menú ⋯)
            if !bad.isEmpty {
                Text(bad.joined(separator: ", ") + " dañado").font(.caption.weight(.bold)).foregroundColor(WARN)
                    .tip("Su programa no está: repárala en el menú ⋯")
            }
            if php2shellVulnerable(st) {
                Text("Vulnerable (PHP2Shell)").font(.caption.weight(.bold)).foregroundColor(WARN)
                    .tip(php2shellText(st, inst.php).isEmpty ? "" : "Vulnerable a PHP2Shell")
            }
            if let b = b, b.latest == inst.php {
                if st == "parcheable" {
                    Text("Parche de seguridad disponible").font(.caption).foregroundColor(ACCENT)
                } else if !php2shellVulnerable(st) && bad.isEmpty {
                    // (vulnerable o dañada no está «Actualizado», aunque tenga el último parche de su rama)
                    Text("Actualizado").font(.caption.weight(.semibold)).foregroundColor(GREEN)
                }
                if st == "parche" {
                    Text("+ parche de seguridad (\(PHP2SHELL_DATE))").font(.caption).foregroundColor(.secondary)
                        .tip("Parche oficial contra PHP2Shell")
                }
            } else if let b = b, let n = newer {
                Text("PHP \(n) disponible").font(.caption).foregroundColor(ACCENT)
                if !b.date.isEmpty {
                    Text(fmtDay(b.date)).font(.caption).foregroundColor(.secondary)
                }
            } else if !php2shellVulnerable(st) {
                Text("—").foregroundColor(.secondary)
            }
        }
    }

    /// Menú ⋯ de una versión. Actualizar: las XAMPP-X.Y de antes se ponen al día en su carpeta; las
    /// XAMPP-X.Y.Z, instalando el parche nuevo a su lado (y pasándole después sus BBDD). Las 7.4.33,
    /// 8.0.30 y 8.1.34 sin el parche de seguridad se rehacen con él. Sin datos de php.net, se
    /// comprueba al pulsar
    func versionMenu(_ inst: Install, _ newer: String?) -> some View {
        // (las XAMPP-X.Y de antes y las que llevan el número entero de su PHP se ponen al día en su carpeta; un PHP
        // más nuevo, o el nombre de la rama, se unifica en la carpeta del nuevo)
        let updatable = inst.folder.split(separator: ".").count == 2 || inst.folder == inst.php
        let unify = model.unifyTarget(inst)
        let st = model.data?.php2shell[inst.folder] ?? "ok"
        return OutlineMenu(nil, symbol: "ellipsis", bordered: false) {
            Button("Componentes…") { model.panel = .components(inst.folder) }
            // (una pieza dañada: se rehace la versión entera, con sus BBDD)
            if let bad = model.broken[inst.folder], !bad.isEmpty, updatable {
                Button("Reparar (\(bad.joined(separator: ", ")) dañado)…") { model.update(inst.folder) }
            }
            if let t = unify {
                Button("Unificar en XAMPP-\(t)…") { model.unify(inst, t) }
            } else if st == "parcheable" && newer == nil {
                Button("Poner el parche de seguridad (PHP2Shell)…") { model.update(inst.folder) }
            } else if updatable && (newer != nil || model.branch(inst.php) == nil || inst.folder == inst.php) {
                Button(newer.map { "Actualizar a PHP \($0)" } ?? "Buscar parches nuevos") { model.update(inst.folder) }
            } else if let n = newer {
                Button("Actualizar a PHP \(n)…") { model.upgradePinned(inst, n) }
            }
            if pmaOutdated(inst.php, inst.pma) {
                Button("Actualizar phpMyAdmin") { model.updatePma(inst.folder) }
            }
            Button("Desinstalar…") {
                if inst.blocker.isEmpty { model.remove(inst) } else { message("No se puede desinstalar", inst.blocker) }
            }
        }
        .busyGuard(model.busy)
    }
}

/// Componentes de cada versión en una tabla, con el logotipo de cada uno
struct ComponentsPanel: View {
    @EnvironmentObject var model: AppModel
    let only: String

    var body: some View {
        let list = (model.data?.installs ?? []).filter { only.isEmpty || $0.folder == only }
        let heads: [(String, String)] = [("PHP", "logo:php"), ("Apache", "logo:apache"), ("MariaDB", "logo:mariadb"),
                                         ("FTP", "arrow.up.arrow.down"), ("Perl", "logo:perl"), ("PMA", "logo:phpmyadmin")]
        return TableBox {
            HStack(spacing: 12) {
                Text("VERSIÓN").font(.system(size: 10.5, weight: .semibold)).foregroundColor(.secondary).col(150)
                ForEach(heads, id: \.0) { h in
                    HStack(spacing: 5) {
                        if h.1.hasPrefix("logo:") {
                            let n = String(h.1.dropFirst(5))
                            BrandLogo(name: n, size: 14)
                        } else {
                            UIIcon(h.1, size: 11).foregroundColor(.orange)
                        }
                        Text(h.0.uppercased()).font(.system(size: 10.5, weight: .semibold)).foregroundColor(.secondary)
                    }
                    .col(78)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.04))
            ForEach(list) { inst in
                Divider()
                HStack(spacing: 12) {
                    Text("XAMPP-\(inst.folder)").font(.system(size: 12, design: .monospaced)).col(150)
                    let bad = model.broken[inst.folder] ?? []
                    ForEach(Array([(inst.php, "PHP"), (inst.apache, "Apache"), (inst.mariadb, "MariaDB"), (inst.ftp, "ProFTPD"),
                                   (inst.perl, "Perl")].enumerated()), id: \.offset) { _, v in
                        // (las dañadas, en naranja y con «dañado»: se reparan en el menú ⋯ de la versión)
                        Text(bad.contains(v.1) ? v.0 + " · dañado" : v.0).font(.system(size: 11.5, design: .monospaced))
                            .foregroundColor(bad.contains(v.1) ? WARN : Color.primary)
                            .col(78)
                            .tip(bad.contains(v.1) ? "Su programa no está: repárala en el menú ⋯ de la versión" : "")
                    }
                    Text(bad.contains("phpMyAdmin") ? inst.pma + " · dañado" : inst.pma).font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(pmaOutdated(inst.php, inst.pma) || bad.contains("phpMyAdmin") ? WARN : Color.primary)
                        .col(78)
                        .tip(bad.contains("phpMyAdmin") ? "Le falta su index.php: repárala en el menú ⋯ de la versión"
                             : pmaOutdated(inst.php, inst.pma) ? "phpMyAdmin antiguo: actualízalo en ⋯" : "")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
        }
    }
}
