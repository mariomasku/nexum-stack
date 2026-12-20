// MARK: - Pestaña Herramientas

struct HostEntry: Equatable {
    var name: String
    var alias: String
    var folder: String
    var fake: Bool
    var https: Bool
    var crt: Bool
    var ps: Bool
    var custom: Bool
    var media: String = ""
}

/// Dominios de los vhosts y si están falseados en /etc/hosts (llevan a este Mac). Al cargar una
/// tienda PrestaShop se falsea su dominio y el resto vuelve a la web real.
// MARK: - Pestaña Servicios

/// Apache, MariaDB y el FTP de la versión montada, como el panel de XAMPP: si están en marcha, si se
/// puede entrar desde la red y botones para arrancarlos, pararlos o reiniciarlos. El FTP no arranca
/// con la versión: se arranca aquí cuando haga falta
struct ServicesView: View {
    @EnvironmentObject var model: AppModel
    /// Cierra el desplegable de arriba (al arrancar o parar la versión entera)
    var close: () -> Void = {}

    var body: some View {
        // (en un recuadro: al alto de sus servicios)
        FitScroll(limit: dialogHeight(680)) {
            VStack(alignment: .leading, spacing: 24) { inside }.padding(24)
        }
    }

    @ViewBuilder
    var inside: some View {
        if let d = model.data, let services = model.services {
            if d.active.isEmpty {
                Card("Servicios") {
                    Row("Ninguna versión activa", "Activa una versión en Versiones de PHP para ver sus servicios.", leading: {
                        Circle().fill(Color.secondary.opacity(0.4)).frame(width: 9, height: 9)
                    }, trailing: { EmptyView() })
                }
            } else {
                servicesHeader(d, services)
                VStack(spacing: 10) {
                    ForEach(services) { sv in serviceCard(sv) }
                }
                if services.contains(where: { $0.open }) {
                    Card("Se puede entrar desde otros equipos de la red") {
                        Row("Abierto a la red", d.exposed.isEmpty ? "Algún servicio escucha en toda la red" : d.exposed, trailing: {
                            Button("Cerrar a la red") { model.secure() }.busyGuard(model.busy)
                        })
                    }
                }
            }
        } else {
            Loading()
        }
    }

    /// Cabecera: versión, cuántos están en marcha y si solo se entra desde este Mac
    func servicesHeader(_ d: AppData, _ services: [Service]) -> some View {
        let running = services.filter { $0.running }.count
        let exposed = services.contains(where: { $0.open })
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Servicios de XAMPP-\(d.active)").font(.title2.bold())
                Text("\(running) de \(services.count) en marcha").foregroundColor(.secondary)
            }
            Spacer(minLength: 8)
            // Arrancar o parar la versión entera: lo que hacía el botón Encendidos del visor
            if d.running {
                Button("Parar y desactivar") { close(); model.power() }.busyGuard(model.busy)
            } else {
                Button("Arrancar XAMPP-\(d.active)") { close(); model.power() }
                    .buttonStyle(OutlineButton(kind: "primary"))
                    .busyGuard(model.busy)
            }
            if exposed {
                Badge(text: "Abierto a la red", symbol: "exclamationmark.triangle.fill", color: WARN)
            } else {
                Badge(text: "Solo desde este Mac", symbol: "lock.shield.fill", color: GREEN)
                    .tip("Solo accesibles desde este Mac")
            }
        }
    }

    /// Una tarjeta por servicio: icono, estado, puertos y botones con texto
    func serviceCard(_ sv: Service) -> some View {
        let titles = ["apache": "Apache", "mariadb": "MariaDB", "ftp": "FTP (ProFTPD)"]
        let helps = ["apache": "Servidor web: las webs de htdocs y phpMyAdmin (con PHP)",
                     "mariadb": "Servidor de BBDD",
                     "ftp": "Acceso por FTP a htdocs. No arranca con la versión: arráncalo cuando lo necesites y páralo después."]
        let icons: [String: (String, Color)] = ["apache": ("logo:apache", brand("apache")),
                                                "mariadb": ("logo:mariadb", brand("mariadb")),
                                                "ftp": ("arrow.up.arrow.down", .orange)]
        let title = titles[sv.name] ?? sv.name
        let ic = icons[sv.name] ?? ("gearshape.fill", .gray)
        var chips = sv.ports.components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { "Puerto " + $0 }
        if sv.name == "ftp" {
            if !sv.user.isEmpty { chips.append("usuario \(sv.user)") }
            if sv.auto { chips.append("arranca con la versión") }
        }
        return HStack(alignment: .center, spacing: 14) {
            ColorIcon(symbol: ic.0, color: ic.1, size: 44)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(title).font(.headline)
                    if sv.running {
                        Badge(text: "En marcha", symbol: nil, color: GREEN)
                    } else {
                        Badge(text: "Parado", symbol: nil, color: .gray)
                    }
                    if sv.open {
                        Badge(text: "Abierto a la red", symbol: nil, color: WARN)
                    }
                }
                Text(helps[sv.name] ?? "").font(.callout).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    ForEach(chips, id: \.self) { c in
                        Text(c).font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.primary.opacity(0.08)))
                    }
                }
            }
            Spacer(minLength: 8)
            if sv.running {
                Button(action: { model.service(sv.name, "reiniciar", title) }) {
                    Label { Text("Reiniciar") } icon: { TintIcon("arrow.clockwise") }
                }
                .busyGuard(model.busy)
                Button(action: { model.service(sv.name, "parar", title) }) {
                    Label { Text("Parar") } icon: { TintIcon("stop.fill") }
                }
                .busyGuard(model.busy)
            } else {
                Button(action: { model.service(sv.name, "arrancar", title) }) {
                    Label { Text("Arrancar") } icon: { TintIcon("play.fill") }
                }
                .buttonStyle(OutlineButton(kind: "primary"))
                .busyGuard(model.busy)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.04)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.12), lineWidth: 1))
    }
}

/// Etiqueta de estado en una cápsula de color suave (En marcha, Parado, Solo desde este Mac)
struct Badge: View {
    let text: String
    let symbol: String?
    let color: Color
    var body: some View {
        HStack(spacing: 4) {
            if let sym = symbol { UIIcon(sym, size: 10, weight: .bold) }
            Text(text)
        }
        .font(.caption.weight(.bold))
        .foregroundColor(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .background(Capsule().fill(color.opacity(0.16)))
    }
}

/// Ancho disponible para OneThirdTwoThirds
private struct AvailableWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = Swift.max(value, nextValue()) }
}

/// Dos tarjetas en una fila: la primera ocupa 1/3 y la segunda, 2/3. (Sin Layout ni Grid, que no están
/// en macOS 12: se mide el ancho disponible y a cada una se le da el suyo)
struct OneThirdTwoThirds<First: View, Second: View>: View {
    let first: First
    let second: Second
    @State private var width: CGFloat = 0
    private let spacing: CGFloat = 18
    /// La parte del ancho del primero (de partida, un tercio; el segundo, el resto)
    private let share: CGFloat
    init(share: CGFloat = 1.0 / 3, @ViewBuilder first: () -> First, @ViewBuilder second: () -> Second) {
        self.share = share
        self.first = first()
        self.second = second()
    }
    private var unit: CGFloat { Swift.max(0, width - spacing) / 3 }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { g in
                Color.clear.preference(key: AvailableWidthKey.self, value: g.size.width)
            }
            .frame(height: 0)
            if width > 0 {
                HStack(alignment: .top, spacing: spacing) {
                    first.frame(width: unit * 3 * share, alignment: .topLeading)
                    second.frame(width: unit * 3 * (1 - share), alignment: .topLeading)
                }
            }
        }
        .onPreferenceChange(AvailableWidthKey.self) { width = $0 }
    }
}

