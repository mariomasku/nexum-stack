class App2(NvBandeja,
           NvTerminal,
           NvCorreo,
           NvDatosAvisos,
           NvProyectos,
           NvActualizarProyecto,
           NvConfiguracion,
           NvGithub,
           NvBasesDatos,
           NvDocker,
           App):
    def __init__(self):
        super().__init__()

        self.selected_project = None
        self.np_dialog = None
        # Pestaña Docker: vista (cont, img, vol), filtros, proyectos plegados y uso de CPU y memoria
        # (dk_open: el proyecto desplegado, uno como mucho; al entrar en la pestaña, todos plegados)
        self.dk_view, self.dk_query, self.dk_only_up, self.dk_open, self.dk_stats = "cont", "", False, set(), None
        # Pestaña Bases de datos: buscador y «solo la activa» (la activa se ve desplegada al abrir)
        self.db_query, self.db_only_active = "", False
        # Tamaño de cada BBDD: (version duena, base) -> (bytes, cuando se midio)
        self.db_sizes = {}
        # Correo de pruebas: correos sin leer en Mailpit (None: no se sabe) y si se esta preguntando
        self.mail_unread, self.mail_polling = None, False

    # ------------------------------------------------------------------ ventana
    def do_activate(self):
        if getattr(self, "win", None):
            self.win.present()
            # (abrir Nexum con la ventana escondida junto al reloj también es «abrirlo»: se busca otra vez)
            self.update_recheck()
            return
        hand = Gdk.Cursor.new_from_name(Gdk.Display.get_default(), "pointer")

        def pointer_hook(widget, event, *_):
            if isinstance(widget, (Gtk.Button, Gtk.Switch)) and event.window is not None:
                event.window.set_cursor(hand if widget.is_sensitive() else None)
            return True
        GObject.add_emission_hook(Gtk.Widget, "enter-notify-event", pointer_hook)

        # Los desplegables se abren debajo del boton, como una lista. Sin esto, GTK 3 pone la opcion
        # elegida encima del boton y, con muchas (los proyectos), deja huecos vacios por arriba o abajo
        # Y los de 8 opciones o más, con buscador (combo_search): el menú de GTK se cierra nada más abrirse
        def popup_shown(combo, _pspec):
            if combo.get_property("popup-shown") and not combo.get_has_entry() \
                    and len(combo.get_model() or []) >= COMBO_SEARCH_MIN:
                combo.popdown()
                GLib.idle_add(lambda: (combo_search(combo), False)[1])

        def combo_hook(widget, *_):
            if isinstance(widget, Gtk.ComboBox) and widget.get_wrap_width() == 0:
                widget.set_wrap_width(1)
                widget.connect("notify::popup-shown", popup_shown)
            return True
        GObject.add_emission_hook(Gtk.Widget, "realize", combo_hook)

        # Los diálogos (y las ventanas de las tareas), siempre más pequeños que la ventana de Nexum y dentro de la
        # pantalla: al abrirse, su tamaño se recorta a esos límites y no se pueden agrandar más allá
        def dialog_hook(widget, *_):
            if isinstance(widget, Gtk.Window) and widget is not getattr(self, "win", None) \
                    and widget.get_window_type() == Gtk.WindowType.TOPLEVEL:
                # (y encima de la modal que haya a la vista: si no, se quedaba debajo y sin poder usarse)
                keep_on_top(widget, getattr(self, "win", None))
                self.nv_fit_dialog(widget)
                # (con el tema claro, como la ventana: los avisos, en el naranja oscuro)
                main = getattr(self, "win", None)
                if main is not None and main.get_style_context().has_class("nv-claro"):
                    widget.get_style_context().add_class("nv-claro")
                # (al esconderse o cerrarse, lo que cuelga de ella a la vista pasa a la de debajo, encima de todo; y la
                # modal de debajo vuelve con el foco, si se lo ha llevado la principal)
                if not getattr(widget, "nv_adopts", False):
                    widget.nv_adopts = True
                    # (no al esconderla y enseñarla para traerla al frente, raise_window: no se está cerrando)
                    widget.connect("unmap", lambda w: getattr(w, "nv_restacking", False) or
                                   (adopt_orphans(w, getattr(self, "win", None)),
                                    regain_modal(w, getattr(self, "win", None))))
                # (si recibe el foco con una modal a la vista que no es ella, la modal vuelve encima)
                guard_modal(widget, getattr(self, "win", None))
            return True
        # (al crearse su ventana, antes de verse: con «show», PyGObject se cae)
        GObject.add_emission_hook(Gtk.Widget, "realize", dialog_hook)
        # (las dos hojas se guardan con su texto: el tamaño de Apariencia las vuelve a cargar a escala)
        self.nv_css = []
        for text in (CSS, NEW_CSS):
            prov = Gtk.CssProvider()
            prov.load_from_data(css_zoom(text, look_conf()["zoom"]).encode())
            Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), prov,
                                                     Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
            self.nv_css.append((text, prov))
        theme = Gtk.IconTheme.get_default()
        self.icon = ICON if theme.lookup_icon(ICON, 24, 0) else "utilities-terminal"
        Gtk.Window.set_default_icon_name(self.icon)
        for name, cb in [("localhost", lambda *_: self.open_uri("http://localhost/")),
                         ("phpmyadmin", lambda *_: self.open_uri("http://127.0.0.1/phpmyadmin/")),
                         ("vhosts", self.on_vhosts), ("hosts", self.on_hosts),
                         ("logs", lambda *_: self.open_uri("file://" + LOG_DIR)),
                         ("update", lambda *_: self.check_package(manual=True)),
                         ("terminal", self.on_terminal), ("refresh", self.on_refresh),
                         ("changes", self.on_changes), ("about", self.on_about)]:
            act = Gio.SimpleAction.new(name, None)
            act.connect("activate", cb)
            self.add_action(act)
        self.win = Gtk.ApplicationWindow(application=self, title="Nexum Dev Stack")
        # Sin ninguna ventana del programa, se cierra del todo
        self.connect("window-removed", lambda app, _w: app.get_windows() or self.nv_exit())
        # (con el icono junto al reloj, la X la esconde: se vuelve a abrir o se sale desde él)
        self.win.connect("delete-event", lambda *_: self.nv_tray_hide())
        self.tray, self.tray_items, self.tray_ticks = None, {}, 0
        self.nv_tray_setup()
        self.win.set_default_size(1240, 840)
        self.nv_apply_look()
        self.win.set_titlebar(self.nv_header())
        try:
            with open(THEME_FILE, encoding="utf-8") as f:
                saved = f.read().strip()
        except OSError:
            saved = ""
        if saved in ("claro", "oscuro"):
            self.nv_apply_theme(saved == "oscuro")
        else:
            self.nv_apply_theme(self.nv_is_dark())

        # Cajas que rellenan los constructores de siempre (algunas no se ven: de ellas se sacan los
        # avisos, el asistente de proyecto nuevo e Instalar)
        self.legacy_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self.ver_box = self.legacy_box
        self.inst_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=24)
        self.services_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12, margin=12)
        self.services_box.set_size_request(520, -1)
        self.services_pop.add(self.services_box)
        self.page_dbs, self.db_box = new_page()
        self.page_tools, self.tools_box = new_page(620)
        # (los apartados de Configuración, en una columna pegada al menú lateral)
        self.tools_side = css(Gtk.Box(orientation=Gtk.Orientation.VERTICAL), "nv-subnav-lateral")
        self.tools_side.set_size_request(220, -1)
        self.tools_wrap = Gtk.Box()
        self.tools_wrap.pack_start(self.tools_side, False, False, 0)
        self.tools_wrap.pack_start(self.page_tools, True, True, 0)
        self.page_hosts, self.hosts_box = new_page()
        self.page_docker, self.docker_box = new_page(940)
        # (el visor, fijo arriba: solo la lista de proyectos se desplaza)
        self.page_projects, self.proj_page, self.proj_list_page, self.proj_scroll = new_split_page(940)
        self.page_repos, self.repos_page = new_page(940)
        self.repos, self.repos_all, self.github = None, False, None
        self.page_node, self.node_page = new_page(940)
        self.node_rows = None
        self.page_nginx, self.nginx_page = new_page(940)
        self.nginx_data = None
        self.page_vers, self.vers_page = new_page(900)
        # (la bandeja del correo de pruebas: la abre el botón Correo del menú lateral; su configuración, en Ajustes)
        self.page_mail, self.mail_page = new_page(900)
        self.mail_page_key = None
        # (sin fundido: la pestaña elegida sale al momento)
        self.stack = Gtk.Stack(transition_type=Gtk.StackTransitionType.NONE)
        for name, w in [("proyectos", self.page_projects), ("repos", self.page_repos), ("versiones", self.page_vers),
                        ("bbdd", self.page_dbs), ("docker", self.page_docker), ("node", self.page_node), ("nginx", self.page_nginx),
                        ("dominios", self.page_hosts), ("config", self.tools_wrap), ("correo", self.page_mail)]:
            self.stack.add_named(w, name)
        body = Gtk.Box()
        body.pack_start(self.nv_sidebar(), False, False, 0)
        # (el contenido arriba y, abajo, la terminal: se cambia de alto arrastrando el borde)
        self.term_paned = Gtk.Paned(orientation=Gtk.Orientation.VERTICAL)
        self.term_paned.pack1(self.stack, True, False)
        self.term_paned.pack2(self.nv_term_panel(), False, False)
        body.pack_start(self.term_paned, True, True, 0)
        # (abajo, a lo ancho de la ventana, la barra de estado: a dónde apunta web.local)
        main = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        main.pack_start(body, True, True, 0)
        main.pack_start(self.nv_status_bar(), False, False, 0)
        overlay = Gtk.Overlay()
        overlay.add(main)
        overlay.add_overlay(self.build_toast())
        self.win.add(overlay)
        self.nv_build_projects_shell()
        for box in (self.db_box, self.vers_page):
            self.loading(box)
        self.win.show_all()
        # (al volver de junto al reloj, los diálogos que se quedaron abiertos, encima de ella otra vez)
        self.win.connect("map", lambda w: GLib.idle_add(lambda: (restack_children(w), False)[1]))
        # (la principal, también: al pulsarla con una modal a la vista, la modal vuelve encima)
        guard_modal(self.win, self.win)
        # (la barra de arriba y la de abajo como diga Apariencia: visor arriba o clásico)
        self.nv_visor_layout()
        # (abierta al iniciar sesión y con el icono junto al reloj: se queda en él; se esconde antes de que
        # la ventana llegue a pintarse)
        if START_HIDDEN and self.tray is not None:
            self.win.hide()
        self.toast_rev.set_reveal_child(False)
        self.reload(branches=True)
        GLib.timeout_add_seconds(20, self.on_tick)
        # Los repositorios del buscador de Nuevo proyecto, ya cargados cuando se abra: los de la última
        # vez y, en cuanto la ventana ha cargado lo suyo, los de GitHub
        self.np_repos_load(cache=True)
        GLib.timeout_add_seconds(5, lambda: (self.np_repos_load(), False)[1])
        # Al abrir: si hay una versión nueva del programa (con los datos ya leídos: la versión actual)
        GLib.timeout_add_seconds(6, self.auto_check_package)
        GLib.timeout_add_seconds(UPDATE_RECHECK_OPEN, lambda: (self.update_recheck(), True)[1])
        # (los correos sin leer, tambien al volver a la ventana)
        self.win.connect("notify::is-active", lambda w, _p: w.is_active() and self.nv_mail_poll())
        # (sin foco, las animaciones que no acaban nunca, quietas: los chevrones y los puntos que laten)
        self.win.connect("notify::is-active", lambda *_: self.nv_focus_quiet())
        self.nv_focus_quiet()
        # Capturas de cada página (LVM_CAPTURA=<carpeta>: las del manual, con LVM_DEMO)
        if os.environ.get("LVM_CAPTURA"):
            GLib.timeout_add(6000, self.nv_capture_all)

    def nv_focus_quiet(self):
        """Con la ventana sin foco (otra delante, o escondida junto al reloj), la clase nv-quieta (los puntos que laten
        y la flecha de la tarea, sin animación) y los chevrones de la barra de abajo parados; con foco, como siempre."""
        quiet = not self.win.is_active()
        (self.win.get_style_context().add_class if quiet else self.win.get_style_context().remove_class)("nv-quieta")
        chev = getattr(self, "st_chev", None)
        if chev is not None:
            chev.set_paused(quiet)

    def nv_fit_dialog(self, dlg):
        """Un diálogo, más pequeño que la ventana de Nexum (y que la pantalla), centrado sobre ella: su tamaño de
        partida se recorta a DIALOG_MARGIN menos que ella y no se puede agrandar más (si su contenido pide más, se
        queda en el límite). Sin la ventana a la vista (escondida junto al reloj), el límite es la pantalla."""
        win = getattr(self, "win", None)
        if win is None or getattr(dlg, "nv_fitted", False):
            return
        dlg.nv_fitted = True
        disp = Gdk.Display.get_default()
        gw = win.get_window() if win.get_visible() else None
        mon = disp.get_monitor_at_window(gw) if gw is not None else disp.get_primary_monitor() or disp.get_monitor(0)
        if mon is None:
            return
        area = mon.get_workarea()
        mw, mh = win.get_size() if gw is not None else (area.width, area.height)
        lim_w = max(320, min(mw, area.width) - DIALOG_MARGIN)
        lim_h = max(240, min(mh, area.height) - DIALOG_MARGIN)
        dw, dh = dlg.get_default_size()
        want_w = dw if dw > 0 else dlg.get_preferred_width()[1]
        want_h = dh if dh > 0 else dlg.get_preferred_height()[1]
        if want_w > lim_w or want_h > lim_h:
            dlg.set_default_size(min(want_w, lim_w), min(want_h, lim_h))
            dlg.resize(min(want_w, lim_w), min(want_h, lim_h))
        geom = Gdk.Geometry()
        geom.max_width, geom.max_height = lim_w, lim_h
        dlg.set_geometry_hints(None, geom, Gdk.WindowHints.MAX_SIZE)
        if gw is not None:
            if dlg.get_transient_for() is None:
                dlg.set_transient_for(win)
            dlg.set_position(Gtk.WindowPosition.CENTER_ON_PARENT)

    # ------------------------------------------------------------------ barra de estado
    def nv_status_bar(self):
        """La barra de abajo: «web.local >>>>> proyecto» (los chevrones en verde, con su onda), «web.local
        >>>>> dominio falseado · tienda.com» si el dominio del proyecto cargado está falseado o, sin proyecto
        cargado, «web.local >>>>> sin enlace» (chevrones y texto en gris)."""
        bar = css(Gtk.Box(spacing=6), "nv-estado")
        self.st_link = label("web.local", "nv-mono", "nv-chico")
        self.st_chev = LinkChevrons()
        self.st_target = label("sin enlace", "nv-mono", "nv-chico", "nv-tenue", ellipsize=2)  # (Pango.EllipsizeMode.MIDDLE)
        for w in (self.st_link, self.st_chev, self.st_target):
            bar.pack_start(w, False, False, 0)
        # (pegado a los chevrones, con el ancho de su nombre: el sitio que sobra queda a su derecha)
        self.st_target.set_max_width_chars(90)
        # (a la derecha, con el visor arriba de Apariencia: la versión activa, Apache y MariaDB, ▶ / ■ y el
        # consumo, sin recuadro; lo coloca nv_visor_layout)
        self.st_right = css(Gtk.Box(spacing=8, valign=Gtk.Align.CENTER), "nv-estado-version")
        self.st_right.set_no_show_all(True)
        bar.pack_end(self.st_right, False, False, 0)
        self.nv_status_update()
        return bar

    def nv_status_update(self):
        if getattr(self, "st_link", None) is None:
            return
        p = self.projects or {}
        self.st_link.set_text(p.get("link") or "web.local")
        folder = self.loaded_project_folder()
        ctx = self.st_target.get_style_context()
        # (con el dominio del proyecto falseado, se dice: sus visitas van a esta copia y no a la web real)
        fakes = [h["name"] for h in self.project_hosts(os.path.basename(folder)) if h["fake"]] if folder else []
        if fakes:
            self.st_target.set_text("dominio falseado · %s" % ", ".join(fakes))
            ctx.remove_class("nv-tenue")
            self.st_target.set_tooltip_text("%s, con %s falseado: va a esta copia y no a la web real" % (folder, ", ".join(fakes)))
        elif folder:
            self.st_target.set_text(os.path.basename(folder))
            ctx.remove_class("nv-tenue")
            self.st_target.set_tooltip_text(folder)
        else:
            self.st_target.set_text("sin enlace")
            ctx.add_class("nv-tenue")
            self.st_target.set_tooltip_text("Ningún proyecto cargado: %s enseña una página vacía" % (p.get("link") or "web.local"))
        self.st_chev.set_linked(bool(folder))

    def nv_capture_all(self):
        """Una captura de cada página y de cada apartado de Configuración en LVM_CAPTURA (nombre-de-pagina.png),
        y se cierra. Para el manual (ayuda/herramientas/capturas-linux.sh) y para revisar la ventana."""
        # (sin animaciones: los cambios de color de la selección y de los botones se animan, y con la ventana
        # detrás de otras la animación no avanza: se capturaban a medias, con la selección de antes)
        quiet = Gtk.CssProvider()
        quiet.load_from_data(b"* { transition: none; animation: none; }")
        Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), quiet, Gtk.STYLE_PROVIDER_PRIORITY_USER + 10)
        # (primero un paso sin captura: la ventana se termina de dibujar; la primera salía en blanco)
        steps = [(lambda: self.show_tab("versiones"), None)]
        steps += [(lambda n=n: self.show_tab(n), "pagina-" + n)
                  for n in ("proyectos", "versiones", "bbdd", "docker", "node", "nginx", "repos", "dominios") if n in self.tabs]
        # (y cada bloque de General, con él arriba)
        for title in [t for t, _name, _ic in self.TOOLS_SECTIONS] + self.GENERAL_PARTS:
            slug = re.sub(r"[^a-z0-9]+", "-", title.lower().translate(str.maketrans("áéíóúñ", "aeioun"))).strip("-")
            steps.append((lambda t=title: self.nv_tools_show(t), "config-" + slug))
        # (con el Mailpit de la demostración: uno de sus correos, abierto en la bandeja)
        mail_id = os.environ.get("LVM_DEMO_CORREO_ID", "")
        if DEMO and re.fullmatch(r"[A-Za-z0-9]{6,40}", mail_id):
            def open_mail():
                self.show_tab("correo")
                # (el visor se crea al verse el apartado: aquí, ya, para abrir el correo en él)
                if getattr(self, "mail_holder", None) is not None:
                    self.nv_mail_attach(self.mail_holder)
                web, m = getattr(self, "mail_web", None), self.nv_mail()
                if web is not None and m:
                    web.load_uri(m["url"] + "view/" + mail_id)
            steps.append((open_mail, "config-correo-abierto"))

        # Paso a paso: cada uno espera a que su captura salga bien antes del siguiente. Una vacía (de un solo
        # color: la ventana aún cambiaba de tamaño o rehacía la página) se repite un segundo después
        def run(i):
            if i >= len(steps):
                self.nv_exit()
                return False
            fn, shot = steps[i]
            # (sin el fundido al cambiar de página: con la ventana detrás de otras no avanza, y se capturaba la
            # anterior. Antes de cada paso: Configuración rehace los suyos)
            for w in self.nv_walk(self.win):
                if isinstance(w, Gtk.Stack):
                    w.set_transition_type(Gtk.StackTransitionType.NONE)
            fn()

            def shoot(tries):
                if shot and not self.capture(self.win, shot, last=tries >= 8) and tries < 8:
                    GLib.timeout_add(1000, shoot, tries + 1)
                    return False
                GLib.timeout_add(600, run, i + 1)
                return False
            GLib.timeout_add(1800, shoot, 0)
            return False
        GLib.timeout_add(2500, run, 0)
        return False
