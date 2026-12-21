// MARK: - Ventana de una tarea

struct TaskView: View {
    @ObservedObject var task: TaskRunner
    /// (la cola: las que empiezan cuando acabe esta)
    @EnvironmentObject var model: AppModel
    /// Dentro del asistente de Nuevo proyecto (sin su hoja, sin márgenes ni su ancho)
    var embedded: Bool = false

    var body: some View {
        if embedded {
            content
                .sheet(isPresented: $task.showReport) { ReportView(task: task).buttonStyle(PointerButtonStyle()) }
        } else {
            content
                .padding(24)
                // (ancha: el registro de la tarea, con recuadros como el de Actualizar proyecto, se lee entero)
                .frame(width: dialogWidth(820))
                .fitDialog()
                .interactiveDismissDisabled(true)
                .sheet(isPresented: $task.showReport) { ReportView(task: task).buttonStyle(PointerButtonStyle()) }
        }
    }

    var content: some View {
        VStack(alignment: .leading, spacing: 12) {
            // «Terminado» en gris no se ve de un vistazo: check azul grande y el título en azul
            if task.succeeded {
                UIIcon("checkmark.circle.fill", size: 60)
                    .foregroundColor(ACCENT)
                    .frame(maxWidth: .infinity)
            }
            Text(task.head).font(.title3.weight(.semibold))
                .foregroundColor(task.succeeded ? ACCENT : .primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .center)
            // Encima de la barra: lo que se hace (a la izquierda) y el porcentaje con lo que queda
            HStack(spacing: 12) {
                Text(task.barText).foregroundColor(.secondary).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 8)
                Text(task.pctText).font(Font.system(size: 13, weight: .bold).monospacedDigit())
            }
            .padding(.top, 4)
            TaskBar(fraction: task.fraction, failed: task.failed)
            if !task.info.isEmpty {
                Text(task.info).font(.callout).foregroundColor(.secondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
            }
            if !model.taskQueue.isEmpty {
                HStack(spacing: 8) {
                    Text("Después, en la cola: " + model.taskQueue.map { "«\($0.title)»" }.joined(separator: ", "))
                        .font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Button("Vaciar la cola") { model.clearTaskQueue() }
                        .buttonStyle(OutlineButton())
                }
            }
            if !task.parts.isEmpty {
                Card {
                    ForEach(Array(task.parts.enumerated()), id: \.offset) { i, part in
                        VStack(spacing: 0) {
                            if i > 0 { Divider() }
                            Row(part) { partState(i + 1) }
                        }
                    }
                }
            }
            // El registro, como una terminal (sin DisclosureGroup: su botón tomaría el estilo de la ventana)
            Button(action: { task.showLog.toggle() }) {
                HStack(spacing: 6) {
                    UIIcon(task.showLog ? "chevron.down" : "chevron.right", size: 11, weight: .semibold).frame(width: 12)
                    Text("Ver registro")
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .hoverPointer()
            if task.showLog {
                TaskConsole(log: task.log, height: task.withProgress ? 220 : 180)
            }
            HStack(spacing: 10) {
                Spacer()
                if task.failed {
                    Button("Ver el log del error") { task.showReport = true }
                        .buttonStyle(OutlineButton(big: true))
                }
                if let label = task.extraLabel {
                    Button(label) { task.extraAction?() }
                        .buttonStyle(OutlineButton(kind: task.extraDestructive ? "danger" : "primary", big: true))
                }
                if !task.finished && !embedded {
                    Button("Seguir en segundo plano") { task.model?.taskHidden = true }
                        .buttonStyle(OutlineButton(big: true))
                        .tip("Esconder esta ventana y seguir usando el programa")
                }
                // (dentro del asistente, al acabar, lo siguiente lo ponen sus botones)
                if !(embedded && task.finished) {
                    Button(task.finished ? "Cerrar" : "Cancelar") { task.closeTapped() }
                        .buttonStyle(OutlineButton(big: true))
                        .keyboardShortcut(.cancelAction)
                }
                Spacer()
            }
            .padding(.top, 4)
        }
    }

    @ViewBuilder
    func partState(_ i: Int) -> some View {
        if task.finished && task.failedPart == i && task.head != task.doneText {
            UIIcon("xmark.circle.fill").foregroundColor(.red)
        } else if i < task.cur {
            UIIcon("checkmark.circle.fill").foregroundColor(ACCENT)
        } else if i == task.cur && !task.finished {
            ProgressView().scaleEffect(0.5).frame(width: 16, height: 16)
        } else {
            Text("…").foregroundColor(.secondary)
        }
    }
}

/// Barra de una tarea: gruesa (12 de alto), redondeada y azul; roja si ha fallado. Sin porcentaje
/// (fraction nil), un trozo que va y viene
struct TaskBar: View {
    let fraction: Double?
    let failed: Bool

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(failed ? RED.opacity(0.22) : Color.primary.opacity(0.10))
                if let f = fraction {
                    Capsule().fill(failed ? RED : ACCENT)
                        .frame(width: g.size.width * CGFloat(max(0, min(1, f))))
                        .animation(.easeOut(duration: 0.3), value: f)
                } else {
                    // (unos 30 dibujos por segundo bastan)
                    TimelineView(.animation(minimumInterval: 1.0 / 30)) { ctx in
                        Capsule().fill(ACCENT)
                            .frame(width: g.size.width * 0.3)
                            .offset(x: swing(ctx.date) * g.size.width * 0.7)
                    }
                    .frame(width: g.size.width, alignment: .leading)
                }
            }
        }
        .frame(height: 12)
    }

    /// De 0 a 1 y vuelta, suave (cada 2,8 s)
    func swing(_ date: Date) -> CGFloat {
        return CGFloat((sin(date.timeIntervalSinceReferenceDate * 2.25) + 1) / 2)
    }
}