struct HostsView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        WidePage {
            HStack(alignment: .top) {
                PageTitle(title: "Dominios y hosts",
                          sub: "Los dominios de los vhosts y los que se llevan a este equipo en /etc/hosts", symbol: "network")
                Spacer(minLength: 12)
                Button(action: { model.chromeExtension() }) { Label { Text("Aviso en Chrome") } icon: { TintIcon("exclamationmark.shield") } }
                    .buttonStyle(OutlineButton())
                    .tip("La extensión de Chrome que avisa, en la propia página (un marco rojo con «COPIA LOCAL»), de que una web de verdad es tu copia local: su dominio, falseado. Se prepara en ~/nexum-extension-chrome y se carga una vez en Chrome")
                // (los dos ficheros se editan desde aquí: una copia que se aplica, con la contraseña)
                Button(action: { model.editVhosts() }) { Label { Text("Virtual hosts") } icon: { TintIcon("doc.text") } }
                    .buttonStyle(OutlineButton())
                    .busyGuard(model.busy)
                    .tip("Editar \(model.data?.vhosts ?? "los virtual hosts")")
                Button(action: { model.editHosts() }) { Label { Text("Hosts del sistema") } icon: { TintIcon("doc.text") } }
                    .buttonStyle(OutlineButton())
                    .busyGuard(model.busy)
                    .tip("Editar \(model.data?.hosts ?? "/etc/hosts")")
            }
            if let hosts = model.hosts {
                // Primero, si el vhost de los proyectos no lleva a este Mac: el navegador no conecta
                ForEach(model.hostsLinkFix, id: \.self) { f in
                    Card("\(f[0]) no lleva a este Mac",
                         "Apache solo escucha en 127.0.0.1 y ::1, y en /etc/hosts \(f[1].isEmpty ? "no está" : "apunta a \(f[1])"). El navegador da «No se puede acceder a este sitio web». Arreglarlo hace que \(f[0]) lleve a 127.0.0.1 y ::1 (una sola vez\(FileManager.default.fileExists(atPath: COPIES_FILES_FLAG) ? "; la copia del /etc/hosts anterior queda en ~/nexum-backups" : "")). Pide la contraseña de administrador.") {
                        Row("\(f[0]) → \(f[1].isEmpty ? "sin línea en /etc/hosts" : f[1])", "Tiene que ir a 127.0.0.1, donde escucha Apache", trailing: {
                            Button("Arreglarlo") { model.fixHostsLink() }
                                .buttonStyle(OutlineButton(kind: "primary"))
                                .busyGuard(model.busy)
                        })
                    }
                }
                // Arriba, en la misma fila: a la izquierda (1/3), en un recuadro como el visor de Proyectos, todos
                // los que llevan a este Mac (también los .local), cada uno con su interruptor; a la derecha (2/3),
                // el proyecto nuevo con dominio falseado
                // (2/5 para que se lean los dominios con sus botones; 3/5 para el formulario)
                OneThirdTwoThirds(share: 0.4, first: {
                    hostsVisor(fakes(hosts))
                }, second: {
                    newDomainCard(hosts)
                })
                // Debajo, a todo el ancho y en dos columnas (de dos en dos, por filas): los demás dominios de los vhosts
                let others = rest(hosts)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text("Dominios de los vhosts").font(.system(size: 13.5, weight: .semibold))
                        UIIcon("info.circle").foregroundColor(.secondary)
                            .tip("Los que llevan a su web real. Encendido, el dominio lleva a este Mac (127.0.0.1 y ::1) y sube al recuadro de arriba. Se pide la contraseña de administrador para cambiar /etc/hosts.")
                    }
                    if others.isEmpty {
                        Card { Row("No hay más dominios", "Los vhosts están en XAMPP-compartido/httpd-vhosts.conf") }
                    } else {
                        HStack(alignment: .top, spacing: 18) {
                            hostColumn(others.enumerated().filter { $0.offset % 2 == 0 }.map { $0.element })
                            hostColumn(others.enumerated().filter { $0.offset % 2 == 1 }.map { $0.element })
                        }
                    }
                }
            } else {
                Loading()
            }
        }
    }

    /// Proyecto nuevo con el dominio de producción falseado: la carpeta se elige entre las de htdocs
    /// (por ejemplo, la de un git clone) o se crea; la base, entre las de la versión activa o se crea
    func newDomainCard(_ hosts: [HostEntry]) -> some View {
        let active = model.data?.active ?? ""
        let folders = projectFolders()
        let dbs = model.data?.dbs[active] ?? []
        let withDomain = Dictionary(hosts.filter { !$0.folder.isEmpty }.map { ($0.folder, $0.name) },
                                    uniquingKeysWith: { a, _ in a })
        let folderChoices = folders + (model.newFolder.isEmpty || folders.contains(model.newFolder) ? [] : [model.newFolder])
        let dbChoices = dbs + (model.newDb.isEmpty || dbs.contains(model.newDb) ? [] : [model.newDb])
        let domain = cleanDomain(model.newDomain)
        let canCreate = matches(DOMAIN_RX, domain) && !model.newFolder.isEmpty
        // (junto al botón, lo que falta para poder crearlo: sin eso no se puede pulsar)
        let why = domain.isEmpty ? "Escribe el dominio de producción"
            : !matches(DOMAIN_RX, domain) ? "«\(domain)» no es un dominio (por ejemplo: mitienda.com)"
            : model.newFolder.isEmpty ? "Elige su carpeta"
            : model.busy ? "Espera a que acabe la tarea en marcha"
            : "https://\(domain.lowercased()) → htdocs/\(model.newFolder)"
        return Card("Nuevo proyecto con dominio falseado",
                    "Para construir en local un proyecto nuevo con su dominio y su BBDD de producción, sin tocar nada en producción. Elige su carpeta de htdocs (por ejemplo, la de un git clone) o crea una, y su BBDD. Se crea su vhost http y https con certificado, lo que falte de la carpeta y la BBDD, y se falsea el dominio. Al terminar se exporta a producción tal cual.") {
            Row("Dominio", "El de producción") {
                TextField("mitienda.com", text: $model.newDomain).frame(width: 230)
            }
            Divider()
            Row("Carpeta", withDomain[model.newFolder].map { "Ya tiene el dominio \($0)" } ?? "En htdocs (git clone) o nueva") {
                SearchPicker(selection: Binding(get: { model.newFolder }, set: { model.pickNewFolder($0) }),
                             items: (model.newFolder.isEmpty ? [("", "Elige una carpeta")] : [] as [(String, String)])
                                 + folderChoices.map { f in (f, folders.contains(f) ? f : "\(f) (nueva)") })
                IconButton(symbol: "plus", help: "Crear una carpeta nueva") { model.askNewDomainName(db: false) }
                    .busyGuard(model.busy)
            }
            Divider()
            Row("BBDD", active.isEmpty ? "No hay ninguna versión activa" : "En XAMPP-\(active)") {
                SearchPicker(selection: $model.newDb,
                             items: [("", "Sin BBDD")] + dbChoices.map { db in (db, dbs.contains(db) ? db : "\(db) (nueva)") })
                .disabled(active.isEmpty)
                IconButton(symbol: "plus", help: "Crear una BBDD nueva") { model.askNewDomainName(db: true) }
                    .disabled(active.isEmpty).busyGuard(model.busy)
            }
            Divider()
            HStack {
                Text(why).font(.system(size: 11.5)).foregroundColor(.secondary).lineLimit(1).truncationMode(.middle)
                Spacer()
                Button("Crear y falsear") { model.createNewDomain() }
                    .buttonStyle(OutlineButton(kind: "primary", big: true))
                    .disabled(!canCreate).busyGuard(model.busy)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
    }

    // Falseados: los que llevan a este Mac en /etc/hosts. También los .local (siempre están, sin su línea
    // se preguntaría a la red), aunque no haya ninguna web real a la que devolverlos
    func fakes(_ hosts: [HostEntry]) -> [HostEntry] {
        return hosts.filter { $0.fake }
    }
    func rest(_ hosts: [HostEntry]) -> [HostEntry] {
        return hosts.filter { !$0.fake }
    }

    /// El recuadro de arriba a la izquierda, como el visor de Proyectos: su cabecera (el punto verde si hay alguno)
    /// y, en una tarjeta, los dominios falseados uno debajo de otro, cada uno con su interruptor
    func hostsVisor(_ fake: [HostEntry]) -> some View {
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                StatusDot(on: !fake.isEmpty, blink: false)
                Text("DOMINIOS Y HOSTS FALSEADOS")
                    .font(.system(size: 11, weight: .semibold)).foregroundColor(.secondary)
                UIIcon("info.circle").foregroundColor(.secondary)
                    .tip("Llevan a este Mac y no a internet. Los .local, siempre, y los dominios que falsees tú (al cargar un proyecto, todos vuelven a la web real). Apagado, el dominio baja a «Dominios de los vhosts» y lleva a su web real.")
                Spacer()
                if !fake.isEmpty {
                    Text("\(fake.count) \(fake.count == 1 ? "lleva" : "llevan") a este Mac")
                        .font(.caption).foregroundColor(.secondary)
                }
            }
            // (un solo recuadro: la lista misma; sin ninguno, la tarjeta con lo que pasa)
            if fake.isEmpty {
                Text("Ningún dominio falseado: los dominios de los vhosts llevan a sus webs reales.")
                    .foregroundColor(.secondary)
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.primary.opacity(0.03)))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.12), lineWidth: 1))
            } else {
                hostColumn(fake)
            }
        }
    }

    /// Una columna del recuadro de arriba: sus dominios en una lista con bordes redondeados (vacía, su hueco)
    @ViewBuilder
    func hostColumn(_ hs: [HostEntry]) -> some View {
        if hs.isEmpty {
            Color.clear.frame(height: 1).frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 0) {
                ForEach(hs, id: \.name) { h in
                    if h.name != hs.first?.name { Divider() }
                    hostRow(h)
                }
            }
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.04)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.12), lineWidth: 1))
            .frame(maxWidth: .infinity)
        }
    }

    func info(_ h: HostEntry) -> String {
        var parts = [h.folder.isEmpty ? "sin carpeta en htdocs" : h.folder]
        if h.ps { parts.append("PrestaShop") } else if h.custom { parts.append("Proyecto nuevo") }
        if !h.https { parts.append("sin https") } else if !h.crt { parts.append("falta el certificado") }
        if !h.media.isEmpty { parts.append("imágenes que faltan de \(h.media)") }
        return parts.joined(separator: "  ·  ")
    }

    func hostRow(_ h: HostEntry) -> some View {
        Row(h.name, info(h), leading: {
            hostIcon(h)
        }, trailing: {
            if h.fake {
                Button("Abrir") {
                    if let url = URL(string: "\(h.https ? "https" : "http")://\(h.name)") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .tip("\(h.https ? "https" : "http")://\(h.name)")
            }
            if h.name.lowercased().hasSuffix(".local") {
                Button(action: { model.mediaProxy(h) }) { TintIcon("photo") }
                    .busyGuard(model.busy)
                    .tip("Imágenes de producción"
                         + (h.media.isEmpty ? "" : ": \(h.media)"))
            }
            Toggle("", isOn: Binding(get: { h.fake }, set: { model.setHostFake(h, $0) }))
                .toggleStyle(SwitchToggleStyle()).labelsHidden().tint(GREEN)
                .busyGuard(model.busy)
                .tip(h.name.lowercased().hasSuffix(".local")
                     ? (h.fake ? "Apagar este .local" : "Encender este .local")
                     : (h.fake ? "Host falseado" : "Falsear Host"))
        })
    }

    /// Logotipo del dominio: PrestaShop, WordPress (por el nombre de su carpeta) o un globo
    func hostIcon(_ h: HostEntry) -> ColorIcon {
        if h.ps { return LogoIcon("prestashop", size: 20) }
        if h.folder.lowercased().contains("wordpress") { return LogoIcon("wordpress", size: 20) }
        return ColorIcon(symbol: "globe", color: .blue, size: 20)
    }
}

