class AppSubirBajarBD:
    """Descargar, crear y borrar bases de datos, y entrar en MariaDB."""

    # ------------------------------------------------- descargar una base de datos
    def on_download_db(self, db, folder):
        d = self.data
        inst = next((i for i in d["installs"] if i["folder"] == folder), None)
        if not inst:
            return
        act = next((i for i in d["installs"] if i["folder"] == d["active"]), None)
        running = bool(act) and d["running"] and act["owner"] == inst["owner"]
        dlg = Gtk.FileChooserDialog(title="Descargar la BBDD %s" % db,
                                    transient_for=self.win, action=Gtk.FileChooserAction.SAVE,
                                    do_overwrite_confirmation=True)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        css(dlg.add_button("Descargar", Gtk.ResponseType.ACCEPT), "verde")
        dlg.set_default_response(Gtk.ResponseType.ACCEPT)
        dlg.set_current_folder(
            GLib.get_user_special_dir(GLib.UserDirectory.DIRECTORY_DOWNLOAD)
            or os.path.expanduser("~"))
        dlg.set_current_name("%s-lampp-%s-%s.zip" % (db, folder, time.strftime("%Y%m%d-%H%M")))
        if not running:
            dlg.set_extra_widget(label(
                "lampp-%s no está en marcha: se arranca un MariaDB temporal solo para la copia "
                "(pide la contraseña de sudo)." % folder, "dim-label", wrap=True,
                max_width_chars=60))
        path = dlg.get_filename() if run_dialog(dlg) == Gtk.ResponseType.ACCEPT else None
        dlg.destroy()
        if not path:
            return
        if not re.search(r"(?i)(\.sql(\.gz)?|\.zip)$", path):
            path += ".zip"

        def start(pwd):
            def done(ok, task, _p):
                if ok:
                    task.offer("Abrir la carpeta", lambda: self.open_uri(
                        GLib.filename_to_uri(os.path.dirname(path))))
            self.run_task("Descargando %s" % db, ["exportar-bd", db, path, folder],
                          env={"MYSQL_PWD": pwd} if pwd else None, on_done=done,
                          done_text="Copia de «%s» guardada: %s" % (db, os.path.basename(path)),
                          cancel_text=("¿Cancelar la descarga?",
                                       "No se guarda nada.", "Cancelar la descarga"))
        if running:
            self.check_db_access(start)
        else:
            start(None)

    # crear y borrar bases de datos (siempre en la version activa)
    def db_env(self):
        pwd = self.db_pwd.get(self.data["active"])
        return {"MYSQL_PWD": pwd} if pwd else None

    def on_create_db(self, *_):
        self.check_db_access(lambda _pwd: self.ask_new_db())

    def ask_new_db(self):
        folder = self.data["active"]
        existing = self.data["dbs"].get(folder, [])
        dlg = Gtk.MessageDialog(transient_for=self.win, modal=True,
                                message_type=Gtk.MessageType.QUESTION,
                                buttons=Gtk.ButtonsType.NONE, text="Crear BBDD")
        dlg.format_secondary_text("Se crea vacía en el MariaDB de lampp-%s, con juego de "
                                  "caracteres utf8mb4 (utf8mb4_general_ci)." % folder)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        entry = Gtk.Entry(placeholder_text="nombre_de_la_base", max_length=64,
                          activates_default=True)
        box.pack_start(entry, False, False, 0)
        hint = label("Letras sin acentos, números, _ y -", "dim-label", wrap=True,
                     max_width_chars=50)
        box.pack_start(hint, False, False, 0)
        dlg.get_message_area().pack_start(box, False, False, 0)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        ok = css(dlg.add_button("Crear", Gtk.ResponseType.ACCEPT), "verde")
        ok.set_sensitive(False)
        dlg.set_default_response(Gtk.ResponseType.ACCEPT)

        def update(*_):
            name = entry.get_text().strip()
            valid = bool(re.match(r"^[A-Za-z0-9_-]{1,64}$", name))
            taken = name in existing or name.lower() in (
                "information_schema", "mysql", "performance_schema", "phpmyadmin", "sys", "test")
            act = next((i for i in self.installs() if i["folder"] == folder), None)
            others = [] if taken or not valid else \
                self.db_installs(name, skip_owner=act["owner"] if act else None)
            if taken:
                hint.set_label("Ya hay una BBDD con ese nombre.")
            elif others:
                hint.set_label("Ya existe en %s. Si sigues, se crea también en lampp-%s."
                               % (", ".join("lampp-%s (PHP %s)" % (i["folder"], i["php"])
                                            for i in others), folder))
            else:
                hint.set_label("Letras sin acentos, números, _ y -")
            ctx = hint.get_style_context()
            (ctx.add_class if taken or (name and not valid) else ctx.remove_class)("error")
            (ctx.add_class if others else ctx.remove_class)("aviso")
            ok.set_sensitive(valid and not taken)
        entry.connect("changed", update)
        dlg.show_all()
        resp = run_dialog(dlg)
        name = entry.get_text().strip()
        dlg.destroy()
        if resp != Gtk.ResponseType.ACCEPT:
            return

        def created(rc, out):
            if rc == 0:
                self.toast("BBDD «%s» creada" % name)
                self.reload()
            else:
                message(self.win, "No se ha podido crear la BBDD", out.strip()[-600:],
                        Gtk.MessageType.ERROR)
            return False
        # (con una tarea en marcha, no: puede estar reiniciando MariaDB; espera a que acabe)
        if self.task_running():
            self.refuse_task()
            return
        run_quick(["crear-bd", name], created, env=self.db_env())

    def on_drop_db(self, db):
        if not db:
            return

        def info(rc, out):
            res = [f for f in parse_lines(out) if f[0] == "I"]
            if rc != 0 or not res:
                message(self.win, "No se puede borrar la BBDD", out.strip()[-600:],
                        Gtk.MessageType.ERROR)
            else:
                self.confirm_drop(db, int(res[0][1]), int(res[0][2]))
            return False
        self.check_db_access(lambda _pwd: run_quick(["gui-bd-info", db], info,
                                                    env=self.db_env()))

    def confirm_drop(self, db, tables, size):
        folder = self.data["active"]
        dlg = Gtk.MessageDialog(transient_for=self.win, modal=True,
                                message_type=Gtk.MessageType.WARNING,
                                buttons=Gtk.ButtonsType.NONE,
                                text="¿Borrar la BBDD «%s»?" % db)
        state = {"copy": False}
        if tables:
            dlg.format_secondary_markup(
                "En lampp-%s, con <b>%s</b> (%s). <b>No se puede deshacer.</b>"
                % (folder, plural(tables, "tabla", "tablas"), fmt_size(size)))
        else:
            dlg.format_secondary_text("En lampp-%s, vacía (sin tablas). No se puede deshacer." % folder)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        ok = css(dlg.add_button("Borrar la BBDD", Gtk.ResponseType.ACCEPT), "destructive-action")
        dlg.set_default_response(Gtk.ResponseType.CANCEL)
        if tables:
            extra = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
            copy = Gtk.CheckButton(label="Guardar antes una copia en ~/nexum-backups "
                                         "(se puede volver a cargar)", active=False)
            extra.pack_start(copy, False, False, 0)
            warn = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
            warn.pack_start(label("Sin copia, el contenido no se podrá recuperar. "
                                  "Escribe %s para confirmar:" % db, "error", wrap=True,
                                  max_width_chars=50), False, False, 0)
            entry = Gtk.Entry()
            warn.pack_start(entry, False, False, 0)
            extra.pack_start(warn, False, False, 0)
            dlg.get_message_area().pack_start(extra, False, False, 0)

            def update(*_):
                state["copy"] = copy.get_active()
                warn.set_visible(not state["copy"])
                ok.set_sensitive(state["copy"] or entry.get_text().strip() == db)
            copy.connect("toggled", update)
            entry.connect("changed", update)
            dlg.show_all()
            update()
        else:
            dlg.show_all()
        resp = run_dialog(dlg)
        dlg.destroy()
        if resp != Gtk.ResponseType.ACCEPT:
            return

        self.run_task("Borrando la BBDD %s" % db,
                      ["borrar-bd", db] + (["--copia"] if state["copy"] else []),
                      env=self.db_env(), auto_close=True,
                      done_text="BBDD «%s» borrada" % db
                      + (" (copia en ~/nexum-backups)" if state["copy"] else ""))

    def check_db_access(self, then, retry=False):
        """Comprueba que se puede entrar en el MariaDB activo; si root tiene contraseña la pide."""
        folder = self.data["active"]
        pwd = self.db_pwd.get(folder)

        def checked(_rc, out):
            res = (out.strip().splitlines() or ["no|Sin respuesta"])[-1].split("|")
            if res[0] == "ok":
                then(pwd)
            elif res[0] == "clave":
                new = self.ask_db_password(folder, retry=pwd is not None)
                if new is not None:
                    self.db_pwd[folder] = new
                    self.check_db_access(then, retry=True)
            else:
                message(self.win, "No se puede entrar en MariaDB", "|".join(res[1:]),
                        Gtk.MessageType.ERROR)
            return False
        run_quick(["gui-bd-comprobar"], checked, env={"MYSQL_PWD": pwd} if pwd else None)

    def ask_db_password(self, folder, retry=False):
        dlg = Gtk.Dialog(title="Contraseña de MariaDB", transient_for=self.win, modal=True,
                         use_header_bar=True)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        css(dlg.add_button("Continuar", Gtk.ResponseType.OK), "verde")
        dlg.set_default_response(Gtk.ResponseType.OK)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10, margin=20)
        box.pack_start(icon("dialog-password-symbolic", 48), False, False, 0)
        box.pack_start(label("El usuario root del MariaDB de lampp-%s tiene contraseña.\n"
                             "Escríbela para continuar." % folder,
                             xalign=0.5, justify=Gtk.Justification.CENTER), False, False, 0)
        if retry:
            box.pack_start(label("Contraseña incorrecta. Vuelve a intentarlo.", "error",
                                 xalign=0.5), False, False, 0)
        entry = Gtk.Entry(visibility=False, activates_default=True,
                          input_purpose=Gtk.InputPurpose.PASSWORD)
        box.pack_start(entry, False, False, 0)
        dlg.get_content_area().add(box)
        dlg.show_all()
        resp = run_dialog(dlg)
        pwd = entry.get_text()
        dlg.destroy()
        return pwd if resp == Gtk.ResponseType.OK else None

