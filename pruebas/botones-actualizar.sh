#!/bin/bash
# Botones del visor a tu gusto y cuándo se buscan actualizaciones al abrir (Linux 1.56.1): la
# configuración de los botones aguanta un fichero roto o de otra versión, y se busca el primer
# arranque del día y después cada UPDATE_EVERY. Uso: botones-actualizar.sh <lvm-instalador.sh>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
W=$(mktemp -d "$TMPBASE/w-botones.XXXX") || exit 1
trap 'rm -rf "$W"' EXIT
grep -q '^def buttons_conf(' "$SRC" || { echo "  ok    (sin botones a tu gusto)"; exit 0; }
sed -n "/^    cat <<'LVM_GUI_PY'$/,/^LVM_GUI_PY$/p" "$SRC" | sed '1d;$d' > "$W/gui.py"

out=$(python3 -I - "$W/gui.py" "$W" << 'EOF'
import ast, json, os, sys, time
src, w = sys.argv[1:3]
tree = ast.parse(open(src, encoding="utf-8").read())
want = {"buttons_conf", "_buttons_pick", "buttons_save", "update_check_due", "top_visor_sizes"}
consts = {"VISOR_BUTTONS", "VISOR_HIDDEN_NEW", "BUTTON_STYLES", "UPDATE_EVERY", "UPDATE_RECHECK", "UPDATE_RECHECK_OPEN", "BUTTON_SIZES", "BUTTON_SIZE_MIN", "BUTTON_SIZE_MAX",
          "TOP_VISOR_SIDE", "TOP_VISOR_MAX", "VISORS"}
code = []
for node in ast.walk(tree):
    if isinstance(node, ast.FunctionDef) and node.name in want:
        node.decorator_list = []
        code.append(ast.unparse(node))
    elif isinstance(node, ast.Assign) and any(isinstance(n, ast.Name) and n.id in consts
                                              for t in node.targets for n in ast.walk(t)):
        code.append(ast.unparse(node))
g = {"os": os, "json": json, "time": time, "LOG_DIR": w, "SIMULATE": False, "_buttons_sim": {},
     "BUTTONS_FILE": os.path.join(w, "botones-visor")}
exec("\n".join(code), g)


def say(name, ok):
    print("%s|%s" % ("ok" if ok else "FALLA", name))


keys = [k for k, _n, _i in g["VISOR_BUTTONS"]]
conf = g["buttons_conf"]


def save(order, hidden, style, size, top=56, visores=None):
    """Guarda como el diálogo: el mismo orden y los mismos ocultos en los tres visores (o los de visores)."""
    v = {k: {"order": list(order), "hidden": set(hidden)} for k, _n in g["VISORS"]}
    v.update(visores or {})
    g["buttons_save"]({"visores": v, "style": style, "size": size, "arriba": top})


c = conf("proyectos")
say("botones: sin fichero, todos, en su orden y con su nombre; Abrir carpeta, Exportar y Limpiar caché, sin verse (1.60.11)",
    c["order"] == keys and c["hidden"] == {"carpeta", "exportar", "limpiar"} and c["style"] == "nombre")
say("botones: Correo y Terminal ya no son botones de un visor (van en el menú lateral, 1.60.10)",
    "correo" not in keys and "terminal" not in keys and keys[-1] == "unlink")
i = keys.index("compartir")
say("botones: Compartir, detrás de Docker y antes de Log", keys[i - 1] == "docker" and keys[i + 1] == "log")
open(g["BUTTONS_FILE"], "w").write("{roto")
say("botones: un fichero roto no rompe nada", conf("proyectos")["order"] == keys)
json.dump({"order": ["log", "inventado", "web", "correo", "terminal"], "hidden": ["pma", "otro", "correo"], "style": "raro"},
          open(g["BUTTONS_FILE"], "w"))
c = conf("proyectos")
o = c["order"]
say("botones: lo que no se conoce se ignora, lo guardado sigue en su orden y los que faltan van detrás del que les precede",
    o.index("log") < o.index("web") and o.index("vscode") == o.index("web") + 1
    and o.index("actualizar") == o.index("log") + 1 and sorted(o) == sorted(keys) and c["hidden"] == {"pma", "carpeta", "exportar", "limpiar"}
    and c["style"] == "nombre")
say("botones: lo guardado antes de la 1.60.10 (uno para todos) es lo de partida de los tres visores",
    all(conf(v)["order"] == o and conf(v)["hidden"] == {"pma", "carpeta", "exportar", "limpiar"} for v, _n in g["VISORS"]))
save(list(reversed(keys)), {"vscode"}, "grande", 96)
c = conf("proyectos")
say("botones: se guarda el orden, los ocultos y el estilo", c["order"] == list(reversed(keys)) and c["hidden"] == {"vscode"} and c["style"] == "grande")
save(keys, set(), "icono", 64, visores={"arriba": {"order": list(reversed(keys)), "hidden": {"log", "pma"}},
                                        "docker": {"order": keys, "hidden": {"web"}}})
say("botones: cada visor, los suyos (arriba, Proyectos y Docker, 1.60.10)",
    conf("arriba")["order"] == list(reversed(keys)) and conf("arriba")["hidden"] == {"log", "pma"}
    and conf("proyectos")["order"] == keys and not conf("proyectos")["hidden"] and conf("docker")["hidden"] == {"web"})
saved = json.load(open(g["BUTTONS_FILE"]))
say("botones: en el fichero, order y hidden de arriba del todo son los de Proyectos (los lee una versión de antes)",
    saved["order"] == keys and saved["hidden"] == [] and sorted(saved["visores"]) == ["arriba", "docker"]
    and saved["visores"]["arriba"]["hidden"] == ["log", "pma"])
json.dump({"order": keys, "visores": {"arriba": "roto", "docker": {"order": 5, "hidden": ["web", "nada"]}}}, open(g["BUTTONS_FILE"], "w"))
say("botones: un visor roto en el fichero sale con los de partida", conf("arriba")["order"] == keys and conf("docker")["order"] == keys
    and conf("docker")["hidden"] == {"web", "carpeta", "exportar", "limpiar"})
json.dump({"style": "icono"}, open(g["BUTTONS_FILE"], "w"))
c = conf()
say("botones: cada estilo cuadrado con su tamaño si no se ha elegido otro", c["size"] == g["BUTTON_SIZES"]["icono"])
json.dump({"style": "grande", "size": 9999}, open(g["BUTTONS_FILE"], "w"))
say("botones: un tamaño fuera de lo que deja el deslizador no vale", conf()["size"] == g["BUTTON_SIZES"]["grande"])
save(keys, set(), "icono", 64)
say("botones: se guarda el tamaño", conf()["size"] == 64)
# (1.60.3) el visor de arriba, con su propio tamaño: de 56 a 80, con el icono y el nombre a la par
say("botones: el visor de arriba, de 56 si no se ha elegido otro", conf()["arriba"] == 56)
save(keys, set(), "icono", 64, 72)
say("botones: se guarda el tamaño del visor de arriba", conf()["arriba"] == 72 and conf()["size"] == 64)
json.dump({"arriba": 200}, open(g["BUTTONS_FILE"], "w"))
say("botones: un tamaño arriba fuera de 56…80 no vale", conf()["arriba"] == 56)
say("botones: arriba, el icono y las letras del nombre crecen con el lado",
    g["top_visor_sizes"](56) == (20, 9) and g["top_visor_sizes"](80) == (32, 13))
save(list(reversed(keys)), {"vscode"}, "grande", 96)
g["SIMULATE"] = True
save(keys, set(), "icono", 40)
say("botones: en la simulación no se escribe el fichero", json.load(open(g["BUTTONS_FILE"]))["style"] == "grande"
    and conf()["style"] == "icono" and conf("docker")["order"] == keys)
g["SIMULATE"] = False

due = g["update_check_due"]
path = os.path.join(w, "actualizaciones-arranques")
seq = [due(None) for _ in range(9)]
every = g["UPDATE_EVERY"]
say("actualizaciones: el primer arranque del día se busca", seq[0])
say("actualizaciones: después, cada %d arranques" % every,
    [n for n, d in enumerate(seq) if d] == list(range(0, 9, every)))
open(path, "w").write("2000-01-01 2\n")
say("actualizaciones: otro día, se vuelve a buscar al primer arranque", due(None) and open(path).read().startswith(time.strftime("%Y-%m-%d") + " 0"))
open(path, "w").write("basura")
say("actualizaciones: un fichero roto cuenta como el primero del día", due(None))
g["SIMULATE"] = True
open(path, "w").write(time.strftime("%Y-%m-%d") + " 1\n")
say("actualizaciones: en la simulación se busca sin apuntar nada", due(None) and open(path).read().endswith(" 1\n"))
src = open(sys.argv[1], encoding="utf-8").read()
say("actualizaciones del programa: siempre al abrir; los componentes, cuando toca (1.57.51)",
    "        self.update_checked = time.time()\n        self.check_package(auto=True)\n        if self.update_check_due():" in src)
say("actualizaciones: al volver a la ventana (icono o abrirlo otra vez) y cada pocas horas",
    src.count("self.update_recheck()") >= 3 and "GLib.timeout_add_seconds(UPDATE_RECHECK_OPEN," in src
    and g["UPDATE_RECHECK"] == 1800 and g["UPDATE_RECHECK_OPEN"] == 14400)
say("actualizaciones: con la ventana escondida se guarda y se ofrece al mostrarla; la rechazada no se repite sola",
    "self.update_pending = args" in src and "if auto and f[1] in getattr(self, \"update_declined\", set()):" in src)
EOF
)
while IFS='|' read -r st name; do
    [ "$st" == ok ] && ok "$name" || bad "$name"
