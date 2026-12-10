class NvGithub:
    """Repositorios de GitHub."""

    # ------------------------------------------------------------------ repositorios de GitHub
    def nv_github_tools(self):
        """Configuración, GitHub: la conexión (un token en el llavero o la sesión de gh), la organización o
        cuenta y los prefijos de los repositorios que se ven en Repositorios."""
        box, lb = tile_group("GitHub (Repositorios)",
                             "Para la pestaña Repositorios: la lista de una organización o cuenta de GitHub, para "
                             "clonarlos por SSH (con tu clave) en /opt/htdocs. La lista se lee con un token de GitHub, "
                             "que se guarda en el llavero de la sesión (no en un fichero), o con tu sesión de gh. "
                             "Solo se ven los repositorios que empiezan por alguno de los prefijos (en la pestaña, "
                             "«Mostrar todos» enseña el resto).")
        self.tools_box.pack_start(box, False, False, 0)
        # (debajo del correo de pruebas)
        self.tools_box.reorder_child(box, 3)

        def fill(_rc, out):
            g = next((f for f in parse_lines(out) if f[0] == "G" and len(f) >= 6), None)
            # (si Configuración se ha rehecho mientras tanto, este apartado ya no está en la ventana)
            if g is None or box.get_toplevel() is not self.win:
                return False
            self.github_out = out
            self.github = {"on": g[1] == "1", "login": g[2], "source": g[3], "account": g[4], "prefixes": g[5]}
            gh = self.github
            how = {"llavero": "con el token del llavero", "gh": "con tu sesión de gh"}.get(gh["source"], "")
            row = ActionRow("Conexión", ("Conectado como %s, %s" % (gh["login"], how)) if gh["on"] else
                            "⚠ El token ya no vale (¿caducado?): conéctalo de nuevo" if gh["source"] else
                            "Sin conectar: hace falta para ver la lista de repositorios (también los privados)")
            row.add_prefix(logo("github", 18))
            row.wide = True
            b = css(busy_guard(Gtk.Button(label="Conectar con un token…", valign=Gtk.Align.CENTER), self.busy),
                    *(() if gh["on"] else ("verde",)))
            b.connect("clicked", lambda *_: self.nv_github_token())
            row.add_suffix(b)
            if shutil.which("gh") and gh["source"] != "gh":
                b = busy_guard(Gtk.Button(label="Usar la sesión de gh", valign=Gtk.Align.CENTER,
                               tooltip_text="Usar la sesión de gh auth login"), self.busy)
                b.connect("clicked", lambda *_: run_quick(["github-conectar", "--gh"], self.nv_github_done))
                row.add_suffix(b)
            if gh["source"]:
                b = busy_guard(Gtk.Button(label="Desconectar", valign=Gtk.Align.CENTER), self.busy)
                b.connect("clicked", lambda *_: run_quick(["github-desconectar"], self.nv_github_done))
                row.add_suffix(b)
            lb.add(row)
            for key, title, sub, value, width in (
                    ("cuenta", "Organización o cuenta", "La de los repositorios que se ven (por ejemplo, mi-empresa)",
                     gh["account"], 22),
                    ("prefijos", "Prefijos de los repositorios",
                     "Separados por espacios (wordpress- tienda- …); vacío: todos", gh["prefixes"], 34)):
                row = ActionRow(title, sub)
                entry = Gtk.Entry(text=value, width_chars=width, valign=Gtk.Align.CENTER)
                save = Gtk.Button(label="Guardar", valign=Gtk.Align.CENTER, sensitive=False)
                entry.connect("changed", lambda e, b=save, v=value: b.set_sensitive(e.get_text().strip() != v))
                save.connect("clicked", lambda _b, k=key, e=entry: run_quick(["github", k, e.get_text().strip()],
                                                                            self.nv_github_saved))
                entry.connect("activate", lambda e, b=save: b.get_sensitive() and b.clicked())
                row.add_suffix(entry)
                row.add_suffix(save)
                lb.add(row)
            box.show_all()
            return False
        # (lo de la última vez, al momento: se lee de nuevo al conectar o cambiar algo)
        if getattr(self, "github_out", None):
            fill(0, self.github_out)
        else:
            run_quick(["github"], fill)

    def nv_github_done(self, rc, out):
        lines = [l for l in out.strip().splitlines() if l.strip()]
        if rc == 0:
            self.toast(lines[-1] if lines else "Hecho")
        elif "secret-tool" in out:
            # (falta el paquete del llavero: se ofrece instalarlo y, luego, pegar el token otra vez)
            self.nv_github_keyring()
        else:
            # (un error se queda en una ventana hasta que se cierra: en el aviso de abajo no da tiempo a leerlo)
            message(self.win, "No se ha podido conectar con GitHub",
                    "\n".join(lines[-6:]) if lines else "No se ha podido", Gtk.MessageType.WARNING)
        # (la lista de antes puede ser de otra cuenta o con otros prefijos)
        self.repos, self.github_out = None, None
        self.build_tools()
        return False

    def nv_github_saved(self, rc, out):
        """Guardar la cuenta o los prefijos: si no vale, se dice en una ventana y lo escrito se queda."""
        lines = [l for l in out.strip().splitlines() if l.strip()]
        if rc != 0:
            message(self.win, "No se ha guardado", lines[-1] if lines else "No se ha podido guardar", Gtk.MessageType.WARNING)
            return False
        return self.nv_github_done(rc, out)

    def nv_github_keyring(self):
        """Sin secret-tool no se puede guardar el token en el llavero: se explica en una ventana (que no se va
        sola), con un botón para instalar su paquete (pide la contraseña de administrador) y, al acabar, se
        vuelve a pedir el token."""
        cmd = "sudo apt install libsecret-tools"
        dlg = Gtk.MessageDialog(transient_for=self.win, modal=True, message_type=Gtk.MessageType.INFO,
                                buttons=Gtk.ButtonsType.NONE,
                                text="Hace falta secret-tool para guardar el token")
        dlg.format_secondary_text(
            "El token de GitHub se guarda en el llavero de la sesión (el almacén cifrado de contraseñas de "
            "Ubuntu), no en un fichero. Para eso hace falta secret-tool, del paquete libsecret-tools, que "
            "no viene instalado en este equipo.\n\n"
            "«Instalarlo» lo instala ahora (pide la contraseña de administrador) y vuelve a pedir el token. "
            "También puedes instalarlo tú en una terminal:\n\n%s" % cmd)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        dlg.add_button("Copiar la orden", 1)
        css(dlg.add_button("Instalarlo", Gtk.ResponseType.OK), "verde")
        dlg.set_default_response(Gtk.ResponseType.OK)
        widen(dlg)
        resp = run_dialog(dlg)
        dlg.destroy()
        if resp == 1:
            Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text(cmd, -1)
            self.toast("Orden copiada: pégala en la terminal")
        elif resp == Gtk.ResponseType.OK:
            def done(ok, *_):
                # (en la simulación no se instala nada: se sigue igual, para ver el paso del token)
                if ok and (SIMULATE or shutil.which("secret-tool")):
                    GLib.idle_add(self.nv_github_token, True)
            self.run_task("Instalando secret-tool (libsecret-tools)", ["github-llavero-instalar"],
                          done_text="secret-tool instalado: ya puedes pegar el token", auto_close=True,
                          on_done=done)

    def nv_github_token(self, installed=False):
        # (sin secret-tool no se podría guardar: se ofrece instalarlo antes de pedir el token)
        if not installed and not shutil.which("secret-tool"):
            self.nv_github_keyring()
            return False
        dlg = Gtk.Dialog(title="Conectar con GitHub", transient_for=self.win, modal=True, use_header_bar=True)
        dlg.set_default_size(520, -1)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12, margin=22)
        head = Gtk.Box(spacing=10)
        head.pack_start(logo("github", 28), False, False, 0)
        head.pack_start(label("Token de GitHub", "nv-titulo"), False, False, 0)
        box.pack_start(head, False, False, 0)
        box.pack_start(label("Solo para leer la lista de repositorios (también los privados): se clonan por SSH, con tu "
                             "clave. Créalo en GitHub con el permiso «repo» (y «read:org» para los de una organización) "
                             "y pégalo aquí. Se guarda en el llavero de la sesión, no en un fichero.",
                             "nv-tenue", wrap=True, max_width_chars=60), False, False, 0)
        link = Gtk.LinkButton(uri="https://github.com/settings/tokens/new?scopes=repo,read:org&description=Nexum%20Dev%20Stack",
                              label="Crear un token en GitHub", halign=Gtk.Align.START)
        box.pack_start(link, False, False, 0)
        entry = Gtk.Entry(visibility=False, input_purpose=Gtk.InputPurpose.PASSWORD, activates_default=True,
                          placeholder_text="ghp_… o github_pat_…")
        box.pack_start(entry, False, False, 0)
        dlg.get_content_area().add(box)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        ok = css(dlg.add_button("Conectar", Gtk.ResponseType.OK), "nv-azul")
        ok.set_sensitive(False)
        entry.connect("changed", lambda e: ok.set_sensitive(len(e.get_text().strip()) >= 20))
        dlg.set_default_response(Gtk.ResponseType.OK)
        dlg.show_all()
        resp = run_dialog(dlg)
        token = entry.get_text().strip()
        dlg.destroy()
        if resp == Gtk.ResponseType.OK and token:
            self.toast("Comprobando el token con GitHub…")
            run_quick_input(["github-conectar"], token + "\n", self.nv_github_done)
        return False

    def nv_node_load(self):
        """Pestaña Node: los proyectos de htdocs con su package.json y cómo están."""
        def got(_rc, out):
            self.nv_node_parse(out)
            self.nv_node_render()
            return False
        run_quick(["gui-node"], got)

    def nv_node_parse(self, out):
        self.node_rows = [{"folder": f[1], "kind": f[2], "running": f[3] == "marcha", "mode": f[4], "url": f[5],
                           "need": f[6], "deps": f[7] == "1", "scripts": f[8]}
                          for f in parse_lines(out) if f[0] == "P" and len(f) >= 9]

    def nv_node_render(self):
        if self.node_rows is None:
            return
        box = self.node_page
        clear(box)
        head = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        # (de título, el logotipo de Node: su hexágono y sus letras, en su color)
        title = BrandLogo("node", 34)
        title.set_halign(Gtk.Align.START)
        head.pack_start(title, False, False, 0)
        head.pack_start(label("Proyectos de %s hechos con Astro, Next, Nuxt, SvelteKit o Vite. Cada uno con su servidor en "
                              "este equipo, con tu usuario y con la versión de Node que pide." % ("/opt/htdocs" if DEMO else HTDOCS),
                              "nv-chico", "nv-tenue", wrap=True, xalign=0), False, False, 0)
        box.pack_start(head, False, False, 0)
        lb = css(Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE), "caja")
        for p in self.node_rows:
            lb.add(self.nv_node_row(p))
        if not self.node_rows:
            lb.add(ActionRow("Ningún proyecto de Node", "Se buscan las carpetas de %s con su package.json" % HTDOCS))
        box.pack_start(lb, False, False, 0)
        box.show_all()

    def nv_node_row(self, p):
        bits = [p["kind"], "Node %s" % p["need"] if p["need"] else ""]
        if p["running"]:
            bits.append("en marcha (%s): %s" % (p["mode"], p["url"]))
        elif not p["deps"]:
            bits.append("sin dependencias instaladas: se instalan al arrancar")
        row = ActionRow(p["folder"], " · ".join(b for b in bits if b))
        row.add_prefix(label("●", "punto-verde" if p["running"] else "punto-gris"))
        # (y con qué está hecho, como en Proyectos: su logotipo, con su nombre al pasar el ratón)
        t = NODE_KIND_LOGO.get(p["kind"], "node")
        mark = logo(t, 18)
        mark.set_tooltip_text("Hecho con %s" % TECH_NAMES.get(t, t))
        row.add_prefix(mark)
        path = os.path.join(HTDOCS, p["folder"])

        def add(image, text, tip, cb, *classes, task=True):
            b = nv_button(image, text, tip, lambda *_: cb(), "nv-proyecto-btn", *classes)
            if task:
                busy_guard(b, self.busy)
            row.add_suffix(b)
        # (los de siempre, solo con su icono: el proyecto en el editor, en su carpeta y lo que dice su servidor)
        code = vscode_app()
        if code is not None:
            img = None
            if code.get_icon() is not None:
                img = Gtk.Image.new_from_gicon(code.get_icon(), Gtk.IconSize.BUTTON)
                img.set_pixel_size(18)
            add(img or "text-editor-symbolic", None, "Abrir en Visual Studio Code", lambda: self.open_in_vscode(path), task=False)
        add("folder-open-symbolic", None, "Abrir su carpeta", lambda: self.open_uri(GLib.filename_to_uri(path, None)), task=False)
        add(icon(visor_icon("log"), 18), None, "Registro: lo último que ha dicho su servidor", lambda: self.run_task(
            "Registro de %s" % p["folder"], ["node-registro", p["folder"]]))
        if p["running"]:
            add("view-refresh-symbolic", None, "Volver a compilar y arrancar" if p["mode"] == "compilado" else "Reiniciar su servidor",
                lambda: self.nv_node_start(p, p["mode"]))
            add(logo("globo", 18), "Abrir web", "Abrir %s" % p["url"],
                lambda: web_url_ok(p["url"]) and self.open_uri(p["url"]), task=False)
        else:
            add("media-playback-start-symbolic", "Arrancar", "En desarrollo: los cambios se ven al momento",
                lambda: self.nv_node_start(p, "desarrollo"))
            add("system-run-symbolic", "Compilar", "Compilar y arrancar, como en producción",
                lambda: self.nv_node_start(p, "compilado"))
        st = tunnel_state()
        if p["running"] and st and st["target"] == p["url"]:
            add(logo("cloudflare", 18), "Compartiendo", "Ver dirección y contraseña del túnel",
                lambda: self.nv_share_dialog(), "nv-compartiendo", task=False)
        else:
            add(logo("cloudflare", 18), "Túnel", "Compartir con un túnel de Cloudflare" if p["running"] and p["mode"] == "compilado"
                else "Compilar, arrancar y compartir con un túnel de Cloudflare", lambda: self.nv_node_share(p))
        if p["running"]:
            add("media-playback-stop-symbolic", "Parar", "Parar su servidor (y su túnel, si se está compartiendo)",
                lambda: self.nv_node_stop(p))
        return row

    def nv_node_share(self, p):
        """Túnel: solo se comparte lo compilado (el túnel no deja pasar /node_modules/.vite y así el código
        fuente no sale del equipo). Si no lo está, se compila y arranca antes."""
        path = os.path.join(HTDOCS, p["folder"])
        if p["running"] and p["mode"] == "compilado":
            self.nv_share(p["url"], path, p["folder"], live=False)
            return
        if p["running"] and not confirm(self.win, "¿Compilar %s para compartirlo?" % p["folder"],
                                        "Está en desarrollo, y lo que se comparte es la versión compilada. Se para y "
                                        "arranca compilado: los cambios ya no se verán al momento.", "Compilar y compartir"):
            return

        def got(_rc, out):
            self.nv_node_parse(out)
            self.nv_node_render()
            now = next((r for r in self.node_rows if r["folder"] == p["folder"]), None)
            if now and now["running"]:
                GLib.idle_add(lambda: self.nv_share(now["url"], path, p["folder"], live=False) and False)
            return False
        self.run_task("Arrancando %s" % p["folder"], ["node-arrancar", p["folder"], "compilado"], progress=True, auto_close=True,
                      done_text="%s en marcha" % p["folder"],
                      on_done=lambda ok, *_: run_quick(["gui-node"], got) if ok else self.nv_node_load())

    def nv_node_start(self, p, mode):
        self.run_task("Arrancando %s" % p["folder"], ["node-arrancar", p["folder"], mode], progress=True, auto_close=True,
                      done_text="%s en marcha" % p["folder"], on_done=lambda *_: self.nv_node_load())

    def nv_node_stop(self, p):
        def done(*_):
            self.nv_node_load()
        self.run_task("Parando %s" % p["folder"], ["node-parar", p["folder"]], auto_close=True,
                      done_text="%s parado" % p["folder"], on_done=done)

    # ------------------------------------------------------------------ Nginx
    def nv_nginx_load(self):
        """Pestaña Nginx: cómo está y los proyectos que sirve (gui-nginx)."""
        def got(_rc, out):
            self.nv_nginx_parse(out)
            self.nv_nginx_render()
            return False
        run_quick(["gui-nginx"], got)

    def nv_nginx_parse(self, out):
        lines = parse_lines(out)
        n = next((f for f in lines if f[0] == "N" and len(f) >= 8), None)
        self.nginx_data = {
            "installed": bool(n) and n[1] == "1", "version": n[2] if n else "", "latest": n[3] if n else "",
            "running": bool(n) and n[4] == "1", "http": n[5] if n else "8080", "https": n[6] if n else "8443",
            "php": n[7] if n else "",
            "projects": [{"folder": f[1], "root": f[2], "host": f[3], "exists": f[4] == "1"}
                         for f in lines if f[0] == "P" and len(f) >= 5],
            "candidates": [f[1] for f in lines if f[0] == "C" and len(f) >= 2], "used": bool(n) and len(n) > 8 and n[8] == "1"}

    def nv_nginx_url(self, p, secure=True):
        d = self.nginx_data
        return "%s://%s:%s/" % ("https" if secure else "http", p["host"], d["https"] if secure else d["http"])

    def nv_nginx_render(self):
        d = self.nginx_data
        if d is None:
            return
        box = self.nginx_page
        clear(box)
        head = Gtk.Box(spacing=12)
        t = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        # (de título, el logotipo de NGINX: sus letras, en su verde, como los de Docker y Node)
        tl = BrandLogo("nginx", 26)
        tl.set_halign(Gtk.Align.START)
        tl.set_margin_top(4)
        tl.set_margin_bottom(4)
        t.pack_start(tl, False, False, 0)
        t.pack_start(label("Otro servidor web, aparte de Apache, para los proyectos de %s que le añadas (Laravel, Symfony, "
                           "PHP...). Solo en este equipo y con tu usuario: cada uno por su nombre, con el PHP de la versión "
                           "activa y sus BBDD." % ("/opt/htdocs" if DEMO else HTDOCS), "nv-chico", "nv-tenue", wrap=True, xalign=0),
                     False, False, 0)
        head.pack_start(t, True, True, 0)
        if d["installed"]:
            add = nv_button("list-add-symbolic", "Añadir proyecto…", None, lambda *_: self.nv_nginx_add_dialog(), "nv-azul")
            head.pack_end(busy_guard(add, self.busy), False, False, 0)
        box.pack_start(head, False, False, 0)
        # Cómo está: instalado, en marcha, sus puertos y el PHP de la versión activa
        lb = css(Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE), "caja")
        if not d["installed"]:
            row = ActionRow("Nginx %s" % d["latest"], "Aún no está instalado: se compila de su código, con tu usuario, en "
                            "~/.nexum/nginx (menos de un minuto)")
            row.add_prefix(label("●", "punto-gris"))
            b = css(busy_guard(Gtk.Button(label="Instalar", valign=Gtk.Align.CENTER), self.busy), "verde")
            b.connect("clicked", lambda *_: self.nv_nginx_install())
            row.add_suffix(b)
        else:
            if d["running"]:
                text = "En marcha en este equipo: puertos %s (http) y %s (https)" % (d["http"], d["https"])
            else:
                text = "Parado. Puertos %s (http) y %s (https), en Ajustes, Nginx" % (d["http"], d["https"])
            text += {"parado": ". El PHP de la versión activa no está en marcha: arráncala para que sirva PHP",
                     "sin-fpm": ". La versión activa no tiene PHP-FPM (un XAMPP oficial): solo sirve ficheros"}.get(d["php"], "")
            row = ActionRow("Nginx %s" % d["version"], text)
            row.add_prefix(label("●", "punto-verde" if d["running"] else "punto-gris"))

            def act(image, text, tip, cb, *classes):
                b = busy_guard(nv_button(image, text, tip, lambda *_: cb(), "nv-proyecto-btn", *classes), self.busy)
                row.add_suffix(b)
            if d["version"] != d["latest"]:
                act("software-update-available-symbolic", "Actualizar a la %s" % d["latest"], "Compilar la versión de este gestor",
                    self.nv_nginx_install)
            act(icon(visor_icon("log"), 18), None, "Registro: sus errores", lambda: self.run_task("Registro de Nginx", ["nginx-registro"]))
            if d["running"]:
                act("view-refresh-symbolic", None, "Reiniciar Nginx", lambda: self.nv_nginx_do("nginx-reiniciar", "Reiniciando Nginx",
                                                                                              "Nginx en marcha"))
                act("media-playback-stop-symbolic", "Parar", "Parar Nginx (Apache sigue igual)",
                    lambda: self.nv_nginx_do("nginx-parar", "Parando Nginx", "Nginx parado"))
            else:
                act("media-playback-start-symbolic", "Arrancar", "Arrancar Nginx en este equipo",
                    lambda: self.nv_nginx_do("nginx-arrancar", "Arrancando Nginx", "Nginx en marcha"))
        lb.add(row)
        box.pack_start(lb, False, False, 0)
        if d["installed"]:
            box.pack_start(label("Proyectos", "nv-apartado-titulo", xalign=0, margin_top=8), False, False, 0)
            lb = css(Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE), "caja")
            for p in d["projects"]:
                lb.add(self.nv_nginx_row(p))
            if not d["projects"]:
                lb.add(ActionRow("Ningún proyecto en Nginx", "Añade uno: se sirve en http://<carpeta>.localhost:%s y "
                                 "https://<carpeta>.localhost:%s" % (d["http"], d["https"])))
            box.pack_start(lb, False, False, 0)
        box.show_all()

    def nv_nginx_row(self, p):
        d = self.nginx_data
        if not p["exists"]:
            text = "Su carpeta ya no está en %s" % HTDOCS
        else:
            text = "%s · sirve %s" % (self.nv_nginx_url(p), (p["root"] + "/") if p["root"] else "la carpeta entera")
        row = ActionRow(p["folder"], text)
        row.add_prefix(label("●", "punto-verde" if d["running"] and p["exists"] else "punto-gris"))
        path = os.path.join(HTDOCS, p["folder"])

        def add(image, text, tip, cb, *classes, task=True):
            b = nv_button(image, text, tip, lambda *_: cb(), "nv-proyecto-btn", *classes)
            if task:
                busy_guard(b, self.busy)
            row.add_suffix(b)
        if p["exists"]:
            code = vscode_app()
            if code is not None:
                img = None
                if code.get_icon() is not None:
                    img = Gtk.Image.new_from_gicon(code.get_icon(), Gtk.IconSize.BUTTON)
                    img.set_pixel_size(18)
                add(img or "text-editor-symbolic", None, "Abrir en Visual Studio Code", lambda: self.open_in_vscode(path), task=False)
            add("folder-open-symbolic", None, "Abrir su carpeta", lambda: self.open_uri(GLib.filename_to_uri(path, None)), task=False)
            if d["running"]:
                add(logo("globo", 18), "Abrir web", "Abrir %s" % self.nv_nginx_url(p), lambda: self.open_uri(self.nv_nginx_url(p)),
                    task=False)
        add("list-remove-symbolic", "Quitar", "Dejar de servirlo con Nginx (su carpeta no se toca)", lambda: self.nv_nginx_remove(p))
        return row

    def nv_nginx_do(self, cmd, title, done):
        self.run_task(title, [cmd], auto_close=True, done_text=done, on_done=lambda *_: self.nv_nginx_load())

    def nv_nginx_install(self):
        d = self.nginx_data or {}
        self.run_task("Instalando Nginx %s" % d.get("latest", ""), ["nginx-instalar"], progress=True, auto_close=True,
                      done_text="Nginx instalado", on_done=lambda *_: self.nv_nginx_load())

    def nv_nginx_add_dialog(self):
        d = self.nginx_data
        if not d["candidates"]:
            message(self.win, "No hay más proyectos que añadir", "Todas las carpetas de %s ya están en Nginx." % HTDOCS)
            return
        extra = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6, margin_top=6)
        extra.pack_start(label("Proyecto", "nv-chico", "nv-tenue"), False, False, 0)
        combo = Gtk.ComboBoxText()
        for c in d["candidates"]:
            combo.append_text(c)
        combo.set_active(0)
        extra.pack_start(combo, False, False, 0)
        extra.pack_start(label("Subcarpeta que se sirve (vacía: public si la tiene, web o la carpeta entera)",
                               "nv-chico", "nv-tenue", margin_top=6), False, False, 0)
        root = Gtk.Entry(placeholder_text="public", max_length=120)
        extra.pack_start(root, False, False, 0)
        if not confirm(self.win, "¿Añadir un proyecto a Nginx?",
                       "Se sirve en http://<carpeta>.localhost:%s y https://<carpeta>.localhost:%s, con el PHP de la versión "
                       "activa. Apache lo sigue sirviendo como siempre." % (d["http"], d["https"]), "Añadir", extra=extra):
            return
        folder = combo.get_active_text()
        sub = root.get_text().strip().strip("/")
        if not folder:
            return
        self.run_task("Añadiendo %s a Nginx" % folder, ["nginx-anadir", folder] + ([sub] if sub else []), auto_close=True,
                      done_text="%s en Nginx" % folder, on_done=lambda *_: self.nv_nginx_load())

    def nv_nginx_remove(self, p):
        if not confirm(self.win, "¿Quitar %s de Nginx?" % p["folder"],
                       "Deja de servirse en %s. Su carpeta y sus BBDD no se tocan, y Apache lo sigue sirviendo." % p["host"],
                       "Quitar", destructive=True):
            return
        self.run_task("Quitando %s de Nginx" % p["folder"], ["nginx-quitar", p["folder"]], auto_close=True,
                      done_text="%s ya no está en Nginx" % p["folder"], on_done=lambda *_: self.nv_nginx_load())

    def nv_nginx_tools(self):
        """Configuración, Nginx: sus puertos (8080 y 8443 de serie) y que el navegador acepte sus certificados."""
        w = {"HTTP": "8080", "HTTPS": "8443"}
        try:
            for line in open(os.path.join(LOG_DIR, "nginx", "ajustes"), encoding="utf-8", errors="replace"):
                k, _, v = line.strip().partition("=")
                if k in w and re.fullmatch(r"[1-9][0-9]{3,4}", v):
                    w[k] = v
        except OSError:
            pass
        box, lb = tile_group("Nginx", "Otro servidor web, aparte de Apache: solo en este equipo y con tu usuario. Apagado de "
                             "serie; encendido, sale su pestaña y desde ella se instala y se le añaden proyectos, en "
                             "http://<carpeta>.localhost y https://<carpeta>.localhost con estos puertos.", tiles=True)
        used = nginx_used()
        row = ActionRow("Usar Nginx", "Encendido: su pestaña sale en el menú lateral" if used else
                        "Apagado: su pestaña no sale. Apagarlo lo para, sin borrar sus proyectos ni sus ajustes")
        row.wide = True
        sw = busy_guard(Gtk.Switch(active=used, valign=Gtk.Align.CENTER), self.busy)

        def toggled(w, _p):
            on = w.get_active()
            if on == nginx_used():
                return
            self.run_task("Nginx: %s" % ("encendiendo" if on else "apagando"), ["nginx-usar", "si" if on else "no"],
                          auto_close=True, done_text="Nginx %s" % ("encendido" if on else "apagado"),
                          on_done=lambda *_: (self.nv_sidebar_fill(), self.build_tools()))
        sw.connect("notify::active", toggled)
        row.add_suffix(sw)
        lb.add(row)
        if not used:
            self.tools_box.pack_start(box, False, False, 0)
            box.show_all()
            return
        row = ActionRow("Puertos", "De 1024 en adelante (los de abajo son de root), distintos de los de Apache. Si está en "
                        "marcha, los usa al momento.")
        row.wide = True
        form = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10, valign=Gtk.Align.CENTER)
        fields = Gtk.Box(spacing=8)
        form.pack_start(fields, False, False, 0)
        entries = {}
        for key in ("HTTP", "HTTPS"):
            field = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
            field.pack_start(label(key, "nv-chico", "nv-tenue"), False, False, 0)
            e = Gtk.Entry(text=w[key], width_chars=5, max_length=5)
            field.pack_start(e, False, False, 0)
            fields.pack_start(field, False, False, 0)
            entries[key] = e

        def save(*_):
            http, https = (entries[k].get_text().strip() for k in ("HTTP", "HTTPS"))
            if not (http.isdigit() and https.isdigit() and 1024 <= int(http) <= 65535 and 1024 <= int(https) <= 65535) \
                    or http == https:
                message(self.win, "Puertos no válidos", "Dos números distintos, de 1024 a 65535 (como 8080 y 8443).",
                        Gtk.MessageType.WARNING)
                return
            self.run_task("Puertos de Nginx", ["nginx-puertos", http, https], auto_close=True,
                          done_text="Nginx en los puertos %s y %s" % (http, https),
                          on_done=lambda *a: (self.build_tools(), self.nv_nginx_load()))
        buttons = Gtk.Box(spacing=8, halign=Gtk.Align.END)
        b = css(busy_guard(Gtk.Button(label="Guardar"), self.busy), "verde")
        b.connect("clicked", save)
        buttons.pack_start(b, False, False, 0)
        form.pack_start(buttons, False, False, 0)
        row.add_suffix(form)
        lb.add(row)
        row = ActionRow("Certificados", "Que el navegador acepte sin aviso el https de cada proyecto (se hace solo al "
                        "añadirlo: esto, si lo has quitado o has cambiado de navegador)")
        b = busy_guard(Gtk.Button(label="Confiar", valign=Gtk.Align.CENTER), self.busy)
        b.connect("clicked", lambda *_: self.run_task("Certificados de Nginx", ["nginx-confiar"], auto_close=True,
                                                     done_text="Certificados de Nginx"))
        row.add_suffix(b)
        lb.add(row)
        self.tools_box.pack_start(box, False, False, 0)
        box.show_all()

    def nv_repos_open(self):
        """Al entrar en Repositorios: la lista de la última vez, al momento, y luego la de GitHub."""
        if self.repos is None:
            self.nv_repos_render(loading=True)
            self.nv_repos_load(cache=True)
        self.nv_repos_load()

    def nv_repos_load(self, cache=False):
        args = ["repos"] + (["--todos"] if self.repos_all else []) + (["--cache"] if cache else [])
        if not cache:
            self.repos_loading = True

        def got(_rc, out):
            if not cache:
                self.repos_loading = False
            res = {"rows": [], "error": None, "head": None}
            for f in parse_lines(out):
                if f[0] == "R" and len(f) >= 11:
                    res["rows"].append({"full": f[1], "name": f[2], "private": f[3] == "1", "date": f[4],
                                        "branch": f[5], "prefix": f[6], "web": f[7], "desc": f[8],
                                        "state": f[9], "folder": f[10]})
                elif f[0] == "C" and len(f) >= 6:
                    res["head"] = f
                elif f[0] == "E" and len(f) >= 2:
                    res["error"] = f[1]
            if cache and not res["head"]:
                return False
            if not cache and res["error"] and self.repos and self.repos.get("head"):
                # (sin conexión con GitHub: se queda la lista de la última vez, y se dice)
                self.repos["error"] = res["error"]
            else:
                self.repos = res
            self.nv_repos_render()
            return False
        run_quick(args, got)

    def nv_repos_render(self, loading=False):
        box = self.repos_page
        # (se rehace entera al llegar la lista de GitHub, unos segundos después de la guardada: lo
        # escrito en el buscador, el cursor si se estaba escribiendo y por dónde iba la lista se quedan)
        old = getattr(self, "repos_search", None)
        typing = old is not None and old.is_focus()
        pos = old.get_position() if typing else -1
        vadj = self.page_repos.get_vadjustment()
        scroll = vadj.get_value()
        self.repos_search = None
        clear(box)
        head = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        tl = Gtk.Box(spacing=10)
        tl.pack_start(MonoLogo("github", 26), False, False, 0)
        tl.pack_start(label("Repositorios", "nv-titulo-grande"), False, False, 0)
        head.pack_start(tl, False, False, 0)
        r = self.repos or {}
        h = r.get("head")
        sub = ("%s en GitHub: %s de %s repositorios%s" % (h[2], h[5], h[4], "" if self.repos_all else " (los de sus prefijos)")
               if h else "Los repositorios de tu organización en GitHub, para clonarlos por SSH en /opt/htdocs")
        head.pack_start(label(sub, "nv-chico", "nv-tenue"), False, False, 0)
        box.pack_start(head, False, False, 0)
        if r.get("error") and not h:
            card = css(Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10), "nv-mosaico")
            card.pack_start(label(r["error"], wrap=True, xalign=0), False, False, 0)
            b = Gtk.Button(label="Ir a Ajustes", halign=Gtk.Align.START)
            b.connect("clicked", lambda *_: self.nv_tools_show("GitHub (Repositorios)"))
            card.pack_start(b, False, False, 0)
            box.pack_start(card, False, False, 0)
            box.show_all()
            return
        bar = Gtk.Box(spacing=10)
        search = Gtk.SearchEntry(placeholder_text="Buscar por nombre, descripción o web", width_chars=36)
        search.set_text(getattr(self, "repos_query", ""))
        self.repos_search = search
        bar.pack_start(search, False, False, 0)
        bar.pack_start(label("Mostrar todos", "nv-tenue", valign=Gtk.Align.CENTER), False, False, 0)
        sw = Gtk.Switch(active=self.repos_all, valign=Gtk.Align.CENTER,
                        tooltip_text="Incluir los que no tienen prefijo")
        sw.connect("notify::active", lambda w, _p: (setattr(self, "repos_all", w.get_active()),
                                                    self.nv_repos_load(cache=True), self.nv_repos_load()))
        bar.pack_start(sw, False, False, 0)
        # (buscar plugins, módulos o ficheros en todos los repositorios, en GitHub, sin clonarlos)
        find = nv_button("system-search-symbolic", "Buscar en los repositorios…",
                         "Buscar un plugin de WordPress, un módulo de PrestaShop o un fichero en todos los repositorios, "
                         "con su versión, y exportar la lista", lambda *_: self.nv_repos_search_dialog(), "nv-azul")
        bar.pack_end(find, False, False, 0)
        if loading or getattr(self, "repos_loading", False):
            bar.pack_end(Gtk.Spinner(active=True), False, False, 0)
        else:
            rb = nv_button("view-refresh-symbolic", None, "Leer de nuevo la lista de GitHub", lambda *_: self.nv_repos_load())
            bar.pack_end(rb, False, False, 0)
        if r.get("error"):
            bar.pack_end(label("⚠ " + r["error"], "nv-chico", wrap=True, max_width_chars=40), False, False, 0)
        box.pack_start(bar, False, False, 0)
        lb = css(Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE), "caja")
        # (Clonar y Traer cambios, todos del ancho del más ancho)
        self.repo_btn_group = Gtk.SizeGroup(mode=Gtk.SizeGroupMode.HORIZONTAL)
        for repo in r.get("rows", []):
            lb.add(self.nv_repo_row(repo))
        if not r.get("rows"):
            lb.add(ActionRow("Cargando la lista de GitHub…" if loading or getattr(self, "repos_loading", False)
                             else "Ningún repositorio", ""))

        def match(row):
            q = search.get_text().strip().lower()
            return not q or q in getattr(row, "haystack", "")
        lb.set_filter_func(match)
        search.connect("changed", lambda e: setattr(self, "repos_query", e.get_text()))
        search.connect("search-changed", lambda *_: lb.invalidate_filter())
        box.pack_start(lb, False, False, 0)
        box.show_all()
        if typing:
            search.grab_focus_without_selecting()
            search.set_position(pos)
        GLib.idle_add(lambda: (vadj.set_value(min(scroll, vadj.get_upper() - vadj.get_page_size())), False)[1])

    def nv_repo_row(self, repo):
        bits = [b for b in (("clonado en %s" % repo["folder"]) if repo["state"] == "clonado" else "", repo["desc"], repo["web"],
                            ("actualizado el %s" % repo["date"]) if repo["date"] else "") if b]
        row = ActionRow(repo["name"] + ("  🔒" if repo["private"] else ""), " · ".join(bits))
        kind = next((k for k in ("wordpress", "prestashop") if k in repo["prefix"] or k in repo["name"]), None)
        row.add_prefix(logo(kind, 20) if kind else MonoLogo("github", 20))
        row.haystack = " ".join((repo["full"], repo["desc"], repo["web"])).lower()
        if repo["state"] == "clonado":
            b = busy_guard(Gtk.Button(label="Traer cambios", valign=Gtk.Align.CENTER,
                           tooltip_text="Actualizar con git pull"), self.busy)
            b.connect("clicked", lambda *_: self.nv_repo_fetch(repo))
        elif repo["state"] == "ocupado":
            b = Gtk.Button(label="Clonar", valign=Gtk.Align.CENTER, sensitive=False,
                           tooltip_text="Ya hay una carpeta con ese nombre")
        else:
            b = css(busy_guard(Gtk.Button(label="Clonar", valign=Gtk.Align.CENTER,
                               tooltip_text="Clonar por SSH en /opt/htdocs"), self.busy), "verde")
            b.connect("clicked", lambda *_: self.nv_repo_fetch(repo))
        # (Clonar, tan ancho como Traer cambios: los botones de todas las filas, en columna; y, aunque no haya ningún
        # Traer cambios en la lista, del ancho que tendría)
        group = getattr(self, "repo_btn_group", None)
        if group is not None:
            group.add_widget(b)
        ref = Gtk.Button(label="Traer cambios")
        b.set_size_request(max(ref.get_preferred_width()[1], b.get_preferred_width()[1]), -1)
        row.add_suffix(b)
        # (detrás, el repositorio en GitHub: sus cambios, ramas y pull requests; solo el logotipo, así
        # todos los botones quedan a la misma altura)
        # (para pegarlo en Nuevo proyecto)
        cp = Gtk.Button(valign=Gtk.Align.CENTER, tooltip_text="Copiar repositorio")
        cp.add(icon("edit-copy-symbolic"))
        cp.connect("clicked", lambda *_: self.nv_repo_copy(repo))
        row.add_suffix(cp)
        gh = Gtk.Button(valign=Gtk.Align.CENTER, tooltip_text="Abrir en GitHub")
        gh.add(MonoLogo("github", 18))
        gh.connect("clicked", lambda *_: self.open_uri("https://github.com/%s" % repo["full"]))
        row.add_suffix(gh)
        return row

    def nv_repo_copy(self, repo):
        Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text("git@github.com:%s.git" % repo["full"], -1)
        self.toast("Repositorio copiado: %s" % repo["name"])

    # ------------------------------------------------------------------ buscar en los repositorios
    def nv_repos_search_dialog(self):
        """«Buscar en los repositorios…»: un plugin de WordPress o un módulo de PrestaShop (por su nombre) o un fichero
        (por su nombre o su ruta), en todos los repositorios de la cuenta, en GitHub y sin clonarlos. Va como una tarea
        (con su avance) y, al acabar, sale la lista de lo encontrado, con su versión, para exportarla."""
        last = getattr(self, "repos_find", {"q": "", "files": False, "all": False})
        dlg = Gtk.Dialog(title="Buscar en los repositorios", transient_for=self.win, modal=True, use_header_bar=True)
        dlg.set_default_size(620, -1)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12, margin=22)
        box.pack_start(label("Buscar en los repositorios de GitHub", "nv-titulo"), False, False, 0)
        box.pack_start(label("Se mira cada repositorio en GitHub (su rama principal), sin clonarlo. Sirve para saber en qué "
                             "proyectos está un plugin o un módulo con una vulnerabilidad, y con qué versión.",
                             "nv-tenue", wrap=True, max_width_chars=70, xalign=0), False, False, 0)
        entry = Gtk.Entry(text=last["q"], activates_default=True, placeholder_text="contact-form-7, wp-file-manager, *.ico…")
        box.pack_start(entry, False, False, 0)
        kinds = Gtk.Box(spacing=18)
        plug = Gtk.RadioButton.new_with_label_from_widget(None, "Plugins de WordPress y módulos de PrestaShop")
        files = Gtk.RadioButton.new_with_label_from_widget(plug, "Ficheros (por su nombre o, con /, su ruta)")
        files.set_active(last["files"])
        kinds.pack_start(plug, False, False, 0)
        kinds.pack_start(files, False, False, 0)
        box.pack_start(kinds, False, False, 0)
        hint = label("", "nv-chico", "nv-tenue", wrap=True, max_width_chars=80, xalign=0)

        def show_hint(*_):
            hint.set_label("Lo que lleva ese texto en su nombre (* y ?, como en la terminal): busca las carpetas de "
                           "wp-content/plugins y los módulos de PrestaShop, y lee la versión de cada uno."
                           if plug.get_active() else
                           "Los ficheros cuyo nombre lleva ese texto, en todo el repositorio. Con /, su ruta entera: "
                           "*/uploads/*.php busca PHP dentro de uploads.")
        plug.connect("toggled", show_hint)
        show_hint()
        box.pack_start(hint, False, False, 0)
        every = Gtk.CheckButton(label="Todos los repositorios (no solo los de sus prefijos)", active=last["all"])
        box.pack_start(every, False, False, 0)
        dlg.get_content_area().add(box)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        go = css(dlg.add_button("Buscar", Gtk.ResponseType.ACCEPT), "verde")
        dlg.set_default_response(Gtk.ResponseType.ACCEPT)
        entry.connect("changed", lambda e: go.set_sensitive(bool(e.get_text().strip())))
        go.set_sensitive(bool(entry.get_text().strip()))
        dlg.show_all()
        resp = run_dialog(dlg)
        q, want_files, want_all = entry.get_text().strip(), files.get_active(), every.get_active()
        dlg.destroy()
        if resp != Gtk.ResponseType.ACCEPT or not q:
            return
        self.repos_find = {"q": q, "files": want_files, "all": want_all}
        folder = os.path.join(LOG_DIR, "temporal")
        os.makedirs(folder, mode=0o700, exist_ok=True)
        out = os.path.join(folder, "busqueda-repositorios-%d.txt" % os.getpid())
        args = ["github", "buscar", q, "--salida", out] + (["--ficheros"] if want_files else []) + (["--todos"] if want_all else [])

        def done(ok, *_):
            if ok:
                self.nv_repos_search_results(out)
        # (una tarea de las de siempre: con «Seguir en segundo plano» y, si hay otra, en la cola. Al acabar, la lista)
        self.run_task("Buscando «%s» en los repositorios" % q, args, on_done=done)

    def nv_repos_search_results(self, path):
        """La lista de lo encontrado (lo que ha escrito «nexum github buscar … --salida»): proyecto, tipo, nombre,
        versión y ruta; al pulsar dos veces una fila, se abre en GitHub. Con «Exportar CSV…»."""
        try:
            with open(path, encoding="utf-8", errors="replace") as f:
                lines = [l.rstrip("\n").split("|") for l in f]
            os.remove(path)
        except OSError as exc:
            message(self.win, "No se ha podido leer el resultado de la búsqueda", str(exc), Gtk.MessageType.ERROR)
            return
        head = next((l for l in lines if l[0] == "T" and len(l) >= 5), ["T", "", "plugins", "0", ""])
        rows = [l[1:8] for l in lines if l[0] == "B" and len(l) >= 8]
        notes = [l[1:3] for l in lines if l[0] == "N" and len(l) >= 3]
        names = {"plugin": "Plugin", "plugin-fichero": "Plugin", "modulo": "Módulo", "fichero": "Fichero"}
        dlg = Gtk.Dialog(title="Búsqueda en los repositorios", transient_for=self.win, modal=True, use_header_bar=True)
        dlg.set_default_size(1000, 640)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10, margin=18)
        projects = len({r[0] for r in rows})
        box.pack_start(label("«%s»: %s en %s" % (head[1], plural(len(rows), "resultado", "resultados"),
                                                 plural(projects, "proyecto", "proyectos")), "nv-titulo"), False, False, 0)
        box.pack_start(label("%s · %s repositorios mirados · %s. Pulsa dos veces una fila para abrirla en GitHub."
                             % ("Ficheros" if head[2] == "ficheros" else "Plugins de WordPress y módulos de PrestaShop",
                                head[3], head[4]), "nv-chico", "nv-tenue", xalign=0, wrap=True), False, False, 0)
        store = Gtk.ListStore(str, str, str, str, str, str)
        for full, _branch, kind, name, ver, rel, url in rows:
            store.append([full.split("/", 1)[-1], names.get(kind, kind), name, ver or "—", rel, url])
        view = Gtk.TreeView(model=store)
        for n, (title, expand) in enumerate((("Proyecto", False), ("Tipo", False), ("Nombre", False), ("Versión", False),
                                             ("Ruta", True))):
            cell = Gtk.CellRendererText(ellipsize=3 if expand else 0)
            col = Gtk.TreeViewColumn(title, cell, text=n)
            col.set_resizable(True)
            col.set_sort_column_id(n)
            col.set_expand(expand)
            view.append_column(col)
        view.connect("row-activated", lambda v, tp, _c: self.open_uri(store[tp][5]))
        sw = Gtk.ScrolledWindow(vexpand=True)
        sw.add(view)
        box.pack_start(sw, True, True, 0)
        if not rows:
            box.pack_start(label("No está en ningún repositorio.", "nv-tenue", xalign=0), False, False, 0)
        if notes:
            box.pack_start(label("No se han podido mirar del todo: " + "; ".join("%s (%s)" % (r, t) for r, t in notes[:8])
                                 + (" y %d más" % (len(notes) - 8) if len(notes) > 8 else ""),
                                 "nv-chico", "aviso", xalign=0, wrap=True), False, False, 0)
        dlg.get_content_area().add(box)
        again = dlg.add_button("Nueva búsqueda…", 1)
        export = css(dlg.add_button("Exportar CSV…", 2), "verde")
        export.set_sensitive(bool(rows))
        dlg.add_button("Cerrar", Gtk.ResponseType.CLOSE)
        _ = again
        dlg.show_all()
        while True:
            resp = run_dialog(dlg)
            if resp == 2:
                self.nv_repos_search_csv(head[1], rows, names)
                continue
            dlg.destroy()
            if resp == 1:
                self.nv_repos_search_dialog()
            return

    def nv_repos_search_csv(self, query, rows, names):
        """Exportar CSV…: la lista en una hoja de cálculo (separada por ;, con su codificación para Excel), en Descargas
        de partida."""
        dlg = Gtk.FileChooserDialog(title="Exportar la búsqueda", transient_for=self.win, action=Gtk.FileChooserAction.SAVE,
                                    do_overwrite_confirmation=True)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        css(dlg.add_button("Exportar", Gtk.ResponseType.ACCEPT), "verde")
        dlg.set_default_response(Gtk.ResponseType.ACCEPT)
        dlg.set_current_folder(GLib.get_user_special_dir(GLib.UserDirectory.DIRECTORY_DOWNLOAD) or os.path.expanduser("~"))
        slug = re.sub(r"[^A-Za-z0-9._-]+", "-", query).strip("-")[:40] or "busqueda"
        dlg.set_current_name("busqueda-%s-%s.csv" % (slug, time.strftime("%Y%m%d-%H%M")))
        path = dlg.get_filename() if run_dialog(dlg) == Gtk.ResponseType.ACCEPT else None
        dlg.destroy()
        if not path:
            return
        if not path.lower().endswith(".csv"):
            path += ".csv"
        try:
            with open(path, "w", encoding="utf-8-sig", newline="") as f:
                w = csv.writer(f, delimiter=";")
                w.writerow(["Proyecto", "Repositorio", "Rama", "Tipo", "Nombre", "Versión", "Ruta", "Enlace"])
                for full, branch, kind, name, ver, rel, url in rows:
                    w.writerow([full.split("/", 1)[-1], full, branch, names.get(kind, kind), name, ver, rel, url])
        except OSError as exc:
            message(self.win, "No se ha podido guardar la hoja de cálculo", str(exc), Gtk.MessageType.ERROR)
            return
        self.toast("Exportada: %s" % os.path.basename(path))

    def nv_repo_fetch(self, repo):
        # (solo con git, en su carpeta y sin sudo: va ya, al lado de la que siga, si no es de la misma carpeta)
        free = self.task_free(repo["folder"])
        if repo["state"] == "clonado":
            if not confirm(self.win, "¿Traer los cambios de GitHub a %s?" % repo["folder"],
                           "Este repositorio ya está clonado en /opt/htdocs/%s. Se traen sus cambios de GitHub (git pull) "
                           "y se juntan con los tuyos. Si chocan con lo que tienes sin subir o sin guardar, no se toca "
                           "nada y se dice." % repo["folder"], "Traer los cambios", task=not free):
                return
            args, title = ["repo-traer", repo["full"], "--actualizar"], "Trayendo los cambios de %s" % repo["name"]
        else:
            args, title = ["repo-traer", repo["full"]], "Clonando %s" % repo["name"]

        def done(ok, *_):
            # (su estado, de nuevo: ya clonado, en su carpeta)
            self.nv_repos_load(cache=True)
            if ok and repo["state"] != "clonado":
                self.toast("%s, en Proyectos" % repo["name"])
        self.run_task(title, args, auto_close=True, done_text="Hecho", on_done=done, free=free)

    def nv_docker_tools(self):
        """Configuración del Apache de Docker (docker-web): su dirección y sus puertos, permitir que Docker
        sin root use los de menos de 1024 y que el navegador acepte el certificado de *.docker.local."""
        w = {"IP": "127.0.0.2", "HTTP": "80", "HTTPS": "443"}
        try:
            for line in open(os.path.join(LOG_DIR, "docker", "web.conf"), encoding="utf-8", errors="replace"):
                k, _, v = line.strip().partition("=")
                if k in w and re.fullmatch(r"[0-9.]{1,15}", v):
                    w[k] = v
        except OSError:
            pass
        try:
            start = int(open("/proc/sys/net/ipv4/ip_unprivileged_port_start").read().strip())
        except (OSError, ValueError):
            start = 1024
        ports_ok = min(int(w["HTTP"]), int(w["HTTPS"])) >= start
        box, lb = tile_group("Docker",
                        "Los proyectos de Docker van con su propio Apache, en otra dirección de este equipo (nunca "
                        "abierta a la red): funcionan sin LAMPP y a la vez que él, con las mismas reglas de seguridad. "
                        "Con los puertos 80 y 443, las direcciones van sin puerto.", tiles=True)
        # La dirección y los dos puertos, juntos en una tarjeta a lo ancho (con Guardar y, si hace falta, Permitir)
        entries = {}
        row = ActionRow("Dirección y puertos",
                        "De este equipo (127.x.x.x; 127.0.0.1 con 80 y 443 es la de LAMPP). HTTP lleva siempre a https; si "
                        "HTTPS no es el 443, las direcciones lo llevan (https://…:8443). "
                        + ("Docker sin root ya puede usar sus puertos." if ports_ok else
                           "Docker sin root aún no puede usar los de menos de 1024: se permite una vez."))
        row.wide = True
        # (los campos en una línea y, debajo, a la derecha, Guardar y, si hace falta, Permitir)
        form = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10, valign=Gtk.Align.CENTER)
        fields = Gtk.Box(spacing=8)
        form.pack_start(fields, False, False, 0)
        buttons = Gtk.Box(spacing=8, halign=Gtk.Align.END)
        form.pack_start(buttons, False, False, 0)
        row.add_suffix(form)
        for key, text, width in (("IP", "Dirección", 13), ("HTTP", "HTTP", 5), ("HTTPS", "HTTPS", 5)):
            field = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
            field.pack_start(label(text, "nv-chico", "nv-tenue"), False, False, 0)
            e = Gtk.Entry(text=w[key], width_chars=width, max_length=15)
            field.pack_start(e, False, False, 0)
            fields.pack_start(field, False, False, 0)
            entries[key] = e

        def save(*_):
            ip, http, https = (entries[k].get_text().strip() for k in ("IP", "HTTP", "HTTPS"))
            if not re.fullmatch(r"127\.\d{1,3}\.\d{1,3}\.\d{1,3}", ip) or not http.isdigit() or not https.isdigit():
                message(self.win, "Dirección o puertos no válidos",
                        "La dirección tiene que ser de este equipo (127.x.x.x, como 127.0.0.2) y los puertos, números.",
                        Gtk.MessageType.WARNING)
                return
            self.run_task("Dirección y puertos del Apache de Docker", ["docker-web", "puertos", ip, http, https],
                          done_text="Apache de Docker en %s (%s y %s)" % (ip, http, https), auto_close=True,
                          on_done=lambda *a: (run_quick(["gui-docker"], self.on_docker_data), self.build_tools()))
        if not ports_ok:
            b = busy_guard(Gtk.Button(label="Permitir",
                           tooltip_text="Permitir puertos desde el %s"
                           % min(int(w["HTTP"]), int(w["HTTPS"]))), self.busy)
            b.connect("clicked", lambda *_: self.run_task(
                "Permitiendo los puertos del Apache de Docker", ["docker-web", "permitir"], auto_close=True,
                done_text="Docker ya puede usar sus puertos",
                on_done=lambda *a: (run_quick(["gui-docker"], self.on_docker_data), self.build_tools())))
            buttons.pack_start(b, False, False, 0)
        b = css(busy_guard(Gtk.Button(label="Guardar"), self.busy), "verde")
        b.connect("clicked", save)
        buttons.pack_start(b, False, False, 0)
        lb.add(row)
        # DNS comodín de *.docker.test: los dominios de Docker ya no van en /etc/hosts (sin contraseña al
        # añadir proyectos o versiones). web.local y lo demás, igual
        conf = {}
        try:
            for line in open(os.path.join(LOG_DIR, "docker", "web.conf"), encoding="utf-8", errors="replace"):
                k, _, v = line.strip().partition("=")
                conf[k] = v
        except OSError:
            pass
        dns = conf.get("DNS") == "1" and conf.get("TLD") == "docker.test"
        row = ActionRow("DNS de *.docker.test",
                        "Puesto: los dominios de Docker (<proyecto>-php83.docker.test) no van en /etc/hosts ni piden la contraseña"
                        if dns else "Los dominios de Docker pasan a .docker.test y dejan de ir en /etc/hosts: sin contraseña al "
                        "añadir proyectos o versiones. web.local, los proyectos de siempre y las tiendas falseadas, igual")
        b = busy_guard(Gtk.Button(label="Quitar" if dns else "Activar", valign=Gtk.Align.CENTER), self.busy)
        b.connect("clicked", lambda *_: self.nv_docker_dns(not dns))
        row.add_suffix(b)
        lb.add(row)
        row = ActionRow("Certificado de *.docker.local y *.docker.test",
                        "Chrome y Firefox lo aceptan sin aviso: solo vale para esos dominios (no es de una CA)")
        b = busy_guard(Gtk.Button(label="Confiar", valign=Gtk.Align.CENTER), self.busy)
        b.connect("clicked", lambda *_: self.run_task("Certificado de Docker en el navegador", ["docker-web", "confiar"],
                                                      done_text="El navegador acepta el certificado de Docker", auto_close=True))
        row.add_suffix(b)
        lb.add(row)
        # Los proyectos sin visitas se paran solos (docker-reposo): cuántas horas (0: nunca; 3 si no se ha dicho)
        try:
            idle = open(os.path.join(LOG_DIR, "docker", "reposo"), encoding="utf-8").read(10).strip()
        except OSError:
            idle = "3"
        idle = idle if re.fullmatch(r"[0-9]|1[0-9]|2[0-4]", idle) else "3"
        try:
            last = open(os.path.join(LOG_DIR, "docker-reposo.log"), encoding="utf-8", errors="replace").read().strip().splitlines()[-1]
        except (OSError, IndexError):
            last = ""
        row = ActionRow("Parar los proyectos sin visitas",
                        ("Un proyecto de Docker que lleva esas horas sin ninguna visita (tampoco por el túnel) se para "
                         "solo, y con él lo común que ya no use nadie (su MariaDB, el Apache de Docker): no gasta "
                         "memoria ni CPU. Se mira cada 15 minutos, también con la ventana cerrada. Al entrar en uno "
                         "parado, la web lo dice: se arranca en la pestaña Docker." if idle != "0" else
                         "Apagado: los proyectos de Docker siguen en marcha hasta que se paren a mano")
                        + ("\nLo último: %s" % last if last and idle != "0" else ""))
        row.wide = True
        combo = busy_guard(Gtk.ComboBoxText(valign=Gtk.Align.CENTER), self.busy)
        for h in ("0", "1", "2", "3", "4", "6", "8", "12", "24"):
            combo.append(h, "Nunca" if h == "0" else "A la hora sin visitas" if h == "1" else "A las %s h sin visitas" % h)
        if not combo.set_active_id(idle):
            combo.append(idle, "A las %s h sin visitas" % idle)
            combo.set_active_id(idle)
        combo.connect("changed", lambda c: c.get_active_id() != idle and run_quick(
            ["docker-reposo", "horas", c.get_active_id()],
            lambda rc, out: (self.toast((out.strip().splitlines() or ["Hecho"])[-1]), self.build_tools(), False)[2]))
        row.add_suffix(combo)
        lb.add(row)
        # WP-CLI en las imágenes de PHP (docker-wp-cli): apagado de serie, la imagen es la de todos los proyectos
        wp_on = os.path.exists(os.path.join(LOG_DIR, "docker", "wp-cli"))
        row = ActionRow("WP-CLI en los contenedores de PHP",
                        "Puesto: wp dentro de los contenedores, con la base de datos de Docker (docker exec <contenedor> wp …). "
                        "Vale para todos los proyectos de Docker" if wp_on else
                        "Apagado: los contenedores de PHP no traen wp. Al ponerlo, vale para todos los proyectos de Docker")
        row.wide = True
        sw = busy_guard(Gtk.Switch(active=wp_on, valign=Gtk.Align.CENTER), self.busy)
        sw.connect("notify::active", lambda s, _p: s.get_active() != wp_on and self.nv_docker_wp_cli(s.get_active()))
        row.add_suffix(sw)
        lb.add(row)
        self.nv_docker_extras(lb)
        self.tools_box.pack_start(box, False, False, 0)
        self.tools_box.reorder_child(box, 2)
        box.show_all()

    def nv_docker_extras(self, lb):
        """Configuración, Docker: la PostgreSQL común (docker-postgres) y el Nginx común (docker-nginx), con lo
        que diga su estado al llegar."""
        pg = ActionRow("PostgreSQL de Docker", "Consultando…")
        pg.wide = True
        lb.add(pg)
        ng = ActionRow("Nginx de Docker", "Consultando…")
        ng.wide = True
        lb.add(ng)
        ngp = ActionRow("Proyectos en el Nginx de Docker", "Consultando…")
        ngp.wide = True
        lb.add(ngp)
        sub = lambda r, t: (r.subtitle.set_label(t), r.subtitle.set_ellipsize(0), r.subtitle.set_line_wrap(True))
        # (lo de cada una, debajo de su texto y a la derecha: al lado, el texto se quedaba en una columna estrecha)
        def below(r, w):
            w.set_halign(Gtk.Align.END)
            w.set_margin_top(8)
            r.texts.pack_start(w, False, False, 0)
            r.texts.show_all()
        # (Configuración pone en la ventana solo el apartado elegido: sin ventana aún, la fila vale; destruida, no)
        gone = set()
        for r in (pg, ng, ngp):
            r.connect("destroy", lambda w: gone.add(id(w)))
        done = lambda *_: self.build_tools()

        def pg_got(_rc, out):
            if id(pg) in gone:
                return False
            lines = parse_lines(out)
            have = [f for f in lines if f[0] == "G" and len(f) >= 5]
            offer = next((f[1].split() for f in lines if f[0] == "O" and len(f) >= 2), [])
            sub(pg, "Una común por versión, como las MariaDB, para todos los proyectos de Docker: desde sus PHP, "
                "nexum-postgres-<versión>, puerto 5432; desde este equipo (tus herramientas de BBDD), 127.0.0.1 y su puerto. "
                "Usuario postgres. Con alguna, las imágenes de PHP de Docker traen pgsql y pdo_pgsql." +
                ("" if have else " Aún no hay ninguna."))
            form = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8, valign=Gtk.Align.CENTER)
            for f in have:
                v, st, port = f[1], f[2], f[3]
                line = Gtk.Box(spacing=8, halign=Gtk.Align.END)
                line.pack_start(label("PostgreSQL %s · %s · 127.0.0.1:%s" % (v, {"marcha": "en marcha", "parado": "parada"}.get(st, st), port),
                                      "nv-chico", valign=Gtk.Align.CENTER), False, False, 0)
                b = busy_guard(Gtk.Button(label="Copiar contraseña"), self.busy)
                b.connect("clicked", lambda *_x, v=v: self.nv_pg_copy(v))
                line.pack_start(b, False, False, 0)
                act = "parar" if st == "marcha" else "arrancar"
                b = busy_guard(Gtk.Button(label="Parar" if st == "marcha" else "Arrancar"), self.busy)
                b.connect("clicked", lambda *_x, v=v, act=act: self.run_task(
                    "PostgreSQL %s de Docker" % v, ["docker-postgres", act, v], auto_close=True, progress=act == "arrancar",
                    done_text="PostgreSQL %s %s" % (v, "parada" if act == "parar" else "en marcha"), on_done=done))
                line.pack_start(b, False, False, 0)
                b = css(busy_guard(Gtk.Button(label="Borrar"), self.busy), "destructive-action")
                b.connect("clicked", lambda *_x, v=v: self.nv_pg_delete(v))
                line.pack_start(b, False, False, 0)
                form.pack_start(line, False, False, 0)
            free = [v for v in offer if v not in [f[1] for f in have]]
            if free:
                line = Gtk.Box(spacing=8, halign=Gtk.Align.END)
                combo = Gtk.ComboBoxText()
                for v in free:
                    combo.append_text(v)
                combo.set_active(0)
                line.pack_start(combo, False, False, 0)
                b = css(busy_guard(Gtk.Button(label="Crear"), self.busy), "verde")
                b.connect("clicked", lambda *_x: self.nv_pg_create(combo.get_active_text()))
                line.pack_start(b, False, False, 0)
                form.pack_start(line, False, False, 0)
            below(pg, form)
            return False

        def ng_got(_rc, out):
            if id(ng) in gone:
                return False
            lines = parse_lines(out)
            x = next((f for f in lines if f[0] == "X" and len(f) >= 5), None)
            projects = [f for f in lines if f[0] == "Y" and len(f) >= 4]
            if x is None or x[1] == "?":
                sub(ng, "Docker no está en marcha: arráncalo en la pestaña Docker")
                sub(ngp, "—")
                return False
            st, ip, http, https = x[1], x[2], x[3], x[4]
            sub(ng, "Uno común, al lado del Apache de Docker, para los proyectos de Docker que le añadas: en %s, con los mismos "
                "dominios, en los puertos %s (http) y %s (https). %s" % (ip, http, https,
                {"marcha": "En marcha.", "parado": "Parado.", "nuevo": "Aún no se ha creado: «Arrancar» lo crea (imagen oficial de Nginx)."}.get(st, "")))
            form = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8, valign=Gtk.Align.CENTER)
            fields = Gtk.Box(spacing=8, halign=Gtk.Align.END)
            entries = {}
            for key, val in (("HTTP", http), ("HTTPS", https)):
                fb = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3)
                fb.pack_start(label(key, "nv-chico", "nv-tenue"), False, False, 0)
                e = Gtk.Entry(text=val, width_chars=5, max_length=5)
                fb.pack_start(e, False, False, 0)
                fields.pack_start(fb, False, False, 0)
                entries[key] = e
            form.pack_start(fields, False, False, 0)
            buttons = Gtk.Box(spacing=8, halign=Gtk.Align.END)

            def save(*_):
                h, hs = entries["HTTP"].get_text().strip(), entries["HTTPS"].get_text().strip()
                if not (h.isdigit() and hs.isdigit() and 1024 <= int(h) <= 65535 and 1024 <= int(hs) <= 65535) or h == hs:
                    message(self.win, "Puertos no válidos", "Dos números distintos, de 1024 a 65535 (como 8081 y 8444).",
                            Gtk.MessageType.WARNING)
                    return
                self.run_task("Puertos del Nginx de Docker", ["docker-nginx", "puertos", h, hs], auto_close=True,
                              done_text="Nginx de Docker en los puertos %s y %s" % (h, hs), on_done=done)
            b = busy_guard(Gtk.Button(label="Guardar puertos"), self.busy)
            b.connect("clicked", save)
            buttons.pack_start(b, False, False, 0)
            act = "parar" if st == "marcha" else "arrancar"
            b = busy_guard(Gtk.Button(label="Parar" if st == "marcha" else "Arrancar"), self.busy)
            if st != "marcha":
                css(b, "verde")
            b.connect("clicked", lambda *_x: self.run_task("Nginx de Docker", ["docker-nginx", act], auto_close=True,
                                                          progress=act == "arrancar", on_done=done,
                                                          done_text="Nginx de Docker %s" % ("parado" if act == "parar" else "en marcha")))
            buttons.pack_start(b, False, False, 0)
            form.pack_start(buttons, False, False, 0)
            below(ng, form)
            # Los proyectos: los del Apache de Docker, cada uno con su casilla
            if not projects:
                sub(ngp, "Aún no hay proyectos de Docker: créalos en la pestaña Docker")
            else:
                sub(ngp, "Marca los que van también por el Nginx de Docker (con el Apache de Docker siguen igual). Al pasar el "
                    "ratón, sus direcciones")
                grid = Gtk.FlowBox(selection_mode=Gtk.SelectionMode.NONE, min_children_per_line=2, max_children_per_line=4, column_spacing=12,
                                   valign=Gtk.Align.CENTER)
                for f in projects:
                    cb = busy_guard(Gtk.CheckButton(label=f[1], active=f[2] == "1"), self.busy)
                    cb.set_tooltip_text("\n".join(f[3].split()) or f[1])
                    cb.connect("toggled", lambda w, slug=f[1]: self.run_task(
                        "Nginx de Docker: %s" % slug, ["docker-nginx", "anadir" if w.get_active() else "quitar", slug],
                        auto_close=True, done_text="%s %s" % (slug, "en el Nginx de Docker" if w.get_active() else "fuera del Nginx de Docker"),
                        on_done=done))
                    grid.add(cb)
                below(ngp, grid)
                grid.set_halign(Gtk.Align.FILL)
            return False
        run_quick(["docker-postgres"], pg_got)
        run_quick(["docker-nginx"], ng_got)

    def nv_pg_create(self, v):
        if not v or not confirm(self.win, "¿Crear la PostgreSQL %s de Docker?" % v,
                                "Una común para todos los proyectos de Docker, con el usuario postgres y una contraseña al azar "
                                "(«Copiar contraseña»). Se descarga su imagen oficial y, si tienes imágenes de PHP de Docker, se "
                                "rehacen con pgsql y pdo_pgsql (unos minutos cada una).", "Crear"):
            return
        self.run_task("Creando la PostgreSQL %s de Docker" % v, ["docker-postgres", "arrancar", v], progress=True,
                      auto_close=True, done_text="PostgreSQL %s en marcha" % v, on_done=lambda *_: self.build_tools())

    def nv_pg_delete(self, v):
        if not confirm(self.win, "¿Borrar la PostgreSQL %s de Docker?" % v,
                       "Se borran su contenedor y todas sus BBDD. No se puede deshacer.", "Borrar", destructive=True):
            return
        self.run_task("Borrando la PostgreSQL %s de Docker" % v, ["docker-postgres", "borrar", v], auto_close=True,
                      done_text="PostgreSQL %s borrada" % v, on_done=lambda *_: self.build_tools())

    def nv_pg_copy(self, v):
        """La contraseña del usuario postgres, al portapapeles (de su .env, solo tuyo)."""
        try:
            for line in open(os.path.join(LOG_DIR, "docker", "postgres-%s" % v, ".env"), encoding="utf-8"):
                if line.startswith("PG_PASS="):
                    Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text(line.strip()[8:], -1)
                    self.toast("Contraseña de postgres copiada")
                    return
        except OSError:
            pass
        self.toast("No se ha podido leer su contraseña")

    def nv_tunnel_tools(self):
        """Configuración, Túnel de Cloudflare: cloudflared, el túnel abierto (con Cerrar) y su registro. La
        contraseña, las horas y el admin de cada túnel se eligen al abrirlo («Compartir»)."""
        box, lb = tile_group("Túnel de Cloudflare",
                        "Para enseñar una web de este equipo a un cliente o a un compañero: una dirección "
                        "https://….trycloudflare.com (sin cuenta de Cloudflare; cambia cada vez) con contraseña, "
                        "que se cierra sola. Sin abrir puertos del router. La web no se toca: su dominio local se "
                        "cambia por el del túnel al pasar. Se abre con «Compartir» en el visor del proyecto, y "
                        "ahí se elige su contraseña, cuánto dura y si se bloquea el admin.")
        self.tools_box.pack_start(box, False, False, 0)
        self.tools_box.reorder_child(box, 3)
        def fill(rc, out):
            info = next((f for f in parse_lines(out) if f[0] == "I" and len(f) >= 4), None)
            row = ActionRow("cloudflared", "Aún no está: se descarga de GitHub la primera vez que compartes (unos 40 MB)"
                            if not info or info[1] != "1" else "Versión %s, en ~/.nexum/tunel" % info[2])
            if info and (info[1] != "1" or info[2] != info[3]):
                b = busy_guard(Gtk.Button(label="Instalar" if info[1] != "1" else "Actualizar a la %s" % info[3],
                               valign=Gtk.Align.CENTER), self.busy)
                b.connect("clicked", lambda *_: self.run_task("Instalando cloudflared", ["tunel-instalar"], progress=True, auto_close=True,
                                                              done_text="cloudflared instalado",
                                                              on_done=lambda *a: self.build_tools()))
                row.add_suffix(b)
            lb.insert(row, 0)
            row.show_all()
            return False
        run_quick(["tunel"], fill)
        # (cloudflared y el registro, juntos en una fila; el túnel abierto, debajo a lo ancho)
        reg = os.path.join(LOG_DIR, "tunel", "registro")
        if os.path.isfile(reg):
            row = ActionRow("Registro del túnel", "Quién entra, las contraseñas equivocadas y lo que se bloquea (el último túnel)")
            b = Gtk.Button(label="Ver", valign=Gtk.Align.CENTER)
            b.connect("clicked", lambda *_: self.show_log_tail(reg))
            row.add_suffix(b)
            lb.add(row)
        st = tunnel_state()
        if st:
            row = ActionRow("Túnel abierto", "%s → %s, hasta las %s" % (st["url"], st["target"],
                                                                       time.strftime("%H:%M", time.localtime(st["expires"]))))
            row.add_suffix(Gtk.Button(label="Ver", valign=Gtk.Align.CENTER))
            row.suffix.get_children()[-1].connect("clicked", lambda *_: self.nv_share_dialog())
            b = css(Gtk.Button(label="Cerrar", valign=Gtk.Align.CENTER), "destructive-action")
            b.connect("clicked", lambda *_: self.nv_tunnel_close())
            row.add_suffix(b)
            row.wide = True
            lb.add(row)
        box.show_all()

    def nv_place_buttons(self, acts, btns, fixed=(), conf=None, visor="proyectos"):
        """Los botones de un visor (clave: botón) en acts: los que se ven en él, en su orden y con su estilo. fixed:
        los que van siempre (botón, icono, nombre), ya colocados: con el mismo estilo y el mismo tamaño."""
        conf = conf or buttons_conf(visor)
        for key in conf["order"]:
            if key in btns and key not in conf["hidden"]:
                b = btns[key]
                self.nv_restyle(b, conf, ("logo", b.nv_logo) if getattr(b, "nv_logo", None) else visor_spec(key),
                                dict((k, n) for k, n, _i in VISOR_BUTTONS)[key])
                if isinstance(acts, Gtk.FlowBox):
                    nv_flow_add(acts, b)
                else:
                    acts.pack_start(b, False, False, 0)
        for b, spec, name in fixed:
            self.nv_restyle(b, conf, spec, name)

    def nv_restyle(self, b, conf, spec, name):
        """Un botón de nv_button (o un menú de nv_menu_button) como dice conf: con su nombre (como está),
        solo el icono o con el icono y el nombre debajo, en un cuadrado de conf["size"] de lado."""
        if conf["style"] == "nombre":
            return
        old = b.get_child()
        texts = [w.get_text() for w in old.get_children() if isinstance(w, Gtk.Label)] \
            if isinstance(old, Gtk.Container) else []
        name = texts[0] if texts else name
        tip = b.get_tooltip_text()
        b.remove(old)
        side = conf["size"]
        if isinstance(b, Gtk.Button):
            b.set_relief(Gtk.ReliefStyle.NORMAL)
        css(b, "nv-proyecto-btn", "nv-boton-cuadrado")
        if conf["style"] == "icono":
            b.add(button_icon(spec, max(16, side // 2)))
            # (⋮ «Más», sin mensaje: solo despliega su menú)
            b.set_tooltip_text(None if name == "Más" else
                               "%s: %s" % (name, tip) if tip and not tip.startswith(name) else tip or name)
        elif conf.get("compacto"):
            # (el visor de arriba: pequeños, siempre del mismo lado, con el nombre en letra pequeña; ⋮, solo el icono)
            top_icon, chars = top_visor_sizes(side)
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=3, valign=Gtk.Align.CENTER)
            box.pack_start(button_icon(spec, top_icon + (4 if conf.get("sin_nombre") else 0)), False, False, 0)
            if name != "Más" and not conf.get("sin_nombre"):
                box.pack_start(label(square_name(name, side - 6, chars, "nv-visor-nombre"), "nv-visor-nombre", xalign=0.5,
                                     ellipsize=3, max_width_chars=chars), False, False, 0)
                if not b.get_tooltip_text():
                    b.set_tooltip_text(name)
            b.add(box)
            b.get_style_context().add_class("nv-visor-btn")
        else:
            side = max(side, BUTTON_SIZE_NAMED)
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4, valign=Gtk.Align.CENTER)
            box.pack_start(button_icon(spec, max(18, side * 2 // 5)), False, False, 0)
            # (⋮, solo el icono)
            if name != "Más":
                box.pack_start(label(square_name(name, side - 10, max(6, side // 8), "nv-chico"), "nv-chico", xalign=0.5, ellipsize=3,
                                     max_width_chars=max(6, side // 8)), False, False, 0)
            b.add(box)
        b.set_size_request(side, side)
        b.set_valign(Gtk.Align.CENTER)
        b.show_all()

    def nv_buttons_dialog(self, visor="proyectos"):
        """Personalizar los botones de cada visor (el de arriba, el de Proyectos y el de Docker): cuáles se ven y en qué
        orden, y cómo (el estilo y los tamaños, de todos). El orden, arrastrándolos en la vista previa; al pulsar uno, se
        oculta o se vuelve a ver (los ocultos, apagados). Se abre en el visor desde el que se pide."""
        conf = buttons_conf()
        up = getattr(self, "visor_mode", None) == "arriba"
        visors = [(k, n) for k, n in VISORS if k != "arriba" or up]
        cur = {"v": visor if visor in dict(visors) else "proyectos"}
        dlg = Gtk.Dialog(title="Botones del proyecto", transient_for=self.win, modal=True, use_header_bar=True)
        dlg.set_default_size(760, -1)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12, margin=22)
        box.pack_start(label("Botones de los visores", "nv-titulo"), False, False, 0)
        box.pack_start(label("Cada visor, con los suyos: el %sde Proyectos (el proyecto cargado) y el de cada proyecto de "
                             "Docker. ⋮, el último, y los propios de Docker (Versiones de PHP, Arrancar o Parar) se ven "
                             "siempre; Docker, Actualizar y Unlink son solo del proyecto cargado. El estilo y los "
                             "tamaños valen para todos. "
                             "«Icono y nombre en horizontal», solo en Proyectos y Docker: arriba van siempre cuadrados."
                             % ("de arriba, el " if up else ""),
                             "nv-tenue", wrap=True, max_width_chars=100), False, False, 0)
        side = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        box.pack_start(side, False, False, 0)
        grid = Gtk.Grid(column_spacing=12, row_spacing=10)
        # (qué visor se está eligiendo: los botones de uno no cambian los de los otros)
        grid.attach(label("Visor", valign=Gtk.Align.CENTER, xalign=0), 0, 0, 1, 1)
        pick = css(Gtk.Box(halign=Gtk.Align.START), "linked")
        first = None
        for key, name in visors:
            rb = Gtk.RadioButton.new_with_label_from_widget(first, name)
            rb.set_mode(False)
            rb.set_active(key == cur["v"])
            rb.connect("toggled", lambda w, k=key: w.get_active() and (cur.update(v=k), show_preview()))
            pick.pack_start(rb, False, False, 0)
            first = first or rb
        grid.attach(pick, 1, 0, 2, 1)
        grid.attach(label("Estilo", valign=Gtk.Align.CENTER, xalign=0), 0, 1, 1, 1)
        combo = Gtk.ComboBoxText(hexpand=True)
        for key, text in BUTTON_STYLES:
            combo.append(key, text)
        combo.set_active_id(conf["style"])
        grid.attach(combo, 1, 1, 2, 1)
        # (el tamaño del visor de arriba, aparte: de su tamaño de siempre a un poco más grande)
        top_scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, TOP_VISOR_SIDE, TOP_VISOR_MAX, 4)
        top_scale.set_draw_value(False)
        top_scale.set_hexpand(True)
        top_scale.set_value(conf["arriba"])
        top_lbl = label("", "nv-mono", "nv-tenue", width_chars=9)
        scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, BUTTON_SIZE_MIN, BUTTON_SIZE_MAX, 4)
        scale.set_draw_value(False)
        scale.set_hexpand(True)
        scale.set_value(conf["size"])
        size_lbl = label("", "nv-mono", "nv-tenue", width_chars=9)
        # (con el visor arriba, el otro tamaño es el de los botones de Proyectos y Docker)
        sizes = [("Tamaño arriba", top_scale, top_lbl), ("Tamaño en Proyectos\ny Docker", scale, size_lbl)] if up \
            else [("Tamaño", scale, size_lbl)]
        for n, (text, sc, lbl) in enumerate(sizes, 2):
            grid.attach(label(text, valign=Gtk.Align.CENTER, xalign=0), 0, n, 1, 1)
            grid.attach(sc, 1, n, 1, 1)
            grid.attach(lbl, 2, n, 1, 1)
        side.pack_start(grid, False, False, 0)
        # Vista previa: los botones del visor elegido, como quedarán (con ⋮, el último). Se ordenan arrastrándolos
        hint = label("", "nv-chico", "nv-tenue", wrap=True, max_width_chars=100, xalign=0)
        side.pack_start(hint, False, False, 0)
        # (en varias filas si no caben: se ven todos, del tamaño que tendrán)
        preview = Gtk.FlowBox(selection_mode=Gtk.SelectionMode.NONE, column_spacing=8, row_spacing=8,
                              max_children_per_line=14, homogeneous=False, margin=4)
        side.pack_start(preview, False, False, 0)
        # (drop, a mano en las pruebas: el arrastre de verdad necesita el ratón)
        preview.nv_drop = lambda *a: drop(*a)
        preview.nv_visor = lambda k: [rb.set_active(True) for rb in pick.get_children()
                                      if rb.get_label() == dict(visors)[k]]
        touched = {"size": False}
        target = [Gtk.TargetEntry.new("nexum/boton-visor", Gtk.TargetFlags.SAME_APP, 0)]

        def mine():
            return conf["visores"][cur["v"]]

        def drop(key, onto, after):
            """Pone key delante (o detrás) de onto; onto None: al final, delante de ⋮."""
            o = mine()["order"]
            if key == onto or key not in o:
                return
            o.remove(key)
            o.insert(len(o) if onto is None else o.index(onto) + (1 if after else 0), key)
            GLib.idle_add(lambda: (show_preview(), False)[1])

        def toggle(key):
            hidden = mine()["hidden"]
            (hidden.discard if key in hidden else hidden.add)(key)
            GLib.idle_add(lambda: (show_preview(), False)[1])

        def mark(w, cls):
            ctx = w.get_style_context()
            for c in ("nv-soltar-antes", "nv-soltar-despues"):
                ctx.remove_class(c) if c != cls else ctx.add_class(c)

        def drag_icon(w, ctx):
            """Al arrastrar, el propio botón bajo el ratón (y apagado en su sitio mientras tanto)."""
            a = w.get_allocation()
            pix = Gdk.pixbuf_get_from_window(w.get_window(), a.x, a.y, a.width, a.height) if w.get_window() else None
            if pix is not None:
                Gtk.drag_set_icon_pixbuf(ctx, pix, a.width // 2, a.height // 2)
            w.set_opacity(0.3)

        def make_drop(b, key, after_all=False):
            b.drag_dest_set(Gtk.DestDefaults.MOTION | Gtk.DestDefaults.DROP, target, Gdk.DragAction.MOVE)
            b.drag_dest_set_track_motion(True)
            b.connect("drag-motion", lambda w, _c, x, _y, _t: mark(w, "nv-soltar-antes" if not after_all
                                                                   and x < w.get_allocated_width() // 2 else
                                                                   "nv-soltar-despues") or False)
            b.connect("drag-leave", lambda w, *_: mark(w, None))
            b.connect("drag-data-received", lambda w, _c, x, _y, data, *_: drop(
                (data.get_data() or b"").decode("utf-8", "replace"), None if after_all else key,
                x >= w.get_allocated_width() // 2))

        def show_preview(*_):
            conf["style"] = combo.get_active_id() or "nombre"
            conf["size"] = int(scale.get_value())
            conf["arriba"] = int(top_scale.get_value())
            square = conf["style"] != "nombre"
            scale.set_sensitive(square)
            side_px = max(conf["size"], BUTTON_SIZE_NAMED) if conf["style"] == "grande" else conf["size"]
            size_lbl.set_label("%d×%d px" % (side_px, side_px) if square else "—")
            top_lbl.set_label("%d×%d px" % (conf["arriba"], conf["arriba"]))
            top = cur["v"] == "arriba"
            where = {"arriba": "en el visor de arriba", "proyectos": "en Proyectos", "docker": "en Docker"}[cur["v"]]
            hint.set_label("Así quedan %s. Arrastra un botón para cambiarlo de sitio; púlsalo para ocultarlo o volver a "
                           "verlo (los ocultos, apagados)." % where)
            ctx = preview.get_style_context()
            (ctx.add_class if top else ctx.remove_class)("nv-visor-arriba")
            preview.foreach(preview.remove)
            look = dict(conf, style="grande", size=conf["arriba"], compacto=True,
                        sin_nombre=conf["style"] == "icono") if top else dict(conf)
            # (los de este visor: Docker, Actualizar y Unlink, solo en el del proyecto cargado. Salen todos, también
            # los ocultos: apagados, para poder volver a verlos)
            order = [k for k in mine()["order"] if k not in LOADED_ONLY or cur["v"] != "docker"]
            look.update(order=order, hidden=set())
            btns = {}
            for key, name, _spec in VISOR_BUTTONS:
                btns[key] = nv_button(button_icon(visor_spec(key), 18), name, None, None, "nv-proyecto-btn")
            more = self.nv_menu_button(None, "view-more-symbolic", [])
            fixed = [(more, ("icono", "view-more-symbolic"), "Más")]
            row = Gtk.Box()
            self.nv_place_buttons(row, btns, fixed, look)
            names = dict((k, n) for k, n, _i in VISOR_BUTTONS)
            for key in order:
                b = btns[key]
                if b.get_parent():
                    b.get_parent().remove(b)
                hidden = key in mine()["hidden"]
                b.set_opacity(0.35 if hidden else 1)
                b.set_tooltip_text("%s (oculto): púlsalo para verlo; arrástralo para cambiarlo de sitio" % names[key]
                                   if hidden else
                                   "%s: arrástralo para cambiarlo de sitio; púlsalo para ocultarlo" % names[key])
                b.drag_source_set(Gdk.ModifierType.BUTTON1_MASK, target, Gdk.DragAction.MOVE)
                b.connect("drag-begin", drag_icon)
                b.connect("drag-end", lambda w, _c, k=key: w.set_opacity(0.35 if k in mine()["hidden"] else 1))
                b.connect("drag-data-get", lambda _w, _c, data, *_a, k=key: data.set(data.get_target(), 8,
                                                                                     k.encode("utf-8")))
                make_drop(b, key)
                b.connect("clicked", lambda _w, k=key: toggle(k))
                if top:
                    b.get_style_context().add_class("nv-visor-btn")
                preview.add(b)
            # ⋮, siempre el último: soltar encima de él lleva al final
            if more.get_parent():
                more.get_parent().remove(more)
            more.set_sensitive(True)
            more.set_tooltip_text("Siempre el último: suelta aquí un botón para llevarlo al final")
            make_drop(more, None, after_all=True)
            if top:
                # (arriba, como en la barra: sin recuadro, con los tres puntos blancos)
                more.remove(more.get_child())
                more.add(MoreDots())
                ctx = more.get_style_context()
                for c in ("nv-proyecto-btn", "nv-boton-cuadrado"):
                    ctx.remove_class(c)
                ctx.add_class("nv-mas-arriba")
                more.set_size_request(-1, conf["arriba"])
            preview.add(more)
            for child in preview.get_children():
                child.set_can_focus(False)
                # (cada uno de su tamaño, sin estirarse al ancho de la columna)
                child.get_child().set_halign(Gtk.Align.START)
                child.get_child().set_can_focus(False)
            preview.show_all()

        def style_changed(*_):
            if not touched["size"]:
                scale.set_value(BUTTON_SIZES.get(combo.get_active_id(), conf["size"]))
            show_preview()

        def size_changed(*_):
            touched["size"] = True
            show_preview()
        combo.connect("changed", style_changed)
        scale.connect("value-changed", size_changed)
        top_scale.connect("value-changed", show_preview)
        show_preview()

        def reset(*_):
            # (todos los visores, con todos sus botones en el orden de siempre)
            for key, _n in VISORS:
                conf["visores"][key] = {"order": [k for k, _n2, _i in VISOR_BUTTONS], "hidden": set(VISOR_HIDDEN_NEW)}
            touched["size"] = False
            top_scale.set_value(TOP_VISOR_SIDE)
            combo.set_active_id("nombre")
            show_preview()
        rb = css(Gtk.Button(label="Como al principio", halign=Gtk.Align.START,
                            tooltip_text="Volver a los botones de siempre"), "flat")
        rb.connect("clicked", reset)
        side.pack_end(rb, False, False, 0)
        dlg.get_content_area().add(box)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        css(dlg.add_button("Guardar", Gtk.ResponseType.ACCEPT), "verde")
        dlg.set_default_response(Gtk.ResponseType.ACCEPT)
        dlg.show_all()
        resp = run_dialog(dlg)
        conf["style"] = combo.get_active_id() or "nombre"
        conf["size"] = int(scale.get_value())
        conf["arriba"] = int(top_scale.get_value())
        dlg.destroy()
        if resp != Gtk.ResponseType.ACCEPT:
            return
        try:
            buttons_save(conf)
        except OSError as exc:
            message(self.win, "No se han podido guardar los botones", str(exc), Gtk.MessageType.ERROR)
            return
        self.nv_tunnel_refresh()
        self.toast("Botones del proyecto guardados")

    # ------------------------------------------------------------------ FileZilla
    def nv_filezilla_button(self, name, folder):
        """FileZilla, en el visor: abre FileZilla con el sitio de este proyecto (y su carpeta a la izquierda). Sin
        sitio elegido, lo pregunta antes; sin FileZilla, dice cómo instalarlo."""
        site = filezilla_links().get(name)
        tip = ("Abrir FileZilla con el sitio «%s»" % site[2:].replace("\\/", "/") if site else
               "Elegir el sitio de FileZilla de este proyecto y abrirlo")
        b = nv_button(logo("filezilla", 18), "FileZilla", tip, lambda *_: self.nv_filezilla(name, folder),
                      "nv-proyecto-btn")
        b.nv_logo = "filezilla"
        return b

    def nv_filezilla(self, name, folder, choose=False):
        """Abre FileZilla con el sitio del proyecto (filezilla -c) y su carpeta (-a). choose (o sin sitio, o si ya no
        está en el Gestor de sitios): antes se elige."""
        fz = filezilla_cmd()
        if fz is None:
            self.nv_filezilla_install()
            return
        cmd, xml = fz
        sites = filezilla_sites(xml)
        site = filezilla_links().get(name)
        if choose or not site or site not in [x["path"] for x in sites]:
            site = self.nv_filezilla_choose(name, folder, cmd, xml, sites, site)
            if not site:
                return
        args = cmd + ["-c", site] + (["-a", folder] if os.path.isdir(folder) else [])
        if SIMULATE:
            self.toast("Simulación: %s" % " ".join(shlex.quote(a) for a in args))
            return
        try:
            subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                             start_new_session=True)
        except OSError as exc:
            message(self.win, "No se ha podido abrir FileZilla", str(exc), Gtk.MessageType.ERROR)
            return
        self.toast("Abriendo FileZilla con «%s»" % site[2:].replace("\\/", "/"))

    def nv_filezilla_choose(self, name, folder, cmd, xml, sites, current):
        """Qué sitio del Gestor de sitios de FileZilla es el de este proyecto: la lista (con buscador), con el
        elegido o el que más se le parece ya marcado. Lo elegido se apunta (filezilla_link_save) y se devuelve
        (None: cancelado o sin sitio)."""
        dlg = Gtk.Dialog(title="FileZilla", transient_for=self.win, modal=True, use_header_bar=True)
        dlg.set_default_size(620, 520)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12, margin=22)
        head = Gtk.Box(spacing=10)
        head.pack_start(logo("filezilla", 30), False, False, 0)
        head.pack_start(label("Sitio de FileZilla de %s" % short_project_name(name), "nv-titulo", wrap=True), False, False, 0)
        box.pack_start(head, False, False, 0)
        box.pack_start(label("Elige el sitio de tu Gestor de sitios de FileZilla que es el de este proyecto: el botón "
                             "FileZilla lo abrirá conectado a él, con la carpeta del proyecto a la izquierda. La "
                             "contraseña se queda en FileZilla: Nexum solo apunta qué sitio es de cada proyecto.",
                             "nv-tenue", wrap=True, max_width_chars=72), False, False, 0)
        state = {"sites": sites, "pick": current if current in [x["path"] for x in sites] else
                 filezilla_guess(name, sites)}
        search = Gtk.SearchEntry(placeholder_text="Buscar por nombre, servidor o usuario")
        box.pack_start(search, False, False, 0)
        sw = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER, vexpand=True)
        sw.set_min_content_height(220)
        lb = css(Gtk.ListBox(selection_mode=Gtk.SelectionMode.SINGLE), "caja")
        sw.add(lb)
        box.pack_start(sw, True, True, 0)
        empty = label("", "nv-tenue", wrap=True, max_width_chars=72)
        box.pack_start(empty, False, False, 0)

        def fill(*_):
            lb.foreach(lb.remove)
            q = search.get_text().strip().lower()
            shown = [x for x in state["sites"] if not q or q in (" ".join((x["name"], x["folder"], x["host"],
                                                                        x["user"]))).lower()]
            for x in shown:
                row = ActionRow(x["name"], "%s · %s%s%s" % (x["proto"], "%s@" % x["user"] if x["user"] else "",
                                                           x["host"] or "sin servidor",
                                                           "  ·  en %s" % x["folder"] if x["folder"] else ""),
                                activatable=True)
                row.set_selectable(True)
                row.nv_site = x["path"]
                lb.add(row)
                if x["path"] == state["pick"]:
                    lb.select_row(row)
            lb.show_all()
            empty.set_label("" if shown else "Aún no tienes sitios en FileZilla: créalo en su Gestor de sitios y "
                            "pulsa «Volver a leer»." if not state["sites"] else "Ningún sitio coincide con la búsqueda.")
            sel = lb.get_selected_row()
            if sel is not None:
                GLib.idle_add(lambda: (sel.grab_focus(), False)[1] if sel.get_parent() else False)
            ok.set_sensitive(sel is not None)

        def picked(_lb, row):
            if row is not None:
                state["pick"] = row.nv_site
            ok.set_sensitive(row is not None)

        def reread(*_):
            state["sites"] = filezilla_sites(xml)
            fill()

        def manager(*_):
            if not SIMULATE:
                try:
                    subprocess.Popen(cmd + ["-s"], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                     stderr=subprocess.DEVNULL, start_new_session=True)
                except OSError:
                    pass
        tools = Gtk.Box(spacing=8)
        b = Gtk.Button(label="Abrir el Gestor de sitios", tooltip_text="Para crear el sitio si aún no lo tienes")
        b.connect("clicked", manager)
        tools.pack_start(b, False, False, 0)
        b = Gtk.Button(label="Volver a leer", tooltip_text="Leer otra vez el Gestor de sitios (tras crear o cambiar un sitio)")
        b.connect("clicked", reread)
        tools.pack_start(b, False, False, 0)
        if current:
            b = css(Gtk.Button(label="Quitar el sitio", tooltip_text="Este proyecto deja de tener sitio de FileZilla"),
                    "flat")
            b.connect("clicked", lambda *_: dlg.response(2))
            tools.pack_end(b, False, False, 0)
        box.pack_start(tools, False, False, 0)
        dlg.get_content_area().add(box)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        ok = css(dlg.add_button("Abrir FileZilla", Gtk.ResponseType.ACCEPT), "verde")
        dlg.set_default_response(Gtk.ResponseType.ACCEPT)
        lb.connect("row-selected", picked)
        lb.connect("row-activated", lambda *_: dlg.response(Gtk.ResponseType.ACCEPT))
        search.connect("search-changed", fill)
        fill()
        dlg.show_all()
        resp = run_dialog(dlg)
        row = lb.get_selected_row()
        site = row.nv_site if row is not None else None
        dlg.destroy()
        if resp == 2:
            filezilla_link_save(name, None)
            self.toast("%s ya no tiene sitio de FileZilla" % short_project_name(name))
            self.nv_filezilla_refresh()
            return None
        if resp != Gtk.ResponseType.ACCEPT or not site:
            return None
        filezilla_link_save(name, site)
        self.nv_filezilla_refresh()
        return site

    def nv_filezilla_refresh(self):
        """Los visores, con el sitio nuevo en el mensaje del botón."""
        self.nv_top_visor_fill()
        if getattr(self, "nv_list", None) is not None:
            self.nv_build_projects()

    def nv_filezilla_install(self):
        """Sin FileZilla: la orden para instalarlo, lista para copiar."""
        cmd = "sudo apt install filezilla"
        dlg = Gtk.MessageDialog(transient_for=self.win, modal=True, message_type=Gtk.MessageType.INFO,
                                buttons=Gtk.ButtonsType.NONE, text="FileZilla no está instalado")
        dlg.format_secondary_text("Abre una terminal (Ctrl+Alt+T), pega esta orden y escribe tu contraseña:\n\n%s\n\n"
                                  "Después, vuelve a pulsar FileZilla. (También vale el de Flathub.)" % cmd)
        dlg.add_button("Copiar la orden", 1)
        dlg.add_button("Cerrar", Gtk.ResponseType.CLOSE)
        widen(dlg)
        if run_dialog(dlg) == 1:
            Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD).set_text(cmd, -1)
            self.toast("Orden copiada: pégala en la terminal")
        dlg.destroy()

    def nv_share_button(self, url, folder, name, tip_extra=""):
        """«Compartir» del visor de un proyecto: abre un túnel de Cloudflare a esa dirección; si ya lo
        está, «Compartiendo» (en verde) enseña la dirección y la contraseña."""
        st = tunnel_state()
        mine = bool(st) and st["target"] == url.rstrip("/")
        b = nv_button(logo("cloudflare", 18), "Compartiendo" if mine else "Compartir",
                      "Ver dirección y contraseña" if mine else
                      "Compartir con un túnel de Cloudflare%s" % tip_extra,
                      lambda *_: self.nv_share_dialog() if mine else self.nv_share(url, folder, name), "nv-proyecto-btn")
        if mine:
            css(b, "nv-compartiendo")
        return b

    def nv_share(self, url, folder, name, live=True):
        """Abre un túnel a esa web, con lo suyo, que se elige ahora: cuánto dura y si se bloquea el panel de
        administración. Su contraseña, siempre una nueva al azar (se ve al abrirlo, para copiarla)."""
        st = tunnel_state()
        dlg = Gtk.Dialog(title="Compartir", transient_for=self.win, modal=True, use_header_bar=True)
        dlg.set_default_size(560, -1)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12, margin=22)
        head = Gtk.Box(spacing=10)
        head.pack_start(logo("cloudflare", 30), False, False, 0)
        head.pack_start(label("Compartir %s" % name, "nv-titulo", wrap=True), False, False, 0)
        box.pack_start(head, False, False, 0)
        text = ("Cualquiera que tenga la dirección y la contraseña verá %s tal y como está en este equipo%s mientras "
                "el túnel esté abierto." % (url, " (lo que cambies, al momento)" if live else ""))
        if st:
            text += " Se cierra el que hay abierto (%s)." % st["target"]
        if not os.path.isfile(os.path.join(LOG_DIR, "tunel", "cloudflared")):
            text += " La primera vez se descarga cloudflared, el programa de Cloudflare (unos 40 MB)."
        text += " Lleva una contraseña nueva al azar: se ve al abrirlo, para copiarla y mandarla."
        box.pack_start(label(text, "nv-tenue", wrap=True, max_width_chars=64), False, False, 0)
        grid = Gtk.Grid(column_spacing=14, row_spacing=10, margin_top=4)
        grid.attach(label("Se cierra solo en", valign=Gtk.Align.CENTER), 0, 1, 1, 1)
        # (desde 15 minutos; de partida, 2 horas)
        times = Gtk.ComboBoxText(halign=Gtk.Align.START, valign=Gtk.Align.CENTER)
        for minutes, text in TUNNEL_TIMES:
            times.append(str(minutes), text)
        times.set_active_id("120")
        grid.attach(times, 1, 1, 2, 1)
        grid.attach(label("Bloquear el panel de\nadministración", valign=Gtk.Align.CENTER), 0, 2, 1, 1)
        sw = Gtk.Switch(active=True, halign=Gtk.Align.START, valign=Gtk.Align.CENTER)
        grid.attach(sw, 1, 2, 1, 1)
        note = label("", "nv-chico", wrap=True, max_width_chars=64)
        box.pack_start(grid, False, False, 0)
        box.pack_start(note, False, False, 0)
        dlg.get_content_area().add(box)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        css(dlg.add_button("Compartir", Gtk.ResponseType.OK), "nv-azul")
        dlg.set_default_response(Gtk.ResponseType.OK)

        def update(*_):
            note.set_label("wp-admin y el admin de PrestaShop no se abren por el túnel (tus BBDD llevan el administrador "
                           "de pruebas, con una contraseña conocida)" if sw.get_active() else
                           "⚠ El panel de administración se podrá abrir por el túnel: cualquiera con la contraseña puede "
                           "probar a entrar")
        sw.connect("notify::active", update)
        dlg.show_all()
        update()
        resp = run_dialog(dlg)
        minutes, admin = times.get_active_id() or "120", "bloquear" if sw.get_active() else "permitir"
        dlg.destroy()
        if resp != Gtk.ResponseType.OK:
            return
        args = ["tunel-abrir", url, folder, "--minutos", minutes, "--admin", admin]

        def opened(ok_, *_):
            self.nv_tunnel_refresh()
            if ok_ and tunnel_state():
                self.nv_share_dialog()
        if not os.path.isfile(os.path.join(LOG_DIR, "tunel", "cloudflared")):
            self.run_task("Instalando cloudflared", ["tunel-instalar"], progress=True, auto_close=True, done_text="cloudflared instalado",
                          on_done=lambda ok_, *a: ok_ and GLib.idle_add(
                              lambda: self.run_task("Abriendo el túnel de %s" % name, args, auto_close=True,
                                                    done_text="Túnel abierto", on_done=opened) and False))
            return
        self.run_task("Abriendo el túnel de %s" % name, args, auto_close=True, done_text="Túnel abierto",
                      on_done=opened)

    def nv_share_dialog(self):
        """La dirección del túnel abierto y su contraseña, para copiarlas y mandarlas."""
        st = tunnel_state()
        if not st:
            self.toast("El túnel ya está cerrado")
            self.nv_tunnel_refresh()
            return
        password, blocked = st.get("password", ""), st.get("admin") != "permitir"
        until = time.strftime("%H:%M", time.localtime(st["expires"]))
        clip = Gtk.Clipboard.get(Gdk.SELECTION_CLIPBOARD)
        dlg = Gtk.Dialog(title="Túnel de Cloudflare", transient_for=self.win, modal=True, use_header_bar=True)
        dlg.set_default_size(640, -1)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12, margin=22)
        head = Gtk.Box(spacing=10)
        head.pack_start(logo("cloudflare", 30), False, False, 0)
        head.pack_start(label("Compartiendo %s" % st["target"], "nv-titulo", wrap=True), False, False, 0)
        box.pack_start(head, False, False, 0)
        # La dirección y la contraseña, cada una en su fila: su nombre encima, el valor a la izquierda y Copiar a
        # la derecha. Lo copiado se dice debajo, en verde (el aviso de la ventana queda detrás del diálogo)
        copied = label("", "nv-verde", xalign=0)
        timer = [0]

        def copy(text, what):
            # (la contraseña, que se borra del portapapeles a los 60 s si sigue en él; la dirección se queda)
            if text == password and what.startswith("Contraseña"):
                copy_secret(text)
            else:
                clip.set_text(text, -1)
            copied.set_label("✓ %s" % what)
            if timer[0]:
                GLib.source_remove(timer[0])
            timer[0] = GLib.timeout_add_seconds(4, lambda: (copied.set_label(""), timer.__setitem__(0, 0), False)[2])
        fields = css(Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE, margin_top=4), "caja")
        fields.set_header_func(lambda row, before: row.set_header(Gtk.Separator() if before is not None else None))
        for title, value in (("Dirección", st["url"]), ("Contraseña", password)):
            row = Gtk.Box(spacing=12, margin=12)
            texts = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2, valign=Gtk.Align.CENTER)
            texts.pack_start(label(title, "nv-tenue", "nv-chico", xalign=0, halign=Gtk.Align.START), False, False, 0)
            texts.pack_start(label(value, "nv-mono", selectable=True, xalign=0, halign=Gtk.Align.START,
                                   ellipsize=3, max_width_chars=60, tooltip_text=value), False, False, 0)
            row.pack_start(texts, True, True, 0)
            b = nv_button("edit-copy-symbolic", "Copiar", "Copiar %s" % title.lower(),
                          lambda *_, v=value, w=title: copy(v, "%s copiada" % w))
            b.set_valign(Gtk.Align.CENTER)
            row.pack_end(b, False, False, 0)
            r = Gtk.ListBoxRow(activatable=False, selectable=False)
            r.add(row)
            fields.add(r)
        box.pack_start(fields, False, False, 0)
        box.pack_start(copied, False, False, 0)
        box.pack_start(label("Se cierra solo a las %s. %s Quién entra y lo que se bloquea queda en el registro del "
                             "túnel (Ajustes, Túnel de Cloudflare)." % (
                                 until, "El panel de administración va bloqueado." if blocked
                                 else "⚠ El panel de administración no va bloqueado."),
                             "nv-tenue", wrap=True, max_width_chars=64), False, False, 0)
        # (la dirección y la contraseña se copian cada una por su lado: se mandan por separado)
        acts = Gtk.Box(spacing=8)
        # (solo una dirección http(s): la del túnel viene de su fichero de estado)
        acts.pack_start(nv_button("web-browser-symbolic", "Abrir", "Abrirla tú en el navegador",
                                  lambda *_: web_url_ok(st["url"]) and self.open_uri(st["url"])), False, False, 0)
        box.pack_start(acts, False, False, 0)
        dlg.get_content_area().add(box)
        close = dlg.add_button("Cerrar el túnel", Gtk.ResponseType.REJECT)
        css(close, "destructive-action")
        dlg.add_button("Listo", Gtk.ResponseType.CLOSE)
        dlg.set_default_response(Gtk.ResponseType.CLOSE)
        dlg.show_all()
        resp = run_dialog(dlg)
        dlg.destroy()
        if resp == Gtk.ResponseType.REJECT:
            self.nv_tunnel_close()

    def nv_tunnel_close(self):
        def done(rc, out):
            self.toast("Túnel cerrado: la dirección ya no lleva a ningún sitio" if rc == 0 else "No se ha podido cerrar el túnel")
            self.nv_tunnel_refresh()
            return False
        run_quick(["tunel-cerrar"], done)

    def nv_tunnel_refresh(self):
        """Los botones de Compartir y Configuración, con el túnel como esté ahora."""
        for fn in (self.nv_build_projects, self.nv_dk_table, self.nv_node_render, self.build_tools):
            try:
                fn()
            except Exception:  # noqa: BLE001 - una pestaña aún sin datos
                pass

    def nv_docker_wp_cli(self, on):
        """docker-wp-cli si|no [--rehacer]: pregunta si se rehacen ya las imágenes de PHP que hay."""
        now = Gtk.CheckButton(label="Rehacer ya las imágenes de PHP que tienes (unos minutos cada una)", active=True)
        if not confirm(self.win, "¿Poner WP-CLI en los contenedores de PHP?" if on else "¿Quitar WP-CLI de los contenedores de PHP?",
                       ("Las imágenes de PHP de Docker traerán WP-CLI: podrás ejecutar wp en el contenedor de cada proyecto, "
                        "con su base de datos de Docker. La imagen de una versión de PHP es la de todos sus proyectos, así que "
                        "vale para todos. Los proyectos en marcha se vuelven a crear con la imagen nueva; sus bases de datos y "
                        "su configuración no cambian.") if on else
                       ("Las imágenes de PHP de Docker dejarán de traer WP-CLI, en todos los proyectos. Los que estén en "
                        "marcha se vuelven a crear con la imagen nueva; sus bases de datos y su configuración no cambian."),
                       "Poner" if on else "Quitar", extra=now):
            self.build_tools()
            return
        args = ["docker-wp-cli", "si" if on else "no"] + (["--rehacer"] if now.get_active() else [])
        self.run_task("Poniendo WP-CLI en Docker" if on else "Quitando WP-CLI de Docker", args,
                      done_text="WP-CLI en Docker " + ("puesto" if on else "quitado"), auto_close=not now.get_active(),
                      on_done=lambda *a: self.build_tools())

    def nv_docker_dns(self, on):
        """docker-web dns activar|quitar"""
        if on:
            if not confirm(self.win, "¿Activar el DNS de *.docker.test?",
                           "Un DNS mínimo, solo en este equipo (127.0.0.1), que contesta a cualquier <algo>.docker.test. Los "
                           "proyectos del Apache de Docker pasan a .docker.test (su configuración, el dominio de las tiendas en "
                           "su BBDD y el certificado) y sus líneas salen de /etc/hosts. Desde entonces, añadir proyectos o "
                           "versiones de Docker no pide la contraseña por los dominios. web.local, los proyectos de siempre y "
                           "los dominios falseados de las tiendas no cambian. Si no contesta, se quita y todo sigue como "
                           "estaba. Pide la contraseña de administrador.", "Activar"):
                return
        elif not confirm(self.win, "¿Quitar el DNS de *.docker.test?",
                         "Los dominios de Docker siguen siendo .docker.test y vuelven a /etc/hosts. Pide la contraseña de "
                         "administrador.", "Quitar", destructive=True):
            return
        self.run_task("Activando el DNS de *.docker.test" if on else "Quitando el DNS de *.docker.test",
                      ["docker-web", "dns", "activar" if on else "quitar"],
                      done_text="DNS de *.docker.test " + ("puesto" if on else "quitado"),
                      on_done=lambda *a: (run_quick(["gui-docker"], self.on_docker_data), self.build_tools()))

    def on_cross_site_allow(self):
        """Webs permitidas: una de confianza (el ERP de la empresa) que la barrera deja pasar en todas las
        versiones. Se escribe el dominio o se pega la dirección entera."""
        allowed = cross_site_allowed()
        dlg = Gtk.MessageDialog(transient_for=self.win, modal=True, message_type=Gtk.MessageType.QUESTION,
                                buttons=Gtk.ButtonsType.NONE, text="Permitir una web")
        dlg.format_secondary_text(
            "Lo que mande esa web a tus proyectos (un formulario que te lleva a tu back office, su vuelta con un "
            "POST, un iframe, un fetch) pasa la barrera. Pon solo webs tuyas o de confianza. Se aplica a todas las "
            "versiones y pide la contraseña de administrador.")
        hint_text = "erp.empresa.com, o *.empresa.com para todos sus subdominios"
        entry = Gtk.Entry(max_length=253, activates_default=True, placeholder_text="erp.empresa.com")
        hint = label(hint_text, "dim-label", xalign=0)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        box.pack_start(entry, False, False, 0)
        box.pack_start(hint, False, False, 0)
        dlg.get_message_area().pack_start(box, False, False, 0)
        dlg.add_button("Cancelar", Gtk.ResponseType.CANCEL)
        ok = css(dlg.add_button("Permitir", Gtk.ResponseType.ACCEPT), "verde")
        dlg.set_default_response(Gtk.ResponseType.ACCEPT)

        def update(*_):
            dom = cross_site_domain(entry.get_text())
            ok.set_sensitive(bool(dom) and dom not in allowed)
            hint.set_label("Ya está en la lista." if dom in allowed else ("Se permite %s" % dom) if dom else hint_text)
        entry.connect("changed", update)
        update()
        dlg.show_all()
        resp = run_dialog(dlg)
        dom = cross_site_domain(entry.get_text())
        dlg.destroy()
        if resp != Gtk.ResponseType.ACCEPT or not dom:
            return
        self.run_task("Permitiendo %s" % dom, ["barrera-web", "permitir", dom], auto_close=True,
                      done_text="%s, permitida" % dom, on_done=lambda *_: self.build_tools())

    def on_cross_site_unallow(self, dom):
        if not confirm(self.win, "¿Quitar %s de las webs permitidas?" % dom,
                       "La barrera vuelve a parar lo que mande a tus proyectos, como a cualquier otra web. Se aplica "
                       "a todas las versiones y pide la contraseña de administrador.", "Quitar", destructive=True):
            return
        self.run_task("Quitando %s de las webs permitidas" % dom, ["barrera-web", "quitar", dom], auto_close=True,
                      done_text="%s ya no está permitida" % dom, on_done=lambda *_: self.build_tools())

    def on_cross_site(self, sw, _p):
        on = sw.get_active()
        if on == (not os.path.exists(os.path.join(LOG_DIR, "sin-barrera-entre-webs"))):
            return
        self.run_task("Encendiendo la barrera entre webs" if on else "Apagando la barrera entre webs",
                      ["barrera-web", "si" if on else "no"], auto_close=True,
                      done_text="Barrera entre webs %s" % ("encendida" if on else "apagada"),
                      on_done=lambda *_: self.build_tools())
