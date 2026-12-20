// Pinta en imágenes, en un Mac de verdad, los recuadros de la ventana (Nuevo proyecto y otra versión de PHP, paso a
// paso y en una ventana normal y en una baja; una tarea, Actualizar y Cargar proyecto, Avisos y Servicios) y comprueba que cada uno mide lo que su contenido: ni estirado (hueco
// arriba y abajo) ni cortado. Lo compila y lo lanza GitHub (.github/workflows) con src/mac/ventana/ sin su @main:
//   mac-ventanas <carpeta de las imágenes>
// Los datos son inventados y no se llama al script.

@main
struct PintarVentanas {
    static var failed = false

    static func spin(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }

    /// Lo que ocupa el recuadro, de alto, en el centro de la imagen: las filas que no son del fondo
    static func boxHeight(_ rep: NSBitmapImageRep, _ scale: CGFloat) -> CGFloat {
        let x = rep.pixelsWide / 2
        guard let back = rep.colorAt(x: x, y: 2)?.usingColorSpace(.deviceRGB) else { return 0 }
        var first = -1, last = -1
        for y in 0..<rep.pixelsHigh {
            guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
            let d = abs(c.redComponent - back.redComponent) + abs(c.greenComponent - back.greenComponent) + abs(c.blueComponent - back.blueComponent)
            if d > 0.25 {
                if first < 0 { first = y }
                last = y
            }
        }
        return first < 0 ? 0 : CGFloat(last - first + 1) / scale
    }

