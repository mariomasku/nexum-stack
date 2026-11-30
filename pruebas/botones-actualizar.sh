#!/bin/bash
# Botones del visor a tu gusto y cuándo se buscan actualizaciones al abrir (Linux 1.56.1): la
# configuración de los botones aguanta un fichero roto o de otra versión, y se busca el primer
# arranque del día y después cada UPDATE_EVERY. Uso: botones-actualizar.sh <lvm-instalador.sh>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
W=$(mktemp -d "$TMPBASE/w-botones.XXXX") || exit 1
trap 'rm -rf "$W"' EXIT
grep -q '^def buttons_conf():' "$SRC" || { echo "  ok    (sin botones a tu gusto)"; exit 0; }
sed -n "/^    cat <<'LVM_GUI_PY'$/,/^LVM_GUI_PY$/p" "$SRC" | sed '1d;$d' > "$W/gui.py"

out=$(python3 -I - "$W/gui.py" "$W" << 'EOF'
import ast, json, os, sys, time
src, w = sys.argv[1:3]
tree = ast.parse(open(src, encoding="utf-8").read())
want = {"buttons_conf", "buttons_save", "update_check_due", "top_visor_sizes"}
consts = {"VISOR_BUTTONS", "BUTTON_STYLES", "UPDATE_EVERY", "UPDATE_RECHECK", "UPDATE_RECHECK_OPEN", "BUTTON_SIZES", "BUTTON_SIZE_MIN", "BUTTON_SIZE_MAX",
          "TOP_VISOR_SIDE", "TOP_VISOR_MAX"}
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
c = g["buttons_conf"]()
say("botones: sin fichero, todos, en su orden y con su nombre", c["order"] == keys and not c["hidden"] and c["style"] == "nombre")
i = keys.index("compartir")
say("botones: Compartir, detrás de Docker y antes de Log", keys[i - 1] == "docker" and keys[i + 1] == "log")
open(g["BUTTONS_FILE"], "w").write("{roto")
say("botones: un fichero roto no rompe nada", g["buttons_conf"]()["order"] == keys)
json.dump({"order": ["log", "inventado", "web"], "hidden": ["pma", "otro"], "style": "raro"}, open(g["BUTTONS_FILE"], "w"))
c = g["buttons_conf"]()
o = c["order"]
say("botones: lo que no se conoce se ignora, lo guardado sigue en su orden y los que faltan van detrás del que les precede",
    o.index("log") < o.index("web") and o.index("vscode") == o.index("web") + 1
    and o.index("actualizar") == o.index("log") + 1 and sorted(o) == sorted(keys) and c["hidden"] == {"pma"}
    and c["style"] == "nombre")
g["buttons_save"]({"order": list(reversed(keys)), "hidden": {"vscode"}, "style": "grande", "size": 96})
c = g["buttons_conf"]()
say("botones: se guarda el orden, los ocultos y el estilo", c["order"] == list(reversed(keys)) and c["hidden"] == {"vscode"} and c["style"] == "grande")
json.dump({"style": "icono"}, open(g["BUTTONS_FILE"], "w"))
c = g["buttons_conf"]()
say("botones: cada estilo cuadrado con su tamaño si no se ha elegido otro", c["size"] == g["BUTTON_SIZES"]["icono"])
json.dump({"style": "grande", "size": 9999}, open(g["BUTTONS_FILE"], "w"))
say("botones: un tamaño fuera de lo que deja el deslizador no vale", g["buttons_conf"]()["size"] == g["BUTTON_SIZES"]["grande"])
g["buttons_save"]({"order": keys, "hidden": set(), "style": "icono", "size": 64})
say("botones: se guarda el tamaño", g["buttons_conf"]()["size"] == 64)
# (1.60.3) el visor de arriba, con su propio tamaño: de 56 a 80, con el icono y el nombre a la par
say("botones: el visor de arriba, de 56 si no se ha elegido otro", g["buttons_conf"]()["arriba"] == 56)
g["buttons_save"]({"order": keys, "hidden": set(), "style": "icono", "size": 64, "arriba": 72})
say("botones: se guarda el tamaño del visor de arriba", g["buttons_conf"]()["arriba"] == 72 and g["buttons_conf"]()["size"] == 64)
json.dump({"arriba": 200}, open(g["BUTTONS_FILE"], "w"))
say("botones: un tamaño arriba fuera de 56…80 no vale", g["buttons_conf"]()["arriba"] == 56)
say("botones: arriba, el icono y las letras del nombre crecen con el lado",
    g["top_visor_sizes"](56) == (20, 9) and g["top_visor_sizes"](80) == (32, 13))
g["buttons_save"]({"order": list(reversed(keys)), "hidden": {"vscode"}, "style": "grande", "size": 96})
g["SIMULATE"] = True
g["buttons_save"]({"order": keys, "hidden": set(), "style": "icono", "size": 40})
say("botones: en la simulación no se escribe el fichero", json.load(open(g["BUTTONS_FILE"]))["style"] == "grande"
    and g["buttons_conf"]()["style"] == "icono")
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
check "ventana: «Personalizar los botones…» en el menú ⋮ y en Configuración" 'grep -q "(\"Personalizar los botones…\", lambda: self.nv_buttons_dialog())" "$SRC" && grep -q "lb = block(\"Visor de los proyectos\"" "$SRC"'
check "ventana: Unlink, uno más de los que se eligen; ⋮ y los fijos de Docker, del mismo estilo y tamaño (1.60.0)" 'grep -qF "btns[\"unlink\"] = eject" "$SRC" && grep -qF "self.nv_place_buttons(flow, btns)" "$SRC" && grep -q "self.nv_restyle(more, buttons_conf()" "$SRC" && grep -q "self.nv_restyle(power, conf" "$SRC" && grep -q "self.nv_restyle(vb, conf" "$SRC"'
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
check "botones: el visor de arriba con su tamaño (barra, Correo, Terminal y botones)" 'grep -qF "self.top_wrap.set_size_request(-1, own[\"arriba\"] + 2)" "$SRC" && grep -qF "side=own[\"arriba\"])" "$SRC" && grep -qF "size=own[\"arriba\"], compacto=True" "$SRC" && grep -qF "(\"Tamaño arriba\", top_scale, top_lbl)" "$SRC"'
exit $fail