struct ToolsView: View {
    @EnvironmentObject var model: AppModel
    // Dirección y puertos del Apache de Docker (se rellenan con los de gui-docker)
    @State private var dkIP = ""
    @State private var dkHTTP = ""
    @State private var dkHTTPS = ""
    /// La explicación del apartado abierto (la de su tarjeta)
    @State private var toolsDesc: String? = nil
    /// Lo que ocupa la caché de descargas (Carpetas): se mide al abrir el apartado y al acabar una tarea, no en
    /// cada redibujado
    @State private var dlCache: (files: Int, size: Int64) = (0, 0)

    /// Apartados de Configuración (como en Linux): su clave, su nombre en la columna de la izquierda y su icono.
    /// Cada pestaña (Ajustes o Sistema, configTabOf) enseña solo los suyos
    /// (general, de Ajustes: la configuración del programa; mantenimiento, de Sistema: sus registros de errores y los
    /// parches nuevos, como en Linux)
    /// (en Ajustes, lo que se configura; en Mantenimiento, configTabOf, lo que solo se mira, se comprueba o se limpia)
    static let sections: [(String, String, String)] = [
        ("general", "General", "slider.horizontal.3"),
        ("apariencia", "Apariencia", "paintpalette"),
        ("carpetas", "Carpetas", "folder"),
        ("seguridad", "Seguridad entre webs", "lock.shield"),
        ("nginx", "Nginx", "logo:nginx"),
        ("docker", "Docker", "logo:docker"),
        ("tunel", "Túnel de Cloudflare", "cloud"),
        ("correo", "Correo de pruebas", "envelope"),
        ("admin", "Administrador de pruebas", "person.crop.circle"),
        ("github", "GitHub", "logo:github"),
        ("tareas", "Registro de tareas", "clock.arrow.circlepath"),
        ("errores", "Registro de errores", "exclamationmark.triangle"),
        ("mantenimiento", "Actualizaciones", "arrow.down.circle"),
        ("limpieza", "Limpieza", "sparkles"),
        ("oficial", "XAMPP oficial", "externaldrive"),
        ("info", "Información", "info.circle")]
    /// El grupo de cada apartado en la columna (su título, encima del primero de ellos), como en Linux
    static let groups: [String: String] = [
        "general": "PROGRAMA", "apariencia": "PROGRAMA", "carpetas": "PROGRAMA",
        "seguridad": "SERVIDOR Y DOMINIOS", "nginx": "SERVIDOR Y DOMINIOS", "docker": "SERVIDOR Y DOMINIOS",
        "tunel": "SERVIDOR Y DOMINIOS", "correo": "PRUEBAS", "admin": "PRUEBAS", "github": "CUENTAS",
        "tareas": "REGISTROS", "errores": "REGISTROS", "mantenimiento": "ACTUALIZACIONES Y LIMPIEZA",
        "limpieza": "ACTUALIZACIONES Y LIMPIEZA", "oficial": "ACTUALIZACIONES Y LIMPIEZA", "info": "INFORMACIÓN"]
    /// La explicación de Actualizaciones (la clave sigue siendo «mantenimiento»)
    static let generalDesc = "Los parches nuevos de todo lo que usa Nexum"
    /// La explicación del Registro de errores
    static let errorsDesc = "Si la web cargada da un error (el «error crítico» de WordPress), el motivo está en el registro de su vhost: ahí van los errores de PHP. Los de Apache (que no arranca, un vhost mal escrito…), en el general. Lo más reciente está al final."
    /// La explicación de General (Ajustes): la configuración del propio programa
    static let appDesc = "Cómo se comporta Nexum Dev Stack: cuánto recuerda la contraseña de administrador, qué hace al cerrar la ventana y si se abre al iniciar sesión."
    /// La explicación del Registro de tareas (su apartado propio en Sistema)
    static let tasksDesc = "Cada tarea que lanza la ventana (instalar, activar, arrancar, copiar una BBDD, limpiar…) guarda aquí su registro entero: la orden de nexum que se ha ejecutado, todo lo que ha dicho, lo mismo que en su ventana, y cómo acabó. Se guardan las \(TASKS_KEEP) últimas en ~/.nexum/tareas, solo para ti; las contraseñas y los tokens no se escriben."