    static func shot<V: View>(_ name: String, _ size: CGSize, _ model: AppModel, _ view: V, limit: CGFloat) {
        let host = NSHostingView(rootView: ZStack {
            Color(NSColor.windowBackgroundColor)
            view
        }.environmentObject(model).buttonStyle(PointerButtonStyle()).frame(width: size.width, height: size.height))
        let win = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        win.isReleasedWhenClosed = false
        win.contentView = host
        win.orderFrontRegardless()
        spin(0.8)
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { failed = true; return }
        host.cacheDisplay(in: host.bounds, to: rep)
        let h = boxHeight(rep, CGFloat(rep.pixelsHigh) / size.height)
        let ok = h > 40 && h <= limit
        if !ok { failed = true }
        print("\(ok ? "  ok   " : "  FALLA") \(name): \(Int(h)) de alto en una ventana de \(Int(size.height)) (como mucho \(Int(limit)))")
        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(name + ".png"))
        }
        win.orderOut(nil)
    }

    static func install(_ v: String, _ maria: String) -> Install {
        return Install(folder: v, php: v, apache: "2.4.72", mariadb: maria, ftp: "1.3.9", perl: "5.40", pma: "5.2.3", blocker: "")
    }

    static func main() {
        NSApplication.shared.setActivationPolicy(.accessory)
        let m = AppModel()
        spin(1)
        var d = AppData()
        d.installs = [install("8.6.1", "12.3.4"), install("8.5.14", "12.3.4"), install("8.4.29", "11.8.10"), install("7.4.33", "10.11.20")]
        d.active = "8.4.29"
        d.dbs = ["8.4.29": ["wp_panaderia_8_4"], "8.6.1": ["wp_panaderia_8_6"]]
        m.data = d
        let p = Project(name: "dob-wordpress-panaderia", db: "wp_panaderia_8_4", php: "", kind: "wp", tech: "wordpress")
        m.projects = ProjectsData(list: [p])
        m.npUrl = "https://github.com/tu-usuario/dob-wordpress-panaderia.git"
        m.npFolder = "dob-wordpress-panaderia"
        m.npFolderDone = m.npFolder
        m.npVersion = "8.4.29"
        m.npBranchG = ["G": ["G", "1"], "A": ["A", "main"], "N": ["N", "0"]]
        m.npBranches = [["R", "main", "1", "1"], ["R", "desarrollo", "0", "1"]]
        m.npBranchPick = "main"
        let normal = CGSize(width: 1180, height: 800), low = CGSize(width: 1000, height: 560)
        func np() -> some View { PanelBox(title: "Nuevo proyecto", width: 960, close: {}) { NewProjectWizard() } }
        func rv() -> some View { PanelBox(title: "dob-wordpress-panaderia en otra versión de PHP", width: 960, close: {}) { VersionWizard() } }
        for s in [1, 2, 3, 5, 6, 7] {
            m.npStep = s
            if s == 6 {
                m.npFile = "/Users/tu-usuario/Downloads/panaderia.sql.gz"
                m.npDb = "panaderia"
            }
            shot("nuevo-\(s)", normal, m, np(), limit: 560)
        }
        var v = VersionCopy(project: p, pairs: [(d.installs[2], "wp_panaderia_8_4")])
        v.to = "8.6.1"
        v.name = "wp_panaderia_8_6"
        v.folder = p.name
        m.rv = v
        shot("version-1", normal, m, rv(), limit: 480)
        m.rv?.step = 2
        shot("version-2", normal, m, rv(), limit: 560)
        m.rv?.sql = "/Users/tu-usuario/Downloads/panaderia.sql.gz"
        m.rv?.code = "/Users/tu-usuario/Downloads/panaderia.zip"
        m.rv?.git = "Rama main  ·  2 cambios sin commit"
        m.rv?.canPull = true
        shot("version-2-todo", normal, m, rv(), limit: 760)
        shot("version-2-baja", low, m, rv(), limit: 540)
        // Todos los recuadros, en la ventana más pequeña que deja Nexum: enteros, sin desplazarse (656 es todo el sitio que hay)
        let least = CGSize(width: 1100, height: 680)
        shot("minima-version-2-todo", least, m, rv(), limit: 640)
        for s in [1, 2, 3, 5, 6, 7] {
            m.npStep = s
            shot("minima-nuevo-\(s)", least, m, np(), limit: 640)
        }
        for v in ["proyectos", "docker", "arriba"] {
            m.buttonsVisor = v
            for look in ["arriba", "clasico"] where v != "arriba" || look == "arriba" {
                m.look.visor = look
                shot("minima-botones-\(v)-\(look)", least, m,
                     PanelBox(title: "Botones del proyecto", width: Panel.buttons.width, close: {}) { ButtonsPanel() }, limit: 640)
            }
        }
        var dk = DockerData()
        dk.php = ["8.5", "8.4"]
        dk.maria = ["12.3", "11.8"]
        m.docker = dk
        m.dkForm.folder = p.name
        m.dkForm.source = "8.4.29|wp_panaderia_8_4"
        shot("minima-docker", least, m, PanelBox(title: "Proyecto en Docker", width: Panel.dockerNew.width, close: {}) { DockerNewPanel() }, limit: 640)
        shot("minima-componentes", least, m,
             PanelBox(title: "Componentes", width: Panel.components("").width, close: {}) { PanelBody { ComponentsPanel(only: "") } }, limit: 640)
        m.branches = ["8.6", "8.5", "8.4", "8.3", "8.2", "8.1", "8.0", "7.4"].map {
            Branch(branch: $0, latest: $0 + ".1", supported: true, mariadb: "12.3", perl: "5.44", state: "nueva", phpState: "stable",
                   activeEnd: "2028-12-31", securityEnd: "2030-12-31", date: "2026-12-17", security: false)
        }
        m.branchesError = nil
        func installBox() -> some View {
            PanelBox(title: "Instalar versión", width: Panel.install.width, close: {}) {
                PanelBody(content: { VStack(alignment: .leading, spacing: 18) { InstallSection() } }, buttons: { InstallButtons() })
            }
        }
        // (con ocho ramas puede no caber: entonces, con su flecha y sus botones a la vista)
        shot("minima-instalar", least, m, installBox(), limit: 660)
        shot("instalar", CGSize(width: 1180, height: 900), m, installBox(), limit: 876)
        // Las hojas y los recuadros de la barra: sobre un fondo propio, para ver lo que ocupan
        func sheet<V: View>(_ v: V) -> some View { v.background(Color.gray) }
        let task = TaskRunner(title: "Cargando dob-wordpress-panaderia", args: [], withProgress: true, doneText: "Listo",
                              autoClose: false, env: [:], cancelText: nil)
        shot("hoja-tarea", normal, m, sheet(TaskView(task: task)), limit: 360)
        m.upFolder = p.name
        m.upDb = "wp_panaderia_8_4"
        m.upDbKnown = true
        shot("hoja-actualizar", normal, m, sheet(UpdateProjectSheet()), limit: 600)
        let req = ProjectRequest(db: "wp_panaderia_8_4", inst: d.installs[2], link: "web.local", current: "", create: false, projects: [p], saved: [:])
        shot("hoja-cargar", normal, m, sheet(ProjectSheet(req: req)), limit: 520)
        m.services = [Service(name: "apache", running: true, ports: "80, 443", open: false, auto: true, user: "daemon"),
                      Service(name: "mariadb", running: true, ports: "3306", open: false, auto: true, user: "mysql")]
        shot("recuadro-servicios", normal, m, sheet(ServicesView().frame(width: 660)), limit: 420)
        shot("recuadro-avisos", normal, m, sheet(FitScroll(limit: 480) { WarningsView().padding(18) }.frame(width: 620)), limit: 480)
        // Las tablas, por sus cabeceras
        func first(_ what: String, _ got: String, _ want: String) {
            if got != want { failed = true }
            print("\(got == want ? "  ok   " : "  FALLA") \(what): el primero, \(got)")
        }
        for (col, desc, want) in [("bbdd", true, "8.6.1"), ("php", false, "7.4.33"), ("version", true, "8.6.1")] {
            m.sorts["versiones"] = TableOrder(col: col, desc: desc)
            first("versiones por \(col)", m.sortedVersions(d).first?.folder ?? "", want)
        }
        let list = [p, Project(name: "dob-prestashop-ferreteria", db: "ps_ferreteria", php: "", kind: "ps"),
                    Project(name: "dob-web-almacen", db: "", php: "")]
        m.projectSizes = ["dob-wordpress-panaderia": [5_000, 1], "dob-prestashop-ferreteria": [9_000, 1]]
        for (col, desc, want) in [("nombre", false, "dob-prestashop-ferreteria"), ("nombre", true, "dob-wordpress-panaderia"),
                                  ("tamano", true, "dob-prestashop-ferreteria"), ("tamano", false, "dob-wordpress-panaderia")] {
            m.sorts["proyectos"] = TableOrder(col: col, desc: desc)
            first("proyectos por \(col)", m.sortedProjects(list).first?.name ?? "", want)
        }
        m.dbSizes = ["8.6.1|wp_panaderia_8_6": [100, 1], "8.4.29|wp_panaderia_8_4": [900, 1], "8.4.29|wp_zapatos": [50, 1]]
        m.sorts["bbdd"] = TableOrder(col: "tamano", desc: true)
        first("versiones con BBDD por tamaño", m.sortedDbInstalls(d.installs, d).first?.folder ?? "", "8.4.29")
        m.sorts["bbdd"] = TableOrder(col: "tamano", desc: false)
        first("BBDD por tamaño", m.sortedDbs([("wp_panaderia_8_4", p.name), ("wp_zapatos", "")], "8.4.29", d).first?.0 ?? "", "wp_zapatos")
        m.rvOpen = false
        shot("versiones", normal, m, VersionsView(), limit: 800)
        m.expanded.insert("@db8.4.29")
        shot("bbdd", normal, m, DatabasesView(), limit: 800)
        exit(failed ? 1 : 0)
    }
}