/// El registro de una tarea como una terminal: fondo oscuro, letra clara de ancho fijo que salta de
/// línea y siempre al final
struct TaskConsole: View {
    let log: String
    let height: CGFloat
    /// (el informe del error se lee desde el principio)
    var toEnd = true

    var body: some View {
        // (en un NSTextView: las listas de ficheros que deja la tarea, como las de Actualizar proyecto, se pueden
        // pulsar para abrirlas)
        ConsoleTextView(log: log, toEnd: toEnd)
            .frame(height: height)
            .background(CONSOLE_BG)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.black.opacity(0.25), lineWidth: 1))
            // (la barra de desplazamiento, la de un fondo oscuro)
            .environment(\.colorScheme, .dark)
    }
}

/// La consola de una tarea: el registro en monoespaciada clara sobre el fondo oscuro, seleccionable, con las rutas
/// de las listas como enlaces; abajo del todo cada vez que cambia (toEnd)
struct ConsoleTextView: NSViewRepresentable {
    let log: String
    let toEnd: Bool

    final class Coordinator {
        var shown: String? = nil
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.appearance = NSAppearance(named: .darkAqua)
        if let tv = scroll.documentView as? NSTextView {
            tv.isEditable = false
            tv.drawsBackground = false
            tv.textContainerInset = NSSize(width: 10, height: 10)
            setupListLinks(tv)
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard context.coordinator.shown != log, let tv = scroll.documentView as? NSTextView else { return }
        let old: String = context.coordinator.shown ?? ""
        context.coordinator.shown = log
        let font = NSFont.monospacedSystemFont(ofSize: 11.5, weight: .regular)
        let color = NSColor(CONSOLE_TEXT)
        // (si solo se ha añadido al final, se añade eso: rehacer todo el texto con cada trozo se hacía lento con
        // registros largos; si ha cambiado lo de antes, como al reescribir una barra de progreso, entero)
        // (con la ruta de una lista a medias al final, entero: así el número sale como enlace)
        if !old.isEmpty && log.count > old.count && log.hasPrefix(old) && !listsMarkOpen(old), let storage = tv.textStorage {
            let added = String(log.dropFirst(old.count))
            storage.append(listsAttributed(added, font: font, color: color, lineSpacing: 3))
        } else {
            tv.textStorage?.setAttributedString(listsAttributed(log, font: font, color: color, lineSpacing: 3))
        }
        if toEnd {
            tv.scrollToEndOfDocument(nil)
        } else {
            tv.scrollToBeginningOfDocument(nil)
        }
    }
}

// Informe del error para copiarlo y buscar la solución
struct ReportView: View {
    @ObservedObject var task: TaskRunner
    @State private var copied = false

    var body: some View {
        let (text, folder, isReport) = task.report()
        return VStack(alignment: .leading, spacing: 12) {
            Text("Log del error").font(.title3.weight(.semibold)).frame(maxWidth: .infinity)
            Text("Cópialo para buscar la solución o enviarlo. "
                 + (isReport ? "Lleva el sistema, el paso que ha fallado y sus errores. " : "")
                 + "Los logs completos están en \(folder).")
                .foregroundColor(.secondary).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
            TaskConsole(log: text, height: dialogHeight(420, extra: 200), toEnd: false)
            HStack(spacing: 10) {
                Spacer()
                Button(copied ? "Copiado" : "Copiar todo") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
                }
                .buttonStyle(OutlineButton(kind: "primary", big: true))
                Button("Abrir la carpeta de logs") { showFolder(folder) }
                    .buttonStyle(OutlineButton(big: true))
                Button("Cerrar") { task.showReport = false }
                    .buttonStyle(OutlineButton(big: true))
                    .keyboardShortcut(.cancelAction)
                Spacer()
            }
        }
        .padding(20)
        .frame(width: dialogWidth(760))
        .fitDialog()
    }
}