    var body: some View {
        // Los apartados, en una columna pegada al menú lateral; a la derecha, lo que se puede cambiar del elegido.
        // (Ajustes y Mantenimiento comparten esta página: cada una, con sus apartados, por grupos)
        let tab = model.tab == "sistema" ? "sistema" : "ajustes"
        let mine = ToolsView.sections.filter { configTabOf($0.0) == tab }
        return HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(mine.enumerated()), id: \.element.0) { item in
                        let g = ToolsView.groups[item.element.0] ?? ""
                        if !g.isEmpty && (item.offset == 0 || ToolsView.groups[mine[item.offset - 1].0] != g) {
                            Text(g)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(.secondary)
                                .padding(.leading, 12)
                                .padding(.top, item.offset == 0 ? 14 : 16)
                                .padding(.bottom, 3)
                        }
                        SubNavRow(key: item.element.0, text: item.element.1, icon: item.element.2)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 10)
            }
            .frame(width: 220)
            .background(Color.primary.opacity(0.018))
            .overlay(Rectangle().fill(Color.primary.opacity(0.08)).frame(width: 1), alignment: .trailing)
            WidePage {
                // (el título, el del apartado abierto: su icono, su nombre y su explicación)
                let sec = ToolsView.sections.first(where: { $0.0 == model.toolsSection })
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    PageTitle(title: sec?.1 ?? (tab == "sistema" ? "Mantenimiento" : "Ajustes"), sub: toolsDesc ?? "",
                              symbol: (sec?.2 ?? "gearshape").hasPrefix("logo:") ? nil : (sec?.2 ?? "gearshape"),
                              logo: (sec?.2 ?? "").hasPrefix("logo:") ? String((sec?.2 ?? "").dropFirst(5)) : nil)
                    // (el correo se enciende con el interruptor de su título)
                    if model.toolsSection == "correo", let m = model.data?.mail { mailSwitch(m) }
                    Spacer(minLength: 0)
                }
                if let d = model.data {
                    VStack(alignment: .leading, spacing: 12) {
                        section(model.toolsSection, d)
                    }
                    .environment(\.toolsSection, sec?.1)
                    .onPreferenceChange(ToolsDescKey.self) { toolsDesc = $0 }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                } else {
                    Loading()
                }
            }
        }
    }

    /// Lo que se puede cambiar de un apartado
    @ViewBuilder
    func section(_ key: String, _ d: AppData) -> some View {
        switch key {
        case "seguridad":
            TileCard("Seguridad entre webs", "Impide que otra web abierta en tu navegador use tus proyectos locales sin que lo sepas.",
                     wide: true) {
                Tile("Barrera entre webs", d.barrier ? "Encendida: tus proyectos solo aceptan lo que llega desde ellos mismos"
                     : "Apagada: enciéndela cuando acabes de probar los pagos") {
                    Toggle("", isOn: Binding(get: { d.barrier }, set: { model.setBarrier($0) }))
                        .toggleStyle(SwitchToggleStyle()).labelsHidden()
                        .disabled(d.installs.isEmpty).busyGuard(model.busy)
                }
                // Webs permitidas: las de confianza (el ERP de la empresa), que la barrera deja pasar
                Tile("Webs permitidas", d.barrierAllowed.isEmpty
                     ? "Ninguna. Añade las de confianza (el ERP de tu empresa) para que puedan mandarte a tus proyectos con un formulario, abrirlos en un iframe o hacerles peticiones (fetch)"
                     : "La barrera deja pasar lo que mandan a tus proyectos (*.dominio vale también para sus subdominios)") {
                    Button("Añadir…") { model.addBarrierAllowed() }
                        .disabled(d.installs.isEmpty).busyGuard(model.busy)
                }
                ForEach(d.barrierAllowed, id: \.self) { dom in
                    Tile(dom, dom.hasPrefix("*.") ? "\(dom.dropFirst(2)) y todos sus subdominios" : "Solo este dominio",
                         leading: { UIIcon("checkmark.shield", size: 15).foregroundColor(.green).frame(width: 22) },
                         trailing: {
                             Button("Quitar") { model.removeBarrierAllowed(dom) }.busyGuard(model.busy)
                         })
                }
            }
            // Qué es, explicado: el problema, lo que hace, cuándo apagarla y dónde vale
            TileCard("Qué es", wide: true) {
                ForEach(CROSS_SITE_HELP, id: \.1) { h in
                    Tile(h.1, h.2, leading: { UIIcon(h.0, size: 15).foregroundColor(.secondary).frame(width: 22) },
                         trailing: { EmptyView() })
                }
            }
            .padding(.top, 10)
        case "general":
            appSection()
        case "correo":
            mailCard(d)
        case "admin":
            AdminTestCard()
        case "docker":
            dockerCard()
        case "nginx":
            NginxCard()
        case "tunel":
            tunnelCard()
        case "apariencia":
            AppearanceCard()
        case "github":
            GitHubCard()
        case "limpieza":
            CleanCard()
        case "carpetas":
            TileCard("Carpetas") {
                // Copias de seguridad: abrirlas y borrarlas (nexum copias vaciar)
                let bk = model.backups ?? [0, 0]
                Tile("Copias de seguridad", "~/nexum-backups: las copias que pides al borrar, sustituir o actualizar, y las del XAMPP oficial · "
                     + (bk[1] > 0 ? "\(fmtSize(bk[0])), \(bk[1]) \(bk[1] == 1 ? "fichero" : "ficheros")" : "vacía")) {
                    Button("Abrir") {
                        try? FileManager.default.createDirectory(atPath: COPIES_DIR, withIntermediateDirectories: true,
                                                                 attributes: [.posixPermissions: 0o700])
                        openFolder(COPIES_DIR)
                    }
                    Button("Borrar…") { model.clearCopies(Int(bk[1]), bk[0]) }.disabled(bk[1] == 0).busyGuard(model.busy)
                }
                .onAppear { model.refreshBackups() }
                // Copias de los ficheros que cambia el programa por su cuenta (nexum copias-ficheros si|no)
                Tile("Copias de los ficheros que cambia el programa",
                     "El fichero de hosts, los vhosts y la configuración de los proyectos, antes de cambiarlos") {
                    Toggle("", isOn: Binding(get: { model.copiesFiles }, set: { model.setCopiesFiles($0) }))
                        .toggleStyle(SwitchToggleStyle()).labelsHidden()
                        .busyGuard(model.busy)
                }
                VSCodeWsTile()
                Tile("Registros de instalaciones", "~/.nexum: logs de las instalaciones y de la ventana") {
                    Button("Abrir") { openFolder(LOG_DIR) }
                }
                // Caché de descargas de las pilas propias: lo que ocupa y vaciarla
                let cache = dlCache
                Tile("Caché de descargas", "\(DL_CACHE_DIR): lo ya descargado de PHP, Apache, MariaDB… · "
                     + (cache.files > 0 ? "\(fmtSize(cache.size)), \(cache.files) \(cache.files == 1 ? "fichero" : "ficheros")" : "vacía")) {
                    Button("Vaciar…") { model.clearDownloads(cache.size) }.disabled(cache.files == 0).busyGuard(model.busy)
                }
                .onAppear { dlCache = downloadsCacheSize() }
                .onChange(of: model.busy) { _ in dlCache = downloadsCacheSize() }
            }
        case "oficial":
            officialCard(d)
        case "errores":
            errorsSection(d)
        case "tareas":
            // (antes, un bloque de General; ahora, su apartado en Mantenimiento)
            TaskLogsCard()
                .preference(key: ToolsDescKey.self, value: ToolsView.tasksDesc)
        case "info":
            TileCard("Información") {
                Tile("Comandos de nexum", "Todos los comandos para la terminal y qué hace cada uno") {
                    Button("Ver") { model.showCommands() }
                }
                Tile("Novedades", "Qué ha cambiado en cada versión") {
                    Button("Ver") { model.showChanges() }
                }
                Tile("Acerca de", "\(d.name) \(d.version)") {
                    Button("Ver") { model.showAbout() }
                }
            }
        default:
            generalSection(d)
        }
    }

    /// Ajustes → General: la configuración del propio programa (la contraseña de administrador, al cerrar la ventana y
    /// al iniciar sesión), como en Linux
    func appSection() -> some View {
        TileCard(wide: true) {
            SudoKeepTile()
            Tile("Dejar en la barra de menús al cerrar",
                 "Icono junto al reloj: al cerrar la ventana, la aplicación sigue en él. Desde ahí se abre otra vez, se arranca o para la versión, se abre web.local o se sale.") {
                Toggle("", isOn: Binding(get: { model.trayOn }, set: { model.setTray($0) }))
                    .toggleStyle(SwitchToggleStyle()).labelsHidden()
            }
            Tile("Abrir al iniciar sesión",
                 "Nexum Dev Stack se abre al entrar en tu sesión; con el icono en la barra de menús, se queda en él sin abrir la ventana.") {
                Toggle("", isOn: Binding(get: { model.loginOn }, set: { model.setLoginItem($0) }))
                    .toggleStyle(SwitchToggleStyle()).labelsHidden()
            }
        }
        // (debajo del título grande de Configuración)
        .preference(key: ToolsDescKey.self, value: ToolsView.appDesc)
    }

    /// Mantenimiento → Registro de errores: el de la web cargada y el de Apache
    func errorsSection(_ d: AppData) -> some View {
        TileCard {
            if let path = projectErrorLog(d) {
                errorLogRow(d, path: path, title: "error_log de \(model.projects?.link ?? "")"
                            + ((model.projects?.current ?? "").isEmpty ? "" : "  (\(((model.projects?.current ?? "") as NSString).lastPathComponent))"))
            }
            errorLogRow(d, path: ERROR_LOG, title: d.active.isEmpty ? "error_log de Apache" : "error_log de Apache (XAMPP-\(d.active))")
        }
        .preference(key: ToolsDescKey.self, value: ToolsView.errorsDesc)
    }

    /// Mantenimiento → Actualizaciones (clave «mantenimiento»): los parches nuevos, en su bloque con su título y su
    /// explicación a la vista
    func generalSection(_ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: 30) {
            generalBlock("Parches nuevos", "Los parches de seguridad de todo lo que usa Nexum: cada versión de PHP (PHP, Apache, MariaDB, ProFTPD, Perl y phpMyAdmin, frente a lo último de su rama), Docker Desktop (frente a la que ofrece su actualizador) y las imágenes de Docker (las MariaDB comunes, phpMyAdmin y PHP, frente a Docker Hub), los Node que ha descargado Nexum (frente a lo último de su rama), Mailpit, cloudflared y Nginx. Se busca al abrir la ventana el primer arranque del día y cada pocos arranques. Las versiones XAMPP-X.Y se rehacen (la de ahora sigue funcionando mientras se compila); las XAMPP-X.Y.Z llevan su parche en el nombre: la nueva se instala a su lado. Los contenedores de Docker se rehacen en unos segundos, con sus BBDD. Docker Desktop se instala a mano: antes, «Actualizar todo» copia todas las BBDD de Docker en ~/nexum-backups y abre su descarga.") {
                componentsCard()
            }
        }
        // (debajo del título grande de Configuración)
        .preference(key: ToolsDescKey.self, value: ToolsView.generalDesc)
    }

    /// Un bloque de General: su título, su explicación y lo suyo debajo
    func generalBlock<C: View>(_ title: String, _ sub: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline)
            Text(sub).font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            content().padding(.top, 6)
        }
    }

    /// Docker: la dirección y los puertos del Apache de Docker, dar de alta la dirección en este Mac y que el
    /// navegador acepte el certificado de *.docker.local
    func dockerCard() -> some View {
        let w = model.docker?.web ?? DockerWeb()
        return VStack(alignment: .leading, spacing: 12) {
          TileCard("Docker", "Los proyectos de Docker van con su propio Apache, en otra dirección de este Mac (nunca abierta a la red): funcionan sin XAMPP-X y a la vez que él, con las mismas reglas de seguridad. Con los puertos 80 y 443, las direcciones van sin puerto. macOS solo tiene 127.0.0.1: la otra se da de alta una vez («Permitir», pide la contraseña).", wide: true, tiles: true) {
            Tile("Dirección y puertos", "De este Mac (127.x.x.x; 127.0.0.1 con 80 y 443 es la de XAMPP-X). HTTP lleva siempre a https; si HTTPS no es el 443, las direcciones lo llevan. "
                 + (w.ok ? "\(w.ip) ya está en este Mac." : "\(w.ip) aún no está: se da de alta una vez y queda puesta en cada arranque.")) {
                // (los campos en una línea y, debajo, a la derecha, Guardar y, si hace falta, Permitir)
                VStack(alignment: .trailing, spacing: 10) {
                    HStack(spacing: 8) {
                        field("Dirección", $dkIP, 120)
                        field("HTTP", $dkHTTP, 60)
                        field("HTTPS", $dkHTTPS, 60)
                    }
                    HStack(spacing: 8) {
                        if !w.ok {
                            Button("Permitir") { model.dockerWebCommand("permitir") }.busyGuard(model.busy)
                        }
                        Button("Guardar") { model.dockerWebPorts(dkIP, dkHTTP, dkHTTPS) }
                            .buttonStyle(OutlineButton(kind: "primary"))
                            .busyGuard(model.busy)
                    }
                }
            }
          }
          TileCard(tiles: true) {
            Tile("DNS de *.docker.test", w.dns ? "Puesto: los dominios de Docker (<proyecto>-php83.docker.test) no van en /etc/hosts ni piden la contraseña"
                : "Los dominios de Docker pasan a .docker.test y dejan de ir en /etc/hosts: sin contraseña al añadir proyectos o versiones. web.local, los proyectos de siempre y las tiendas falseadas, igual") {
                Button(w.dns ? "Quitar" : "Activar") { model.dockerDNS(!w.dns) }.busyGuard(model.busy)
            }
            Tile("Certificado de *.docker.local y *.docker.test", "Safari y Chrome lo aceptan sin aviso: solo vale para esos dominios (no es de una CA)") {
                Button("Confiar") { model.dockerWebCommand("confiar") }.busyGuard(model.busy)
            }
          }
          IdleStopCard()
          WpCliCard()
          PgCard()
          DockerNginxCard()
        }
        .onAppear {
            if model.docker == nil { model.reloadDocker() }
            fillDocker()
        }
        .onChange(of: model.docker?.web) { _ in fillDocker() }
    }

    /// Campo con su nombre encima (la dirección y los puertos de Docker), tan alto como los botones
    func field(_ title: String, _ text: Binding<String>, _ width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundColor(.secondary)
            TextField("", text: text).textFieldStyle(PlainTextFieldStyle())
                .padding(.horizontal, 8)
                .frame(width: width, height: 28)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color(NSColor.textBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
        }
    }

    func fillDocker() {
        guard let w = model.docker?.web else { return }
        if dkIP.isEmpty { dkIP = w.ip }
        if dkHTTP.isEmpty { dkHTTP = w.http }
        if dkHTTPS.isEmpty { dkHTTPS = w.https }
    }

    /// Túnel de Cloudflare: cloudflared, el túnel abierto (con Cerrar) y su registro. La contraseña, las horas
    /// y el admin de cada túnel se eligen al abrirlo («Compartir»)
    func tunnelCard() -> some View {
        let info = model.tunnelInfo
        let log = TUNNEL_DIR + "/registro"
        return VStack(alignment: .leading, spacing: 12) {
          TileCard("Túnel de Cloudflare", "Para enseñar una web de este Mac a un cliente o a un compañero: una dirección https://….trycloudflare.com (sin cuenta de Cloudflare; cambia cada vez) con contraseña, que se cierra sola. Sin abrir puertos del router. La web no se toca: su dominio local se cambia por el del túnel al pasar. Se abre con «Compartir» en el visor del proyecto, y ahí se elige su contraseña, cuánto dura y si se bloquea el admin.") {
            Tile("cloudflared", info == nil ? "…" : (info?[1] == "1" ? "Versión \(info?[2] ?? ""), en ~/.nexum/tunel"
                                                     : "Aún no está: se descarga de GitHub la primera vez que compartes (unos 20 MB)"),
                leading: { BrandLogo(name: "cloudflare", size: 20) }) {
                if let f = info, f[1] != "1" || f[2] != f[3] {
                    Button(f[1] != "1" ? "Instalar" : "Actualizar a la \(f[3])") {
                        model.runTask("Instalando cloudflared", ["tunel-instalar"], progress: true, doneText: "cloudflared instalado", autoClose: true) { _, _, _ in
                            model.reloadTunnelInfo()
                        }
                    }
                    .busyGuard(model.busy)
                }
            }
            if FileManager.default.fileExists(atPath: log) {
                Tile("Registro del túnel", "Quién entra, las contraseñas equivocadas y lo que se bloquea (el último túnel)") {
                    Button("Ver") { model.showLogTail(log) }
                }
            }
          }
          if let t = model.tunnel {
            TileCard(wide: true) {
                Tile("Túnel abierto", "\(t.url) → \(t.target), hasta las \(clockTime(t.expires))") {
                    Button("Ver") { model.shareDialog() }
                    Button("Cerrar") { model.tunnelClose() }.buttonStyle(OutlineButton(kind: "stop"))
                }
            }
          }
        }
        .onAppear { model.reloadTunnelInfo() }
    }

    /// Parches nuevos (en General, con su título y su explicación): lo que tiene un parche publicado y «Actualizar todo»
    func componentsCard() -> some View {
        let c = model.components
        var text = "Buscando parches nuevos…"
        if let c = c {
            text = c.items.isEmpty ? (c.errors.isEmpty ? "Todo al día: no hay parches nuevos."
                                      : "No se ha podido consultar: " + c.errors.joined(separator: ", "))
                : c.items.map { "• " + $0 }.joined(separator: "\n")
            if !c.notes.isEmpty { text += "\n" + c.notes.map { "• " + $0 }.joined(separator: "\n") }
            if !c.items.isEmpty && !c.errors.isEmpty { text += "\n(No se ha podido consultar: " + c.errors.joined(separator: ", ") + ")" }
        }
        return TileCard(wide: true) {
            Tile("Componentes", text) {
                Button("Buscar de nuevo") { model.components = nil; model.reloadComponents() }.disabled(c == nil).busyGuard(model.busy)
                if let c = c, !c.items.isEmpty {
                    Button("Actualizar todo (\(c.items.count))") { model.updateComponents(c) }
                        .buttonStyle(OutlineButton(kind: "primary"))
                        .busyGuard(model.busy)
                }
            }
        }
        .onAppear { if model.components == nil { model.reloadComponents() } }
    }

    /// El interruptor del correo de pruebas (al lado del título del apartado)
    func mailSwitch(_ m: MailState) -> some View {
        HStack(spacing: 8) {
            Toggle("", isOn: Binding(get: { m.on }, set: { model.setMail($0) }))
                .toggleStyle(SwitchToggleStyle()).labelsHidden()
                .busyGuard(model.busy)
                .tip(m.on ? "Encendido: el correo de las webs va a Mailpit" : "Apagado: lo que manden las webs puede llegar de verdad a los clientes")
            if !m.on {
                Text("Apagado: lo que manden las webs puede llegar de verdad a los clientes")
                    .font(.caption).foregroundColor(.orange)
            }
        }
    }

    /// Correo de pruebas (Mailpit): encenderlo, los plugins de correo de WordPress y la bandeja
    @ViewBuilder
    func mailCard(_ d: AppData) -> some View {
        if let m = d.mail {
            TileCard("Correo de pruebas (Mailpit)", "Lo que mandan las webs de este Mac (formularios, pedidos, contraseñas) no llega a nadie: va a Mailpit, que lo enseña en su bandeja. PHP (mail()) en todas las versiones, PrestaShop por SMTP y WordPress según su opción. Lo que se cambia en las BBDD no va en las copias que descargas (exportar-bd, copiar-bd, Docker). Mailpit arranca y para con la versión activa y solo se ve desde este Mac.", tiles: true,
                     lead: AnyView(BrandLogo(name: "mailpit", size: 20)),
                     tail: AnyView(mailSwitch(m))) {
                Tile("WordPress con plugins de SMTP o Brevo", mailWpText(m.wp)) {
                    SearchPicker(selection: Binding(get: { m.wp }, set: { model.setMailWp($0) }),
                                 items: [("mailpit", "Llevarlos a Mailpit"), ("desactivar", "Desactivarlos en la copia local"),
                                         ("nada", "No tocarlos")], width: 250)
                    .disabled(!m.on).busyGuard(model.busy)
                    .tip("Qué hacer con sus plugins de correo")
                }
                if m.installed {
                    Tile("Bandeja de entrada", mailInboxText(m)) {
                        if !m.version.isEmpty && !m.offer.isEmpty && verParts(m.version).lexicographicallyPrecedes(verParts(m.offer)) {
                            Button("Actualizar a \(m.offer)") { model.installMail() }
                                .buttonStyle(OutlineButton(kind: "primary"))
                                .busyGuard(model.busy)
                        }
                        Button("Vaciar") { model.clearMail() }.disabled(!m.running).busyGuard(model.busy)
                        // (la bandeja, en su página: la del botón Correo del menú lateral)
                        Button("Abrir") { model.openMail() }.disabled(!m.on)
                    }
                } else {
                    Tile("Mailpit no está instalado",
                        "Sin él, el correo de las webs no sale ni se ve. Se descarga de GitHub (Mailpit \(m.offer)) y se comprueba antes de instalarlo") {
                        Button("Instalar Mailpit") { model.installMail() }
                            .buttonStyle(OutlineButton(kind: "primary"))
                            .busyGuard(model.busy)
                    }
                }
            }
        }
    }

    func mailInboxText(_ m: MailState) -> String {
        let v = m.version.isEmpty ? "?" : m.version
        let state = m.running ? "en marcha: " + m.url : "parado: arranca con la versión activa"
        return "Mailpit " + v + " · " + state
    }

    /// Lo que pasa con los plugins de correo de WordPress en cada modo
    func mailWpText(_ mode: String) -> String {
        switch mode {
        case "desactivar": return "Se desactivan en la copia local: WordPress manda con mail(), a Mailpit"
        case "nada": return "⚠ No se tocan: lo que manden puede llegar de verdad a los clientes"
        default: return "Siguen funcionando, con su correo a Mailpit (los que usan una API, como Brevo, se desactivan en la copia local)"
        }
    }

    /// Registro de errores del vhost de los proyectos (web.local), sacado de su ErrorLog: con
    /// PHP-FPM, los errores de PHP de la web cargada van ahí y no al error_log general de Apache
    func projectErrorLog(_ d: AppData) -> String? {
        return projectErrorLogPath(link: model.projects?.link ?? "", vhosts: d.vhosts)
    }

    /// Fila de un registro de errores: dónde está, cuánto ocupa y cuándo se cambió
    func errorLogRow(_ d: AppData, path: String, title: String) -> some View {
        let attrs = try? FileManager.default.attributesOfItem(atPath: path)
        let size = (attrs?[.size] as? NSNumber)?.int64Value ?? -1
        let date = attrs?[.modificationDate] as? Date ?? Date()
        let fmt = DateFormatter()
        fmt.dateFormat = "dd/MM/yyyy HH:mm"
        let sizeText = ByteCountFormatter.string(fromByteCount: max(size, 0), countStyle: .file)
        let sub = size < 0 ? "\(path): no existe todavía (se crea con el primer error)"
            : "\(path)  ·  \(sizeText)  ·  modificado el \(fmt.string(from: date))"
        return Tile(title, sub) {
            Button("Ver el final") { model.showLogTail(path) }.disabled(size <= 0)
            Button("Abrir") { model.openInEditor(path) }
                .disabled(size < 0 || size > LOG_OPEN_MAX)
                .tip(size > LOG_OPEN_MAX ? "Ocupa \(sizeText): usa «Ver el final»" : path)
        }
    }

    func openFolder(_ path: String) {
        try? FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
        showFolder(path)
    }

    /// XAMPP oficial: apartarlo, volver a él y cargar las copias de sus bases
    func officialCard(_ d: AppData) -> some View {
        TileCard("XAMPP oficial",
             "Si este Mac tenía un XAMPP oficial en /Applications/XAMPP: al apartarlo se copian sus BBDD, sus proyectos y sus vhosts, sin borrar nada.", wide: true) {
            if d.official {
                Tile("Hay un XAMPP oficial en /Applications/XAMPP", "Hay que apartarlo para activar las versiones del gestor") {
                    Button("Apartar…") { model.setAside() }.busyGuard(model.busy)
                }
            } else if d.asides.isEmpty && d.copies.isEmpty {
                Tile("No hay ningún XAMPP oficial apartado")
            }
            ForEach(d.copies.keys.sorted(), id: \.self) { folder in
                Tile("BBDD de \((folder as NSString).lastPathComponent)",
                    "\(plural(d.copies[folder] ?? 0, "copia", "copias")) en ~/nexum-backups. Las que ya existan en la versión activa no se tocan.") {
                    Button("Carpeta") { showFolder(folder) }
                    Button(d.active.isEmpty ? "Cargar" : "Cargar en XAMPP-\(d.active)") { model.importBackups(folder) }
                        .disabled(d.active.isEmpty || !d.running).busyGuard(model.busy)
                        .tip(d.active.isEmpty || !d.running ? "Activa y arranca antes una versión" : "Carga estas BBDD en la versión activa")
                }
            }
            ForEach(d.asides, id: \.self) { a in
                Tile((a as NSString).lastPathComponent, "Si algo no va: se desactiva la versión del gestor y vuelve a /Applications/XAMPP") {
                    Button("Volver al XAMPP oficial…") { model.restoreOfficial(a) }.disabled(d.official).busyGuard(model.busy)
                }
            }
        }
    }
}

