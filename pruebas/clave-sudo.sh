#!/bin/bash
# Contraseña de administrador recordada: la ventana no la pide en cada tarea. Solo en memoria, con su plazo
# (Ajustes → General → Programa), y se olvida al fallar, al pasar el plazo, al bloquear la pantalla o con «Olvidarla».
# Uso: clave-sudo.sh <script>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
if grep -q "^let ERROR_LOG = " "$SRC"; then
    check "Mac: los plazos de SUDO_KEEP, 15 minutos de partida" 'grep -qF "let SUDO_KEEP: [(Int, String)] = [(15, \"15 minutos sin usarla\"), (60, \"1 hora sin usarla\")," "$SRC" && grep -qF "(-1, \"Mientras el programa esté abierto\"), (0, \"No recordarla (pedirla en cada tarea)\")]" "$SRC" && grep -qF "let SUDO_KEEP_DEFAULT = 15" "$SRC"'
    check "Mac: «clave» en la apariencia, solo con un plazo de la lista" 'grep -qF "    var clave = SUDO_KEEP_DEFAULT" "$SRC" && grep -qF "if let k = o[\"clave\"] as? Int, SUDO_KEEP.contains(where:" "$SRC" && grep -qF "\"visor\": visor, \"iconos\": iconos, \"clave\": clave]" "$SRC"'
    check "Mac: solo en memoria (ni UserDefaults ni llavero)" 'grep -qF "final class SudoKeep: ObservableObject {" "$SRC" && grep -qF "    private var secret: String? = nil" "$SRC" && ! awk "/^final class SudoKeep/,/^}/" "$SRC" | grep -qE "UserDefaults|SecItem|write\(|createFile"'
    check "Mac: el plazo se mira al usarla y cada 30 s" 'grep -qF "        if let u = until, Date() > u {" "$SRC" && grep -qF "Timer.scheduledTimer(withTimeInterval: 30, repeats: true)" "$SRC"'
    check "Mac: en la simulación y con «No recordarla», no se recuerda" 'grep -qF "        if minutes == 0 || SIMULATE {" "$SRC" && grep -qF "        if minutes == 0 || SIMULATE { return \"\" }" "$SRC"'
    check "Mac: se olvida al bloquear la pantalla, al dormir (no al esconder la ventana)" 'grep -qF "NSNotification.Name(\"com.apple.screenIsLocked\")" "$SRC" && grep -qF "DistributedNotificationCenter.default().addObserver(forName: locked" "$SRC" && grep -qF "NSWorkspace.willSleepNotification" "$SRC" && ! grep -qF "forgetIfNoWindow" "$SRC"'
    check "Mac: si falla, se olvida y se pide; si no, se usa sin diálogo" 'grep -qF "        if retry { keep.forget() }" "$SRC" && grep -qF "        var password: String? = keep.get()" "$SRC" && grep -qF "        if password == nil {" "$SRC"'
    check "Mac: la recordada, solo tras comprobar que la pide el sudo de verdad" '[ "$(awk "/    private func askPassword\(\) \{/,/^    }/" "$SRC" | grep -nF "guard sudoAsking() else {" | cut -d: -f1)" -lt "$(awk "/    private func askPassword\(\) \{/,/^    }/" "$SRC" | grep -nF "keep.get()" | cut -d: -f1)" ]'
    check "Mac: tras escribirla se renueva el plazo" 'grep -qF "        keep.keep(pass, minutes: minutes)" "$SRC"'
    check "Mac: el diálogo dice cuánto la recuerda" 'grep -qF "PasswordPanel.ask(user: user, retry: retry, note: SudoKeep.note(minutes: minutes))" "$SRC" && grep -qF "PasswordView(user: user, retry: retry, note: note, onDone:" "$SRC" && grep -qF "para no pedírtela en cada tarea (Ajustes → General)." "$SRC"'
    check "Mac: fila en Ajustes → General (1.60.14), con su desplegable y «Olvidarla»" 'sed -n "/    func appSection() -> some View {/,/^    }/p" "$SRC" | grep -qF "SudoKeepTile()" && grep -qF "«mientras el programa esté abierto», hasta que salgas de él (también con la ventana escondida)" "$SRC" && grep -qF "            .disabled(!keep.kept)" "$SRC"'
    check "Mac: al cambiar el plazo, se olvida la recordada" 'grep -qF "            model.look.clave = n" "$SRC" && awk "/^struct SudoKeepTile/,/^}/" "$SRC" | grep -qF "keep.forget()"'
