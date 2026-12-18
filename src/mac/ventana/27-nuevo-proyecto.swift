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

struct NewProjectWizard: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let check = model.npCheck()
        return VStack(alignment: .leading, spacing: 12) {
            Text(["", "Paso 1 de 3: el repositorio", "Paso 2 de 3: versión de PHP",
                  "Paso 3 de 3: dominio de producción"][model.npStep])
                .font(.headline).frame(maxWidth: .infinity)
            Group {
                if model.npStep == 1 {
                    stepRepo()
                } else if model.npStep == 2 {
                    stepVersion()
                } else {
                    stepDomain()
                }
            }
            if !check.1.isEmpty {
                Text(check.1).font(.callout.weight(.semibold)).foregroundColor(WARN)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button("Cancelar") { model.newProject(false) }.buttonStyle(OutlineButton(big: true))
                Spacer()
                if model.npStep > 1 {
                    Button("Atrás") { model.npGo(-1) }.buttonStyle(OutlineButton(big: true))
                }
                Button(model.npStep == 3 ? "Montar proyecto" : "Siguiente") { model.npGo(1) }
                    .buttonStyle(OutlineButton(kind: "primary", big: true))
                    .disabled(!check.0).busyGuard(model.busy)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.12), lineWidth: 1))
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
            extra()
        }
    }

    /// La BBDD y el código de producción (opcionales), plegados tras un botón para no llenar la primera pantalla. El
    /// volcado es el del paso 3 (la BBDD nueva) y el código se fusiona sobre el clon antes de cargarlo
    func extra() -> some View {
        let names = [model.npFile ?? "", model.npCode].filter { !$0.isEmpty }.map { ($0 as NSString).lastPathComponent }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Button(action: { withAnimation(.easeInOut(duration: 0.2)) { model.npExtraOpen.toggle() } }) {
                    HStack(spacing: 6) {
                        UIIcon("plus", size: 12)
                        Text("Añadir BBDD y Código (opcional)")
                        UIIcon(model.npExtraOpen ? "chevron.down" : "chevron.right", size: 11)
                    }
                }
                // (en azul, resaltado: se ve aunque esté plegado)
                .buttonStyle(OutlineButton(kind: "primary"))
                .tip(model.npExtraOpen ? "Plegar" : "Desplegar")
                // (plegado, lo elegido al lado del botón)
                if !model.npExtraOpen && !names.isEmpty {
                    Text("· " + names.joined(separator: ", ")).font(.caption).foregroundColor(.secondary)
                        .lineLimit(1).truncationMode(.middle)
                }
            }
            .padding(.top, 6)
            if model.npExtraOpen {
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
            // (sin volcado, se monta sin BBDD: lo que pasa con la web)
            if model.npFile == nil {
                Text(model.npNoDbNote())
                    .font(.callout).foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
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
    @State private var over = false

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
                Button(action: { model.npSet(code: code, "") }) { TintIcon("xmark.circle") }
                    .buttonStyle(LinkHoverButton())
                    .tip("Quitar")
            }
            Button("Elegir fichero…") { model.npPick(code: code, folder: false) }
            if folders {
                Button("Elegir carpeta…") { model.npPick(code: code, folder: true) }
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
                    DispatchQueue.main.async { model.npSet(code: code, url.path) }
                }
            }
            return true
        }
    }
}