/// Sistema, Registro de tareas (como en Linux): las tareas que ha lanzado la ventana (las
/// TASKS_KEEP últimas de TASKS_DIR), cada una con su fecha y cómo acabó; con «Ver», entera
/// Configuración, Administrador de pruebas (nexum admin-pruebas): la cuenta con la que el botón Panel entra en
/// WordPress y PrestaShop. Su correo (que es también el usuario) y su contraseña, con un ojo para verla, se leen
/// del ajuste (testAdminConf) y se guardan con la orden, con la contraseña por la entrada: así no sale en la línea
/// de órdenes, ni en ps ni en el registro de tareas
struct AdminTestCard: View {
    @EnvironmentObject var model: AppModel
    @State private var mail = ""
    @State private var password = ""
    @State private var show = false
    @State private var own = false
    @State private var saved = ("", "")
    @State private var error = ""

    /// Lo que no vale de lo escrito (vacío si vale)
    var problem: String {
        let m = mail.trimmingCharacters(in: .whitespaces)
        if m.isEmpty && password.isEmpty { return "Escribe el correo y la contraseña" }
        if !testAdminMailOK(m) {
            return "El correo no vale: solo letras sin tildes, números y . _ % + - con forma de correo (ana@local.test), hasta 60 caracteres"
        }
        if m.lowercased() == "local@local.test" {
            return "local@local.test es el de siempre: para volver a él, «Volver a local@local.test»"
        }
        if !testAdminPassOK(password) { return "La contraseña no vale: de 4 a 64 letras sin tildes, números o " + TEST_ADMIN_PASS_CHARS }
        return ""
    }