else
    check "Linux: los plazos de SUDO_KEEP, 15 minutos de partida, en la apariencia" 'grep -qF "SUDO_KEEP = [(15, \"15 minutos sin usarla\"), (60, \"1 hora sin usarla\"), (-1, \"Mientras el programa esté abierto\")," "$SRC" && grep -qF "SUDO_KEEP_DEFAULT = 15" "$SRC" && grep -qF "\"clave\": conf.get(\"clave\") if conf.get(\"clave\") in [m for m, _t in SUDO_KEEP] else SUDO_KEEP_DEFAULT}" "$SRC"'
    check "Linux: la recordada solo después de comprobar que la pide el sudo de verdad, y el eco apagado también para ella" 'awk "/    def ask_password\(self\):/,/    def on_timer/" "$SRC" > "$TMPBASE/ap.$$"; a=$(grep -n "if not self.sudo_asking():" "$TMPBASE/ap.$$" | head -1 | cut -d: -f1); b=$(grep -n "password = sudo_kept(self.app)" "$TMPBASE/ap.$$" | cut -d: -f1); c=$(grep -n "echo = termios.tcgetattr" "$TMPBASE/ap.$$" | cut -d: -f1); rm -f "$TMPBASE/ap.$$"; [ -n "$a" ] && [ -n "$b" ] && [ -n "$c" ] && [ "$a" -lt "$b" ] && [ "$b" -lt "$c" ]'
    check "Linux: si falla, se olvida y se pide; al mandarla, se renueva" 'grep -qF "        if retry:
            sudo_forget(self.app)" "$SRC" && grep -qF "        sudo_keep(self.app, password)" "$SRC"'
    check "Linux: se olvida al bloquear la pantalla" 'grep -qF "bus.signal_subscribe(None, iface, \"ActiveChanged\"" "$SRC" && grep -qF "\"org.gnome.ScreenSaver\", \"org.freedesktop.ScreenSaver\"" "$SRC"'
    check "Linux: la nota en el diálogo y la fila de Ajustes con «Olvidarla»" 'grep -qF "password_dialog(self.window(), os.environ.get(\"USER\", \"\"), retry, sudo_keep_note())" "$SRC" && grep -qF "        self.sudo_keep_row(lb)" "$SRC" && grep -qF "forget = Gtk.Button(label=\"Olvidarla\"" "$SRC"'
    W=$(mktemp -d "$TMPBASE/clave.XXXXXX") || exit 1
    trap 'rm -rf "${W:?}"' EXIT
    awk '/cat <<.LVM_GUI_PY.$/{f=1;next} /^LVM_GUI_PY$/{f=0} f' "$SRC" > "$W/gui.py"
    out=$(python3 -I - "$W/gui.py" << 'PY'
import re, sys, time, types
g_src = open(sys.argv[1], encoding="utf-8").read()
def fn(name):
    return re.search(r"^def %s\(.*?(?=^\S)" % name, g_src, re.S | re.M).group(0)
code = "".join(fn(n) for n in ("sudo_kept", "sudo_keep", "sudo_tick", "sudo_forget", "sudo_keep_note"))
conf = {"clave": 15}
timers = []
GLib = types.SimpleNamespace(timeout_add_seconds=lambda s, f, a: timers.append((s, f, a)) or 7)
g = {"time": time, "GLib": GLib, "SIMULATE": False, "look_conf": lambda: dict(conf),
     "sudo_watch_lock": lambda app: setattr(app, "lock", True)}
exec(code, g)
def say(name, ok):
    print("%s|%s" % ("ok" if ok else "FALLA", name))
app = types.SimpleNamespace()
say("sin recordar nada, no hay contraseña", g["sudo_kept"](app) is None)
g["sudo_keep"](app, "secreta")
say("15 min: se recuerda, con su plazo, su reloj y mirando el bloqueo de pantalla",
    g["sudo_kept"](app) == "secreta" and 14 * 60 < app.sudo_until - time.time() <= 15 * 60 and len(timers) == 1 and app.lock)
app.sudo_until = time.time() - 1
say("pasado el plazo, se olvida", g["sudo_kept"](app) is None and app.sudo_secret is None)
say("y el reloj se para", timers[0][1](app) is False and app.sudo_timer is None)
g["sudo_keep"](app, "secreta")
app.sudo_until = time.time() + 5
g["sudo_keep"](app, "secreta")
say("cada uso renueva el plazo", app.sudo_until - time.time() > 14 * 60)
conf["clave"] = -1
g["sudo_keep"](app, "otra")
say("mientras esté abierta: sin plazo", app.sudo_until == 0 and g["sudo_kept"](app) == "otra")
conf["clave"] = 0
g["sudo_keep"](app, "otra")
say("no recordarla: no se guarda nada", g["sudo_kept"](app) is None and g["sudo_keep_note"]() == "")
conf["clave"] = 60
say("la nota del diálogo dice el plazo", "1 hora sin usarla" in g["sudo_keep_note"]())
g["SIMULATE"] = True
g["sudo_keep"](app, "x")
say("en la simulación no se recuerda", g["sudo_kept"](app) is None)
PY
)
    while IFS='|' read -r st name; do
        [ "$st" == ok ] && ok "Linux: $name" || bad "Linux: $name"
    done <<< "$out"
