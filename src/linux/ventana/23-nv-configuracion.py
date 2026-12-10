class NvConfiguracion:
    """Títulos de las páginas, Hosts y Configuración por apartados."""

    def nv_page_title(self, box, symbol_name, title, sub, trailing=None):
        """Título grande arriba de una página hecha con los constructores de siempre (como el de las
        demás pestañas). trailing: un botón, a su derecha."""
        head = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        tl = Gtk.Box(spacing=10)
        tl.pack_start(symbol(symbol_name, 26), False, False, 0)
        title_lbl = label(title, "nv-titulo-grande")
        tl.pack_start(title_lbl, False, False, 0)
        head.pack_start(tl, False, False, 0)
        sub_lbl = label(sub, "nv-chico", "nv-tenue", xalign=0, wrap=True)
        head.pack_start(sub_lbl, False, False, 0)
        parts = (tl, title_lbl, sub_lbl)
        if trailing is not None:
            line = Gtk.Box(spacing=12)
            line.pack_start(head, True, True, 0)
            line.pack_end(trailing, False, False, 0)
            head = line
        box.pack_start(head, False, False, 0)
        box.reorder_child(head, 0)
        head.show_all()
        return parts

    def build_hosts(self):
        super().build_hosts()
        # (los desplegables y el dominio, del mismo ancho: caben en los 2/3 de la tarjeta)
        for w in self.nv_walk(self.hosts_box):
            if isinstance(w, Gtk.ComboBox):
                narrow(w, 30)
            elif isinstance(w, Gtk.Entry):
                w.set_width_chars(30)
        # (los dos ficheros se editan desde aquí: una copia que se aplica con Aplicar, con la contraseña)
        vhosts = nv_button("text-x-generic-symbolic", "Virtual hosts",
                           "Editar %s" % ("/opt/lampp/etc/extra/httpd-vhosts.conf" if DEMO else self.data["vhosts"] if self.data
                                          else "los virtual hosts"), lambda *_: self.on_vhosts())
        hosts = nv_button("text-x-generic-symbolic", "Hosts del sistema",
                          "Editar %s" % ("/etc/hosts" if DEMO else self.data["hosts"] if self.data else "/etc/hosts"),
                          lambda *_: self.on_hosts())
        chrome = nv_button("web-browser-symbolic", "Aviso en Chrome",
                           "La extensión de Chrome que avisa, en la propia página (un marco rojo con «COPIA LOCAL»), "
                           "de que una web de verdad es tu copia local: su dominio, falseado. Se prepara en "
                           "~/nexum-extension-chrome y se carga una vez en Chrome", self.on_chrome_extension)
        buttons = Gtk.Box(spacing=8)
        for b in (chrome, vhosts, hosts):
            buttons.pack_start(b, False, False, 0)
        self.nv_page_title(self.hosts_box, "network-workgroup-symbolic", "Dominios y hosts",
                           "Los dominios de los vhosts y los que se llevan a este equipo en /etc/hosts", buttons)

    def on_hosts_data(self, rc, out):
        old = self.hosts
        res = super().on_hosts_data(rc, out)
        # (el interruptor del proyecto cargado sigue a /etc/hosts; solo su recuadro, no toda la lista)
        if self.hosts != old and getattr(self, "nv_list", None) and self.projects and self.data:
            loaded = self.loaded_project_entry()
            if loaded is not None:
                self.nv_hero(loaded, loaded)
        return res

    def build_tools(self):
        # (antes de vaciar la pestaña: al soltar su tarjeta, GTK destruiría también el visor del correo)
        web = getattr(self, "mail_web", None)
        if web is not None and web.get_parent() is not None:
            web.get_parent().remove(web)
        super().build_tools()
        # Barrera entre webs (nexum barrera-web): encendida si no existe el fichero
        box, lb = tile_group("Seguridad entre webs",
                             "Impide que otra web abierta en tu navegador use tus proyectos locales sin que lo sepas.")
        on = not os.path.exists(os.path.join(LOG_DIR, "sin-barrera-entre-webs"))
        row = ActionRow("Barrera entre webs", "Encendida: tus proyectos solo aceptan lo que llega desde ellos mismos"
                        if on else "Apagada: enciéndela cuando acabes de probar los pagos")
        sw = busy_guard(Gtk.Switch(active=on, valign=Gtk.Align.CENTER), self.busy)
        sw.connect("notify::active", self.on_cross_site)
        row.add_suffix(sw)
        lb.add(row)
        # Webs permitidas (nexum barrera-web permitir|quitar): las de confianza, como el ERP de la empresa
        allowed = cross_site_allowed()
        row = ActionRow("Webs permitidas",
                        "La barrera deja pasar lo que mandan a tus proyectos (*.dominio vale también para sus subdominios)"
                        if allowed else
                        "Ninguna. Añade las de confianza (el ERP de tu empresa) para que puedan mandarte a tus proyectos "
                        "con un formulario, abrirlos en un iframe o hacerles peticiones (fetch)")
        row.subtitle.set_ellipsize(0)
        row.subtitle.set_line_wrap(True)
        row.subtitle.set_xalign(0)
        b = busy_guard(Gtk.Button(label="Añadir…", valign=Gtk.Align.CENTER), self.busy)
        b.connect("clicked", lambda *_: self.on_cross_site_allow())
        row.add_suffix(b)
        lb.add(row)
        for dom in allowed:
            row = ActionRow(dom, "%s y todos sus subdominios" % dom[2:] if dom.startswith("*.") else "Solo este dominio")
            row.add_prefix(css(symbol("security-high-symbolic", 18), "nv-permitida"))
            b = busy_guard(Gtk.Button(label="Quitar", valign=Gtk.Align.CENTER), self.busy)
            b.connect("clicked", lambda _b, d=dom: self.on_cross_site_unallow(d))
            row.add_suffix(b)
            lb.add(row)
        # Qué es, explicado: el problema, lo que hace, cuándo apagarla y dónde vale
        box.pack_start(label("Qué es", "nv-apartado-titulo", xalign=0, margin_top=20), False, False, 0)
        why = css(Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE, margin_top=6), "caja")
        for ic, title, text in CROSS_SITE_HELP:
            r = ActionRow(title, text)
            r.add_prefix(symbol(ic, 18))
            r.subtitle.set_ellipsize(0)
            r.subtitle.set_line_wrap(True)
            r.subtitle.set_xalign(0)
            why.add(r)
        box.pack_start(why, False, False, 0)
        self.tools_box.pack_start(box, False, False, 0)
        self.tools_box.reorder_child(box, 1)
        box.show_all()
        self.nv_components_tools()
        self.nv_tasks_tools()
        self.nv_docker_tools()
        self.nv_nginx_tools()
        self.nv_tunnel_tools()
        self.nv_mail_tools()
        self.nv_admin_tools()
        self.nv_github_tools()
        self.nv_look_tools()
        self.nv_clean_tools()
        # (el título de antes ya no está: lo pone el nuevo, al final)
        self.tools_title = None
        self.nv_tools_sections()
        self.tools_title = self.nv_page_title(self.tools_box, "emblem-system-symbolic", "Ajustes",
                                              "Elige un apartado en la columna de la izquierda")
        self.nv_tools_title()

    # Apartados de Configuración: su nombre en la columna de la izquierda, su icono y el orden (los que no
    # estén aquí, al final). En Ajustes, lo que se configura; en Mantenimiento (config_tab_of), lo que solo se mira,
    # se comprueba o se limpia
    TOOLS_SECTIONS = [("General", "General", "preferences-system-symbolic"),
                      ("Apariencia", "Apariencia", "preferences-desktop-appearance-symbolic"),
                      ("Carpetas", "Carpetas", "folder-symbolic"),
                      ("Seguridad entre webs", "Seguridad entre webs", "security-high-symbolic"),
                      ("Nginx", "Nginx", "logo:nginx"),
                      ("Docker", "Docker", "logo:docker"),
                      ("Túnel de Cloudflare", "Túnel de Cloudflare", "network-transmit-receive-symbolic"),
                      ("Correo de pruebas (Mailpit)", "Correo de pruebas", "mail-unread-symbolic"),
                      ("Administrador de pruebas", "Administrador de pruebas", "avatar-default-symbolic"),
                      ("GitHub (Repositorios)", "GitHub", "logo:github"),
                      ("Registro de tareas", "Registro de tareas", "document-open-recent-symbolic"),
                      ("Registro de errores", "Registro de errores", "dialog-error-symbolic"),
                      ("Actualizaciones", "Actualizaciones", "software-update-available-symbolic"),
                      ("Limpieza", "Limpieza", "edit-clear-all-symbolic"),
                      ("XAMPP sin registrar", "XAMPP sin registrar", "drive-harddisk-symbolic"),
                      ("Información", "Información", "help-about-symbolic")]
    # El grupo de cada apartado en la columna (su título, encima del primero de ellos)
    TOOLS_GROUPS = {"General": "PROGRAMA", "Apariencia": "PROGRAMA", "Carpetas": "PROGRAMA",
                    "Seguridad entre webs": "SERVIDOR Y DOMINIOS",
                    "Nginx": "SERVIDOR Y DOMINIOS", "Docker": "SERVIDOR Y DOMINIOS",
                    "Túnel de Cloudflare": "SERVIDOR Y DOMINIOS",
                    "Correo de pruebas (Mailpit)": "PRUEBAS", "Administrador de pruebas": "PRUEBAS",
                    "GitHub (Repositorios)": "CUENTAS",
                    "Registro de tareas": "REGISTROS", "Registro de errores": "REGISTROS",
                    "Actualizaciones": "ACTUALIZACIONES Y LIMPIEZA", "Limpieza": "ACTUALIZACIONES Y LIMPIEZA",
                    "XAMPP sin registrar": "ACTUALIZACIONES Y LIMPIEZA", "Información": "INFORMACIÓN"}
    # Lo que va junto en Actualizaciones (de Mantenimiento), cada uno en su bloque con su título, en este orden
    GENERAL_PARTS = ["Parches nuevos", "Programa"]
    GENERAL_DESC = "Los parches nuevos de lo que usa Nexum y las versiones nuevas del propio programa"

    def nv_tools_sections(self):
        """Configuración en dos columnas: a la izquierda, los encabezados de sus apartados; a la derecha, lo que
        se puede cambiar del elegido. Los apartados son los de siempre (cada constructor añade el suyo a
        tools_box): aqui se pasan a una hoja cada uno. Los de GENERAL_PARTS van juntos en la de General, cada
        uno con su título y su explicación. El elegido se recuerda al rehacer la pestaña."""
        groups = list(self.tools_box.get_children())
        for g in groups:
            self.tools_box.remove(g)
        order = {t: n for n, (t, _, _) in enumerate(self.TOOLS_SECTIONS)}
        info = {t: (name, ic) for t, name, ic in self.TOOLS_SECTIONS}

        def title_of(g):
            for w in self.nv_walk(g):
                if isinstance(w, Gtk.Label) and w.get_style_context().has_class("grupo-titulo"):
                    return w.get_label()
            return ""
        found = []
        parts = {}
        for n, g in enumerate(groups):
            t = title_of(g) or "Otros"
            if t in self.GENERAL_PARTS and t not in parts:
                parts[t] = g
            else:
                found.append((t, n, g))
        self.tools_parts = parts
        if parts:
            gen = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=30)
            for t in self.GENERAL_PARTS:
                g = parts.get(t)
                if g is None:
                    continue
                # (su explicación, a la vista debajo de su título, en lugar del símbolo de información)
                tlbl = next((w for w in self.nv_walk(g) if isinstance(w, Gtk.Label)
                             and w.get_style_context().has_class("grupo-titulo")), None)
                head = tlbl.get_parent() if tlbl is not None else None
                for c in head.get_children() if head is not None else []:
                    if isinstance(c, Gtk.EventBox) and c.get_tooltip_text():
                        desc = label(c.get_tooltip_text(), "dim-label", "subtitulo", xalign=0, wrap=True)
                        c.set_no_show_all(True)
                        c.hide()
                        g.pack_start(desc, False, False, 0)
                        g.reorder_child(desc, 1)
                        break
                gen.pack_start(g, False, False, 0)
            found.append(("Actualizaciones", -1, gen))
        found.sort(key=lambda x: (order.get(x[0], len(order)), x[1]))
        stack = Gtk.Stack(vhomogeneous=False, hhomogeneous=False, hexpand=True,
                          transition_type=Gtk.StackTransitionType.NONE)
        nav = css(Gtk.ListBox(valign=Gtk.Align.START), "nv-nav", "nv-subnav")
        rows = {}
        self.tools_desc = {"Actualizaciones": self.GENERAL_DESC}
        self.tools_extra = {}
        for title, _n, g in found:
            if title in rows:
                continue
            # (su nombre va en el título grande de arriba: aquí, sin repetirlo; su explicación, debajo de él.
            # General no: cada uno de sus bloques lleva el suyo)
            tlbl = None if title == "Actualizaciones" else next((w for w in self.nv_walk(g) if isinstance(w, Gtk.Label)
                                                         and w.get_style_context().has_class("grupo-titulo")), None)
            if tlbl is not None:
                head = tlbl.get_parent()
                kids = head.get_children()
                extra = []
                for n, c in enumerate(kids):
                    if c is not tlbl and isinstance(c, Gtk.EventBox) and c.get_tooltip_text():
                        self.tools_desc[title] = c.get_tooltip_text()
                    elif n > kids.index(tlbl):
                        # (lo de detrás del título, como el interruptor del correo, va al lado del título grande)
                        extra.append(c)
                    if c not in extra:
                        c.set_no_show_all(True)
                        c.hide()
                for c in extra:
                    head.remove(c)
                    c.set_valign(Gtk.Align.CENTER)
                    c.set_margin_start(14)
                    c.set_no_show_all(False)
                if extra:
                    self.tools_extra[title] = extra
                head.set_no_show_all(True)
                head.hide()
            stack.add_named(g, title)
            name, ic = info.get(title, (title, "emblem-system-symbolic"))
            row = Gtk.ListBoxRow()
            inner = Gtk.Box(spacing=10)
            inner.pack_start(MonoLogo(ic[5:], 16) if ic.startswith("logo:") else symbol(ic, 16), False, False, 0)
            inner.pack_start(label(name, ellipsize=3), True, True, 0)
            row.add(inner)
            row.section = title
            nav.add(row)
            rows[title] = row

        def picked(_lb, row):
            if row is not None:
                self.tools_section = row.section
                self.tools_last[config_tab_of(row.section)] = row.section
                stack.set_visible_child_name(row.section)
                self.nv_tools_title()
        nav.connect("row-selected", picked)

        # (el título de su grupo, TOOLS_GROUPS, encima del primero de cada grupo que se ve: GTK pasa en before el de
        # encima que se ve, así que vale igual para Ajustes que para Mantenimiento)
        def header(row, before):
            g = self.TOOLS_GROUPS.get(row.section, "")
            if not g or (before is not None and self.TOOLS_GROUPS.get(before.section, "") == g):
                row.set_header(None)
                return
            h = label(g, "nv-seccion", xalign=0, margin_start=12, margin_top=4 if before is None else 16, margin_bottom=2)
            h.show()
            row.set_header(h)
        nav.set_header_func(header)
        if not hasattr(self, "tools_last"):
            self.tools_last = {}
        for w in self.tools_side.get_children():
            w.destroy()
        nav.set_margin_top(12)
        self.tools_side.pack_start(nav, False, False, 0)
        self.tools_side.show_all()
        self.tools_box.pack_start(stack, True, True, 0)
        self.tools_nav = rows
        stack.show_all()
        # (la de la pestaña abierta, Ajustes o Mantenimiento, con sus apartados)
        tab = getattr(self, "tools_tab", None) or config_tab_of(getattr(self, "tools_section", None))
        self.nv_tools_group(tab)

    def nv_tools_group(self, tab):
        """Ajustes o Mantenimiento: en la columna de los apartados, solo los suyos (config_tab_of), con los títulos de
        sus grupos, y abierto el último que se miró en ella (o el apartado pedido con nv_tools_show, o el primero)."""
        self.tools_tab = tab
        rows = getattr(self, "tools_nav", None)
        if not rows:
            return
        mine = [t for t, row in rows.items() if config_tab_of(t) == tab]
        for t, row in rows.items():
            row.set_visible(t in mine)
        next(iter(rows.values())).get_parent().invalidate_headers()
        last = getattr(self, "tools_last", {})
        sec = getattr(self, "tools_section", None)
        want = sec if config_tab_of(sec) == tab and sec in mine else last.get(tab)
        if want not in mine:
            nav = next(iter(rows.values())).get_parent()
            want = next((r.section for r in nav.get_children() if r.section in mine), None)
        if want:
            row = rows[want]
            row.get_parent().select_row(row)

    def nv_tools_title(self):
        """El título grande de Configuración: el del apartado abierto (su icono, su nombre y su explicación)."""
        parts = getattr(self, "tools_title", None)
        sec = getattr(self, "tools_section", None)
        if not parts or not sec:
            return
        tl, title_lbl, sub_lbl = parts
        info = {t: (name, ic) for t, name, ic in self.TOOLS_SECTIONS}
        name, ic = info.get(sec, (sec, "emblem-system-symbolic"))
        if not tl.get_children():
            return
        old = tl.get_children()[0]
        tl.remove(old)
        old.destroy()
        new = MonoLogo(ic[5:], 26) if ic.startswith("logo:") else symbol(ic, 26)
        tl.pack_start(new, False, False, 0)
        tl.reorder_child(new, 0)
        new.show()
        title_lbl.set_label(name)
        sub_lbl.set_label(getattr(self, "tools_desc", {}).get(sec) or "")
        # (lo que iba al lado del título del apartado: el de antes sale y entra el del abierto)
        for c in tl.get_children()[2:]:
            tl.remove(c)
        for c in getattr(self, "tools_extra", {}).get(sec, []):
            tl.pack_start(c, False, False, 0)
            c.show_all()

    # Administrador de pruebas (nexum admin-pruebas): la cuenta con la que el botón Panel entra en WordPress y
    # PrestaShop. La ventana lee el ajuste (test_admin_conf) y lo guarda con la orden, con la contraseña por la
    # entrada: así no sale en la línea de órdenes, ni en ps ni en el registro de tareas
    def nv_admin_who(self):
        """El administrador de pruebas de ahora, para los textos: su correo (y la contraseña, si es local)."""
        mail, _password, own = test_admin_conf()
        return "%s, con tu contraseña de Ajustes" % mail if own else "local@local.test, contraseña local"

    def nv_admin_tools(self):
        """Configuración, Administrador de pruebas: su correo (que es también el usuario) y su contraseña, con un
        ojo para verla, «Guardar» y «Volver a local@local.test»."""
        mail, password, own = test_admin_conf()
        box, lb = tile_group("Administrador de pruebas",
                             "La cuenta con la que el botón «Panel» entra en el panel de WordPress y en el de "
                             "PrestaShop de tus proyectos. Nexum la crea, con rol de administrador, al cargar una "
                             "BBDD, y nunca va en las copias que descargas ni en las que exportas.")
        self.tools_box.pack_start(box, False, False, 0)
        now = ActionRow("Ahora", "%s (el tuyo)" % mail if own else
                        "local@local.test con la contraseña local (el de siempre: no has puesto otro)")
        now.add_prefix(symbol("avatar-default-symbolic", 18))
        lb.add(now)
        row = ActionRow("Correo (usuario)", "Mejor uno que no sea de verdad, como ana@local.test")
        entry_mail = Gtk.Entry(text=mail if own else "", width_chars=26, placeholder_text="ana@local.test",
                               input_purpose=Gtk.InputPurpose.EMAIL)
        row.add_suffix(entry_mail)
        lb.add(row)
        row = ActionRow("Contraseña", "De 4 a 64 letras sin tildes, números o %s" % TEST_ADMIN_PASS_CHARS)
        entry_pass = Gtk.Entry(text=password if own else "", width_chars=26, visibility=False,
                               input_purpose=Gtk.InputPurpose.PASSWORD, placeholder_text="Contraseña")
        entry_pass.set_icon_from_icon_name(Gtk.EntryIconPosition.SECONDARY, "view-reveal-symbolic")
        entry_pass.set_icon_tooltip_text(Gtk.EntryIconPosition.SECONDARY, "Mostrar la contraseña")

        def peek(e, _pos, _ev):
            on = not e.get_visibility()
            e.set_visibility(on)
            e.set_icon_from_icon_name(Gtk.EntryIconPosition.SECONDARY,
                                      "view-conceal-symbolic" if on else "view-reveal-symbolic")
            e.set_icon_tooltip_text(Gtk.EntryIconPosition.SECONDARY,
                                    "Ocultar la contraseña" if on else "Mostrar la contraseña")
        entry_pass.connect("icon-press", peek)
        row.add_suffix(entry_pass)
        lb.add(row)
        row = ActionRow("Guardar los cambios", "Sin espacios, comillas, \\, $ ni `. Las BBDD ya cargadas no cambian: se pone al "
                        "cargar una BBDD o al pulsar «Panel» en el proyecto")
        row.subtitle.set_ellipsize(0)
        row.subtitle.set_line_wrap(True)
        save = css(Gtk.Button(label="Guardar", sensitive=False), "verde")
        reset = Gtk.Button(label="Volver a local@local.test", sensitive=own,
                           tooltip_text="Vuelve a local@local.test con la contraseña local (los correos de antes "
                                        "tampoco van en las copias)")
        row.add_suffix(reset)
        row.add_suffix(save)
        lb.add(row)
        warn = label("", "nv-chico", "nv-correo-aviso", wrap=True, margin_top=6)
        warn.set_no_show_all(True)
        box.pack_start(warn, False, False, 0)
        notes = css(Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE, margin_top=14), "caja")
        for ic, title, text in (
                ("security-high-symbolic", "Una cuenta de verdad no se toca",
                 "Si una BBDD ya tiene un usuario de verdad con ese correo (sin la marca de Nexum), no se cambia ni "
                 "su contraseña ni su rol: ahí no se crea el de pruebas y se avisa. Elige otro correo."),
                ("document-save-symbolic", "Fuera de las copias",
                 "Al descargar una BBDD o exportar un proyecto se quita el de ahora, local@local.test y los que "
                 "hayas puesto antes, solo si llevan la marca de Nexum.")):
            r = ActionRow(title, text)
            r.add_prefix(symbol(ic, 18))
            r.subtitle.set_ellipsize(0)
            r.subtitle.set_line_wrap(True)
            r.subtitle.set_xalign(0)
            notes.add(r)
        box.pack_start(notes, False, False, 0)

        def problem():
            m, pw = entry_mail.get_text().strip(), entry_pass.get_text()
            if not m and not pw:
                return "Escribe el correo y la contraseña"
            if not test_admin_mail_ok(m):
                return "El correo no vale: solo letras sin tildes, números y . _ % + - con forma de correo " \
                       "(ana@local.test), hasta 60 caracteres"
            if m.lower() == "local@local.test":
                return "local@local.test es el de siempre: para volver a él, «Volver a local@local.test»"
            if not test_admin_pass_ok(pw):
                return "La contraseña no vale: de 4 a 64 letras sin tildes, números o " + TEST_ADMIN_PASS_CHARS
            return ""

        def changed(*_):
            m, pw = entry_mail.get_text().strip(), entry_pass.get_text()
            bad = problem() if (m or pw) else ""
            warn.set_label(bad)
            warn.set_visible(bool(bad) and bool(m and pw))
            busy_guard(save, self.busy).set_sensitive(not bad and (m, pw) != ((mail, password) if own else ("", "")))
        entry_mail.connect("changed", changed)
        entry_pass.connect("changed", changed)

        def done(rc, out):
            lines = [l for l in out.strip().splitlines() if l.strip() and not l.startswith("  [")]
            if rc != 0:
                warn.set_label(lines[-1] if lines else "No se ha podido guardar")
                warn.set_visible(True)
                return False
            self.toast(lines[0] if lines else "Guardado")
            self.build_tools()
            return False

        def on_save(*_):
            if problem():
                return
            if SIMULATE:
                self.toast("Simulación: no se guarda nada (el administrador de pruebas sigue igual)")
                return
            run_quick_input(["admin-pruebas", entry_mail.get_text().strip(), "-"], entry_pass.get_text() + "\n", done)

        def on_reset(*_):
            if SIMULATE:
                self.toast("Simulación: no se guarda nada (el administrador de pruebas sigue igual)")
                return
            run_quick(["admin-pruebas", "--quitar"], done)
        save.connect("clicked", on_save)
        reset.connect("clicked", on_reset)
        entry_mail.connect("activate", lambda *_: save.get_sensitive() and on_save())
        entry_pass.connect("activate", lambda *_: save.get_sensitive() and on_save())
        box.show_all()

    # Limpieza (nexum gui-limpieza y limpiar <clave>...): cada cosa, con su título, qué es, dónde está, para qué
    # servía y qué pasa si se limpia, lo que se hace (en la confirmación) y si va marcada de partida. Nada de
    # esto lo necesita un proyecto para funcionar
    CLEAN_ITEMS = [
        ("descargas", "Caché de descargas",
         "Los paquetes de código de PHP, Apache, MariaDB, phpMyAdmin… que el programa descargó para instalar o "
         "actualizar tus versiones de PHP. Están en %s. Solo sirven para no descargarlos otra vez si repites una "
         "instalación (o si la web de donde salen no responde). Las versiones ya instaladas no los usan: si se "
         "limpia, todo sigue igual y la próxima instalación los vuelve a descargar. No toca ningún proyecto."
         % DL_CACHE_DIR,
         "se vacía %s: la próxima instalación lo vuelve a descargar" % DL_CACHE_DIR, True),
        ("copias", "Copias de seguridad",
         "Las copias que guardó el programa cuando se lo pediste («Guardar antes una copia» al borrar, sustituir "
         "o actualizar una BBDD o una versión) y, si lo tienes encendido, las de los ficheros que cambia por su "
         "cuenta (hosts, vhosts…). Están en ~/nexum-backups. Sirven para volver atrás si algo salió mal. Tus "
         "proyectos y sus BBDD de ahora no las usan y siguen igual, pero lo que había antes ya no se podrá "
         "recuperar: por eso va sin marcar.",
         "se borra todo lo de ~/nexum-backups (la carpeta se queda): ya no se podrá volver atrás con ellas", False),
        ("correo", "Correo de pruebas",
         "Los correos que han mandado tus webs locales (formularios, pedidos, contraseñas olvidadas…) y que "
         "Mailpit ha recogido para que no lleguen a nadie: los de su bandeja, en Ajustes, Correo de "
         "pruebas. Solo sirven para ver qué mandaron las webs. Si se limpia, la bandeja se queda vacía y Mailpit "
         "sigue recogiendo los nuevos; las webs no notan nada. Mailpit tiene que estar en marcha (va con la "
         "versión activa).",
         "se vacía la bandeja de Mailpit", False),
        ("registros", "Registros del programa",
         "Lo que el programa ha ido apuntando de sus tareas: las instalaciones y actualizaciones de las versiones "
         "(y lo que dejan las que fallan), el registro de tareas de la ventana, las listas de ficheros de "
         "Actualizar proyecto, los de los servidores de Node parados y el de la ventana. Están en ~/.nexum. Solo sirven para ver qué pasó en una tarea "
         "anterior o buscar por qué falló. Sus ajustes no se tocan, ni lo que esté usando una tarea o un "
         "servidor en marcha: el programa y tus proyectos siguen igual.",
         "se borran los registros de ~/.nexum (no sus ajustes ni lo que esté usando una tarea o un "
         "servidor de Node en marcha)", True),
        ("registros-versiones", "Registros de las versiones",
         "Lo que apunta cada versión de PHP: Apache (las visitas y los errores, también los de cada web), PHP-FPM, "
         "los errores de PHP y MariaDB. Están en la carpeta logs de cada /opt/lampp-<versión> (el de MariaDB, "
         "con sus datos). Sirven para buscar por qué falla una web (Mantenimiento, Registro de "
         "errores). Se vacían, no se borran: Apache, PHP y MariaDB siguen escribiendo en ellos sin pararse. Solo "
         "se pierde lo que decían hasta ahora; las webs y sus BBDD no cambian.",
         "se vacían los registros de Apache, PHP-FPM, PHP y MariaDB de cada versión (siguen en marcha)", True),
        ("caches-proyectos", "Cachés de los proyectos",
         "Las páginas y plantillas que WordPress (wp-content/cache, la de sus plugins de caché) y PrestaShop "
         "(var/cache y las de Smarty) guardan ya preparadas para ir más deprisa, en cada proyecto de %s. Son "
         "solo una copia que se rehace sola: si se limpia, la primera visita a cada página va algo más lenta "
         "mientras se vuelve a crear. Nada más del proyecto se toca: ni sus ficheros, ni sus imágenes, ni su "
         "BBDD." % ("/opt/htdocs" if DEMO else HTDOCS),
         "se vacían las cachés de los proyectos de %s (se rehacen solas)" % ("/opt/htdocs" if DEMO else HTDOCS), True),
        ("temporales", "Temporales",
         "Ficheros y carpetas de trabajo que dejan las tareas del programa cuando se cortan a medias (una "
         "descarga, el volcado de una BBDD que se iba a cargar, la lista de imágenes de una tienda…), en /tmp y "
         "en ~/.nexum. Ya no sirven para nada. Solo se borra lo que lleva más de un día sin cambiar y "
         "no está usando ningún programa (un MariaDB temporal en marcha, por ejemplo, se deja). No afecta a "
         "ningún proyecto ni a ninguna versión.",
         "se borran los temporales del programa de más de un día que nada usa", True),
        ("sesiones", "Sesiones de PHP",
         "Los ficheros con los que PHP recuerda quién ha entrado en una web local: tu sesión en phpMyAdmin y la "
         "de las webs o plugins que usan las sesiones de PHP (WordPress y PrestaShop guardan la suya en una "
         "cookie: esa no se cierra). Están en la carpeta temp de cada versión y en /tmp. Si se limpian, esas "
         "sesiones se cierran y hay que volver a entrar; las webs, sus ficheros y sus BBDD no cambian. Va sin "
         "marcar para no cerrarte nada sin querer.",
         "se borran las sesiones de PHP: hay que volver a entrar en phpMyAdmin y en lo que las use", False)]

    def nv_clean_tools(self):
        """Configuración, Limpieza: lo que Nexum va dejando con el uso, cada cosa con lo que ocupa y su casilla;
        arriba, el total, y debajo «Limpiar lo marcado…». Se mide por detrás (gui-limpieza): hasta entonces,
        «Midiendo…». Las casillas se recuerdan mientras la ventana está abierta."""
        box, lb = tile_group("Limpieza", "Lo que Nexum va dejando con el uso y se puede borrar para recuperar "
                             "espacio. Ningún proyecto ni ninguna versión de PHP lo necesita para funcionar: cada "
                             "cosa dice qué es y qué pasa si se limpia. Lo que se limpia no se puede recuperar: no se "
                             "hacen copias.")
        total = ActionRow("Lo que se puede limpiar", "Midiendo…")
        total.add_prefix(icon("edit-clear-all-symbolic", 18))
        lb.add(total)
        marks = getattr(self, "clean_marks", None)
        if marks is None:
            marks = self.clean_marks = {k: on for k, _t, _d, _s, on in self.CLEAN_ITEMS}
        sizes = {}
        rows = {}
        btn = css(Gtk.Button(label="Limpiar lo marcado…", halign=Gtk.Align.END, margin_top=12, sensitive=False),
                  "destructive-action")

        def picked():
            return [k for k, *_r in self.CLEAN_ITEMS if marks.get(k) and sizes.get(k, (0, 0))[1] > 0]

        def update():
            keys = picked()
            busy_guard(btn, self.busy).set_sensitive(bool(keys))
            if sizes:
                all_b = sum(b for b, n in sizes.values() if n)
                sel = sum(sizes[k][0] for k in keys)
                total.subtitle.set_label("Total: %s · marcado: %s" % (fmt_size(all_b), fmt_size(sel)) if all_b
                                         else "Total: nada que limpiar")

        def toggled(w, key):
            marks[key] = w.get_active()
            update()
        for key, title, desc, _step, _on in self.CLEAN_ITEMS:
            row = ActionRow(title, desc)
            row.subtitle.set_ellipsize(0)
            row.subtitle.set_line_wrap(True)
            row.subtitle.set_xalign(0)
            size = label("…", "dim-label", width_chars=22, xalign=1)
            chk = Gtk.CheckButton(active=marks.get(key, False), valign=Gtk.Align.CENTER, sensitive=False)
            chk.connect("toggled", toggled, key)
            row.add_suffix(size)
            row.add_suffix(chk)
            lb.add(row)
            rows[key] = (size, chk)
        btn.connect("clicked", lambda *_: self.nv_clean_run(dict(sizes), picked()))
        box.pack_start(btn, False, False, 0)
        self.tools_box.pack_start(box, False, False, 0)
        box.show_all()

        def got(rc, out):
            # (si Configuración se ha rehecho mientras tanto, estas filas ya no están en la ventana)
            if total.subtitle.get_toplevel() is not self.win:
                return False
            for f in parse_lines(out):
                if f[0] == "L" and len(f) >= 4 and f[2].isdigit() and f[3].isdigit():
                    sizes[f[1]] = (int(f[2]), int(f[3]))
            for key, (size, chk) in rows.items():
                b, n = sizes.get(key, (0, 0))
                size.set_label("%s · %s" % (fmt_size(b), plural(n, "fichero", "ficheros")) if n else "Vacío")
                busy_guard(chk, self.busy).set_sensitive(n > 0)
            if not sizes:
                total.subtitle.set_label("No se ha podido medir: %s" % (out.strip().splitlines() or ["sin respuesta"])[-1])
            update()
            return False
        run_quick(["gui-limpieza"], got)

    def nv_clean_run(self, sizes, keys):
        """«Limpiar lo marcado…»: confirma con lo que se va a hacer, numerado, y el aviso en rojo, y lanza
        limpiar <claves> como tarea; al acabar, se vuelve a medir."""
        if not keys:
            return
        info = {k: (t, step) for k, t, _d, step, _on in self.CLEAN_ITEMS}
        steps = ["%s (%s · %s): %s." % (info[k][0], fmt_size(sizes[k][0]), plural(sizes[k][1], "fichero", "ficheros"),
                                        info[k][1]) for k in keys]
        warn = label("Lo que se limpia no se puede recuperar: no se hacen copias.", "aviso-rojo", wrap=True,
                     max_width_chars=60, xalign=0)
        if not confirm(self.win, "¿Limpiar lo marcado?",
                       "Si algo es del administrador (lo de root), se pide su contraseña.", "Limpiar",
                       destructive=True, extra=warn, steps=steps):
            return
        self.run_task("Limpiando", ["limpiar"] + keys, done_text="Limpieza terminada",
                      on_done=lambda *_: self.build_tools())

    def nv_tools_show(self, section):
        """Abre Configuración en ese apartado (su título, como en TOOLS_SECTIONS). Uno de los bloques de Actualizaciones
        (GENERAL_PARTS): Actualizaciones, con ese bloque arriba."""
        part = section if section in self.GENERAL_PARTS else None
        if part:
            section = "Actualizaciones"
        self.tools_section = section
        self.show_tab(config_tab_of(section))
        row = getattr(self, "tools_nav", {}).get(section)
        if row is not None and row.get_parent() is not None:
            row.get_parent().select_row(row)
        if part:
            GLib.timeout_add(120, self.nv_tools_scroll, part)

    def nv_tools_scroll(self, part):
        """Desplaza Configuración hasta ese bloque de General."""
        g = getattr(self, "tools_parts", {}).get(part)
        adj = self.page_tools.get_vadjustment() if hasattr(self.page_tools, "get_vadjustment") else None
        if g is None or adj is None or g.get_toplevel() is not self.win:
            return False
        pos = g.translate_coordinates(self.tools_box, 0, 0)
        if pos is not None:
            adj.set_value(max(0, min(pos[1] - 12, adj.get_upper() - adj.get_page_size())))
        return False

    def nv_tasks_tools(self):
        """Sistema, Registro de tareas: las tareas que ha lanzado la ventana (las TASKS_KEEP
        últimas de TASKS_DIR), cada una con su fecha y cómo acabó; al pulsarla, entera."""
        # (en la demostración, la de siempre: la de verdad es la de su carpeta de ejemplo)
        home = os.path.expanduser("~")
        where = "~/.nexum/tareas" if DEMO else "~" + TASKS_DIR[len(home):] \
            if TASKS_DIR.startswith(home + os.sep) else TASKS_DIR
        box, lb = tile_group("Registro de tareas",
                             "Cada tarea que lanza la ventana (instalar, activar, arrancar, copiar una BBDD, limpiar…) "
                             "guarda aquí su registro entero: la orden de nexum que se ha ejecutado, todo lo que ha "
                             "dicho, lo mismo que en su ventana, y cómo acabó. Se guardan las %d últimas en %s, solo "
                             "para ti; las contraseñas y los tokens no se escriben." % (TASKS_KEEP, where))
        # (con más de TASKS_VISIBLE, la lista se desplaza dentro de su recuadro: se ven esas y el resto, con su barra)
        parent = lb.get_parent()
        pos = parent.get_children().index(lb) if isinstance(parent, Gtk.Box) else None
        parent.remove(lb)
        self.tasks_sw = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER, propagate_natural_height=True,
                                           max_content_height=TASKS_VISIBLE * 58)
        self.tasks_sw.add(lb)
        # (el alto, con las filas ya en la ventana: medidas fuera de ella, sin su estilo, salen más bajas)
        lb.connect("size-allocate", lambda *_: GLib.idle_add(self.nv_tasks_fit))
        self.tasks_sw.connect("map", lambda *_: GLib.idle_add(self.nv_tasks_fit))
        if pos is None:
            parent.add(self.tasks_sw)
        else:
            parent.pack_start(self.tasks_sw, False, False, 0)
            parent.reorder_child(self.tasks_sw, pos)
        self.tasks_lb = lb
        self.tasks_line = Gtk.Box(spacing=8, halign=Gtk.Align.END, margin_top=6)
        box.pack_start(self.tasks_line, False, False, 0)
        self.tools_box.pack_start(box, False, False, 0)
        self.nv_tasks_fill()
        box.show_all()

    def nv_tasks_fill(self):
        """Las filas del registro de tareas, todas (se ven TASKS_VISIBLE: el resto, desplazando la lista), con «Vaciar el
        registro…», «Abrir la carpeta» y «Abrir las listas de ficheros». Se rehacen al empezar y al acabar cada tarea."""
        lb, line = getattr(self, "tasks_lb", None), getattr(self, "tasks_line", None)
        if lb is None or line is None:
            return
        clear(lb)
        clear(line)
        logs = task_logs()
        marks = {"ok": ("object-select-symbolic", "punto-verde", "Terminada bien"),
                 "error": ("dialog-error-symbolic", "error", "Ha fallado"),
                 "cancel": ("process-stop-symbolic", "dim-label", "Cancelada"),
                 "run": ("media-playback-start-symbolic", "dim-label", "En marcha")}
        if not logs:
            row = ActionRow("Todavía no hay ninguna tarea", "Cada tarea que lances desde la ventana se guarda aquí")
            row.add_prefix(icon("document-open-recent-symbolic", 18))
            lb.add(row)
        for e in logs:
            ic, cls, tip = marks[e["state"]]
            row = ActionRow(e["title"], "%s  ·  %s" % (e["when"], e["result"]), activatable=True)
            mark = css(icon(ic, 18), cls)
            mark.set_tooltip_text(tip)
            row.add_prefix(mark)
            row.set_tooltip_text(e["command"])
            row.on_activate = lambda p=e["path"]: self.nv_task_log_show(p)
            b = Gtk.Button(label="Ver", valign=Gtk.Align.CENTER)
            b.connect("clicked", lambda _b, p=e["path"]: self.nv_task_log_show(p))
            row.add_suffix(b)
            lb.add(row)
        done = [e for e in logs if e["state"] != "run"]
        empty = css(Gtk.Button(label="Vaciar el registro…", sensitive=bool(done)), "destructive-action")
        empty.connect("clicked", lambda *_: self.nv_tasks_empty())
        line.pack_start(empty, False, False, 0)
        folder = Gtk.Button(label="Abrir la carpeta")
        folder.connect("clicked", lambda *_: (task_log_dir(), self.open_uri(GLib.filename_to_uri(TASKS_DIR))))
        line.pack_start(folder, False, False, 0)
        # (1.60.20) las listas enteras de ficheros de Actualizar proyecto, a un clic
        lists = Gtk.Button(label="Abrir las listas de ficheros", tooltip_text=LISTS_DIR)
        lists.connect("clicked", lambda *_: self.nv_lists_open())
        line.pack_start(lists, False, False, 0)
        lb.show_all()
        line.show_all()

        self.nv_tasks_fit()

    def nv_lists_open(self):
        """La carpeta de las listas de ficheros (~/nexum-listas), creándola si aún no hay ninguna."""
        try:
            os.makedirs(LISTS_DIR, mode=0o700, exist_ok=True)
        except OSError:
            pass
        self.open_uri(GLib.filename_to_uri(LISTS_DIR))

    def nv_tasks_fit(self):
        """El alto de la lista: el justo de sus TASKS_VISIBLE primeras filas (con menos, el de las que haya). Con las filas ya
        colocadas, el que tienen en la ventana; antes, el que piden. Se mira al rellenarla, al enseñarla y al
        recolocarla, y solo se cambia si es otro (no se repite sin fin)."""
        sw, lb = getattr(self, "tasks_sw", None), getattr(self, "tasks_lb", None)
        if sw is None or lb is None:
            return False
        rows = lb.get_children()[:TASKS_VISIBLE]
        placed = lb.get_mapped() and all(r.get_allocated_height() > 1 for r in rows)
        h = sum(r.get_allocated_height() if placed else r.get_preferred_height()[1] for r in rows)
        # (nunca menos de 3 filas de las de siempre, aunque se midan mal)
        h = max(h, min(len(rows), 3) * 54)
        if h > 0 and abs(sw.get_max_content_height() - h) > 1:
            # (GTK no quiere el mínimo por encima del máximo: primero el que deja sitio)
            if h > sw.get_max_content_height():
                sw.set_max_content_height(h)
                sw.set_min_content_height(h)
            else:
                sw.set_min_content_height(h)
                sw.set_max_content_height(h)
        return False

    def nv_tasks_empty(self):
        """«Vaciar el registro…»: borra los registros de las tareas que ya han acabado (el de una en marcha se
        queda), sin seguir enlaces."""
        done = [e for e in task_logs() if e["state"] != "run"]
        if not done or not confirm(
                self.win, "¿Vaciar el registro de tareas?",
                "Las tareas en marcha se quedan. Lo borrado no se puede recuperar.", "Vaciar", destructive=True,
                steps=["Se borran los registros de %s de %s." % (plural(len(done), "tarea", "tareas"),
                                                                  "~/.nexum/tareas")]):
            return
        # (en simulación no se borra nada: solo se dice lo que se haría)
        if SIMULATE:
            self.toast("[simulación] se borrarían los registros de %s" % plural(len(done), "tarea", "tareas"))
            return
        n = 0
        for e in done:
            try:
                if not os.path.islink(e["path"]):
                    os.unlink(e["path"])
                    n += 1
            except OSError:
                pass
        self.toast("Registro de tareas vaciado: %s" % plural(n, "tarea borrada", "tareas borradas"))
        self.nv_tasks_fill()

    def nv_task_log_show(self, path):
        """Una tarea del registro, entera: su orden y toda su salida, con «Copiar» y «Abrir la carpeta»."""
        got = task_log_read(path)
        if got is None:
            message(self.win, "No se ha podido leer el registro de la tarea", path, Gtk.MessageType.ERROR)
            return
        head, text = got
        shown = {"text": text}
        dlg = Gtk.Dialog(title=head.get("Tarea", "Tarea"), transient_for=self.win, modal=True, use_header_bar=True)
        dlg.set_default_size(980, 640)
        hb = dlg.get_header_bar()
        hb.set_subtitle("%s  ·  %s" % (head.get("Fecha", ""), head.get("Resultado", "")))
        copy = Gtk.Button(label="Copiar")

        def on_copy(*_):
            Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text(lists_clean(shown["text"]), -1)
            copy.set_label("Copiado")
            GLib.timeout_add(2000, lambda: copy.set_label("Copiar") and False)
        copy.connect("clicked", on_copy)
        hb.pack_end(copy)
        folder = Gtk.Button(label="Abrir la carpeta")
        folder.connect("clicked", lambda *_: self.open_uri(GLib.filename_to_uri(os.path.dirname(path))))
        hb.pack_end(folder)
        view = css(Gtk.TextView(editable=False, monospace=True, cursor_visible=False, wrap_mode=Gtk.WrapMode.WORD_CHAR,
                                left_margin=14, right_margin=14, top_margin=10, bottom_margin=10), "log", "nv-consola")
        lists_insert(view.get_buffer(), view.get_buffer().get_start_iter(), text)
        link_lists(view, self.open_uri)
        sw = css(Gtk.ScrolledWindow(vexpand=True), "nv-consola-marco")
        sw.add(view)
        dlg.get_content_area().add(sw)

        # Una tarea en marcha va guardando su salida: se vuelve a leer cada pocos segundos (abajo del
        # todo si se estaba viendo el final) hasta que acaba o se cierra esta ventana
        def refresh():
            if not dlg.get_visible():
                return False
            got = task_log_read(path)
            if got is None:
                return False
            head, text = got
            hb.set_subtitle("%s  ·  %s" % (head.get("Fecha", ""), head.get("Resultado", "")))
            if text != shown["text"]:
                adj = sw.get_vadjustment()
                at_end = adj.get_value() >= adj.get_upper() - adj.get_page_size() - 40
                shown["text"] = text
                buf = view.get_buffer()
                buf.set_text("")
                lists_insert(buf, buf.get_start_iter(), text)
                if at_end:
                    GLib.idle_add(lambda: adj.set_value(adj.get_upper() - adj.get_page_size()) and False)
            return head.get("Resultado", "").startswith("En marcha")
        if head.get("Resultado", "").startswith("En marcha"):
            GLib.timeout_add_seconds(TASK_LOG_LIVE, refresh)
        dlg.show_all()
        run_dialog(dlg)
        dlg.destroy()

    def nv_components_tools(self):
        """Configuración, Parches nuevos: lo que tiene un parche publicado (cada versión de PHP con su
        Apache, MariaDB, phpMyAdmin…, Docker y sus imágenes, Node, Mailpit, cloudflared y Nginx) y «Actualizar todo»."""
        box, lb = tile_group("Parches nuevos",
                             "Los parches de seguridad de todo lo que usa Nexum: cada versión de PHP (PHP, Apache, "
                             "MariaDB, ProFTPD, Perl y phpMyAdmin, frente a lo último de su rama), Docker (sus "
                             "paquetes de Ubuntu) y sus imágenes (las MariaDB comunes, phpMyAdmin y PHP, frente a "
                             "Docker Hub), los Node que ha descargado Nexum (frente a lo último de su rama), Mailpit, "
                             "cloudflared y Nginx. Se busca al abrir la ventana el primer arranque del día y cada pocos "
                             "arranques. Las versiones de PHP se rehacen (la de ahora sigue funcionando mientras se "
                             "compila); los contenedores de Docker se rehacen en unos segundos, con sus BBDD. Antes de "
                             "poner Docker al día se hace una copia de todas sus BBDD en ~/nexum-backups.")
        row = ActionRow("Componentes", "Buscando parches nuevos…")
        row.add_prefix(icon("software-update-available-symbolic", 18))
        row.wide = True
        lb.add(row)
        self.tools_box.pack_start(box, False, False, 0)
        self.tools_box.reorder_child(box, 1)
        box.show_all()
        cached = getattr(self, "components", None)
        if cached is not None:
            self.nv_components_fill(row, cached)
        else:
            run_quick(["componentes"], lambda rc, out: (self.nv_components_got(out, row), False)[1])

    def nv_components_got(self, out, row=None):
        res = {"items": [], "notes": [], "errors": [], "n": 0}
        for f in parse_lines(out):
            if f[0] == "L" and len(f) >= 5:
                res["items"].append("lampp-%s: %s %s → %s" % (f[1], f[2], f[3], f[4]))
            elif f[0] == "K" and len(f) >= 3:
                res["items"].append("%s (%s): versión nueva en Docker Hub" % (f[1], f[2]))
            elif f[0] == "X" and len(f) >= 4:
                res["items"].append("%s: %s → %s" % (f[1], f[2], f[3]))
            elif f[0] == "N" and len(f) >= 4:
                res["notes"].append("%s %s publicado (Nexum pone el %s hasta que lo traiga una versión suya)"
                                    % (f[1], f[3], f[2]))
            elif f[0] == "E" and len(f) >= 2:
                res["errors"].append(f[1])
            elif f[0] == "S" and len(f) >= 2 and f[1].isdigit():
                res["n"] = int(f[1])
        self.components = res
        self.nv_warn_refresh()
        # (si Configuración se ha rehecho mientras tanto, esa fila ya no está en la ventana)
        if row is not None and row.subtitle.get_toplevel() is self.win:
            self.nv_components_fill(row, res)
        return res

    def nv_components_fill(self, row, res):
        if res["items"]:
            text = "\n".join("• " + i for i in res["items"])
        elif res["errors"]:
            text = "No se ha podido consultar: %s" % ", ".join(res["errors"])
        else:
            text = "Todo al día: no hay parches nuevos."
        if res["items"] and res["errors"]:
            text += "\n(No se ha podido consultar: %s)" % ", ".join(res["errors"])
        if res["notes"]:
            text += "\n" + "\n".join("· " + n for n in res["notes"])
        row.subtitle.set_label(text)
        for ch in row.suffix.get_children():
            row.suffix.remove(ch)
        b = busy_guard(Gtk.Button(label="Buscar de nuevo", valign=Gtk.Align.CENTER), self.busy)
        b.connect("clicked", lambda *_: (setattr(self, "components", None), self.build_tools()))
        row.add_suffix(b)
        if res["items"]:
            b = css(busy_guard(Gtk.Button(label="Actualizar todo (%d)" % len(res["items"]), valign=Gtk.Align.CENTER), self.busy), "verde")
            b.connect("clicked", lambda *_: self.nv_components_update(res))
            row.add_suffix(b)
        row.suffix.show_all()

    def nv_components_update(self, res, ask=True):
        extra = copy_check(UPDATE_COPY_WARN) if ask else None
        if ask and not confirm(self.win, "¿Actualizar todo?",
                               "Las versiones de PHP se rehacen con lo último de su rama (varios minutos; la de "
                               "ahora sigue funcionando mientras se compila). Los contenedores de Docker en marcha se "
                               "rehacen en unos segundos: sus BBDD y su configuración no cambian."
                               + (" Antes de poner Docker al día se copian todas sus BBDD en ~/nexum-backups (si la "
                                  "copia falla, Docker no se toca)." if any(i.startswith(("docker.io:", "docker-compose-v2:",
                                                                                         "rootlesskit:")) for i in res["items"]) else ""),
                               "Actualizar todo",
                               steps=res["items"], extra=extra):
            return
        self.components = None
        self.run_task("Actualizando los componentes",
                      ["componentes-actualizar"] + (["--copia"] if extra is not None and extra.wanted else []),
                      progress=True,
                      reload_branches=True, done_text="Componentes al día",
                      on_done=lambda *_: self.build_tools())

    def nv_components_auto(self):
        """Al abrir (cuando toca buscar una versión nueva del programa): si algo tiene un parche nuevo,
        se dice y se ofrece actualizarlo todo."""
        def got(_rc, out):
            res = self.nv_components_got(out)
            # (sin preguntar: el aviso de arriba lo dice, y se puede dejar para luego)
            if res["items"] and not updates_ignored(res["items"]):
                self.toast("Hay parches nuevos: míralos en los avisos de arriba")
            return False
        run_quick(["componentes"], got)
        return False

    def nv_warn_refresh(self):
        """Los avisos de arriba: los de las versiones y, si hay parches nuevos que no se han dejado para
        luego, el suyo, el primero."""
        if not hasattr(self, "warn_box"):
            return
        for ch in self.warn_box.get_children():
            if getattr(ch, "nv_updates", False):
                ch.destroy()
        res = getattr(self, "components", None)
        if res and res["items"] and not updates_ignored(res["items"]):
            n = len(res["items"])
            box, lb = group("Hay parches nuevos (%d)" % n, None)
            box.nv_updates = True
            shown = res["items"][:6] + (["…y %d más" % (n - 6)] if n > 6 else [])
            row = ActionRow("Conviene ponerlos: son parches de seguridad",
                            "\n".join("• " + i for i in shown) + "\n\nLo de ahora sigue funcionando mientras se actualiza "
                            "(se puede seguir en segundo plano). Si no quieres cambiar nada, «Ahora no» lo deja hasta "
                            "que salga otro parche; siguen en Mantenimiento, Actualizaciones, Parches nuevos.")
            row.add_prefix(icon("software-update-available-symbolic", 18))
            later = Gtk.Button(label="Ahora no", valign=Gtk.Align.CENTER)
            later.connect("clicked", lambda *_: (self.warn_btn.get_popover().popdown(), updates_ignore(res["items"]),
                                                 self.nv_warn_refresh()))
            row.add_suffix(later)
            go = css(busy_guard(Gtk.Button(label="Actualizar todo", valign=Gtk.Align.CENTER), self.busy), "verde")
            go.connect("clicked", lambda *_: (self.warn_btn.get_popover().popdown(), self.nv_components_update(res)))
            row.add_suffix(go)
            lb.add(row)
            self.warn_box.pack_start(box, False, False, 0)
            self.warn_box.reorder_child(box, 0)
        # (los de más de dos líneas, con sus botones debajo: al lado se quedaban en una columna estrecha)
        for w in self.nv_walk(self.warn_box):
            if isinstance(w, ActionRow) and w.suffix.get_children() and w.text_lines() > 2:
                w.suffix_below()
        self.warn_box.show_all()
        n = len(self.warn_box.get_children())
        self.warn_num.set_label(str(n))
        self.warn_btn.set_visible(n > 0)
