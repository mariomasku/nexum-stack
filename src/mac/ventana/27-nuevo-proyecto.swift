// MARK: - Montar nuevo proyecto (asistente de tres pasos dentro de Cargar proyecto)

let GIT_URL_RX = try! NSRegularExpression(pattern: "^(https://[A-Za-z0-9][A-Za-z0-9.-]*(:[0-9]{1,5})?/|git@[A-Za-z0-9][A-Za-z0-9.-]*:|ssh://git@[A-Za-z0-9][A-Za-z0-9.-]*(:[0-9]{1,5})?/)[A-Za-z0-9_~][A-Za-z0-9._~/-]*$")
let NEW_FOLDER_RX = try! NSRegularExpression(pattern: "^[A-Za-z0-9_][A-Za-z0-9._-]{0,99}$")

/// Carpeta que se propone para un repositorio: su nombre sin .git
func folderFromGitURL(_ url: String) -> String {
    var name = url.trimmingCharacters(in: .whitespaces)
    while name.hasSuffix("/") { name = String(name.dropLast()) }
    name = name.components(separatedBy: "/").last ?? ""
    name = name.components(separatedBy: ":").last ?? ""
    if name.hasSuffix(".git") { name = String(name.dropLast(4)) }
    name = name.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "-", options: .regularExpression)
    while name.hasPrefix(".") || name.hasPrefix("-") { name = String(name.dropFirst()) }
    return String(name.prefix(100))
}

/// ¿Nombre de rama nueva que vale? Las reglas de git check-ref-format --branch (sin espacios ni ~ ^ : ? * [ \\, sin
/// .., @{ ni //, ninguna parte que empiece por punto o acabe en .lock, sin / ni punto al final) y, como rama-proyecto,
/// sin - al principio ni |
func branchNameOK(_ name: String) -> Bool {
    if name.isEmpty || name.hasPrefix("-") || name.hasPrefix("/") || name == "HEAD" || name == "@" || name.contains("|") {
        return false
    }
    if name.range(of: "[\\x00-\\x20\\x7f~^:?*\\[\\\\]|\\.\\.|@\\{|//", options: .regularExpression) != nil {
        return false
    }
    if name.hasSuffix("/") || name.hasSuffix(".") { return false }
    return name.components(separatedBy: "/").allSatisfy { !$0.isEmpty && !$0.hasPrefix(".") && !$0.hasSuffix(".lock") }
}

/// Los pasos del asistente de Nuevo proyecto, a la izquierda (como un instalador)
let NP_STEPS = ["Repositorio", "Versión de PHP", "Dominio", "Montar", "Rama", "BBDD y código", "Listo"]

/// Los pasos de un asistente, a la izquierda: el de ahora resaltado, los hechos con ✓ (el último, en cuanto se llega)
struct WizardSide: View {
    let names: [String]
    let step: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(names.enumerated()), id: \.offset) { i, name in
                let n = i + 1
                let done = n < step || step == names.count
                HStack(spacing: 8) {
                    Text(done ? "✓" : "\(n)").frame(width: 18, alignment: .leading)
                    Text(name)
                }
                .font(.system(size: 13, weight: n == step && !done ? .semibold : .regular))
                .foregroundColor(done ? GREEN : n == step ? .primary : .secondary)
            }
        }
        .frame(width: 150, alignment: .leading)
        .padding(.top, 2)
    }
}