fi
# (1.60.14) «Mientras el programa esté abierto»: no se olvida al bloquear la pantalla (con un plazo, sí); y la anterior
# solo ha fallado si lo dice el propio sudo (un «Intentando…» de la tarea la hacía olvidar y pedir otra vez)
fallos=$(python3 -I - "$SRC" << 'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r'SUDO_FAILED_RE = re\.compile\((r"[^\n]*"\s*\n\s*r"[^\n]*")\)', s)
if not m:
    m2 = re.search(r'let SUDO_FAILED_RX = try! NSRegularExpression\(pattern: (".*")\)', s)
    pat = eval(m2.group(1).replace("\\\\", "\\")) if m2 else "x^"
else:
    pat = eval("(" + m.group(1) + ")")
R = re.compile(pat)
casos = ["\r\nSorry, try again.\r\n", "\r\nLo siento, pruebe otra vez.\r\n", "sudo: 3 intentos de contraseña incorrectos\r\n",
         "Intentando arrancar Apache...\r\n", "Vuelve a intentarlo\r\n", "certificado incorrecto\r\n"]
print("".join("1" if R.search(c) else "0" for c in casos))
PY
)
check "la anterior solo ha fallado si lo dice sudo, no por un «Intentando…» o un «incorrecto» de la tarea ($fallos)" '[ "$fallos" = "111000" ]'
if grep -q "^let ERROR_LOG = " "$SRC"; then
    check "Mac: «mientras el programa esté abierto», no se olvida al bloquear la pantalla ni al dormir (con un plazo, sí)" '[ "$(grep -c "in self?.forgetIfTimed()" "$SRC")" -eq 2 ] && grep -qF "if until != nil { forget() }" "$SRC" && ! grep -qF "in self?.forget()" "$SRC"'
else
    check "Linux: «mientras el programa esté abierto», no se olvida al bloquear la pantalla (con un plazo, sí)" 'grep -qF "if locked and getattr(app, \"sudo_until\", 0):" "$SRC"'
fi
exit $fail
