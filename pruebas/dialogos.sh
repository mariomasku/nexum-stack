#!/bin/bash
# Diálogos que piden confirmar varios cambios (Linux 1.57.4, Mac 1.41.3): «Qué se va a realizar» y los
# cambios numerados, a la izquierda; el texto de siempre, debajo como nota.
# Uso: dialogos.sh <script>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
if grep -q "^let ERROR_LOG = " "$SRC"; then
    check "Mac: confirm y runDialog aceptan los pasos" 'grep -qF "             steps: [String] = [], warning: String? = nil, task: Bool = true) -> Bool {" "$SRC" && grep -qF "destructive: destructive, steps: steps, warning: warning).ok" "$SRC"'
    check "Mac: «Qué se va a realizar», numerado y a la izquierda" 'grep -qF "\"Qué se va a realizar\\n\"" "$SRC" && grep -qF "NSAttributedString(string: \"\\(i + 1).\"" "$SRC" && grep -qF "l.alignment = .left" "$SRC"'
    check "Mac: con pasos, la nota a la izquierda" 'grep -qF "steps.isEmpty ? dialogLabel(text) : dialogLabel(text, color: .secondaryLabelColor, align: .left)" "$SRC"'
    check "Mac: crear dominio, copiar, replicar, cargar, actualizar, instalar y Actualizar todo, con pasos" '[ "$(grep -cE "steps: (steps|notes|what|c\.items|list\.map|notes \+ )" "$SRC")" -ge 7 ]'
    check "Mac: git pull antes de copiar, con los pasos" 'grep -qF "let steps = dialogSteps(what)" "$SRC"'
    check "Mac: con otra tarea en marcha, la pregunta dice que va a la cola, nombrándola" 'grep -qF "    return runDialog(title: title, text: task ? withTaskNote(text) : text, okLabel: okLabel," "$SRC" && grep -qF "        TASK_NOTE = { [weak self] in self?.taskNote }" "$SRC" && grep -qF "sigue en marcha: esta se pone en la cola y empieza cuando acabe." "$SRC"'
    check "Mac: Instalar versiones se puede pulsar con otra tarea (y lo dice)" 'grep -qF ".disabled(model.selected.isEmpty)" "$SRC" && ! grep -qF ".disabled(model.selected.isEmpty || model.busy)" "$SRC"'
    check "Mac: ya no hay listas con viñetas en los diálogos" '! grep -qE "confirm\(.*map \{ \"• \" \+" "$SRC"'
    check "Mac: la tarea que se cierra sola se quita antes de su onDone (1.67.2)" 'grep -A1 -F "        if ok && autoClose { model?.task = nil }" "$SRC" | grep -qF "        onDone?(ok, self, p)"'
    check "Mac: borrar proyecto: cada BBDD suya en cada versión; la activa ya, las demás marcadas (1.67.8)" 'grep -qF "for (f, b) in later { runQuick([\"marcar-bd\", f, b]) { _, _ in } }" "$SRC"'
else
    check "Linux: confirm acepta los pasos" 'grep -qF "def confirm(parent, title, text, ok_label, destructive=False, extra=None, steps=None, task=True):" "$SRC"'
    check "Linux: «Qué se va a realizar», numerado y a la izquierda" 'grep -qF "head.set_markup(\"<b>Qué se va a realizar</b>\")" "$SRC" && grep -qF "% (GREEN, i))" "$SRC"'
    check "Linux: el centrado de los diálogos no toca los pasos" 'grep -qF "or getattr(w, \"nv_pasos\", False):" "$SRC"'
    check "Linux: crear dominio, copiar, replicar, cargar, actualizar, instalar y Actualizar todo, con pasos" '[ "$(grep -cE "steps=(steps|notes|what|res\[\"items\"\]|\[\"Se instala|notes \+)" "$SRC")" -ge 7 ]'
    check "Linux: git pull antes de copiar, con los pasos" 'grep -qF "pack_start(steps_box(what," "$SRC"'
    check "Linux: con otra tarea en marcha, la pregunta dice que va a la cola, nombrándola" 'grep -qF "        TASK_GUARD[0] = self.task_note" "$SRC" && grep -qF "sigue en marcha: esta se pone en la cola y empieza cuando acabe.\" % (cur.title" "$SRC"'
    check "Linux: la tarea en marcha se mira aunque no esté en segundo plano" 'grep -qF "        task = Task(self, title, args, on_done=done, **kw)" "$SRC" && grep -qF "        self.cur_task = task" "$SRC" && ! grep -qF "if self.busy and bg is not None and not bg.finished:" "$SRC"'
    check "Linux: cancelar la propia tarea sí se pregunta" 'grep -qF "destructive=True, task=False):" "$SRC"'
    check "Linux: ya no hay listas con viñetas en los diálogos" '! grep -qE "confirm\(.*\"• \" \+ x" "$SRC"'
    # Que se pinte: un diálogo con pasos, sin pantalla de verdad no; con ella, se abre y se cierra solo
    if [ -n "$DISPLAY$WAYLAND_DISPLAY" ] && python3 -c "import gi" 2> /dev/null; then
        W=$(mktemp -d "$TMPBASE/dialogos.XXXXXX") || exit 1
        trap 'rm -rf "${W:?}"' EXIT
        awk '/cat <<.LVM_GUI_PY.$/{f=1;next} /^LVM_GUI_PY$/{f=0} f' "$SRC" > "$W/gui.py"
        python3 -I - "$W/gui.py" > "$W/out" 2>&1 << 'PY'