struct NewProjectWizard: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let check = model.npCheck()
        let titles = ["", "¿De qué repositorio?", "¿En qué versión de PHP?", "¿Falsear su dominio de producción?",
                      "Montando el proyecto", "¿En qué rama empiezas a trabajar?", "La BBDD y el código de producción", "Listo"]
        let running = model.task?.embedded == true && !(model.task?.finished ?? true)
        return HStack(alignment: .top, spacing: 0) {
            WizardSide(names: NP_STEPS, step: model.npStep)
            Divider().padding(.horizontal, 16)
            VStack(alignment: .leading, spacing: 12) {
                Text("Paso \(model.npStep) de \(NP_STEPS.count): \(titles[model.npStep])")
                    .font(.headline)
                Group {
                    switch model.npStep {
                    case 1: stepRepo()
                    case 2: stepVersion()
                    case 3: stepDomain()
                    case 4: stepMount()
                    case 5: stepBranch()
                    case 6: stepExtra()
                    default: stepDone()
                    }
                }
                if !check.1.isEmpty {
                    Text(check.1).font(.callout.weight(.semibold)).foregroundColor(WARN)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    // (a la izquierda: Cancelar, Más tarde (la rama), Saltar (la BBDD y el código) o Cerrar si ha fallado)
                    if [1, 2, 3, 5, 6].contains(model.npStep) && !running || (model.npStep == 4 && model.npFailed) {
                        Button([5: "Más tarde", 6: "Saltar", 4: "Cerrar"][model.npStep] ?? "Cancelar") { model.npSkip() }
                            .buttonStyle(OutlineButton(big: true))
                    }
                    Spacer()
                    if [2, 3].contains(model.npStep) {
                        Button("Atrás") { model.npGo(-1) }.buttonStyle(OutlineButton(big: true))
                    }
                    if model.npStep != 4 && !running {
                        Button([3: "Montar proyecto", 5: "Empezar a trabajar", 6: "Actualizar el proyecto",
                                7: "Cerrar"][model.npStep] ?? "Siguiente") { model.npGo(1) }
                            .buttonStyle(OutlineButton(kind: "primary", big: true))
                            .disabled(!check.0).busyGuard(model.busy && model.npStep <= 3)
                    }
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.12), lineWidth: 1))
    }

    /// Paso 4: el avance del montaje (la tarea, aquí dentro)
    @ViewBuilder
    func stepMount() -> some View {
        if let t = model.task, t.embedded {
            TaskView(task: t, embedded: true)
        } else if model.npFailed {
            Text("No se ha podido montar el proyecto: mira el registro de tareas (Configuración, General).")
                .foregroundColor(WARN).fixedSize(horizontal: false, vertical: true)
        } else {
            Text("Preparando…").foregroundColor(.secondary)
        }
    }

    /// Paso 5: en qué rama se empieza a trabajar y abrirlo en Visual Studio Code
    func stepBranch() -> some View {
        let g = model.npBranchG["G"] ?? ["G", "2", "sin respuesta del instalador"]
        let isGit = field(g, 1) == "1"
        let current = field(model.npBranchG["A"] ?? [], 1)
        let changes = Int(field(model.npBranchG["N"] ?? [], 1)) ?? 0
        let hasCode = vscodeURL() != nil
        let folder = model.npFolderDone
        let (branch, isNew, _) = model.npBranchChoice()
        var steps: [String] = []
        if let b = branch, isNew {
            steps.append("Se crea la rama \(b) a partir de \(current.isEmpty ? "la actual" : current) y se cambia a ella (git switch -c, con tu usuario).")
        } else if let b = branch {
            let remoteOnly = model.npBranches.contains { $0[1] == b && field($0, 2) != "1" }
            steps.append("Se cambia a la rama \(b) (git switch, con tu usuario)" + (remoteOnly ? ": como solo está en origin, se crea en local siguiendo a origin/\(b)." : "."))
        } else if isGit {
            steps.append(current.isEmpty ? "Se queda como está." : "Se queda en la rama \(current).")
        }
        if model.npOpenCode && hasCode { steps.append("Se abre \(HTDOCS)/\(folder) en Visual Studio Code.") }
        return VStack(alignment: .leading, spacing: 8) {
            if isGit {
                Text("«\(folder)» está montado" + (current.isEmpty ? ", sin ninguna rama elegida" : " en la rama \(current) (la predeterminada del repositorio)") + ". Sigue en ella, elige otra del repositorio o crea una rama nueva a partir de ella para empezar a trabajar.")
                    .foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                Picker("", selection: $model.npBranchNew) {
                    Text("Una rama que ya existe:").tag(false)
                    Text(current.isEmpty ? "Una rama nueva:" : "Una rama nueva a partir de \(current):").tag(true)
                }
                .pickerStyle(RadioGroupPickerStyle())
                .labelsHidden()
                .disabled(changes > 0)
                MenuPicker(selection: $model.npBranchPick, items: model.npBranches.map { b in
                    let place = b[1] == current ? "la actual" : field(b, 2) != "1" ? "de origin: se crea en local siguiendo a origin"
                        : field(b, 3) != "1" ? "local" : "local y en origin"
                    return (b[1], "\(b[1])  (\(place))")
                }, width: 360)
                .disabled(model.npBranchNew || changes > 0)
                TextField("nombre-de-la-rama", text: $model.npBranchName)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .frame(width: 360)
                    .disabled(!model.npBranchNew || changes > 0)
                if changes > 0 {
                    Text("Tiene \(plural(changes, "cambio", "cambios")) sin commit: no se puede cambiar de rama hasta hacer commit o descartarlos (se queda en \(current.isEmpty ? "la que está" : current)).")
                        .font(.callout).foregroundColor(WARN).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                let why = field(g, 1) == "2" ? field(g, 2) : ""
                Text("«\(folder)» está montado, pero no es un repositorio git\(why.isEmpty ? "" : " (\(why))"): no tiene ramas. Puedes abrirlo ya en Visual Studio Code.")
                    .foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Toggle("Abrir en Visual Studio Code", isOn: $model.npOpenCode)
                .toggleStyle(CheckboxToggleStyle())
                .disabled(!hasCode)
            if !hasCode {
                Text("Visual Studio Code no está instalado: descárgalo de code.visualstudio.com y muévelo a Aplicaciones.")
                    .font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if !steps.isEmpty {
                Text("Qué se va a realizar").font(.system(size: 13, weight: .semibold)).padding(.top, 4)
                ForEach(Array(steps.enumerated()), id: \.offset) { i, t in
                    Text("\(i + 1). \(t)").fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// Paso 6: la BBDD y el código de producción (opcionales) y, al pulsar, su avance aquí dentro
    @ViewBuilder
    func stepExtra() -> some View {
        if let t = model.task, t.embedded {
            TaskView(task: t, embedded: true)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("¿Le pasas la BBDD y el código de producción? Arrástralos o elígelos (los dos son opcionales); si no, «Saltar».")
                    .foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                NpDropZone(title: "Base de datos de producción", formats: ".sql, .gz o .zip", symbol: "cylinder.split.1x2",
                           path: model.npFile ?? "", error: model.npSqlError, code: false, folders: false)
                // (al añadir el volcado: cómo se llama la BBDD nueva, propuesto por la carpeta)
                if model.npFile != nil {
                    HStack(spacing: 10) {
                        Text("Nombre de la BBDD nueva:")
                        TextField("wp_proyecto", text: Binding(get: { model.npDb }, set: { v in
                            model.npDb = v
                            model.npDbAuto = false
                        }))
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .frame(width: 240)
                    }
                }
                NpDropZone(title: "Código de producción", formats: ".zip, .tar.gz o carpeta", symbol: "folder",
                           path: model.npCode, error: model.npCodeError, code: true, folders: true)
                Text("La BBDD se crea con ese nombre y se carga como root, sin DEFINER. El código se fusiona sobre el clon: lo que traiga sustituye a lo del repositorio y queda como cambios sin commit.")
                    .font(.caption).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Paso 7: cómo ha quedado
    func stepDone() -> some View {
        var lines = ["Montado en \(HTDOCS)/\(model.npFolderDone), con XAMPP-\(model.npVersion)."]
        if !model.npBranchDone.isEmpty { lines.append("Trabajas en la rama \(model.npBranchDone).") }
        if !model.npExtraDb.isEmpty { lines.append("Su BBDD es \(model.npExtraDb), con el volcado de producción.") }
        if !model.npExtraCode.isEmpty { lines.append("Con el código de producción fusionado (sale en git status).") }
        if !model.npDomainDone.isEmpty { lines.append("\(model.npDomainDone), falseado: se abre en local.") }
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, t in
                HStack(alignment: .top, spacing: 8) {
                    Text("✓").foregroundColor(GREEN)
                    Text(t).fixedSize(horizontal: false, vertical: true)
                }
            }
            if model.npExtraDb.isEmpty {
                Text(model.npNoDbNote()).font(.callout).foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    func stepRepo() -> some View {
        let q = repoQuery(model.npRepoQuery)
        let hits = q.count < 2 || model.npRepos.contains(where: { $0.full.lowercased() == q }) ? []
            : Array(model.npRepos.filter { $0.full.lowercased().contains(q) }.prefix(6))
        return VStack(alignment: .leading, spacing: 8) {
            Text("¿De qué repositorio de GitHub? (escribe parte de su nombre)")
            TextField("nombre del repositorio…", text: Binding(get: { model.npRepoQuery }, set: { model.npRepoTyped($0) }))
                .textFieldStyle(RoundedBorderTextFieldStyle())
            if !hits.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(hits) { r in
                        Button(action: { model.npPickRepo(r) }) {
                            HStack {
                                Text(r.full).lineLimit(1)
                                Spacer()
                                if !r.web.isEmpty { Text(r.web).font(.caption).foregroundColor(.secondary).lineLimit(1) }
                            }
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.06)))
            }
            if !model.npRepoNote.isEmpty {
                Text(model.npRepoNote).font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Text("o la dirección de otro repositorio (GitHub u otro servidor):")
            TextField("https://github.com/usuario/repositorio.git", text: Binding(
                get: { model.npUrl },
                set: { v in
                    model.npUrl = v
                    if model.npFolderAuto { model.npFolder = folderFromGitURL(v) }
                    model.npFolderChanged()
                }))
                .textFieldStyle(RoundedBorderTextFieldStyle())
            Text("Carpeta en htdocs:")
            TextField("nombre-del-proyecto", text: Binding(
                get: { model.npFolder },
                set: { v in
                    model.npFolder = v
                    model.npFolderAuto = v.isEmpty
                    model.npFolderChanged()
                }))
                .textFieldStyle(RoundedBorderTextFieldStyle())
            Text("Se clona con tu usuario (sin sudo). Los de la lista, por SSH con tu clave; una dirección https de un privado de GitHub, GitLab o Bitbucket se prueba sola por SSH.")
                .font(.caption).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    func stepVersion() -> some View {
        let d = model.data ?? AppData()
        let insts = d.installs.sorted { a, b in a.php.compare(b.php, options: .numeric) == .orderedDescending }
        return VStack(alignment: .leading, spacing: 8) {
            Text("¿En qué versión de PHP quieres crear el proyecto?")
            if insts.isEmpty {
                Text("No hay ninguna versión instalada: instala una en Versiones de PHP.").foregroundColor(WARN)
            } else {
                Picker("", selection: $model.npVersion) {
                    ForEach(insts) { i in
                        Text("PHP \(i.php)  ·  XAMPP-\(i.folder)" + (i.folder == d.active ? "  (activa)" : "")).tag(i.folder)
                    }
                }
                .pickerStyle(RadioGroupPickerStyle())
                .labelsHidden()
            }
        }
    }

    func stepDomain() -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("¿Falsear su dominio de producción en este Mac?", isOn: $model.npFake)
                .toggleStyle(SwitchToggleStyle())
            Text("Dominio de producción:")
            TextField("midominio.com", text: $model.npDomain)
                .textFieldStyle(RoundedBorderTextFieldStyle())
                .disabled(!model.npFake)
            Text("Falseado, el navegador abre el proyecto en local con su dominio de verdad (con su certificado), como en Dominios y hosts: lo que necesitan las tiendas PrestaShop y los WordPress con el dominio en su BBDD. Si no, se abre en web.local.")
                .font(.caption).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Zona del asistente donde arrastrar el volcado o el código de producción, con sus botones de elegir (como las de
/// Actualizar proyecto)
struct NpDropZone: View {
    @EnvironmentObject var model: AppModel
    let title: String
    let formats: String
    let symbol: String
    let path: String
    let error: String
    let code: Bool
    let folders: Bool
    /// Del asistente de otra versión de PHP (si no, del de Nuevo proyecto)
    var version = false
    @State private var over = false

    func put(_ path: String) {
        if version { model.rvSet(code: code, path) } else { model.npSet(code: code, path) }
    }

    func pick(folder: Bool) {
        if version { model.rvPick(code: code, folder: folder) } else { model.npPick(code: code, folder: folder) }
    }

    var body: some View {
        HStack(spacing: 16) {
            UIIcon(symbol, size: 30).foregroundColor(.blue)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(!error.isEmpty ? error : (path.isEmpty ? "Arrástralo aquí: \(formats)" : path))
                    .font(.caption).foregroundColor(!error.isEmpty ? WARN : .secondary)
                    .lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 8)
            if !path.isEmpty {
                Button(action: { put("") }) { TintIcon("xmark.circle") }
                    .buttonStyle(LinkHoverButton())
                    .tip("Quitar")
            }
            Button("Elegir fichero…") { pick(folder: false) }
            if folders {
                Button("Elegir carpeta…") { pick(folder: true) }
            }
        }
        .padding(.horizontal, 20)
        // (alta: es donde se suelta, tiene que verse bien)
        .frame(minHeight: 96)
        .background(RoundedRectangle(cornerRadius: 12).fill(over ? Color.blue.opacity(0.30)
                                                            : !path.isEmpty ? Color.blue.opacity(0.10) : Color.primary.opacity(0.06)))
        // (el recuadro azul, solo con algo incorporado o al arrastrar encima)
        .overlay(RoundedRectangle(cornerRadius: 12)
            .stroke(over || !path.isEmpty ? Color.blue : Color.primary.opacity(0.28),
                    style: StrokeStyle(lineWidth: 2, dash: over || !path.isEmpty ? [] : [5])))
        .onDrop(of: [UTType.fileURL], isTargeted: $over) { providers in
            guard let item = providers.first else { return false }
            _ = item.loadObject(ofClass: URL.self) { url, _ in
                if let url = url {
                    DispatchQueue.main.async { put(url.path) }
                }
            }
            return true
        }
    }
}

// MARK: - Llevar un proyecto a otra versión de PHP

let RV_STEPS = ["Versión de PHP", "BBDD y código", "Copiar", "Listo"]

/// Lo que recuerda el asistente de llevar un proyecto a otra versión de PHP
struct VersionCopy {
    let project: Project
    /// Las versiones en las que tiene BBDD, con ella
    let pairs: [(Install, String)]
    var step = 1
    /// La de origen (su número en pairs) y la carpeta de la de destino
    var from = "0"
    var to = ""
    /// El nombre de la BBDD en la de destino; auto: el propuesto (cambia con la versión) mientras no se escriba otro
    var name = ""
    var auto = true
    /// La carpeta a la que se vincula ("": ninguna)
    var folder = ""
    var sql = ""
    var sqlError = ""
    var code = ""
    var codeError = ""
    var over = false
    var pull = false
    var keep = false
    var root = false
    /// El repositorio de la carpeta: su estado ("" si no lo es) y si se puede hacer pull
    var git = ""
    var canPull = false
    var failed = false
    var lines: [String] = []

    init(project: Project, pairs: [(Install, String)]) {
        self.project = project
        self.pairs = pairs
    }

    var source: (Install, String) { return pairs[Swift.min(Int(from) ?? 0, pairs.count - 1)] }
    var cleanName: String { return name.trimmingCharacters(in: .whitespaces) }
    /// (el código va a una carpeta: sin carpeta, nada)
    var usedCode: String { return folder.isEmpty ? "" : code }
}

struct VersionWizard: View {
    @EnvironmentObject var model: AppModel

    /// Un campo de model.rv
    func bind<T>(_ path: WritableKeyPath<VersionCopy, T>, _ empty: T, _ then: @escaping () -> Void = {}) -> Binding<T> {
        return Binding<T>(get: { model.rv?[keyPath: path] ?? empty }, set: { v in
            model.rv?[keyPath: path] = v
            then()
        })
    }

    var body: some View {
        let step: Int = model.rv?.step ?? 1
        let failed: Bool = model.rv?.failed ?? false
        let titles = ["", "¿A qué versión de PHP?", "La BBDD y el código de producción (opcional)", "Copiando a la otra versión", "Listo"]
        let php: String = model.rvTarget()?.php ?? ""
        return HStack(alignment: .top, spacing: 0) {
            WizardSide(names: RV_STEPS, step: step)
            Divider().padding(.horizontal, 16)
            VStack(alignment: .leading, spacing: 12) {
                Text("Paso \(step) de \(RV_STEPS.count): \(titles[step])").font(.headline)
                Group {
                    switch step {
                    case 1: stepPhp()
                    case 2: stepExtra()
                    case 3: stepCopy()
                    default: stepDone()
                    }
                }
                HStack {
                    if step <= 2 || (step == 3 && failed) {
                        Button(step == 3 ? "Cerrar" : "Cancelar") { model.rvClose() }.buttonStyle(OutlineButton(big: true))
                    }
                    Spacer()
                    if step == 2 || (step == 3 && failed) {
                        Button("Atrás") { model.rvGo(-1) }.buttonStyle(OutlineButton(big: true))
                    }
                    if step != 3 {
                        Button(step == 4 ? "Cerrar" : step == 2 ? "Copiar a PHP \(php)" : "Siguiente") { model.rvGo(1) }
                            .buttonStyle(OutlineButton(kind: "primary", big: true))
                            .disabled(step != 4 && !model.rvReady())
                    }
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.12), lineWidth: 1))
    }

    func line<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        HStack(spacing: 10) {
            Text(title).foregroundColor(.secondary).frame(width: 130, alignment: .leading)
            content()
        }
    }

    /// Paso 1: desde qué versión, a cuál, el nombre de la BBDD y la carpeta
    func stepPhp() -> some View {
        let pairs: [(Install, String)] = model.rv?.pairs ?? []
        let sources: [(String, String)] = pairs.enumerated().map { (i, p) in
            (String(i), "PHP \(p.0.php)  (XAMPP-\(p.0.folder))  ·  BBDD \(p.1)")
        }
        let targets: [(String, String)] = model.rvTargets().map { ($0.folder, "PHP \($0.php)  (XAMPP-\($0.folder))") }
        let folders: [(String, String)] = [("", "— Ninguna: vincúlala después —")] + (model.projects?.list ?? []).map { ($0.name, $0.name) }
        let name: String = model.rv?.cleanName ?? ""
        let to: String = model.rvTarget()?.folder ?? ""
        let replace: Bool = model.rvReady() && model.rvReplace()
        let hint: String = !model.rvReady() ? "Letras sin acentos, números, _ y - (sin - delante)."
            : replace ? "XAMPP-\(to) ya tiene una BBDD \(name): se sustituye." : "Se crea \(name) en XAMPP-\(to)."
        return VStack(alignment: .leading, spacing: 10) {
            line("Desde") {
                SearchPicker(selection: bind(\.from, "0") { model.rvSource() }, items: sources, width: 400)
            }
            line("A la versión") {
                SearchPicker(selection: bind(\.to, "") { model.rvRename() }, items: targets, width: 400)
            }
            line("Nombre de la BBDD") {
                TextField("wp_proyecto", text: bind(\.name, "") { model.rv?.auto = false })
                    .textFieldStyle(RoundedBorderTextFieldStyle()).frame(width: 400)
            }
            line("") {
                Text(hint).font(.caption).foregroundColor(replace ? WARN : .secondary)
            }
            line("Carpeta") {
                SearchPicker(selection: bind(\.folder, ""), items: folders, width: 400)
            }
            line("") {
                Text("La carpeta con la que se carga en esa versión. La versión de origen no se toca.")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
    }

    /// Paso 2, opcional: la BBDD más nueva y el código, con las casillas que vienen al caso y, debajo, lo que se va a hacer
    func stepExtra() -> some View {
        let v: VersionCopy? = model.rv
        let code: String = v?.usedCode ?? ""
        let loses: Bool = model.rvReplace() || !code.isEmpty
        let steps: [String] = model.rvPlan()
        return VStack(alignment: .leading, spacing: 8) {
            Text("Si no añades nada, se copia la BBDD \(v?.source.1 ?? "") de XAMPP-\(v?.source.0.folder ?? "") tal como está.")
                .foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            NpDropZone(title: "BBDD de producción más nueva (opcional)", formats: ".sql, .gz o .zip", symbol: "cylinder.split.1x2",
                       path: v?.sql ?? "", error: v?.sqlError ?? "", code: false, folders: false, version: true)
            if !(v?.sql ?? "").isEmpty {
                Toggle(ROOT_CHECKBOX, isOn: bind(\.root, false)).toggleStyle(CheckboxToggleStyle())
            }
            NpDropZone(title: "Código de producción (opcional)", formats: ".zip, .tar.gz o carpeta", symbol: "folder",
                       path: code, error: v?.codeError ?? "", code: true, folders: true, version: true)
                .disabled((v?.folder ?? "").isEmpty)
            if !code.isEmpty {
                codeOptions(v)
            }
            if loses {
                Toggle("Guardar antes una copia de lo que se sustituya en ~/nexum-backups", isOn: bind(\.keep, false))
                    .toggleStyle(CheckboxToggleStyle())
                if !(v?.keep ?? false) {
                    Text("Sin copia, lo que se sustituya no se podrá recuperar.")
                        .font(.callout.weight(.semibold)).foregroundColor(WARN)
                }
            }
            Text("Qué se va a realizar").font(.system(size: 13, weight: .semibold)).padding(.top, 4)
            ForEach(Array(steps.enumerated()), id: \.offset) { i, t in
                Text("\(i + 1). \(t)").fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Con código: fusionar o sobrescribir y, si la carpeta es un repositorio, el git pull de antes
    func codeOptions(_ v: VersionCopy?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker("", selection: bind(\.over, false)) {
                Text("Fusionar: copia lo que trae y deja lo demás de la carpeta").tag(false)
                Text("Sobrescribir: además borra lo que no traiga").tag(true)
            }
            .pickerStyle(RadioGroupPickerStyle())
            .labelsHidden()
            if v?.canPull ?? false {
                Toggle("Hacer git pull antes", isOn: bind(\.pull, false)).toggleStyle(CheckboxToggleStyle())
            }
            if !(v?.git ?? "").isEmpty {
                Text(v?.git ?? "").font(.caption).foregroundColor(.secondary)
            }
        }
    }

    /// Paso 3: el avance de la copia (la tarea, aquí dentro)
    @ViewBuilder
    func stepCopy() -> some View {
        if let t = model.task, t.embedded {
            TaskView(task: t, embedded: true)
        } else {
            Text("Preparando…").foregroundColor(.secondary)
        }
    }

    /// Paso 4: cómo ha quedado
    func stepDone() -> some View {
        let lines: [String] = model.rv?.lines ?? []
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, t in
                HStack(alignment: .top, spacing: 8) {
                    Text("✓").foregroundColor(GREEN)
                    Text(t).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
