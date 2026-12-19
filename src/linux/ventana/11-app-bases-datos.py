class AppBasesDatos:
    """Bases de datos: lista, buscador y cargar el proyecto de una base."""

    # ------------------------------------------------------- bases de datos
    def build_databases(self):
        # El buscador no se redibuja (si no, se perderia lo escrito y el foco al refrescar)
        if getattr(self, "db_dyn", None) is None or self.db_dyn.get_parent() is None:
            clear(self.db_box)
            self.db_box.pack_start(self.build_db_search(), False, False, 0)
            self.db_dyn = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=24)
            self.db_box.pack_start(self.db_dyn, False, False, 0)
        clear(self.db_dyn)
        d = self.data
        box, lb = group("BBDD por versión",
                        "Cada versión tiene su propio MariaDB. No se muestran las BBDD del "
                        "sistema (mysql, phpmyadmin…).")
        if not d["installs"]:
            lb.add(ActionRow("No hay ninguna versión instalada"))
        for inst in d["installs"]:
            folder = inst["folder"]
            dbs = d["dbs"].get(folder, [])
            sub = "MariaDB %s  ·  %s" % (inst["mariadb"], plural(len(dbs), "BBDD",
                                                                 "BBDD"))
            if inst["owner"] != folder:
                sub += "  ·  las de lampp-%s" % inst["owner"]
            exp = ExpanderRow("lampp-%s" % folder, sub,
                              on_toggle=lambda on, f=folder: self.remember("@db" + f, on))
            active = folder == d["active"]
            if active:
                exp.add_title_tag(label("Activa", "texto-activa"))
                pma = Gtk.Button(label="Abrir phpMyAdmin", sensitive=d["running"],
                                 tooltip_text=None if d["running"] else
                                 "La versión activa está parada")
                pma.connect("clicked", lambda *_: self.open_uri("http://127.0.0.1/phpmyadmin/"))
                exp.add_suffix(pma)
                row = ActionRow("Crear BBDD…")
                row.add_prefix(icon("list-add-symbolic"))
                row.set_activatable(True)
                row.on_activate = self.on_create_db
                exp.add_row(row)
            elif not dbs:
                exp.add_row(ActionRow("Sin BBDD propias"))
            # En la activa, punto verde en la BBDD que usa el proyecto cargado
            used = self.loaded_project_db() if active else ""
            for db in dbs:
                row = ActionRow(db, db_date_text(*d["dbdate"].get((folder, db), (0, ""))))
                if active:
                    dot = label("●", "punto-verde")
                    if db == used:
                        x = self.loaded_project_entry()
                        dot.set_tooltip_text("La usa el proyecto cargado%s"
                                             % (" (%s)" % x["name"] if x else ""))
                    else:
                        # (invisible: así los nombres quedan alineados)
                        dot.set_opacity(0)
                    row.add_prefix(dot)
                if d["dbdate"].get((folder, db), (0, ""))[1] == "c":
                    row.subtitle.set_tooltip_text(DB_DATE_HELP)
                if is_ps_db(db):
                    row.add_suffix(self.cache_button(db))
                copy = self.copy_button(db, inst)
                if copy:
                    row.add_suffix(copy)
                row.add_suffix(self.download_button(db, folder))
                if active:
                    b = Gtk.Button(tooltip_text="Borrar la BBDD %s" % db,
                                   relief=Gtk.ReliefStyle.NONE)
                    b.add(icon("user-trash-symbolic"))
                    b.connect("clicked", lambda _b, n=db: self.on_drop_db(n))
                    row.add_suffix(b)
                exp.add_row(row)
            if "@db" + folder in self.expanded:
                exp.set_expanded(True)
            lb.add(exp)
        self.db_dyn.pack_start(box, False, False, 0)
        self.db_box.show_all()
        self.update_db_search()

    def cache_button(self, db):
        """Vaciar var/cache de la tienda PrestaShop de la base (la carpeta la busca el script)."""
        b = busy_guard(Gtk.Button(tooltip_text="Vaciar la caché de %s" % db,
                       relief=Gtk.ReliefStyle.NONE), self.busy)
        b.add(icon("edit-clear-all-symbolic"))
        b.connect("clicked", lambda *_: self.run_task(
            "Vaciando la caché de la tienda de %s" % db, ["vaciar-cache", "--bd", db],
            done_text="Caché vaciada", auto_close=True))
        return b

    def copy_targets(self, db, inst):
        """Versiones a las que se puede copiar la base: las que no comparten las bases con la de
        origen. Las que ya la tienen también (se sustituye, con copia antes si se pide)."""
        return [i for i in self.installs() if i["owner"] != inst["owner"]]

    def has_db(self, folder, db):
        return db in self.data["dbs"].get(folder, [])

    def copy_button(self, db, inst):
        """Copiar la base a otra versión de PHP que no la tenga (para probar el proyecto con ella)."""
        if not self.copy_targets(db, inst):
            return None
        b = busy_guard(Gtk.Button(tooltip_text="Copiar %s a otra versión de PHP" % db,
                       relief=Gtk.ReliefStyle.NONE), self.busy)
        b.add(icon("edit-copy-symbolic"))
        b.connect("clicked", lambda *_: self.on_copy_db(db, inst))
        return b

    def on_copy_db(self, db, inst):
        """Copia la BBDD, con el mismo nombre, de la versión pulsada a otra. Siempre se avisa
        antes. (Copiarla con otro nombre o con otra carpeta: Replicar, en Cargar proyecto.)"""
        targets = self.copy_targets(db, inst)
        if not targets:
            return
        dlg = Gtk.Dialog(title="Copiar BBDD", transient_for=self.win, modal=True, use_header_bar=True)
        dlg.set_default_size(520, -1)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        css(dlg.add_button("Copiar", Gtk.ResponseType.ACCEPT), "verde")
        dlg.set_default_response(Gtk.ResponseType.ACCEPT)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8, margin=24)
        dlg.get_content_area().add(box)
        box.pack_start(css(label("¿A qué versión de PHP copias %s?" % db, wrap=True,
                                 max_width_chars=60), "title-3"), False, False, 0)
        box.pack_start(label("Se copia con el mismo nombre desde lampp-%s, que no se toca. Para "
                             "copiarla con otro nombre o con otra carpeta de proyecto, usa, en "
                             "Proyectos, el + de «Entorno»: «En otra versión de PHP (copiar su BBDD)…»." % inst["folder"],
                             "dim-label", wrap=True, max_width_chars=60), False, False, 0)
        first, radios = None, []
        # (con muchas versiones, la lista va con scroll: el diálogo no crece hasta salirse de la pantalla)
        opts = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        box.pack_start(scroll_list(opts, self.win), False, False, 0)
        # (primero las que no la tienen; dentro, de la más nueva a la más antigua)
        for i in sorted(targets, key=lambda i: (not self.has_db(i["folder"], db), ver_tuple(i["php"])),
                        reverse=True):
            rb = Gtk.RadioButton.new_from_widget(first)
            rb.add(label("PHP %s  (lampp-%s)%s%s" % (
                i["php"], i["folder"], "  ·  la activa" if i["folder"] == self.data["active"] else "",
                "  ·  ya la tiene: se sustituye" if self.has_db(i["folder"], db) else "")))
            first = first or rb
            opt = css(Gtk.Box(), "opcion")
            opt.pack_start(rb, True, True, 0)
            rb.connect("toggled", lambda b, o=opt: (o.get_style_context().add_class("elegida")
                                                     if b.get_active() else
                                                     o.get_style_context().remove_class("elegida")))
            if rb is first:
                css(opt, "elegida")
            radios.append((rb, i))
            opts.pack_start(opt, False, False, 0)
        box.show_all()
        resp = run_dialog(dlg)
        chosen = next((i for rb, i in radios if rb.get_active()), None)
        dlg.destroy()
        if resp != Gtk.ResponseType.ACCEPT or chosen is None:
            return
        # (copiar tu propia BBDD a otra versión: es de confianza, se carga como root, como hasta ahora; los volcados
        # de fuera, con el usuario de su BBDD salvo que se marque «Cargar como root»)
        args = ["copiar-bd", db, inst["folder"], chosen["folder"], "--como-root"]
        dst = chosen["folder"]
        notes = ["Se copia %s de lampp-%s (PHP %s) a lampp-%s (PHP %s), con el mismo nombre. "
                 "La de lampp-%s no se toca." % (db, inst["folder"], inst["php"], dst, chosen["php"],
                                                 inst["folder"])]
        if dst != self.data["active"]:
            notes.append("lampp-%s no es la activa: se arranca su MariaDB solo para la copia y se "
                         "pide la contraseña de administrador." % dst)
        replace = self.has_db(dst, db)
        if replace:
            notes.append("lampp-%s ya tiene una BBDD %s: se pone en su lugar la de lampp-%s. Lo que tuviera "
                         "se pierde, salvo que guardes antes una copia." % (dst, db, inst["folder"]))
            args.append("--sustituir")
        extra = copy_check() if replace else None
        if not confirm(self.win, "¿Sustituir %s en lampp-%s?" % (db, dst) if replace else
                       "¿Copiar %s a lampp-%s?" % (db, dst), "",
                       ("Sustituir en lampp-%s" if replace else "Copiar a lampp-%s") % dst, destructive=replace,
                       steps=notes, extra=extra):
            return
        if extra is not None and extra.wanted:
            args.append("--copia")
        self.run_task("Copiando %s a lampp-%s" % (db, dst), args,
                      done_text="%s copiada a lampp-%s" % (db, dst), auto_close=True)

    # --- Llevar un proyecto a otra versión de PHP: en una sola ventana con sus pasos, como Nuevo proyecto

    RV_STEPS = ["Versión de PHP", "BBDD y código", "Copiar", "Listo"]

    def on_replicate(self, project=None):
        """Un proyecto en otra versión de PHP. Paso 1: de qué versión a cuál, el nombre de su BBDD allí (se propone el de
        la versión de destino: wp_x_8_4 → wp_x_8_5) y la carpeta a la que se vincula (la misma, otra o ninguna). Paso 2,
        opcional: una BBDD de producción más nueva (se carga esa en lugar de copiar la de ahora) y el código de producción.
        Paso 3: la copia (copiar-bd y, con código, actualizar-proyecto), con su avance dentro."""
        if not self.data or not self.projects:
            return
        # (con una copia en marcha, la ventana donde estaba)
        w = getattr(self, "rv", None)
        if w and (w.get("running") or w["win"].get_visible()):
            w["win"].show()
            w["win"].present()
            return
        x = project or self.loaded_project_entry()
        pairs = sorted(self.project_pairs(x), key=lambda c: ver_tuple(c[0]["php"]), reverse=True) if x else []
        if not pairs:
            message(self.win, "No hay BBDD que copiar", "%s no tiene su BBDD en ninguna versión instalada."
                    % (x["name"] if x else "Ningún proyecto elegido:"), Gtk.MessageType.INFO)
            return
        if len({i["owner"] for i in self.installs()}) < 2:
            message(self.win, "No hay otra versión de PHP",
                    "Instala otra versión de PHP (con sus propias BBDD) para llevar el proyecto a ella.",
                    Gtk.MessageType.INFO)
            return
        if self.task_running():
            self.refuse_task()
            return
        self.build_version_wizard(x, pairs)

    def build_version_wizard(self, x, pairs):
        w = {"x": x, "pairs": pairs, "targets": [], "auto": True, "set": False, "sql": "", "code": "", "git": None,
             "running": False, "failed": False}
        self.rv = w
        win = Gtk.Window(title="%s en otra versión de PHP" % x["name"], transient_for=self.win, modal=False)
        win.set_default_size(860, -1)
        w["win"] = win
        # (cerrarla con la copia en marcha solo la esconde: al volver a abrirla sigue donde estaba)
        win.connect("delete-event", lambda *_: (self.version_close(), True)[1])
        outer = css(Gtk.Box(spacing=0, margin=20), "asistente")
        win.add(outer)
        side, w["side"] = self.wizard_side(self.RV_STEPS)
        outer.pack_start(side, False, False, 0)
        outer.pack_start(Gtk.Separator(orientation=Gtk.Orientation.VERTICAL), False, False, 0)
        main = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14, margin_start=20)
        outer.pack_start(main, True, True, 0)
        w["step"] = label("", "asistente-paso", halign=Gtk.Align.START)
        main.pack_start(w["step"], False, False, 0)
        w["stack"] = Gtk.Stack(transition_type=Gtk.StackTransitionType.SLIDE_LEFT_RIGHT, vhomogeneous=False,
                               interpolate_size=True)
        main.pack_start(w["stack"], True, True, 0)
        w["stack"].add_named(self.version_page_php(), "1")
        w["stack"].add_named(self.version_page_extra(), "2")
        w["task_box"] = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        w["stack"].add_named(w["task_box"], "3")
        w["done_box"] = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        w["stack"].add_named(w["done_box"], "4")
        nav = Gtk.Box(spacing=8)
        w["cancel"] = Gtk.Button(label="Cancelar")
        w["cancel"].connect("clicked", lambda *_: self.version_close())
        nav.pack_start(w["cancel"], False, False, 0)
        w["next"] = css(Gtk.Button(label="Siguiente"), "verde")
        w["next"].connect("clicked", lambda *_: self.version_go(1))
        nav.pack_end(w["next"], False, False, 0)
        w["back"] = Gtk.Button(label="Atrás")
        w["back"].connect("clicked", lambda *_: self.version_go(-1))
        nav.pack_end(w["back"], False, False, 0)
        main.pack_start(nav, False, False, 0)
        win.show_all()
        self.version_source()
        self.version_show(1)

    def version_page_php(self):
        """Paso 1: desde qué versión, a cuál, el nombre de la BBDD y la carpeta."""
        w = self.rv
        grid = Gtk.Grid(column_spacing=12, row_spacing=10)

        def field(n, text, widget):
            grid.attach(label(text, "dim-label"), 0, n, 1, 1)
            widget.set_hexpand(True)
            grid.attach(widget, 1, n, 1, 1)
            return widget
        w["from"] = field(0, "Desde", Gtk.ComboBoxText())
        for i, d in w["pairs"]:
            w["from"].append_text("PHP %s  (lampp-%s)  ·  BBDD %s" % (i["php"], i["folder"], d))
        # (la de la versión activa, si la tiene)
        w["from"].set_active(next((n for n, (i, _) in enumerate(w["pairs"]) if i["folder"] == self.data["active"]), 0))
        w["to"] = field(1, "A la versión", Gtk.ComboBoxText())
        w["name"] = field(2, "Nombre de la BBDD", Gtk.Entry(max_length=64))
        w["hint"] = label("", "dim-label", "subtitulo", wrap=True, max_width_chars=60)
        grid.attach(w["hint"], 1, 3, 1, 1)
        w["folder"] = field(4, "Carpeta", Gtk.ComboBoxText())
        w["folder"].append("@ninguna", "— Ninguna: vincúlala después —")
        for f in project_folders():
            w["folder"].append(f, f)
        w["folder"].set_active_id(w["x"]["name"])
        grid.attach(label("La carpeta con la que se carga en esa versión. La versión de origen no se toca.", "dim-label",
                          "subtitulo", wrap=True, max_width_chars=60), 1, 5, 1, 1)
        for c in (w["from"], w["to"], w["folder"]):
            narrow(c, 40)

        def edited(*_):
            if not w["set"]:
                w["auto"] = False
            self.version_check()
        w["from"].connect("changed", lambda *_: self.version_source())
        w["to"].connect("changed", lambda *_: self.version_target())
        w["name"].connect("changed", edited)
        w["name"].connect("activate", lambda *_: w["next"].get_sensitive() and self.version_go(1))
        w["folder"].connect("changed", lambda *_: self.version_check())
        return grid

    def version_page_extra(self):
        """Paso 2, opcional: la BBDD de producción más nueva y el código de producción, con sus casillas y, debajo, lo que
        se va a hacer."""
        w = self.rv
        page = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        w["intro"] = label("", "dim-label", wrap=True, xalign=0, max_width_chars=80)
        page.pack_start(w["intro"], False, False, 0)

        def set_sql(path):
            why = ""
            if path and not (os.path.isfile(path) and path.lower().endswith((".sql", ".gz", ".zip"))):
                why, path = "Tiene que ser .sql, .gz o .zip", ""
            w["sql"] = path
            self.version_check()
            return why

        def set_code(path):
            why = ""
            ok = os.path.isdir(path) or (os.path.isfile(path) and path.lower().endswith(
                (".zip", ".tar", ".tgz", ".tar.gz", ".tar.bz2", ".tar.xz")))
            if path and not ok:
                why, path = "Tiene que ser un .zip, un .tar.gz o una carpeta", ""
            w["code"] = path
            self.version_check()
            return why

        def option(widget):
            # (a la vista solo cuando viene al caso: version_check)
            widget.show_all()
            widget.set_no_show_all(True)
            widget.hide()
            page.pack_start(widget, False, False, 0)
            return widget
        zone, w["put_sql"] = self.nv_drop_zone("BBDD de producción más nueva (opcional)", ".sql, .gz o .zip",
                                               "drive-multidisk-symbolic", [("Elegir fichero…", False)], set_sql)
        page.pack_start(zone, False, False, 0)
        # (un volcado de fuera, con el usuario de su BBDD salvo que se marque; tu propia BBDD, como root)
        w["root"] = option(Gtk.CheckButton(label="Cargar como root (solo volcados de confianza: vistas y rutinas de otros "
                                                 "usuarios)"))
        w["code_zone"], w["put_code"] = self.nv_drop_zone("Código de producción (opcional)", ".zip, .tar.gz o carpeta",
                                                          "folder-symbolic", [("Elegir fichero…", False),
                                                                              ("Elegir carpeta…", True)], set_code)
        page.pack_start(w["code_zone"], False, False, 0)
        modes = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        w["merge"] = Gtk.RadioButton.new_with_label(None, "Fusionar: copia lo que trae y deja lo demás de la carpeta")
        w["over"] = Gtk.RadioButton.new_with_label_from_widget(w["merge"], "Sobrescribir: además borra lo que no traiga")
        w["pull"] = Gtk.CheckButton(label="Hacer git pull antes")
        w["git_note"] = label("", "dim-label", wrap=True, xalign=0, max_width_chars=80)
        for wdg in (w["merge"], w["over"], w["pull"], w["git_note"]):
            modes.pack_start(wdg, False, False, 0)
        w["modes"] = option(modes)
        w["copy"] = option(Gtk.CheckButton(label="Guardar antes una copia de lo que se sustituya en ~/nexum-backups"))
        w["copy_note"] = option(label("Sin copia, lo que se sustituya no se podrá recuperar.", "aviso-rojo", wrap=True,
                                      xalign=0))
        for wdg in (w["over"], w["pull"], w["copy"], w["root"]):
            wdg.connect("toggled", lambda *_: self.version_check())
        w["plan"] = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, margin_top=6)
        page.pack_start(w["plan"], False, False, 0)
        return page

    def version_pick(self):
        """Lo elegido en el paso 1: (versión de origen, su BBDD, la de destino o None, nombre, carpeta o "")."""
        w = self.rv
        src, db = w["pairs"][max(0, w["from"].get_active())]
        n = w["to"].get_active()
        folder = w["folder"].get_active_id()
        return (src, db, w["targets"][n] if 0 <= n < len(w["targets"]) else None, w["name"].get_text().strip(),
                "" if folder in (None, "@ninguna") else folder)

    def version_source(self):
        w = self.rv
        src = w["pairs"][max(0, w["from"].get_active())][0]
        w["targets"] = []
        w["to"].remove_all()
        w["targets"] = sorted((i for i in self.installs() if i["owner"] != src["owner"]), key=lambda i: ver_tuple(i["php"]),
                              reverse=True)
        for i in w["targets"]:
            w["to"].append_text("PHP %s  (lampp-%s)" % (i["php"], i["folder"]))
        w["to"].set_active(0 if w["targets"] else -1)

    def version_target(self):
        """Mientras no se escriba otro, el nombre de la BBDD sigue a la versión elegida."""
        w = self.rv
        _src, db, t, _name, _folder = self.version_pick()
        if t and w["auto"]:
            w["set"] = True
            w["name"].set_text(copy_name(db, t["php"]))
            w["set"] = False
        self.version_check()

    def version_check(self):
        """El paso en el que está: sus botones, lo que falta y, en el 2, las casillas que vienen al caso y el plan."""
        w = self.rv
        if "next" not in w:
            return
        page = int(w["stack"].get_visible_child_name() or "1")
        src, db, t, name, folder = self.version_pick()
        self.wizard_mark(w["side"], page)
        titles = {1: "¿A qué versión de PHP?", 2: "La BBDD y el código de producción (opcional)",
                  3: "Copiando a la otra versión", 4: "Listo"}
        w["step"].set_label("Paso %d de %d: %s" % (page, len(self.RV_STEPS), titles[page]))
        valid = bool(re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_-]{0,63}", name)) and \
            name.lower() not in ("information_schema", "mysql", "performance_schema", "phpmyadmin", "sys", "test")
        replace = bool(t) and valid and self.has_db(t["folder"], name)
        ctx = w["hint"].get_style_context()
        (ctx.add_class if replace else ctx.remove_class)("aviso-rojo")
        w["hint"].set_label("Letras sin acentos, números, _ y - (sin - delante)." if not valid else
                            "lampp-%s ya tiene una BBDD %s: se sustituye." % (t["folder"], name) if replace else
                            "Se crea %s en lampp-%s." % (name, t["folder"]) if t else "")
        ready = bool(valid and t)
        if page == 2 and ready:
            code = w["code"] if folder else ""
            w["intro"].set_label("Si no añades nada, se copia la BBDD %s de lampp-%s tal como está." % (db, src["folder"]))
            # (el código va a una carpeta: sin carpeta, nada)
            w["code_zone"].set_sensitive(bool(folder))
            w["root"].set_visible(bool(w["sql"]))
            w["modes"].set_visible(bool(code))
            git = w["git"] if w["git"] and w["git"][0] == folder else None
            w["pull"].set_visible(bool(git and git[2]))
            w["git_note"].set_visible(bool(git))
            w["git_note"].set_label(git[1] if git else "")
            loses = replace or bool(code)
            w["copy"].set_visible(loses)
            w["copy_note"].set_visible(loses and not w["copy"].get_active())
            clear(w["plan"])
            w["plan"].pack_start(steps_box(self.version_plan()), False, False, 0)
            w["plan"].show_all()
        w["cancel"].set_visible(page in (1, 2) or (page == 3 and w["failed"]))
        w["cancel"].set_label("Cerrar" if page == 3 else "Cancelar")
        w["back"].set_visible(page == 2 or (page == 3 and w["failed"]))
        w["next"].set_visible(page != 3)
        w["next"].set_label({2: "Copiar a PHP %s" % t["php"] if t else "Copiar", 4: "Cerrar"}.get(page, "Siguiente"))
        w["next"].set_sensitive(ready or page == 4)

    def version_plan(self):
        """Lo que se va a hacer, paso a paso."""
        w = self.rv
        src, db, t, name, folder = self.version_pick()
        dst = t["folder"]
        where = "y queda como la de %s" % folder if folder else "sin vincular a ninguna carpeta"
        steps = ["Se carga «%s» en lampp-%s como %s, %s. La de lampp-%s no se toca."
                 % (os.path.basename(w["sql"]), dst, name, where, src["folder"]) if w["sql"] else
                 "Se copia %s de lampp-%s a lampp-%s como %s, %s." % (db, src["folder"], dst, name, where)]
        if self.has_db(dst, name):
            steps[0] += " Sustituye a la %s que ya tiene." % name
        if dst != self.data["active"]:
            steps.append("lampp-%s no es la activa: se arranca su MariaDB solo para la copia." % dst)
        if w["code"] and folder:
            pull = w["pull"].get_visible() and w["pull"].get_active()
            steps.append("%s «%s» en %s/%s%s." % ("Se sobrescribe la carpeta con" if w["over"].get_active() else "Se fusiona",
                                                  os.path.basename(w["code"].rstrip("/")), HTDOCS, folder,
                                                  ", después de un git pull" if pull else ""))
        return steps

    def version_show(self, page):
        w = self.rv
        w["stack"].set_visible_child_name(str(page))
        self.version_check()
        self.wizard_fit(w["stack"], w["win"])

    def version_go(self, step):
        w = self.rv
        page = int(w["stack"].get_visible_child_name() or "1")
        if page == 4:
            self.version_close()
        elif page == 2 and step > 0:
            self.version_run()
        elif page == 3:
            # (Atrás, si ha fallado: la tarea, cerrada, para que la cola siga)
            self.wizard_free(w["task_box"])
            w["failed"] = False
            self.version_show(2)
        else:
            if page == 1:
                self.version_git(self.version_pick()[4])
            self.version_show(page + step)

    def version_git(self, folder):
        """Si la carpeta es un repositorio: su rama, lo que hay sin commit o sin subir y si se puede hacer pull."""
        w = self.rv
        w["git"] = None
        if not folder:
            return

        def got(_rc, out):
            f = next((ln for ln in parse_lines(out) if ln[0] == "G" and len(ln) >= 6), None)
            if self.rv is not w or f is None or f[1] != "1":
                return False
            dirty, ahead = int(f[3] or 0), int(f[4] or 0)
            state = ["Rama %s" % (f[2] or "sin rama (HEAD suelto)")]
            if dirty:
                state.append("%s sin commit" % plural(dirty, "cambio", "cambios"))
            if ahead:
                state.append("%s sin subir" % plural(ahead, "commit", "commits"))
            w["git"] = (folder, "  ·  ".join(state), f[5] == "1" and bool(f[2]))
            self.version_check()
            return False
        run_quick(["gui-proyecto-git", folder], got)

    def version_run(self):
        """Paso 3: copiar-bd y, con código, actualizar-proyecto solo con él; con el avance aquí dentro."""
        w = self.rv
        src, db, t, name, folder = self.version_pick()
        dst, sql, code = t["folder"], w["sql"], w["code"] if folder else ""
        keep = w["copy"].get_active()
        replace = self.has_db(dst, name)
        # (tu propia BBDD: como root, como siempre; un volcado de fuera, con el usuario de su BBDD salvo que se marque)
        args = ["copiar-bd", db, src["folder"], dst, "--como", name, "--carpeta", folder or "-"]
        if sql:
            args += ["--desde-fichero", sql]
        if not sql or w["root"].get_active():
            args.append("--como-root")
        if replace:
            args += ["--sustituir"] + (["--copia"] if keep else [])
        lines = ["%s está en lampp-%s (PHP %s) como %s%s." % ("«%s»" % os.path.basename(sql) if sql else db, dst, t["php"],
                                                              name, ", la BBDD de %s" % folder if folder else "")]
        code_args = ["actualizar-proyecto", folder] + (["--copia"] if keep else []) + \
            ["--codigo", code, "--modo", "sobrescribir" if w["over"].get_active() else "fusionar"] + \
            (["--pull"] if w["pull"].get_visible() and w["pull"].get_active() else [])
        w["failed"] = False
        self.version_show(3)

        def failed():
            w["failed"] = True
            self.version_check()
            self.wizard_fit(w["stack"], w["win"])

        def coded(ok):
            if not ok:
                failed()
                return
            lines.append("Con el código de producción en %s/%s." % (HTDOCS, folder))
            self.version_done(lines, folder, t)

        def copied(ok):
            if not ok:
                failed()
            elif code:
                self.wizard_free(w["task_box"])
                self.wizard_task(w, w["task_box"], "Actualizando el código de %s" % folder, code_args, coded, progress=True,
                                 env=self.db_env(), done_text="%s actualizado" % folder)
            else:
                self.version_done(lines, folder, t)
        self.wizard_task(w, w["task_box"], "Copiando a lampp-%s" % dst, args, copied,
                         done_text="%s, en lampp-%s como %s" % (db, dst, name))

    def version_done(self, lines, folder, t):
        """Paso 4: cómo ha quedado."""
        w = self.rv
        self.wizard_free(w["task_box"])
        if folder:
            lines = lines + ["Para trabajar con ella, elige PHP %s en «Entorno», en el visor del proyecto." % t["php"]]
        for text in lines:
            row = Gtk.Box(spacing=8)
            row.pack_start(label("✓", "nv-verde"), False, False, 0)
            row.pack_start(label(text, wrap=True, xalign=0, max_width_chars=80), False, False, 0)
            w["done_box"].pack_start(row, False, False, 0)
        w["done_box"].show_all()
        self.version_show(4)
        if not w["win"].get_visible():
            self.toast(lines[0])

    def version_close(self):
        """Cerrarla: con la copia en marcha sigue, escondida (se vuelve a abrir desde el mismo botón); si no, se acaba."""
        w = self.rv
        if w["running"]:
            w["win"].hide()
            self.toast("La copia sigue: vuelve a pulsar «Nueva versión» para verla")
            return
        self.rv = None
        # (la tarea que iba dentro, cerrada: la cola sigue con la siguiente)
        self.wizard_free(w["task_box"])
        w["win"].destroy()

    def download_button(self, db, folder):
        b = Gtk.Button(tooltip_text="Descargar una copia de %s (.zip)" % db,
                       relief=Gtk.ReliefStyle.NONE)
        b.add(icon("document-save-symbolic"))
        b.connect("clicked", lambda *_: self.on_download_db(db, folder))
        return b

    # ------------------------------------------------------ buscador de bases
    def build_db_search(self):
        box, lb = group("Buscar una BBDD",
                        "Escribe parte del nombre para ver en qué versión está y qué PHP "
                        "tienes que activar para trabajar con ella.")
        self.db_entry = Gtk.SearchEntry(placeholder_text="Nombre de la BBDD…",
                                        margin_top=6)
        self.db_entry.connect("search-changed", lambda *_: self.update_db_search())
        self.db_entry.connect("stop-search", lambda e: e.set_text(""))
        box.pack_start(self.db_entry, False, False, 0)
        box.reorder_child(self.db_entry, len(box.get_children()) - 2)
        self.db_found = label("", "dim-label", "subtitulo")
        self.db_found.set_no_show_all(True)
        box.pack_start(self.db_found, False, False, 0)
        box.reorder_child(self.db_found, len(box.get_children()) - 2)
        lb.set_no_show_all(True)
        self.db_results = lb
        return box

    def db_installs(self, db, skip_owner=None):
        """Versiones en las que está la base (sin repetir las que comparten bases)."""
        return [i for i in self.installs() if db in self.data["dbs"].get(i["folder"], [])
                and i["owner"] != skip_owner]

    def update_db_search(self):
        if getattr(self, "db_results", None) is None or not self.data:
            return
        lb, q = self.db_results, self.db_entry.get_text().strip().lower()
        clear(lb)
        if not q:
            lb.hide()
            self.db_found.hide()
            return
        hits = [(db, inst) for inst in self.installs()
                for db in self.data["dbs"].get(inst["folder"], []) if q in db.lower()]
        # Primero la coincidencia exacta, luego las que empiezan igual; la activa delante
        hits.sort(key=lambda h: (h[0].lower() != q, not h[0].lower().startswith(q),
                                 h[0].lower(), h[1]["folder"] != self.data["active"]))
        names = len({h[0] for h in hits})
        if hits:
            self.db_found.set_label("%s en %s" % (
                plural(names, "BBDD", "BBDD"),
                plural(len({h[1]["folder"] for h in hits}), "versión", "versiones")))
        else:
            self.db_found.set_label("Ninguna versión tiene una BBDD con «%s» en el "
                                    "nombre." % q)
        self.db_found.show()
        if not hits:
            lb.hide()
            return
        limit = 40
        for db, inst in hits[:limit]:
            lb.add(self.db_hit_row(db, inst, q))
        if len(hits) > limit:
            lb.add(ActionRow("Y %d más…" % (len(hits) - limit),
                             "Escribe más letras del nombre para encontrarla."))
        # no_show_all (para que no aparezca vacía) hace que show_all no la toque: fila a fila
        for row in lb.get_children():
            row.show_all()
        lb.show()

    def db_hit_row(self, db, inst, q):
        folder = inst["folder"]
        row = ActionRow(db)
        start = db.lower().find(q)
        esc = GLib.markup_escape_text
        row.title.set_markup("%s<b>%s</b>%s" % (esc(db[:start]), esc(db[start:start + len(q)]),
                                                esc(db[start + len(q):])))
        sub = "lampp-%s  ·  PHP %s  ·  MariaDB %s" % (folder, inst["php"], inst["mariadb"])
        if inst["owner"] != folder:
            sub += "  ·  las de lampp-%s" % inst["owner"]
        when, kind = self.data["dbdate"].get((folder, db), (0, ""))
        if when:
            sub += "\n" + db_date_text(when, kind)
            if kind == "c":
                row.subtitle.set_tooltip_text(DB_DATE_HELP)
        row.subtitle.set_label(sub)
        row.subtitle.set_no_show_all(False)
        if is_ps_db(db):
            row.add_suffix(self.cache_button(db))
        row.add_suffix(self.download_button(db, folder))
        # Punto verde: su version de PHP es la activa
        active = folder == self.data["active"]
        dot = label("●", "punto-verde" if active else "punto-gris")
        dot.set_tooltip_text("Su versión de PHP está activa" if active else
                             "Su versión de PHP no está activa")
        row.add_prefix(dot)
        load = busy_guard(Gtk.Button(label="Cargar proyecto",
                          tooltip_text="Cargar en lampp-%s (PHP %s)"
                                       % (folder, inst["php"])), self.busy)
        load.connect("clicked", lambda *_: self.on_load_project(db, inst))
        row.add_suffix(load)
        return row

    # ------------------------------------------------- cargar el proyecto de una base
    def on_load_project(self, db, inst):
        def got(rc, out):
            link, current, projects, saved, create = "", "", [], {}, False
            vlinks = {}
            for f in parse_lines(out):
                if f[0] == "E" and len(f) >= 3:
                    link, current = f[1], f[2]
                    create = len(f) >= 4 and f[3] == "N"
                elif f[0] == "P" and len(f) >= 4:
                    projects.append({"name": f[1], "db": f[2], "php": f[3]})
                elif f[0] == "R" and len(f) >= 3:
                    saved[f[1]] = f[2]
                elif f[0] == "V" and len(f) >= 4:
                    vlinks[(f[1], f[2])] = f[3]
            # (el vínculo de la versión manda sobre el de todas; "" = desvinculada en ella)
            if (db, inst["folder"]) in vlinks:
                saved[db] = vlinks[(db, inst["folder"])]
            if rc != 0 or not projects:
                message(self.win, "No se han podido leer los proyectos",
                        "No se ha podido leer la carpeta /opt/htdocs.", Gtk.MessageType.WARNING)
            elif not link:
                message(self.win, "No hay un vhost para cargar proyectos",
                        "Ningún vhost de /opt/config/httpd-vhosts.conf tiene como DocumentRoot "
                        "un enlace de /opt/htdocs (como web.local).", Gtk.MessageType.WARNING)
            else:
                self.project_dialog(db, inst, link, current, projects, saved, create)
            return False
        run_quick(["gui-proyectos"], got)

    def project_dialog(self, db, inst, link, current, projects, saved, create=False):
        """Carga el proyecto de la base en la versión del resultado pulsado (inst). Si la carpeta
        se sabe (elegida antes o la única cuya configuración usa la base), sin preguntar; si no,
        se elige de una lista. Solo avisa cuando hay que cambiar de versión o crear el vhost."""
        by_name = {p["name"]: p for p in projects}
        matches = [p["name"] for p in projects if p["db"] == db]
        folder, manual = None, False
        if saved.get(db) in by_name:
            folder = saved[db]
        elif len(matches) == 1 and saved.get(db) != "":
            folder = matches[0]
        else:
            folder = self.pick_project_folder(db, projects, matches)
            manual = True
        if not folder:
            return
        self.do_load_project(folder, db, inst, link, create, remember=manual)

    def do_load_project(self, folder, db, inst, link, create, confirm_switch=True, remember=False):
        """Carga una carpeta en una versión. Avisa cuando hay que cambiar de versión (si no se
        acaba de elegir) o crear el vhost."""
        target = inst["folder"]
        act = next((i for i in self.installs() if i["folder"] == self.data["active"]), None)
        where = (", donde está la BBDD %s" % db) if db and db in self.data["dbs"].get(target, []) \
            else ""
        notes = []
        if target != self.data["active"] and confirm_switch:
            if act:
                notes.append("Se va a cambiar de versión de PHP: se para lampp-%s (PHP %s) y se "
                             "activa lampp-%s (PHP %s)%s."
                             % (act["folder"], act["php"], target, inst["php"], where))
            else:
                notes.append("Se activa lampp-%s (PHP %s)%s." % (target, inst["php"], where))
        if create:
            notes.append("Todavía no hay un vhost para cargar proyectos: se crea %s (http y "
                         "https, con su certificado y su línea en /etc/hosts)." % link)
        if notes:
            title = "¿Cambiar a PHP %s?" % inst["php"] if target != self.data["active"] \
                and confirm_switch else "¿Crear %s?" % link
            if not confirm(self.win, title, "", "Cargar %s" % folder,
                           steps=notes + ["%s apuntará a %s." % (link, folder)]):
                return
        if remember:
            self.remember_project(db, folder, target)
        def loaded(ok_, *_):
            if not ok_:
                return
            # El visor pasa al proyecto nuevo al momento, con sus botones: lo que se acaba de hacer se
            # sabe sin preguntarlo (gui-datos tarda unos segundos; la lectura completa sigue detrás)
            if self.projects is not None:
                self.projects = dict(self.projects, link=link, current=folder, create=False)
                self.selected_project = folder
                if hasattr(self, "nv_status_update"):
                    self.nv_status_update()
            if self.data is not None and target != self.data["active"]:
                self.data = dict(self.data, active=target)
            self.update_project_search()
            # (la lista sube sola hasta arriba, donde está el cargado: sin desplazarla a mano. El visor ya está
            # a la vista, fijo; en la ventana antigua, la página entera)
            GLib.timeout_add(120, lambda: smooth_scroll(getattr(self, "proj_scroll", self.page_projects)) and False)

            def got(_rc, out):
                # Con dominio propio (tienda PrestaShop, proyecto de la pestaña Hosts): se carga sin
                # falsear, y se dice dónde se falsea
                own = [f for f in parse_lines(out) if f[0] == "F" and len(f) >= 9 and f[3] == folder]
                fake = [f[1] for f in own if f[4] == "1"]
                plain = [f[1] for f in own if f[4] != "1"]
                self.on_hosts_data(_rc, out)
                self.toast("Proyecto cargado: %s → %s (PHP %s)%s"
                           % (link, folder, inst["php"],
                              "  ·  %s falseado (pestaña Hosts)" % fake[0] if fake else
                              "  ·  %s sin falsear: se falsea en la pestaña Hosts" % plain[0] if plain else ""))
                return False
            run_quick(["gui-hosts"], got)
        self.run_task("Cargando el proyecto %s" % folder, ["cargar-proyecto", folder, target, db],
                      done_text="%s apunta a %s (PHP %s)" % (link, folder, inst["php"]),
                      auto_close=True, env=self.db_pwd.get(target) and
                      {"MYSQL_PWD": self.db_pwd[target]}, on_done=loaded)

    def pick_project_folder(self, db, projects, matches):
        """Lista con buscador de las carpetas de htdocs para elegir la del proyecto de una base."""
        dlg = Gtk.Dialog(title="Cargar proyecto", transient_for=self.win, modal=True,
                         use_header_bar=True)
        dlg.set_default_size(560, -1)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        ok = css(dlg.add_button("Cargar proyecto", Gtk.ResponseType.ACCEPT), "verde")
        ok.set_sensitive(False)
        dlg.set_default_response(Gtk.ResponseType.ACCEPT)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8, margin=24)
        dlg.get_content_area().add(box)
        box.pack_start(css(label("Proyecto de %s" % db), "title-3"), False, False, 0)
        if len(matches) > 1:
            why = "Hay %d carpetas que usan «%s». Elige la que quieres cargar:" % (
                len(matches), db)
        else:
            why = ("No hay ninguna carpeta cuya configuración use «%s». Elige la del "
                   "proyecto:" % db)
        box.pack_start(label(why, "dim-label", wrap=True, max_width_chars=60), False, False, 0)
        box.pack_start(label("La elección se recuerda para esta BBDD.", "dim-label",
                             "subtitulo"), False, False, 0)
        find = Gtk.SearchEntry(placeholder_text="Buscar una carpeta de htdocs")
        box.pack_start(find, False, False, 0)
        lb = css(Gtk.ListBox(selection_mode=Gtk.SelectionMode.SINGLE,
                             activate_on_single_click=False), "caja")
        sw = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER, min_content_height=260)
        sw.add(lb)
        box.pack_start(sw, False, False, 0)
        # Primero las que usan esta base, luego el resto por nombre
        for p in sorted(projects, key=lambda p: (p["db"] != db, p["name"].lower())):
            sub = ("Usa esta BBDD" if p["db"] == db else
                   "BBDD: %s" % p["db"] if p["db"] else "Sin BBDD detectada")
            if p["php"]:
                sub += "  ·  .php-version %s" % p["php"]
            row = ActionRow(p["name"], sub)
            row.set_selectable(True)
            row.set_activatable(True)
            row.name = p["name"]
            lb.add(row)
        lb.set_filter_func(lambda r: find.get_text().strip().lower() in r.name.lower())
        find.connect("search-changed", lambda *_: lb.invalidate_filter())
        lb.connect("row-selected", lambda _lb, row: ok.set_sensitive(row is not None))
        lb.connect("row-activated", lambda *_: dlg.response(Gtk.ResponseType.ACCEPT))
        box.show_all()
        find.grab_focus()
        resp = run_dialog(dlg)
        row = lb.get_selected_row()
        dlg.destroy()
        return row.name if resp == Gtk.ResponseType.ACCEPT and row is not None else None

    def remember_project(self, db, folder, ver):
        """Guarda en ~/.nexum/proyectos la carpeta elegida a mano para una base en una
        versión."""
        if SIMULATE:
            return
        err = write_links([(db, ver, folder)])
        if err:
            self.toast("No se ha podido recordar la carpeta: %s" % err)