import re, sys
g = open(sys.argv[1], encoding="utf-8").read()
def fn(name):
    return re.search(r"^def %s\(.*?(?=^\S)" % name, g, re.S | re.M).group(0)
code = 'import gi\ngi.require_version("Gtk", "3.0")\nfrom gi.repository import Gtk, GLib\nGREEN = "#45A57C"\nTASK_GUARD = [None]\n'
code += "".join(fn(n) for n in ("css", "center_texts", "airy_dialog", "run_dialog", "widen", "steps_box", "confirm"))
ns = {}
exec(code, ns)
Gtk, GLib = ns["Gtk"], ns["GLib"]
seen = []
def look():
    for w in Gtk.Window.list_toplevels():
        if isinstance(w, Gtk.MessageDialog) and w.get_visible():
            def labels(x):
                if isinstance(x, Gtk.Label):
                    yield x
                elif isinstance(x, Gtk.Container):
                    for c in x.get_children():
                        yield from labels(c)
            for l in labels(w.get_message_area()):
                seen.append("%s|%.1f" % (l.get_text(), l.get_xalign()))
            w.response(Gtk.ResponseType.CANCEL)
    return False
GLib.timeout_add(600, look)
ns["confirm"](None, "¿Crear a.test?", "Se pide la contraseña de sudo.", "Crear", steps=["Uno.", "Dos."])
print("\n".join(seen))
# (1.57.40) con otra tarea en marcha se pregunta igual, con la nota de la cola (salvo lo de la propia tarea)
ns["TASK_GUARD"][0] = lambda: "«Uno» sigue en marcha: esta se pone en la cola y empieza cuando acabe."
seen.clear()
GLib.timeout_add(600, look)
ns["confirm"](None, "¿Instalar?", "Se instala.", "Instalar")
GLib.timeout_add(600, look)
ns["confirm"](None, "¿Cancelar la tarea?", "Se para.", "Cancelar", task=False)
note = [x for x in seen if "se pone en la cola" in x]
print("guarda|%s|%d|%s" % (any(x.startswith("¿Instalar") for x in seen), len(note),
                           any(x.startswith("Se instala.") and "cola" in x for x in seen)))