    var body: some View {
        let m = mail.trimmingCharacters(in: .whitespaces)
        let typed = !m.isEmpty && !password.isEmpty
        let shown = !error.isEmpty ? error : (typed ? problem : "")
        return VStack(alignment: .leading, spacing: 12) {
            TileCard("Administrador de pruebas", "La cuenta con la que el botón «Panel» entra en el panel de WordPress y en el de PrestaShop de tus proyectos. Nexum la crea, con rol de administrador, al cargar una BBDD, y nunca va en las copias que descargas ni en las que exportas.") {
                Tile("Ahora", own ? "\(saved.0) (el tuyo)" : "local@local.test con la contraseña local (el de siempre: no has puesto otro)")
                Tile("Correo (usuario)", "Mejor uno que no sea de verdad, como ana@local.test") {
                    TextField("ana@local.test", text: $mail).textFieldStyle(RoundedBorderTextFieldStyle()).frame(width: 220)
                        .disableAutocorrection(true)
                        .onChange(of: mail) { _ in error = "" }
                }
                Tile("Contraseña", "De 4 a 64 letras sin tildes, números o " + TEST_ADMIN_PASS_CHARS) {
                    Group {
                        if show {
                            TextField("Contraseña", text: $password)
                        } else {
                            SecureField("Contraseña", text: $password)
                        }
                    }
                    .textFieldStyle(RoundedBorderTextFieldStyle()).frame(width: 190)
                    .disableAutocorrection(true)
                    .onChange(of: password) { _ in error = "" }
                    Button(action: { show.toggle() }) {
                        UIIcon(show ? "eye.slash" : "eye")
                    }
                    .buttonStyle(BorderlessButtonStyle())
                    .tip(show ? "Ocultar la contraseña" : "Mostrar la contraseña")
                }
                Tile("Guardar los cambios", "Sin espacios, comillas, \\, $ ni `. Las BBDD ya cargadas no cambian: se pone al cargar una BBDD o al pulsar «Panel» en el proyecto") {
                    Button("Volver a local@local.test") { reset() }
                        .disabled(!own).busyGuard(model.busy)
                        .tip("Vuelve a local@local.test con la contraseña local (los correos de antes tampoco van en las copias)")
                    Button("Guardar") { save() }
                        .buttonStyle(OutlineButton(kind: "primary"))
                        .disabled(!problem.isEmpty || (m, password) == (own ? saved : ("", ""))).busyGuard(model.busy)
                }
            }
            if !shown.isEmpty {
                Text(shown).font(.caption).foregroundColor(.orange).fixedSize(horizontal: false, vertical: true)
            }
            TileCard("Cómo funciona", wide: true) {
                Tile("Una cuenta de verdad no se toca", "Si una BBDD ya tiene un usuario de verdad con ese correo (sin la marca de Nexum), no se cambia ni su contraseña ni su rol: ahí no se crea el de pruebas y se avisa. Elige otro correo.",
                     leading: { UIIcon("lock.shield", size: 15).foregroundColor(.secondary).frame(width: 22) },
                     trailing: { EmptyView() })
                Tile("Fuera de las copias", "Al descargar una BBDD o exportar un proyecto se quita el de ahora, local@local.test y los que hayas puesto antes, solo si llevan la marca de Nexum.",
                     leading: { UIIcon("tray.and.arrow.down", size: 15).foregroundColor(.secondary).frame(width: 22) },
                     trailing: { EmptyView() })
            }
            .padding(.top, 10)
        }
        .onAppear { fill() }
    }

    func fill() {
        let c = testAdminConf()
        own = c.own
        saved = c.own ? (c.mail, c.password) : ("", "")
        mail = saved.0
        password = saved.1
    }

    func done(_ rc: Int32, _ out: String) {
        let lines = out.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty && !$0.hasPrefix("  [") }
        if rc != 0 {
            error = lines.last ?? "No se ha podido guardar"
            return
        }
        model.toast(lines.first ?? "Guardado")
        fill()
    }

    func save() {
        guard problem.isEmpty else { return }
        if SIMULATE {
            model.toast("Simulación: no se guarda nada (el administrador de pruebas sigue igual)")
            return
        }
        runQuick(["admin-pruebas", mail.trimmingCharacters(in: .whitespaces), "-"], input: password + "\n") { rc, out in done(rc, out) }
    }

    func reset() {
        if SIMULATE {
            model.toast("Simulación: no se guarda nada (el administrador de pruebas sigue igual)")
            return
        }
        runQuick(["admin-pruebas", "--quitar"]) { rc, out in done(rc, out) }
    }
}

/// El alto de cada fila del registro de tareas (por su posición), tal como queda en la ventana
private struct TaskRowHeightsKey: PreferenceKey {
    static var defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue()) { $1 }
    }
}

/// Sistema, Registro de tareas, que tiene su apartado: se ven tantas filas; las demás, desplazando la lista (como
/// TASKS_VISIBLE de Linux)
let TASKS_VISIBLE = 10