done <<< "$out"
check "actualizaciones: si se dice que no, ya no se apunta la versión rechazada" '! grep -q "declined_update" "$SRC"'
check "ventana: «Personalizar los botones…» en el ⋮ de cada visor (abre el suyo) y en Configuración" 'grep -qF "(\"Personalizar los botones…\", lambda: self.nv_buttons_dialog(visor))" "$SRC" && grep -qF "(\"Personalizar los botones…\", lambda: self.nv_buttons_dialog(\"docker\"))" "$SRC" && grep -qF "more = self.nv_more_menu(x, visor=\"arriba\")" "$SRC" && grep -q "lb = block(\"Visor de los proyectos\"" "$SRC"'
check "ventana: Unlink, uno más de los que se eligen; ⋮ y los fijos de Docker, del mismo estilo y tamaño (1.60.0)" 'grep -qF "btns[\"unlink\"] = eject" "$SRC" && grep -qF "self.nv_place_buttons(flow, btns, visor=\"proyectos\")" "$SRC" && grep -qF "self.nv_place_buttons(flow, btns, visor=\"docker\")" "$SRC" && grep -qF "self.nv_restyle(more, buttons_conf(\"proyectos\")" "$SRC" && grep -qF "self.nv_restyle(more, conf, (\"icono\", \"view-more-symbolic\"), \"Más\")" "$SRC" && grep -q "self.nv_restyle(power, conf" "$SRC" && grep -q "self.nv_restyle(vb, conf" "$SRC"'
check "ventana: sin nombre, el cuadrado mide lo mismo de alto que de ancho" 'grep -q "b.set_size_request(side, side)" "$SRC"'
check "ventana: al cargar un proyecto, la lista sube sola (el visor, fijo arriba)" 'grep -qF "smooth_scroll(getattr(self, \"proj_scroll\", self.page_projects))" "$SRC" && grep -qF "self.proj_list_page.pack_start(self.nv_list" "$SRC"'
# (1.57.25) Con los botones grandes, la fila del visor pedía más que la ventana y el margen de la página, que
# crecía con ella, la hacía crecer sin parar: en varias líneas (FlowBox) y el margen contando con el contenido
check "ventana: los botones de los dos visores, en varias líneas si no caben" '[ "$(grep -c "flow = nv_button_flow()" "$SRC")" -eq 2 ] && grep -q "Gtk.FlowBox(selection_mode=Gtk.SelectionMode.NONE" "$SRC"'
check "ventana: el margen de la página cuenta con lo que pide su contenido (sin bucle)" '[ "$(grep -c "side = page_side(alloc.width, " "$SRC")" -eq 2 ] && grep -q "need = max(need, least)" "$SRC" && ! grep -q "side = max(26, (alloc.width - PAGE_MAX) // 2)" "$SRC"'
check "ventana: cada logotipo, ajustado a su contorno (la bola del mundo como el círculo de WordPress)" 'grep -q "\"globo\": (2, 2, 20, 20)" "$SRC" && grep -q "\"phpmyadmin\": (0.05, 3.5, 23.9, 17.05)" "$SRC" && grep -q "extra = min(LOGO_OVER, (max(w, h) / max(0.1, min(w, h))) \*\* 0.5)" "$SRC"'
check "ventana: phpMyAdmin en dos colores (velas naranjas, casco azul)" 'grep -q "^LOGO_PARTS = {\"phpmyadmin\": \[" "$SRC" && grep -q "(\"#F39C12\", \"#FBB040\")" "$SRC"'
check "ventana: los dos visores colocan sus botones con lo elegido" '[ "$(grep -c "self.nv_place_buttons(flow, btns" "$SRC")" -eq 2 ]'
check "configuración: sus apartados en tarjetas de dos en dos (Docker: dirección y puertos juntos, a lo ancho)" '[ "$(grep -c "tile_group(\"" "$SRC")" -ge 10 ] && grep -q "^class TileGrid(Gtk.Grid):" "$SRC" && grep -q "row = ActionRow(\"Dirección y puertos\"," "$SRC"'
check "botones: sin la lista de al lado; se ordenan arrastrándolos en la vista previa y se ocultan al pulsarlos (1.60.3)" '! grep -q "cols = Gtk.Box(spacing=26)" "$SRC" && grep -q "side.pack_start(preview, False, False, 0)" "$SRC" && grep -qF "b.drag_source_set(Gdk.ModifierType.BUTTON1_MASK, target, Gdk.DragAction.MOVE)" "$SRC" && grep -qF "make_drop(more, None, after_all=True)" "$SRC" && grep -qF "b.connect(\"clicked\", lambda _w, k=key: toggle(k))" "$SRC" && grep -qF "Arrastra un botón para cambiarlo de sitio; púlsalo para ocultarlo o volver " "$SRC"'
check "botones: el visor de arriba con su tamaño (barra, botones y ⋮)" 'grep -qF "self.top_wrap.set_size_request(-1, own[\"arriba\"] + 2)" "$SRC" && grep -qF "more.set_size_request(-1, own[\"arriba\"])" "$SRC" && grep -qF "size=own[\"arriba\"], compacto=True" "$SRC" && grep -qF "(\"Tamaño arriba\", top_scale, top_lbl)" "$SRC"'
# (1.60.10) Correo y Terminal, abajo del menú lateral; Proyectos con los botones de su visor también con el visor arriba;
# ⋮ de arriba sin recuadro, con tres puntos blancos
check "ventana: Correo y Terminal abajo del menú lateral, fijos, con los apartados encima desplazables; no en la barra de arriba (1.60.10)" 'grep -qF "self.side_tools.pack_start(self.mail_btn, False, False, 0)" "$SRC" && grep -qF "self.side_tools.pack_start(self.term_btn, False, False, 0)" "$SRC" && grep -qF "box, look = self.side_groups, look_conf()" "$SRC" && grep -qF "groups = Gtk.ScrolledWindow(hscrollbar_policy=Gtk.PolicyType.NEVER, propagate_natural_height=True)" "$SRC" && ! grep -qE "header.pack_end\(self.(mail|term)_btn\)|top_btns.pack_start\(self.(mail|term)_btn" "$SRC" && ! grep -q "def nv_mail_term_look" "$SRC"'
check "ventana: con el visor arriba, Proyectos también enseña los botones del cargado (los de su visor)" '! grep -qF "# (con el visor arriba, sus botones ya están en la barra de arriba" "$SRC" && grep -B6 "self.nv_place_buttons(flow, btns, visor=\"proyectos\")" "$SRC" | grep -q "^        if is_loaded:$"'
check "ventana: ⋮ de arriba sin recuadro, con tres puntos blancos rellenos (MoreDots)" 'grep -q "^class MoreDots(Gtk.DrawingArea):" "$SRC" && grep -qF "cr.set_source_rgba(1, 1, 1, 1)" "$SRC" && grep -qF "more.add(MoreDots())" "$SRC" && grep -qF "css(more, \"nv-mas-arriba\")" "$SRC" && grep -qF ".nv-visor-arriba button.nv-mas-arriba:active, .nv-visor-arriba button.nv-mas-arriba:focus {" "$SRC"'
# (1.60.10) BBDD nueva: el último tramo de la carpeta; el nombre del visor de arriba en mayúsculas y separado; el
# registro de tareas, con 10 filas; la ventana de una tarea, más ancha; los buscadores, más anchos y claros
nombre=$(python3 -I - "$SRC" << 'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
g = {"re": re}
exec(re.search(r"(?ms)^def db_name_guess\(.*?\n(?=\S)", s).group(0), g)
print(",".join(g["db_name_guess"](f) for f in ("dob-wordpress-desatascoshenares", "Tienda_Moda.Verde", "panaderia")))
PY
)
check "ventana: la BBDD nueva se propone con el último tramo de la carpeta ($nombre)" '[ "$nombre" = "desatascoshenares,verde,panaderia" ] && grep -qF "guess = known_db or db_name_guess(folder)" "$SRC" && grep -qF "w[\"db\"].set_text(db_name_guess(w[\"folder\"].get_text().strip()) if w[\"folder\"].get_text().strip() else \"\")" "$SRC"'
check "ventana: el proyecto del visor de arriba, en mayúsculas y a unos 100 px de los botones" 'grep -qF "short_project_name(x[\"name\"]).upper() if x else \"Sin proyecto\"" "$SRC" && grep -qF "self.top_btns.pack_start(css(Gtk.Box(), \"nv-sep\"), False, False, 46)" "$SRC"'
check "ventana: registro de tareas con 10 filas a la vista; la ventana de una tarea, de 820" 'grep -qx "TASKS_VISIBLE = 10" "$SRC" && grep -qF "rows = lb.get_children()[:TASKS_VISIBLE]" "$SRC" && grep -qF "dlg.set_default_size(820, -1)" "$SRC"'
check "ventana: los buscadores de Proyectos y BBDD, más anchos y claros" '[ "$(grep -c "\"nv-buscador\")" "$SRC")" -eq 2 ] && grep -qF "entry.nv-buscador { background-image: none;" "$SRC"'
check "ventana: Correo y Terminal sin el borde azul al pasar el ratón (como los apartados)" 'grep -qF "button.flat.nv-lateral-boton:not(.titlebutton):hover { background-color: alpha(@theme_fg_color, 0.06); }" "$SRC"'
check "ventana: Abrir carpeta, Exportar y Limpiar caché en el visor (sin verse de partida); «Limpiar caché…» en ⋮ (1.60.11)" 'grep -qF "VISOR_HIDDEN_NEW = {\"carpeta\", \"exportar\", \"limpiar\"}" "$SRC" && grep -qF "btns[\"exportar\"] = nv_button(icon(\"nexum-exportar-symbolic\", 18), \"Exportar\"," "$SRC" && grep -qF "\"nexum-limpiar-symbolic\": \"broom\"" "$SRC" && grep -qF "items.append((\"Limpiar caché…\", lambda: self.nv_clean_project(x)))" "$SRC" && ! grep -qF "Limpiar proyecto…\"" "$SRC"'
exit $fail
