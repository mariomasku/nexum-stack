class NvDatosAvisos:
    """Los datos de la ventana, las versiones y los avisos."""

    # ------------------------------------------------------------------ datos
    def on_data(self, rc, out):
        res = super().on_data(rc, out)
        d = self.data
        if d:
            act = next((i for i in d["installs"] if i["folder"] == d["active"]), None)
            self.status_lbl.set_label("PHP %s" % act["php"] if act else "Ninguna versión activa")
            self.status_sub.set_label("lampp-%s" % d["active"] if act else "pulsa ▶ para arrancar una")
            self.nv_power_state()
            self.nv_projects_refresh()
            self.nv_mail_header()
            # (la bandeja, si cambia lo que enseña: encendida, en marcha, su dirección)
            if self.stack.get_visible_child_name() == "correo" or self.mail_page_key is not None:
                self.nv_mail_page()
            # (lo que pregunta algo, con los datos de verdad: no con lo guardado al abrir)
            if not getattr(self, "data_from_cache", False):
                GLib.idle_add(self.nv_secure_after_update)
                GLib.idle_add(self.nv_apache_old_check)
        # (con los datos de verdad, el menú del icono vuelve a salir de ellos: no de gui-bandeja)
        if not getattr(self, "data_from_cache", False):
            self.tray_live = None
        self.nv_tray_update()
        return res

    def nv_secure_after_update(self):
        """Tras actualizar Nexum, una vez por versión: si a las versiones de PHP les falta lo que pone esta
        (la barrera entre webs de ahora, las reglas de Apache...), se pregunta si se aplica ya. Al
        actualizar no se toca su configuración (es de root y pide la contraseña); sin esto, seguirían
        con lo de la versión de antes hasta pulsar Protegerlas en Versiones."""
        d = self.data or {}
        version = d.get("version") or ""
        if SIMULATE or not version or getattr(self, "_secure_asked", False):
            return False
        try:
            with open(SECURED_FOR_FILE) as fh:
                done = fh.read().strip()
        except OSError:
            done = ""
        if done == version:
            return False
        self._secure_asked = True
        try:
            os.makedirs(LOG_DIR, mode=0o700, exist_ok=True)
            with open(SECURED_FOR_FILE, "w") as fh:
                fh.write(version + "\n")
        except OSError:
            pass
        # (la primera vez que se abre, sin versión anterior apuntada, también: es lo mismo)
        if d.get("unsecured") and confirm(
                self.win, "Aplicar la seguridad de la %s" % version,
                "Nexum se ha actualizado, pero las versiones de PHP siguen con la configuración de Apache "
                "de antes (%s): les falta lo de esta versión, como la barrera entre webs de ahora. "
                "Aplicarlo pide la contraseña de administrador y reinicia Apache si está en marcha. Si lo "
                "dejas para luego, está en Versiones › Protegerlas."
                % ", ".join("lampp-%s" % v for v in d["unsecured"]), "Aplicar ahora"):
            self.on_secure_all()
        return False

    def nv_apache_old_check(self):
        """Una vez por sesión de la ventana: si el Apache en marcha sigue con la configuración de antes
        (se ha escrito y no se ha recargado), se pregunta si se reinicia. No a la vez que el aviso de
        aplicar la seguridad: ese ya reinicia Apache."""
        d = self.data or {}
        if SIMULATE or not d.get("apache_old") or d.get("unsecured") or getattr(self, "_apache_old_asked", False):
            return False
        self._apache_old_asked = True
        if confirm(self.win, "Apache sigue con la configuración de antes",
                   "La configuración de Apache de lampp-%s ha cambiado (la seguridad, la barrera entre webs...) "
                   "y Apache no se ha recargado: hasta reiniciarlo, sigue con lo de antes. Reiniciarlo pide la "
                   "contraseña de administrador. Si lo dejas para luego, está en Versiones." % d["apache_old"],
                   "Reiniciar Apache"):
            self.on_apache_reload()
        return False

    def on_services_data(self, rc, out):
        res = super().on_services_data(rc, out)
        self.nv_power_state()
        return res

    def nv_power_state(self):
        """Puntos de Apache y MariaDB (de gui-servicios)."""
        d = self.data
        if not d:
            return
        svc = {s["name"]: s["running"] for s in (self.services or [])}
        for name, dt in self.svc_dots.items():
            on = svc.get(name.lower(), False) if svc else d["running"]
            ctx = dt.get_style_context()
            ctx.remove_class("nv-gris" if on else "nv-verde")
            ctx.add_class("nv-verde" if on else "nv-gris")
            (ctx.add_class if on else ctx.remove_class)("nv-latido")
        self.nv_power_button()

    def nv_power_button(self):
        """El ▶ / ■ del visor, según esté la versión activa (o sin ninguna)."""
        d = self.data or {}
        on = bool(d.get("active")) and bool(d.get("running"))
        ctx = self.power_btn.get_style_context()
        ctx.remove_class("nv-play" if on else "nv-stop")
        ctx.add_class("nv-stop" if on else "nv-play")
        set_icon(self.power_img, "media-playback-stop-symbolic" if on else "media-playback-start-symbolic", 22)
        if on:
            tip = "Parar y desactivar lampp-%s" % d["active"]
        elif d.get("active"):
            tip = "Arrancar lampp-%s" % d["active"]
        else:
            tip = "Arrancar una versión"
        self.power_btn.set_tooltip_text(tip)
        self.power_btn.set_sensitive(bool(d.get("active") or d.get("installs")))

    def nv_power_click(self):
        d = self.data or {}
        if d.get("active"):
            if d.get("running"):
                try:
                    os.makedirs(LOG_DIR, mode=0o700, exist_ok=True)
                    with open(LAST_VERSION_FILE, "w") as fh:
                        fh.write(d["active"] + "\n")
                except OSError:
                    pass
            self.nv_power()
            return
        # Sin ninguna activa: las versiones instaladas, la última que se usó la primera
        try:
            with open(LAST_VERSION_FILE) as fh:
                last = fh.read().strip()
        except OSError:
            last = ""
        installs = sorted(d.get("installs") or [], key=lambda i: (i["folder"] != last, i["folder"]))
        # (con el visor arriba, el botón está en la barra de abajo: se abre hacia arriba)
        pop = Gtk.Popover(relative_to=self.power_btn, position=Gtk.PositionType.TOP if getattr(self, "visor_mode", None) == "arriba"
                          else Gtk.PositionType.BOTTOM)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=1, margin=6)
        box.pack_start(label("Arrancar una versión", "nv-chico", "nv-tenue", margin_start=8, margin_bottom=4),
                       False, False, 0)
        for i in installs:
            b = css(Gtk.Button(relief=Gtk.ReliefStyle.NONE), "nv-menuitem")
            row = Gtk.Box(spacing=10)
            row.pack_start(logo("php", 16), False, False, 0)
            row.pack_start(label("PHP %s" % i["php"]), False, False, 0)
            row.pack_start(label("lampp-%s" % i["folder"], "nv-tenue", "nv-mono", "nv-chico"), True, True, 0)
            if i["folder"] == last:
                row.pack_end(label("la última", "nv-chico", "nv-tenue"), False, False, 0)
            b.add(row)
            b.connect("clicked", lambda _b, f=i["folder"]: (pop.popdown(), self.on_activate_version(None, f)))
            box.pack_start(b, False, False, 0)
        pop.add(box)
        box.show_all()
        pop.connect("closed", lambda *_: GLib.idle_add(pop.destroy))
        pop.popup()

    def update_project_search(self):
        # (la busqueda de siempre sigue funcionando por detras: la usa el asistente de proyecto nuevo. Proyectos,
        # solo si ha cambiado algo de lo que enseña: antes se rehacía aquí y otra vez en nv_projects_refresh)
        if getattr(self, "proj_results", None) is not None:
            super().update_project_search()
        self.nv_projects_refresh()

    def on_docker_data(self, rc, out):
        res = super().on_docker_data(rc, out)
        self.nv_projects_refresh()
        return res

    def nv_projects_refresh(self):
        """Rehace Proyectos solo si ha cambiado algo de lo que enseña: los datos, los proyectos y Docker (on_data
        y los demás solo los cambian si llega algo distinto) y el túnel abierto. Cada 20 s llegan los datos de
        siempre: rehacerla entera cada vez costaba unos 400 ms de la interfaz, varias veces por vuelta."""
        key = (self.data, self.projects, self.docker, repr(tunnel_state()))
        old = getattr(self, "nv_proj_key", None)
        if old is not None and all(a is b for a, b in zip(old[:3], key[:3])) and old[3] == key[3]:
            return
        self.nv_proj_key = key
        # (lo que llega seguido, como los datos, los proyectos y Docker al abrir o en cada vuelta, la rehace una
        # sola vez: dentro de 80 ms, con lo último que haya)
        if getattr(self, "nv_proj_pending", False):
            return
        self.nv_proj_pending = True

        def build():
            self.nv_proj_pending = False
            self.nv_build_projects()
            return False
        GLib.timeout_add(80, build)

    # ------------------------------------------------------------------ versiones y avisos
    def build_versions(self):
        # Los de siempre se construyen en una caja que no se ve: de ahi salen los avisos (todo lo que
        # va antes de Cargar proyecto), que pasan al boton de avisos de arriba
        clear(self.legacy_box)
        self.ver_box = self.legacy_box
        # (solo hasta los avisos: lo que va después de Cargar proyecto se tiraba)
        self.nv_warn_only = True
        try:
            super().build_versions()
        finally:
            self.nv_warn_only = False
        clear(self.warn_box)
        n = 0
        for child in list(self.legacy_box.get_children()):
            if child is getattr(self, "proj_box", None):
                break
            self.legacy_box.remove(child)
            self.warn_box.pack_start(child, False, False, 0)
            n += 1
        self.nv_warn_refresh()
        if self.inst_box.get_parent() is self.legacy_box:
            self.legacy_box.remove(self.inst_box)
        self.nv_build_versions()

    def nv_branch(self, php):
        """Linea B (de gui-ramas) de la rama de una version de PHP, o None si no se ha consultado."""
        branch = ".".join(php.split(".")[:2])
        return next((f for f in (self.branches or []) if f[0] == "B" and len(f) > 2 and rec(f, "gui-ramas", "branch") == branch), None)

    def on_branches(self, rc, out):
        res = super().on_branches(rc, out)
        if self.data:
            self.nv_build_versions()
            # (con las ramas de php.net: las versiones que se pueden unificar, preguntadas de una en una)
            GLib.timeout_add(1500, self.nv_unify_offer)
        return res

    def nv_broken_load(self):
        """Las piezas dañadas de cada versión (piezas-danadas: D|versión|piezas), para la tabla, su menú ⋮ y
        Componentes. Se piden al abrir, al entrar en Versiones de PHP y al acabar de reparar una."""
        def got(_rc, out):
            new = {f[1]: f[2].split() for f in parse_lines(out) if f[0] == "D" and len(f) >= 3 and f[2].strip()}
            if new != getattr(self, "broken", {}):
                self.broken = new
                if self.data:
                    self.nv_build_versions()
            return False
        run_quick(["piezas-danadas"], got)

    def nv_repair(self, inst, bad):
        """Reparar una versión con alguna pieza dañada: se rehace entera (sus piezas se compilan juntas),
        con sus BBDD si su MariaDB sigue en la misma rama, como Actualizar."""
        folder = inst["folder"]
        extra = copy_check(UPDATE_COPY_WARN)
        if not confirm(self.win, "¿Reparar lampp-%s?" % folder,
                       "Está dañado: %s (su programa no está o no responde). Se vuelve a compilar la versión entera "
                       "con lo último de su rama, conservando sus BBDD. La de ahora sigue como está mientras se compila "
                       "(varios minutos)." % ", ".join(bad), "Reparar", extra=extra):
            return
        self.run_task("Reparando lampp-%s" % folder, ["actualizar", folder] + (["--copia"] if extra.wanted else []),
                      progress=True, reload_branches=True, done_text="lampp-%s reparada" % folder,
                      on_done=lambda *_: self.nv_broken_load())

    def nv_sort(self, table):
        """Por qué cabecera se ordena una tabla: (columna, de mayor a menor), o None (como la da el script)."""
        if not hasattr(self, "_sorts"):
            self._sorts = {"proyectos": ("nombre", False)}
            try:
                with open(SORT_FILE, errors="replace") as fh:
                    for f in (ln.strip().split("|") for ln in fh):
                        if len(f) == 3 and f[1] in SORT_COLS.get(f[0], {}):
                            self._sorts[f[0]] = (f[1], f[2] == "1")
            except OSError:
                pass
        return self._sorts.get(table)

    def nv_sort_by(self, table, col, rebuild):
        """Al pulsar una cabecera: se ordena por ella; otra vez, al revés. Se recuerda."""
        now = self.nv_sort(table)
        self._sorts[table] = (col, not now[1] if now and now[0] == col else SORT_COLS[table][col])
        if not SIMULATE:
            try:
                with open(SORT_FILE, "w") as fh:
                    fh.writelines("%s|%s|%d\n" % (k, c, desc) for k, (c, desc) in sorted(self._sorts.items()))
            except OSError:
                pass
        rebuild()

    def nv_sorted(self, items, key, desc):
        """items por su clave; los que no la tienen (None: sin medir, sin proyecto…), siempre al final."""
        keyed = [(key(x), x) for x in items]
        return [x for _k, x in sorted((c for c in keyed if c[0] is not None), key=lambda c: c[0], reverse=desc)] + \
            [x for k, x in keyed if k is None]

    def nv_versions_sorted(self):
        """Las versiones, en el orden elegido (a igualdad, la de PHP más nuevo primero)."""
        insts, order = list(self.installs()), self.nv_sort("versiones")
        if order is None:
            return insts

        def key(i):
            f = self.nv_branch(i["php"])
            if order[0] == "version":
                return ver_tuple(i["folder"])
            if order[0] == "php":
                return ver_tuple(i["php"])
            if order[0] == "soporte":
                # (hasta cuándo la mantiene php.net: sin soporte o sin datos, lo último)
                st, a_end, s_end = branch_state(f) if f is not None else ("", "", "")
                return (st in ("stable", "security"), s_end or a_end or "")
            if order[0] == "bbdd":
                return len(self.data["dbs"].get(i["folder"], [])) if i["owner"] == i["folder"] else -1
            # Último parche: dañada o vulnerable, con uno nuevo, al día y sin datos
            if getattr(self, "broken", {}).get(i["folder"]) or \
                    self.data.get("php2shell", {}).get(i["folder"], ("",))[0] == "vulnerable":
                return 0
            latest = f[2] if f is not None and len(f) > 2 else ""
            return 3 if not latest else 1 if ver_tuple(latest) > ver_tuple(i["php"]) else 2
        insts.sort(key=lambda i: ver_tuple(i["php"]), reverse=True)
        insts.sort(key=key, reverse=order[1])
        return insts

    def nv_sort_head(self, table, text, col, rebuild):
        """Una cabecera que ordena: su título y, si manda ella, la flecha (↓ de mayor a menor)."""
        order = self.nv_sort(table)
        on = order is not None and order[0] == col
        b = css(Gtk.Button(relief=Gtk.ReliefStyle.NONE, halign=Gtk.Align.START, tooltip_text="Ordenar por %s" % text), "nv-orden")
        box = Gtk.Box(spacing=4)
        box.pack_start(label(text.upper()), False, False, 0)
        if on:
            box.pack_start(icon("pan-down-symbolic" if order[1] else "pan-up-symbolic", 10), False, False, 0)
        b.add(box)
        b.connect("clicked", lambda *_: self.nv_sort_by(table, col, rebuild))
        cell = Gtk.Box()
        cell.pack_start(b, False, False, 0)
        return cell

    def nv_build_versions(self):
        # (las piezas dañadas, la primera vez: luego, al entrar en la pestaña)
        if not getattr(self, "_broken_asked", False):
            self._broken_asked = True
            self.nv_broken_load()
        clear(self.vers_page)
        d = self.data
        head = Gtk.Box(spacing=12)
        t = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        tl = Gtk.Box(spacing=10)
        tl.pack_start(logo("php", 34), False, False, 0)
        tl.pack_start(label("Versiones de PHP", "nv-titulo-grande"), False, False, 0)
        t.pack_start(tl, False, False, 0)
        t.pack_start(label("Cada versión con su Apache, MariaDB y sus propias BBDD. Soporte y parches, según php.net",
                           "nv-chico", "nv-tenue"), False, False, 0)
        head.pack_start(t, True, True, 0)
        head.pack_end(nv_button("list-add-symbolic", "Instalar versión…", None, lambda *_: self.nv_install_dialog(),
                                "nv-azul"), False, False, 0)
        head.pack_end(nv_button(logo("apache", 16), "Componentes", "Componentes de cada versión",
                                lambda *_: self.nv_components_dialog()), False, False, 0)
        self.vers_page.pack_start(head, False, False, 0)
        lb = css(Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE), "nv-grupo")
        widths = [240, 90, 230, 200, 60, 0]
        groups = [Gtk.SizeGroup(mode=Gtk.SizeGroupMode.HORIZONTAL) for _ in widths]

        def row(cells, head_row=False):
            r = Gtk.ListBoxRow(activatable=False)
            b = css(Gtk.Box(spacing=14), "nv-fila", *(["nv-cab"] if head_row else []))
            for n, c in enumerate(cells):
                w = c if isinstance(c, Gtk.Widget) else label(c.upper() if head_row else c)
                if widths[n]:
                    w.set_size_request(widths[n], -1)
                    groups[n].add_widget(w)
                b.pack_start(w, n == len(cells) - 1, True, 0)
            hover = getattr(cells[-1], "hover_button", None)
            if hover is not None:
                ev = Gtk.EventBox(above_child=False)
                ev.add_events(Gdk.EventMask.ENTER_NOTIFY_MASK | Gdk.EventMask.LEAVE_NOTIFY_MASK)
                ev.connect("enter-notify-event", lambda *_, h=hover: (h.set_opacity(1), False)[1])
                ev.connect("leave-notify-event", lambda _w, e, h=hover: (e.detail == Gdk.NotifyType.INFERIOR
                                                                          or h.set_opacity(0), False)[1])
                ev.add(b)
                r.add(ev)
            else:
                r.add(b)
            lb.add(r)
        row([self.nv_sort_head("versiones", t, c, self.nv_build_versions)
             for t, c in zip(("Versión", "PHP", "Soporte", "Último parche", "BBDD"), SORT_COLS["versiones"])] + [""], True)
        for inst in self.nv_versions_sorted():
            folder = inst["folder"]
            act = folder == d["active"]
            date = self.php_dates.get(folder)
            name = Gtk.Box(spacing=8)
            name.pack_start(nv_dot(act and d["running"]), False, False, 0)
            nt = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
            tl = Gtk.Box(spacing=6)
            tl.pack_start(label("lampp-%s" % folder, "nv-mono"), False, False, 0)
            tl.pack_start(label({"XAMPP": "XAMPP", "propia": "propia"}.get(inst["kind"], "sobre XAMPP"),
                                "nv-etiqueta", valign=Gtk.Align.CENTER), False, False, 0)
            nt.pack_start(tl, False, False, 0)
            nt.pack_start(label(fmt_day(date[1]) if date and date[0] == inst["php"] else "/opt/lampp-%s" % folder,
                                "nv-chico", "nv-tenue"), False, False, 0)
            name.pack_start(nt, False, False, 0)
            name.set_tooltip_text("/opt/lampp-%s" % folder)
            # Soporte de su rama y su ultimo parche (de php.net: llegan aparte)
            f = self.nv_branch(inst["php"])
            sup = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, valign=Gtk.Align.CENTER)
            patch = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, valign=Gtk.Align.CENTER)
            newer = None
            if f is not None:
                st, a_end, s_end = branch_state(f)
                pill = state_pill(st, a_end, s_end)
                pill.set_halign(Gtk.Align.START)
                sup.pack_start(pill, False, False, 0)
                when = s_end if st == "security" else a_end if st == "stable" else ""
                if when:
                    sup.pack_start(label(("seguridad hasta %s" if st == "security" else "hasta %s") % fmt_month(when),
                                         "nv-chico", "nv-tenue"), False, False, 0)
                latest = f[2] if len(f) > 2 else ""
                if latest == inst["php"]:
                    patch.pack_start(label("Actualizado", "nv-verde", "nv-chico"), False, False, 0)
                elif latest and ver_tuple(latest) > ver_tuple(inst["php"]):
                    newer = latest
                    patch.pack_start(label("PHP %s disponible" % latest, "nv-chico", "nv-enlace"), False, False, 0)
                    ldate, _sec = branch_release(f)
                    if ldate and ldate != "-":
                        patch.pack_start(label(fmt_day(ldate), "nv-chico", "nv-tenue"), False, False, 0)
                else:
                    patch.pack_start(label("—", "nv-tenue"), False, False, 0)
            else:
                sup.pack_start(label("consultando php.net…" if self.branches is None else "—", "nv-chico", "nv-tenue"), False, False, 0)
                patch.pack_start(label("—", "nv-tenue"), False, False, 0)
            # PHP2Shell (gui-datos, R|): en rojo si no tiene el arreglo
            p2s, p2s_why = d.get("php2shell", {}).get(folder, ("", ""))
            if p2s == "vulnerable":
                vul = label("Vulnerable (PHP2Shell)", "nv-chico", "error")
                vul.set_halign(Gtk.Align.START)
                vul.set_tooltip_text("Vulnerable: actualízala en el menú ⋮")
                patch.pack_start(vul, False, False, 0)
                patch.reorder_child(vul, 0)
                # (vulnerable no está «Actualizado», aunque tenga el último parche de su rama)
                for w in patch.get_children():
                    if isinstance(w, Gtk.Label) and w.get_text() == "Actualizado":
                        patch.remove(w)
            # Piezas dañadas (piezas-danadas): en rojo, como PHP2Shell, y se reparan en su menú ⋮
            bad = getattr(self, "broken", {}).get(folder)
            if bad:
                dmg = label("%s dañado" % ", ".join(bad), "nv-chico", "error")
                dmg.set_halign(Gtk.Align.START)
                dmg.set_tooltip_text("Su programa no está o no responde: repárala en el menú ⋮")
                patch.pack_start(dmg, False, False, 0)
                patch.reorder_child(dmg, 0)
                for w in patch.get_children():
                    if isinstance(w, Gtk.Label) and w.get_text() == "Actualizado":
                        patch.remove(w)
            php_cell = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, valign=Gtk.Align.CENTER)
            php_cell.pack_start(label(inst["php"], "nv-mono"), False, False, 0)
            if p2s == "parche":
                ps = label("+ parche de seguridad (oct 2026)", "nv-chico", "nv-verde")
                ps.set_tooltip_text("Parche oficial contra PHP2Shell")
                php_cell.pack_start(ps, False, False, 0)
            right = Gtk.Box(spacing=2, halign=Gtk.Align.END)
            if act:
                b = css(Gtk.Button(label="Activa", sensitive=False), "nv-activa")
            else:
                # (como «Cargar» en Proyectos: solo en la version con el raton encima)
                b = css(busy_guard(Gtk.Button(label="Activar"), self.busy), "nv-azul")
                b.connect("clicked", self.on_activate_version, folder)
                b.set_opacity(0)
            b.set_size_request(96, -1)
            right.pack_start(b, False, False, 0)
            right.pack_start(self.nv_version_menu(inst, newer), False, False, 0)
            if not act:
                right.hover_button = b
            dbs = len(d["dbs"].get(folder, []))
            row([name, php_cell, sup, patch,
                 label(str(dbs) if inst["owner"] == folder else "→ %s" % inst["owner"], "nv-mono", "nv-tenue"), right])
        if not self.installs():
            row([label("Ninguna versión instalada: instala la primera")] + [label("") for _ in range(5)])
        self.vers_page.pack_start(lb, False, False, 0)
        self.vers_page.show_all()

    def nv_version_menu(self, inst, newer=None):
        folder = inst["folder"]
        m = Gtk.MenuButton(relief=Gtk.ReliefStyle.NONE)
        m.add(icon("view-more-symbolic"))
        pop = Gtk.Popover(relative_to=m)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, margin=4)
        items = [("Componentes…", lambda: self.nv_components_dialog(inst))]
        bad = getattr(self, "broken", {}).get(folder)
        if bad:
            items.append(("Reparar (%s dañado)" % ", ".join(bad), lambda: self.nv_repair(inst, bad)))
        # Unificar: a la carpeta con el número entero de su PHP y lo último de su rama (lampp-8.5 → lampp-8.5.14,
        # lampp-8.3.37 → lampp-8.3.38). Si no, lo de antes: ponerla al día en su carpeta (las de pila propia; con el
        # último PHP de su rama, lo demás) o, sin datos de php.net, comprobarlo al pulsar
        unify = self.nv_unify_target(inst)
        updatable = inst["kind"] != "XAMPP" and folder in (inst["php"].rsplit(".", 1)[0], inst["php"])
        if unify:
            items.append(("Unificar en lampp-%s…" % unify, lambda: self.nv_unify(inst, unify)))
        elif updatable and (newer or self.nv_branch(inst["php"]) is None or folder == inst["php"]
                            or self.data.get("php2shell", {}).get(folder, ("",))[0] == "vulnerable"):
            items.append(("Actualizar a PHP %s" % newer if newer else "Buscar parches nuevos",
                          lambda: self.nv_update(folder)))
        elif not updatable:
            # Las que no se ponen al dia en su carpeta (lampp-X.Y.Z y los XAMPP): la nueva, al lado
            target = self.nv_fix_target(inst)
            if target:
                items.append(("Actualizar a PHP %s%s" % (target, " + parche de seguridad" if target in PHP2SHELL_BACKPORTS else ""),
                              lambda: self.nv_upgrade_to(inst, target)))
        if pma_outdated(inst["php"], inst["pma"]):
            items.append(("Actualizar phpMyAdmin", lambda: self.on_update_pma(folder)))
        items.append(("Desinstalar…", lambda: self.on_remove(None, inst) if not inst["blocker"]
                      else message(self.win, "No se puede desinstalar", inst["blocker"], Gtk.MessageType.INFO)))
        for text, fn in items:
            b = Gtk.ModelButton(text=text)
            b.connect("clicked", lambda *_, fn=fn: fn())
            box.pack_start(b, False, False, 0)
        box.show_all()
        pop.add(box)
        m.set_popover(pop)
        return m

    def nv_fix_target(self, inst):
        """PHP al que se puede pasar una version que no se actualiza en su carpeta: el ultimo parche
        de su rama si es mas nuevo o, si es un XAMPP o le falta el arreglo de PHP2Shell, aunque sea
        el mismo (7.4.33 de XAMPP -> pila propia 7.4.33 con el parche de seguridad). None si no hay."""
        f = self.nv_branch(inst["php"])
        latest = rec(f, "gui-ramas", "latest") if f is not None else ""
        if not re.fullmatch(r"\d+\.\d+\.\d+", latest):
            return None
        st = self.data.get("php2shell", {}).get(inst["folder"], ("",))[0]
        if ver_tuple(latest) > ver_tuple(inst["php"]):
            return latest
        if latest == inst["php"] and (inst["kind"] == "XAMPP" or st == "vulnerable"):
            return latest
        return None

    def nv_upgrade_to(self, inst, target):
        folder = inst["folder"]
        same = target == folder
        dbs = len(self.data["dbs"].get(folder, [])) if inst["owner"] == folder else 0
        fix = " con el parche de seguridad de PHP2Shell" if target in PHP2SHELL_BACKPORTS else ""
        have = next((i["folder"] for i in self.installs() if i["php"] == target and i["kind"] != "XAMPP"
                     and i["folder"] != folder), None)
        if have and not same:
            text = ("PHP %s ya está en lampp-%s: se le copian %s de lampp-%s con sus vínculos a las carpetas "
                    "de los proyectos%s. lampp-%s no se toca: desinstálala cuando compruebes que todo va bien."
                    % (target, have, plural(dbs, "BBDD", "BBDD") if dbs else "las BBDD (ahora no tiene ninguna)", folder,
                       " y, como es la activa, se activa lampp-%s" % have if folder == self.data["active"] else "",
                       folder))
        elif same:
            text = ("Se vuelve a compilar PHP %s%s en su carpeta, con la última pila de su rama. Conserva "
                    "sus BBDD si su MariaDB sigue en la misma rama (si no, empieza con ellas vacías). Tarda "
                    "varios minutos." % (target, fix))
        else:
            text = ("Se instala PHP %s%s en lampp-%s, al lado de lampp-%s, que no se toca. Después se le copian "
                    "%s con sus vínculos a las carpetas de los proyectos%s. Cuando compruebes que todo va bien "
                    "con lampp-%s, desinstala lampp-%s (menú ⋮, Desinstalar). Tarda varios minutos."
                    % (target, fix, target, folder, plural(dbs, "BBDD", "BBDD") if dbs else "sus BBDD (ahora no tiene ninguna)",
                       " y, como es la activa, se activa la nueva" if folder == self.data["active"] else "",
                       target, folder))
        # (en su carpeta, si MariaDB cambia de rama empieza con las BBDD vacías: copia si se pide)
        extra = copy_check(UPDATE_COPY_WARN) if same else None
        if not confirm(self.win, "¿Actualizar lampp-%s a PHP %s?" % (folder, target), text, "Actualizar",
                       extra=extra):
            return
        self.run_task("lampp-%s → PHP %s" % (folder, target),
                      ["actualizar-a", folder, target] + (["--copia"] if extra is not None and extra.wanted else []),
                      progress=True, reload_branches=True,
                      done_text="PHP %s instalada%s" % (target, "" if same else " con las BBDD de lampp-%s" % folder))

    def nv_update(self, folder):
        """Actualizar una version (como on_update), diciendo en un mensaje si ya esta al dia."""
        self.toast("Comprobando si hay una versión más nueva…")

        def checked(_rc, out):
            res = out.strip().splitlines()[-1].split("|") if out.strip() else ["error"]
            if res[0] == "si":
                message(self.win, "lampp-%s ya está actualizada" % folder,
                        "Tiene el último parche de su rama (%s)." % (res[1] if len(res) > 1 else ""),
                        Gtk.MessageType.INFO)
            elif res[0] == "no" and len(res) > 1:
                extra = copy_check(UPDATE_COPY_WARN)
                if confirm(self.win, "¿Actualizar lampp-%s?" % folder,
                           "PHP %s con los últimos parches de su rama. La actual sigue funcionando "
                           "mientras se compila (varios minutos)." % res[1], "Actualizar a PHP %s" % res[1],
                           extra=extra):
                    self.run_task("Actualizando lampp-%s" % folder,
                                  ["actualizar", folder] + (["--copia"] if extra.wanted else []),
                                  progress=True, reload_branches=True,
                                  done_text="lampp-%s actualizada a PHP %s" % (folder, res[1]))
            elif res[0] == "unificar" and len(res) > 1:
                inst = next((i for i in self.installs() if i["folder"] == folder), None)
                if inst is not None:
                    self.nv_unify(inst, res[1])
            elif res[0] == "parche":
                message(self.win, "lampp-%s no se actualiza en su carpeta" % folder,
                        "Es un parche concreto: instala el nuevo aparte con «Instalar versión…».",
                        Gtk.MessageType.INFO)
            else:
                message(self.win, "No se ha podido comprobar la versión",
                        "No se ha podido consultar php.net. Comprueba la conexión a internet.",
                        Gtk.MessageType.WARNING)
            return False
        run_quick(["gui-al-dia", folder], checked)

    # --- Unificar: cada versión, en la carpeta con el número entero de su PHP y lo último de su rama ---

    def nv_unify_target(self, inst):
        """El PHP en cuya carpeta se unifica una versión (lampp-8.5 con la 8.5.14 → 8.5.14; lampp-8.3.37 con la 8.3.38
        en php.net → 8.3.38; un XAMPP lampp-8.2.4 → el último 8.2), o None: ya está en la suya o no se sabe el último
        de su rama (sin datos de php.net)."""
        f = self.nv_branch(inst["php"])
        latest = rec(f, "gui-ramas", "latest") if f is not None else ""
        if not re.fullmatch(r"\d+\.\d+\.\d+", latest or "") or not re.fullmatch(r"\d+\.\d+\.\d+", inst["php"] or ""):
            return None
        target = latest if ver_tuple(latest) > ver_tuple(inst["php"]) else inst["php"]
        return None if target == inst["folder"] else target

    def nv_unify_offer(self):
        """Pregunta, de una en una, por cada versión que se puede unificar y no se ha preguntado con ese PHP (si se
        dice «Ahora no», vuelve a preguntar con el siguiente parche). Solo con la ventana a la vista, sin tareas ni
        otra pregunta abierta. Primero las de pila propia con el nombre de la rama, luego las demás y los XAMPP."""
        if not self.data or self.busy or not self.win.get_visible() or top_modal() is not None:
            return False
        try:
            with open(UNIFY_ASKED_FILE, errors="replace") as fh:
                asked = {ln.strip() for ln in fh if ln.strip()}
        except OSError:
            asked = set()
        todo = []
        for inst in self.installs():
            t = self.nv_unify_target(inst)
            if t and "%s|%s" % (inst["folder"], t) not in asked:
                todo.append((inst["kind"] == "XAMPP", inst["folder"] != inst["php"].rsplit(".", 1)[0],
                             [-x for x in ver_tuple(inst["php"])], inst, t))
        if not todo:
            return False
        *_k, inst, target = min(todo, key=lambda x: x[:3])
        self.nv_unify(inst, target, offer=True)
        return False

    def nv_unify(self, inst, target, offer=False):
        """¿Unificar lampp-<la de antes> en lampp-<target>? Lo que se hace, paso a paso; si cambia la MariaDB, se
        avisa (las BBDD se copian a la nueva); si la de destino ya tiene BBDD con el mismo nombre, se elige una a una
        cuál se queda (con su tamaño y cuándo cambió). offer: preguntado solo (con «Ahora no»), y se apunta para no
        volver a preguntar con ese PHP."""
        folder = inst["folder"]
        have = next((i for i in self.installs() if i["folder"] == target), None)
        own = inst["owner"] == folder
        dbs = self.data["dbs"].get(folder, []) if own else []
        active = folder == self.data["active"]
        branch = target.rsplit(".", 1)[0]
        if target == inst["php"]:
            text = "lampp-%s lleva PHP %s: pasa a lampp-%s, con el número entero en el nombre." % (folder, target, target)
        else:
            text = "PHP %s es el último parche de la rama %s." % (target, branch)
        steps = ["lampp-%s ya está instalada" % target if have else
                 "Se instala PHP %s en lampp-%s (unos minutos; lampp-%s sigue funcionando)" % (target, target, folder),
                 ("Se le pasan sus %s con sus proyectos" % plural(len(dbs), "BBDD", "BBDD")) if dbs else
                 ("Usa las BBDD de lampp-%s: no tiene propias que pasar" % inst["owner"]) if not own else
                 "No tiene BBDD que pasar"]
        if active:
            steps.append("Como es la activa, se activa lampp-%s" % target)
        steps.append("Se comprueba que lampp-%s responde y tiene todas las BBDD con sus proyectos" % target)
        steps.append("Se pregunta si se desinstala lampp-%s (con una copia de sus BBDD); si no, se quedan las dos"
                     % folder)
        extra = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        # (MariaDB: la de la nueva, si ya está, o la de la pila de su rama; se compara la serie, 11.4 con 11.8)
        f = self.nv_branch(target)
        new_maria = have["mariadb"] if have else (rec(f, "gui-ramas", "mariadb") if f is not None else "")
        old_s, new_s = ".".join((inst["mariadb"] or "").split(".")[:2]), ".".join((new_maria or "").split(".")[:2])
        if dbs and old_s and new_s and old_s != new_s:
            extra.pack_start(label("Cambia la MariaDB: lampp-%s lleva la %s y lampp-%s, la %s. Sus BBDD se copian a la "
                                   "nueva y se siguen cargando igual; las de antes quedan en la copia." % (
                                       folder, old_s, target, new_s), "aviso-rojo", wrap=True, max_width_chars=60,
                                   xalign=0), False, False, 0)
        # Las repetidas: cuál se queda (por defecto, la de la nueva)
        same = sorted(set(dbs) & set(self.data["dbs"].get(target, []))) if have else []
        combos = []
        if same:
            extra.pack_start(label("Están en las dos: elige cuál se queda", "grupo-titulo", halign=Gtk.Align.START),
                             False, False, 0)

            def info(v, db):
                size = self.db_sizes.get((v, db))
                when = self.data.get("dbdate", {}).get((v, db))
                parts = [fmt_size(size[0])] if size else []
                if when:
                    parts.append("cambiada el %s" % time.strftime("%d/%m/%Y", time.localtime(when[0])))
                return " (%s)" % ", ".join(parts) if parts else ""
            grid = Gtk.Grid(column_spacing=12, row_spacing=6)
            for n, db in enumerate(same):
                grid.attach(label(db, "nv-mono", halign=Gtk.Align.START), 0, n, 1, 1)
                c = Gtk.ComboBoxText()
                c.append("nueva", "la de lampp-%s%s" % (target, info(target, db)))
                c.append("vieja", "la de lampp-%s%s" % (folder, info(folder, db)))
                c.set_active_id("nueva")
                grid.attach(c, 1, n, 1, 1)
                combos.append((db, c))
            extra.pack_start(scroll_list(grid, self.win, 260) if len(same) > 6 else grid, False, False, 0)
        dlg = Gtk.MessageDialog(transient_for=self.win, modal=True, message_type=Gtk.MessageType.QUESTION,
                                buttons=Gtk.ButtonsType.NONE, text="¿Unificar lampp-%s en lampp-%s?" % (folder, target))
        dlg.get_message_area().pack_start(steps_box(steps, text), False, False, 0)
        widen(dlg)
        if extra.get_children():
            dlg.get_message_area().pack_start(extra, False, False, 0)
        dlg.add_button("Ahora no" if offer else "Cancelar", Gtk.ResponseType.CANCEL)
        css(dlg.add_button("Unificar", Gtk.ResponseType.ACCEPT), "verde")
        dlg.set_default_response(Gtk.ResponseType.ACCEPT)
        dlg.show_all()
        resp = run_dialog(dlg)
        replace = [db for db, c in combos if c.get_active_id() == "vieja"]
        dlg.destroy()
        # (preguntado con este PHP: no se vuelve a preguntar hasta que haya otro)
        try:
            os.makedirs(LOG_DIR, mode=0o700, exist_ok=True)
            with open(UNIFY_ASKED_FILE, "a") as fh:
                fh.write("%s|%s\n" % (folder, target))
        except OSError:
            pass
        if resp != Gtk.ResponseType.ACCEPT:
            # (las demás que queden, después)
            if offer:
                GLib.timeout_add(800, self.nv_unify_offer)
            return
        self.run_task("Unificando lampp-%s en lampp-%s" % (folder, target),
                      ["unificar", folder, target] + (["--sustituir", ",".join(replace)] if replace else []),
                      progress=True, reload_branches=True, on_done=lambda ok, task, _p: ok and GLib.idle_add(
                          self.nv_unify_ask_remove, task, folder, target),
                      done_text="Unificada y comprobada: lampp-%s sigue instalada" % folder)

    def nv_unify_ask_remove(self, task, folder, target):
        """Unificada y comprobada: ¿se desinstala la de antes? Con «Dejar las dos», se quedan las dos y el botón de la
        tarea lo sigue ofreciendo (y Unificar, en ⋮, lo vuelve a preguntar)."""
        def remove():
            self.run_task("Desinstalando lampp-%s" % folder, ["unificar-quitar", folder, target],
                          reload_branches=True,
                          done_text="lampp-%s desinstalada (copia en ~/nexum-backups)" % folder)
        if task.closed:
            return False
        task.offer("Desinstalar lampp-%s" % folder, remove, destructive=True)
        dlg = Gtk.MessageDialog(transient_for=task.window(), modal=True, message_type=Gtk.MessageType.QUESTION,
                                buttons=Gtk.ButtonsType.NONE, text="¿Desinstalar lampp-%s?" % folder)
        dlg.format_secondary_text(
            "lampp-%s ya tiene todo: responde, tiene sus BBDD y cada una tiene su proyecto vinculado (lo "
            "comprobado está en el registro). Pruébala si quieres antes de decidir.\n\n"
            "Si la desinstalas, antes se vuelve a comprobar y se guarda una copia de sus BBDD en ~/nexum-backups. "
            "Si no, se quedan las dos." % target)
        widen(dlg)
        dlg.add_button("Dejar las dos", Gtk.ResponseType.CANCEL)
        css(dlg.add_button("Desinstalar lampp-%s" % folder, Gtk.ResponseType.ACCEPT), "destructive-action")
        dlg.set_default_response(Gtk.ResponseType.CANCEL)
        dlg.show_all()
        resp = run_dialog(dlg)
        dlg.destroy()
        if resp == Gtk.ResponseType.ACCEPT and not task.closed:
            task.offer_go(remove)
        return False

    def nv_components_dialog(self, only=None):
        """Componentes de cada version en una tabla, con el logotipo de cada uno en color."""
        dlg = Gtk.Dialog(title="Componentes", transient_for=self.win, modal=True, use_header_bar=True)
        dlg.set_default_size(900, -1)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12, margin=22)
        dlg.get_content_area().add(box)
        lb = css(Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE), "nv-grupo")
        widths = [150, 84, 84, 92, 78, 78, 92]
        groups = [Gtk.SizeGroup(mode=Gtk.SizeGroupMode.HORIZONTAL) for _ in widths]

        def row(cells, head_row=False):
            r = Gtk.ListBoxRow(activatable=False)
            b = css(Gtk.Box(spacing=14), "nv-fila", *(["nv-cab"] if head_row else []))
            for n, w in enumerate(cells):
                w.set_size_request(widths[n], -1)
                groups[n].add_widget(w)
                b.pack_start(w, n == len(cells) - 1, True, 0)
            r.add(b)
            lb.add(r)

        def head(text, spec):
            h = Gtk.Box(spacing=6)
            h.pack_start(logo(spec, 16) if spec in LOGO_PATHS else icon(spec, 16), False, False, 0)
            h.pack_start(label(text.upper()), False, False, 0)
            return h
        row([label("VERSIÓN"), head("PHP", "php"), head("Apache", "apache"), head("MariaDB", "mariadb"),
             head("FTP", "folder-remote-symbolic"), head("Perl", "perl"), head("PMA", "phpmyadmin")], True)
        for inst in self.installs():
            if only is not None and inst["folder"] != only["folder"]:
                continue
            pma = label(inst["pma"], "nv-mono", "nv-chico")
            if pma_outdated(inst["php"], inst["pma"]):
                pma.get_style_context().add_class("error")
                pma.set_tooltip_text("phpMyAdmin antiguo: actualízalo en ⋮")
            cells = [label(inst["php"], "nv-mono"), label(inst["apache"], "nv-mono", "nv-chico"),
                     label(inst["mariadb"], "nv-mono", "nv-chico"), label(inst["ftp"], "nv-mono", "nv-chico"),
                     label(inst["perl"], "nv-mono", "nv-chico"), pma]
            # (las dañadas, en rojo y con «dañado»: se reparan en el menú ⋮ de la versión)
            bad = getattr(self, "broken", {}).get(inst["folder"], [])
            for n, part in enumerate(("PHP", "Apache", "MariaDB", "ProFTPD", "Perl", "phpMyAdmin")):
                if part in bad:
                    cells[n].set_text(cells[n].get_text() + " · dañado")
                    cells[n].get_style_context().add_class("error")
                    cells[n].set_tooltip_text("Su programa no está o no responde: repárala en el menú ⋮ de la versión")
            row([label("lampp-%s" % inst["folder"], "nv-mono")] + cells)
        box.pack_start(lb, False, False, 0)
        dlg.add_button("Cerrar", Gtk.ResponseType.CLOSE)
        box.show_all()
        run_dialog(dlg)
        dlg.destroy()

    def nv_install_dialog(self):
        dlg = Gtk.Dialog(title="Instalar versión", transient_for=self.win, modal=False, use_header_bar=True)
        dlg.set_default_size(760, 680)
        sw = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER, vexpand=True)
        if self.inst_box.get_parent():
            self.inst_box.get_parent().remove(self.inst_box)
        self.inst_box.set_margin_start(20)
        self.inst_box.set_margin_end(20)
        self.inst_box.set_margin_top(12)
        sw.add(self.inst_box)
        dlg.get_content_area().pack_start(sw, True, True, 0)
        dlg.connect("destroy", lambda *_: self.inst_box.get_parent() and
                    self.inst_box.get_parent().remove(self.inst_box))
        dlg.show_all()