struct TaskLogsCard: View {
    @EnvironmentObject var model: AppModel
    @State private var logs: [TaskLogEntry] = []
    /// El alto de las TASKS_VISIBLE primeras filas, medido (hasta medirlas, el de esas filas de las de siempre)
    @State private var listHeight: CGFloat = CGFloat(TASKS_VISIBLE) * 58

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // (todas, pero se ven TASKS_VISIBLE: con más, la lista se desplaza dentro de su recuadro, con el alto justo
            // de las primeras tal como quedan, y nunca menos de 3 filas)
            if logs.count > TASKS_VISIBLE {
                TileCard(wide: true) {
                    ScrollView { VStack(spacing: 0) { rows() } }
                        .frame(height: max(listHeight, 3 * 54))
                        .onPreferenceChange(TaskRowHeightsKey.self) { h in
                            let first = (0..<TASKS_VISIBLE).compactMap { h[$0] }
                            if first.count == TASKS_VISIBLE { listHeight = first.reduce(0, +) }
                        }
                }
            } else {
                TileCard(wide: true) { rows() }
            }
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button("Vaciar el registro…") { empty() }
                    .buttonStyle(OutlineButton(kind: "stop"))
                    .disabled(!logs.contains(where: { $0.state != "run" })).busyGuard(model.busy)
                Button("Abrir la carpeta") {
                    _ = taskLogDir()
                    NSWorkspace.shared.open(URL(fileURLWithPath: TASKS_DIR))
                }
                // (1.60.20) las listas enteras de ficheros de Actualizar proyecto, a un clic
                Button("Abrir las listas de ficheros") {
                    try? FileManager.default.createDirectory(atPath: LISTS_DIR, withIntermediateDirectories: true,
                                                             attributes: [.posixPermissions: 0o700])
                    NSWorkspace.shared.open(URL(fileURLWithPath: LISTS_DIR))
                }
                .help(LISTS_DIR)
            }
        }
        .onAppear { logs = taskLogs() }
        .onChange(of: model.taskLogsChanged) { _ in logs = taskLogs() }
    }

    @ViewBuilder
    func rows() -> some View {
        if logs.isEmpty {
            Tile("Todavía no hay ninguna tarea", "Cada tarea que lances desde la ventana se guarda aquí")
        }
        ForEach(Array(logs.enumerated()), id: \.element.id) { i, e in
            Tile(e.title, e.when + "  ·  " + e.result, leading: { mark(e.state) }) {
                Button("Ver") { showTaskLog(e.path) }
                    .tip(e.command)
            }
            .background(GeometryReader { g in
                Color.clear.preference(key: TaskRowHeightsKey.self, value: i < TASKS_VISIBLE ? [i: g.size.height] : [:])
            })
        }
    }

    /// «Vaciar el registro…»: borra los registros de las tareas que ya han acabado (el de una en marcha se queda),
    /// sin seguir enlaces
    func empty() {
        let done = taskLogs().filter { $0.state != "run" }
        guard !done.isEmpty, confirm("¿Vaciar el registro de tareas?", "Las tareas en marcha se quedan. Lo borrado no se puede recuperar.",
                                     "Vaciar", destructive: true,
                                     steps: ["Se borran los registros de \(plural(done.count, "tarea", "tareas")) de ~/.nexum/tareas."])
        else { return }
        // (en simulación no se borra nada: solo se dice lo que se haría)
        if SIMULATE {
            model.toast("[simulación] se borrarían los registros de \(plural(done.count, "tarea", "tareas"))")
            return
        }
        var n = 0
        for e in done {
            let attrs = try? FileManager.default.attributesOfItem(atPath: e.path)
            if (attrs?[.type] as? FileAttributeType) == .typeSymbolicLink { continue }
            if (try? FileManager.default.removeItem(atPath: e.path)) != nil { n += 1 }
        }
        model.toast("Registro de tareas vaciado: \(plural(n, "tarea borrada", "tareas borradas"))")
        logs = taskLogs()
    }

    /// Cómo acabó: bien (verde), mal (rojo), cancelada o en marcha
    func mark(_ state: String) -> some View {
        let m: (String, Color, String) = state == "ok" ? ("checkmark.circle.fill", GREEN, "Terminada bien")
            : state == "error" ? ("xmark.octagon.fill", RED, "Ha fallado")
            : state == "cancel" ? ("stop.circle", Color.secondary, "Cancelada")
            : ("play.circle", Color.secondary, "En marcha")
        return UIIcon(m.0, size: 16).foregroundColor(m.1).frame(width: 22).tip(m.2)
    }
}

/// Limpieza (nexum gui-limpieza y limpiar <clave>...), como en Linux: cada cosa, con su título, lo que
/// es y qué pasa si se limpia, lo que se hace (en la confirmación) y si va marcada de partida
struct CleanItem {
    let key: String
    let title: String
    let desc: String
    let step: String
    let on: Bool
}

let CLEAN_ITEMS: [CleanItem] = [
    CleanItem(key: "descargas", title: "Caché de descargas",
              desc: "Los paquetes de código de PHP, Apache, MariaDB, phpMyAdmin… que el programa descargó para instalar o actualizar tus versiones de PHP. Están en \(DL_CACHE_DIR). Solo sirven para no descargarlos otra vez si repites una instalación (o si la web de donde salen no responde). Las versiones ya instaladas no los usan: si se limpia, todo sigue igual y la próxima instalación los vuelve a descargar. No toca ningún proyecto.",
              step: "se vacía \(DL_CACHE_DIR): la próxima instalación lo vuelve a descargar", on: true),
    CleanItem(key: "copias", title: "Copias de seguridad",
              desc: "Las copias que guardó el programa cuando se lo pediste («Guardar antes una copia» al borrar, sustituir o actualizar una BBDD o una versión), las de las BBDD del XAMPP oficial al apartarlo y, si lo tienes encendido, las de los ficheros que cambia por su cuenta (hosts, vhosts…). Están en ~/nexum-backups. Sirven para volver atrás si algo salió mal. Tus proyectos y sus BBDD de ahora no las usan y siguen igual, pero lo que había antes ya no se podrá recuperar (las del XAMPP oficial que no hayas cargado siguen en el XAMPP apartado): por eso va sin marcar.",
              step: "se borra todo lo de ~/nexum-backups (la carpeta se queda): ya no se podrá volver atrás con ellas", on: false),
    CleanItem(key: "correo", title: "Correo de pruebas",
              desc: "Los correos que han mandado tus webs locales (formularios, pedidos, contraseñas olvidadas…) y que Mailpit ha recogido para que no lleguen a nadie: los de su bandeja, en Ajustes, Correo de pruebas. Solo sirven para ver qué mandaron las webs. Si se limpia, la bandeja se queda vacía y Mailpit sigue recogiendo los nuevos; las webs no notan nada. Mailpit tiene que estar en marcha (va con la versión activa).",
              step: "se vacía la bandeja de Mailpit", on: false),
    CleanItem(key: "registros", title: "Registros del programa",
              desc: "Lo que el programa ha ido apuntando de sus tareas: las instalaciones y actualizaciones de las versiones (y lo que dejan las que fallan), el registro de tareas de la ventana, las listas de ficheros de Actualizar proyecto, los de los servidores de Node parados y el de la compilación de la ventana. Están en ~/.nexum. Solo sirven para ver qué pasó en una tarea anterior o buscar por qué falló. Sus ajustes no se tocan, ni lo que esté usando una tarea o un servidor en marcha: el programa y tus proyectos siguen igual.",
              step: "se borran los registros de ~/.nexum (no sus ajustes ni lo que esté usando una tarea o un servidor de Node en marcha)", on: true),
    CleanItem(key: "registros-versiones", title: "Registros de las versiones",
              desc: "Lo que apunta cada versión de PHP: Apache (las visitas y los errores, también los de cada web), PHP-FPM, los errores de PHP y MariaDB. Están en xamppfiles/logs de cada /Library/Nexum/XAMPP-<versión> (el de MariaDB, con sus datos). Sirven para buscar por qué falla una web (Sistema, Mantenimiento, Registro de errores). Se vacían, no se borran: Apache, PHP y MariaDB siguen escribiendo en ellos sin pararse. Solo se pierde lo que decían hasta ahora; las webs y sus BBDD no cambian.",
              step: "se vacían los registros de Apache, PHP-FPM, PHP y MariaDB de cada versión (siguen en marcha)", on: true),
    CleanItem(key: "caches-proyectos", title: "Cachés de los proyectos",
              desc: "Las páginas y plantillas que WordPress (wp-content/cache, la de sus plugins de caché) y PrestaShop (var/cache y las de Smarty) guardan ya preparadas para ir más deprisa, en cada proyecto de \(HTDOCS). Son solo una copia que se rehace sola: si se limpia, la primera visita a cada página va algo más lenta mientras se vuelve a crear. Nada más del proyecto se toca: ni sus ficheros, ni sus imágenes, ni su BBDD.",
              step: "se vacían las cachés de los proyectos de \(HTDOCS) (se rehacen solas)", on: true),
    CleanItem(key: "temporales", title: "Temporales",
              desc: "Ficheros y carpetas de trabajo que dejan las tareas del programa cuando se cortan a medias (una descarga, el volcado de una BBDD que se iba a cargar, la lista de imágenes de una tienda…), en /tmp y en ~/.nexum. Ya no sirven para nada. Solo se borra lo que lleva más de un día sin cambiar y no está usando ningún programa (un MariaDB temporal en marcha, por ejemplo, se deja). No afecta a ningún proyecto ni a ninguna versión.",
              step: "se borran los temporales del programa de más de un día que nada usa", on: true),
    CleanItem(key: "sesiones", title: "Sesiones de PHP",
              desc: "Los ficheros con los que PHP recuerda quién ha entrado en una web local: tu sesión en phpMyAdmin y la de las webs o plugins que usan las sesiones de PHP (WordPress y PrestaShop guardan la suya en una cookie: esa no se cierra). Están en xamppfiles/temp de cada versión y en /tmp. Si se limpian, esas sesiones se cierran y hay que volver a entrar; las webs, sus ficheros y sus BBDD no cambian. Va sin marcar para no cerrarte nada sin querer.",
              step: "se borran las sesiones de PHP: hay que volver a entrar en phpMyAdmin y en lo que las use", on: false),
]