PY
        check "Linux (pintado): «Qué se va a realizar» y los pasos 1. y 2., a la izquierda" 'grep -qx "Qué se va a realizar|0.0" "$W/out" && grep -qx "1.|1.0" "$W/out" && grep -qx "Uno.|0.0" "$W/out" && grep -qx "2.|1.0" "$W/out" && grep -qx "Se pide la contraseña de sudo.|0.0" "$W/out"'
        check "Linux (pintado): con otra tarea en marcha, confirm pregunta con la nota de la cola (salvo lo de la propia tarea)" 'grep -qx "guarda|True|1|True" "$W/out"'
    fi
    # (1.67.2: lo que se abre con una ventana modal a la vista, encima de ella; la tarea que se cierra sola, fuera antes
    # de su on_done. Si no, la de las claves del túnel se quedaba debajo de «Abriendo el túnel» y había que cerrar todo)
    check "Linux: lo que se abre con una modal a la vista cuelga de la de más arriba" 'grep -qF "def keep_on_top(win, main=None):" "$SRC" && grep -qF "                keep_on_top(widget, getattr(self, \"win\", None))" "$SRC" && grep -qF "    win.set_transient_for(top)" "$SRC"'
    check "Linux: la tarea que se cierra sola se esconde antes de su on_done" 'grep -B3 -F "            self.on_done(ok, self, p)" "$SRC" | grep -qF "            self.dlg.hide()"'
    # (1.67.3: la ventana que se esconde o se cierra deja lo que cuelga de ella en la de debajo y al frente. La tarea
    # de Montar proyecto colgaba de Nuevo proyecto, que se esconde al acabar: se quedaba detrás de la principal,
    # modal, y la principal no se podía pulsar)
    check "Linux: al volver la principal, lo que cuelga de ella otra vez encima" 'grep -qF "def restack_children(win):" "$SRC" && grep -qF "        self.win.connect(\"map\", lambda w: GLib.idle_add(lambda: (restack_children(w), False)[1]))" "$SRC"'
    check "Linux: al esconderse una ventana, lo que cuelga de ella pasa a la de debajo" 'grep -qF "def adopt_orphans(gone, main=None):" "$SRC" && grep -qF "                                   (adopt_orphans(w, getattr(self, \"win\", None))," "$SRC"'
    # (1.67.4: «Más tarde» en el diálogo de la rama dejaba «Montando el proyecto», modal, detrás de la principal: el
    # gestor de ventanas de Wayland le daba el foco a la principal. Se esconde y se vuelve a enseñar)
    check "Linux: al cerrarse un diálogo, la modal de debajo vuelve con el foco (1.67.4)" 'grep -qF "def regain_modal(gone, main=None):" "$SRC" && grep -qF "                                    regain_modal(w, getattr(self, \"win\", None))))" "$SRC" && grep -qF "        return ours == [main] or (not ours and had_focus)" "$SRC"'
    # (1.67.7: también la de debajo que no es modal (Nuevo proyecto) y la que espera en run(), sin esconderla: run()
    # acabaría)
    check "Linux: al cancelar, también vuelve Nuevo proyecto (no modal), varias veces y sin cerrar un run() (1.67.7)" '! grep -qF "    if below is None or below is main or not below.get_modal():" "$SRC" && grep -qF "    tries = [150, 400, 900]" "$SRC" && grep -qF "    if getattr(win, \"nv_running\", False):" "$SRC" && grep -qF "            raise_window(below)" "$SRC" && grep -qF "    dlg.nv_running = True" "$SRC"'
    # (1.67.8: al pulsar la principal con «Montando el proyecto» abierta, Wayland subía la principal encima de la modal
    # y Nexum se quedaba bloqueado sin verse por qué)
    check "Linux: guardia de las modales: la principal o un diálogo con el foco y una modal a la vista, la modal vuelve encima (1.67.8)" 'grep -qF "def guard_modal(win, main):" "$SRC" && grep -qF "        guard_modal(self.win, self.win)" "$SRC" && grep -qF "                guard_modal(widget, getattr(self, \"win\", None))" "$SRC" && grep -qF "        if first and now - getattr(top, \"nv_raised_at\", 0) < 1:" "$SRC" && grep -qF "widget.connect(\"unmap\", lambda w: getattr(w, \"nv_restacking\", False) or" "$SRC"'
    check "Linux: borrar proyecto: cada BBDD suya en cada versión; la activa ya, las demás marcadas (1.67.8)" 'grep -qF "            for folder, db in pairs:" "$SRC" && grep -qF "run_quick([\"marcar-bd\", f, d], lambda *_a: False)" "$SRC"'
    if [ -n "$DISPLAY$WAYLAND_DISPLAY" ] && python3 -c "import gi" 2> /dev/null; then
        W2=$(mktemp -d "$TMPBASE/dialogos.XXXXXX") || exit 1
        trap 'rm -rf "${W:-/nada}" "${W2:?}"' EXIT
        awk '/cat <<.LVM_GUI_PY.$/{f=1;next} /^LVM_GUI_PY$/{f=0} f' "$SRC" > "$W2/gui.py"
        timeout 30 python3 -I - "$W2/gui.py" > "$W2/out" 2>&1 << 'PY'
import re, sys
g = open(sys.argv[1], encoding="utf-8").read()
def fn(name):
    return re.search(r"^def %s\(.*?(?=^\S)" % name, g, re.S | re.M).group(0)
code = 'import gi\ngi.require_version("Gtk", "3.0")\nfrom gi.repository import Gtk, GLib\n'
code += "".join(fn(n) for n in ("top_modal", "keep_on_top", "adopt_orphans", "restack_children"))
ns = {}
exec(code, ns)
Gtk, GLib = ns["Gtk"], ns["GLib"]
main = Gtk.Window(title="principal")
def hook(w, *_):
    if isinstance(w, Gtk.Window) and w is not main and w.get_window_type() == Gtk.WindowType.TOPLEVEL:
        ns["keep_on_top"](w, main)
        if not getattr(w, "nv_adopts", False):
            w.nv_adopts = True
            w.connect("unmap", lambda x: ns["adopt_orphans"](x, main))
    return True
from gi.repository import GObject
GObject.add_emission_hook(Gtk.Widget, "realize", hook)
main.show_all()
np = Gtk.Window(title="Nuevo proyecto", transient_for=main, modal=False)
np.show_all()
np.present()
res = []
def step1():
    # (la tarea, colgada de «Nuevo proyecto», como la deja keep_on_top cuando este tiene el foco)
    global task
    task = Gtk.Dialog(title="Montando", transient_for=np, modal=True)
    task.show_all()
    GLib.timeout_add(400, step2)
    return False
def step2():
    res.append("antes|%s" % (task.get_transient_for() is np))
    np.hide()
    res.append("despues|%s|%s" % (task.get_transient_for() is main, task.get_visible()))
    # (la principal junto al reloj y de vuelta: la tarea sigue colgada de ella y a la vista)
    main.hide()
    main.show()
    ns["restack_children"](main)
    res.append("vuelta|%s|%s" % (task.get_transient_for() is main, task.get_visible()))
    Gtk.main_quit()
    return False
GLib.timeout_add(500, step1)
GLib.timeout_add(10000, Gtk.main_quit)
Gtk.main()
print("\n".join(res))
PY
        check "Linux (pintado): la tarea modal de Nuevo proyecto, al esconderse este, cuelga de la principal y se ve" 'grep -qx "antes|True" "$W2/out" && grep -qx "despues|True|True" "$W2/out" && grep -qx "vuelta|True|True" "$W2/out"'
    fi
fi
exit $fail