/// Limpiar caché (gui-limpiar-proyecto y limpiar-proyecto): cada clave, con su título y lo que se hace
let PROJECT_CLEAN_ITEMS: [(key: String, title: String, step: String)] = [
    ("cache", "Caché", "se vacía su caché"),
    ("registros", "Registros", "se borran sus registros"),
    ("actualizaciones", "Restos de actualizaciones", "se vacían los restos de las actualizaciones"),
]

/// El aviso en rojo de las confirmaciones de la limpieza
let CLEAN_WARNING = "Lo que se limpia no se puede recuperar: no se hacen copias."

/// Lo que ocupa una cosa que se puede limpiar (de gui-limpieza o gui-limpiar-proyecto)
struct CleanSize {
    let bytes: Int64
    let files: Int
}

func cleanSizeText(_ v: CleanSize) -> String {
    return "\(fmtSize(v.bytes)) · \(plural(v.files, "fichero", "ficheros"))"
}

/// Configuración, Limpieza: lo que Nexum va dejando con el uso, cada cosa con lo que ocupa y su casilla; arriba,
/// el total, y debajo «Limpiar lo marcado…». Se mide por detrás (gui-limpieza): hasta entonces, «Midiendo…»
struct CleanCard: View {
    @EnvironmentObject var model: AppModel
    /// Lo que ocupa cada cosa; nil mientras se mide
    @State private var sizes: [String: CleanSize]? = nil
    @State private var failed = ""

    func marked(_ it: CleanItem) -> Bool {
        return model.cleanMarks[it.key] ?? it.on
    }

    var body: some View {
        let s = sizes ?? [:]
        let picked = CLEAN_ITEMS.filter { marked($0) && (s[$0.key]?.files ?? 0) > 0 }.map { $0.key }
        let all = s.values.filter { $0.files > 0 }.reduce(Int64(0)) { $0 + $1.bytes }
        let sel = picked.reduce(Int64(0)) { $0 + (s[$1]?.bytes ?? 0) }
        let summary = sizes == nil ? (failed.isEmpty ? "Midiendo…" : failed)
            : (all > 0 ? "Total: \(fmtSize(all)) · marcado: \(fmtSize(sel))" : "Total: nada que limpiar")
        return VStack(alignment: .leading, spacing: 12) {
            TileCard("Limpieza", "Lo que Nexum va dejando con el uso y se puede borrar para recuperar espacio. Ningún proyecto ni ninguna versión de PHP lo necesita para funcionar: cada cosa dice qué es y qué pasa si se limpia. Lo que se limpia no se puede recuperar: no se hacen copias.") {
                Tile("Lo que se puede limpiar", summary)
                ForEach(CLEAN_ITEMS, id: \.key) { it in
                    let v = s[it.key] ?? CleanSize(bytes: 0, files: 0)
                    Tile(it.title, it.desc) {
                        Text(sizes == nil ? "…" : (v.files > 0 ? cleanSizeText(v) : "Vacío"))
                            .font(.caption).foregroundColor(.secondary)
                            .frame(minWidth: 150, alignment: .trailing)
                        Toggle("", isOn: Binding(get: { marked(it) }, set: { model.cleanMarks[it.key] = $0 }))
                            .toggleStyle(CheckboxToggleStyle()).labelsHidden()
                            .disabled(v.files == 0).busyGuard(model.busy)
                    }
                }
            }
            HStack {
                Spacer(minLength: 0)
                Button("Limpiar lo marcado…") { model.cleanRun(picked, s) { measure() } }
                    .buttonStyle(OutlineButton(kind: "stop"))
                    .disabled(picked.isEmpty).busyGuard(model.busy)
            }
        }
        .onAppear { measure() }
    }

    func measure() {
        runQuick(["gui-limpieza"]) { _, out in
            var got: [String: CleanSize] = [:]
            for f in parseLines(out) where f.count >= 4 && f[0] == "L" {
                if let b = Int64(f[2]), let n = Int(f[3]) {
                    got[f[1]] = CleanSize(bytes: b, files: n)
                }
            }
            if got.isEmpty {
                failed = "No se ha podido medir"
                sizes = nil
            } else {
                failed = ""
                sizes = got
            }
        }
    }
}

/// Carpetas: la de los espacios de trabajo de VS Code (vscodeWorkspace)
struct VSCodeWsTile: View {
    @EnvironmentObject var model: AppModel
    @State private var dir = vscodeWsDir()

    var body: some View {
        Tile("Espacios de trabajo de VS Code", dir.isEmpty
             ? "Sin elegir: los proyectos se abren como carpeta. Elige dónde guardas tus .code-workspace para abrir cada uno con el suyo"
             : "\(dir): cada proyecto se abre con su .code-workspace, que se busca aquí y en sus subcarpetas (si no tiene, se le crea uno aquí)") {
            if !dir.isEmpty && FileManager.default.fileExists(atPath: dir) {
                Button("Abrir") { showFolder(dir) }
            }
            Button(dir.isEmpty ? "Elegir…" : "Cambiar…") { choose() }
            if !dir.isEmpty {
                Button("Quitar") {
                    saveVscodeWsDir("")
                    dir = ""
                    model.toast("Los proyectos vuelven a abrirse en VS Code como carpeta")
                }
            }
        }
    }

    func choose() {
        let panel = NSOpenPanel()
        panel.title = "Carpeta de los espacios de trabajo de VS Code"
        panel.prompt = "Elegir"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        if !dir.isEmpty { panel.directoryURL = URL(fileURLWithPath: dir, isDirectory: true) }
        guard modalFront({ panel.runModal() }) == .OK, let url = panel.url else { return }
        saveVscodeWsDir(url.path)
        dir = url.path
        model.toast("Los proyectos se abren en VS Code con su espacio de trabajo de \(url.path)")
    }
}

/// Programa: cuánto recuerda la ventana la contraseña de administrador (SUDO_KEEP, «clave» de la apariencia) y
/// «Olvidarla» (solo con una recordada). Al cambiar el plazo se olvida la que hubiera: el nuevo empieza con la próxima
struct SudoKeepTile: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var keep = SudoKeep.shared

    var body: some View {
        let items: [(String, String)] = SUDO_KEEP.map { (m: (Int, String)) -> (String, String) in (String(m.0), m.1) }
        let choice = Binding<String>(get: { String(model.look.clave) }, set: { (v: String) in
            guard let n = Int(v), n != model.look.clave else { return }
            model.look.clave = n
            keep.forget()
        })
        return Tile("Contraseña de administrador",
                    "Para no pedirla en cada tarea: solo en la memoria del programa, nunca en un fichero. Con un plazo, se olvida al pasarlo, al bloquear la pantalla o al dormir el Mac; «mientras el programa esté abierto», hasta que salgas de él (también con la ventana escondida)") {
            SearchPicker(selection: choice, items: items, width: 250)
            Button("Olvidarla") {
                keep.forget()
                model.toast("Contraseña olvidada: la próxima tarea la vuelve a pedir")
            }
            .disabled(!keep.kept)
            .tip("Olvidar ahora la contraseña recordada: la próxima tarea la vuelve a pedir")
        }
    }
}

/// La página del botón Correo del menú lateral: solo la bandeja de Mailpit (o por qué no se ve), con Vaciar y, para
/// cambiar algo, sus Ajustes. Con el correo de pruebas encendido, el logotipo de Mailpit en el título
struct MailPage: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        WidePage {
            let m = model.data?.mail
            HStack(alignment: .top) {
                PageTitle(title: "Correo", sub: "Lo que mandan las webs de este Mac: no llega a nadie, se queda aquí",
                          symbol: "envelope", logo: (m?.on ?? false) ? "mailpit" : nil)
                Spacer(minLength: 12)
                Button("Vaciar") { model.clearMail() }
                    .buttonStyle(OutlineButton())
                    .disabled(!(m?.running ?? false)).busyGuard(model.busy)
                Button(action: { model.openTools("correo") }) { Label { Text("Ajustes del correo") } icon: { TintIcon("gearshape") } }
                    .buttonStyle(OutlineButton())
                    .tip("Encenderlo, WordPress y Mailpit")
            }
            if let m = m {
                if m.installed {
                    mailInbox(m)
                } else {
                    Text("Mailpit no está instalado: se instala en Ajustes, Correo de pruebas.")
                        .foregroundColor(.secondary)
                }
            } else {
                Loading()
            }
        }
    }

    /// Debajo de las tarjetas: la bandeja de Mailpit o por qué no se ve (en su página, MailPage)
    @ViewBuilder
    func mailInbox(_ m: MailState) -> some View {
        Group {
            if m.running {
                // (se crea aquí, al entrar en el apartado; si se soltó por no verse, otro nuevo: .id)
                MailWebView(model: model, url: m.url)
                    .id(model.mailWebGen)
                    .onAppear { model.mailWebShown(true) }
                    .onDisappear { model.mailWebShown(false) }
                    // (mientras se ve, el número de sin leer de arriba sigue a lo que se lee o se borra aquí)
                    .onReceive(Timer.publish(every: 5, on: .main, in: .common).autoconnect()) { _ in model.pollMail() }
            } else {
                Text("Mailpit está parado: arranca con la versión activa.")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(height: 620)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.1), lineWidth: 1))
    }
}
