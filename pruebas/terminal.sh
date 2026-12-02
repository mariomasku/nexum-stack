#!/bin/bash
# Terminal abajo de la ventana (Linux 1.56.12, Mac 1.40.1): el boton Terminal (en lugar de Localhost) la
# enseña y la esconde; con el aspecto del visor, un poco hundida; tu shell, en la carpeta del proyecto
# cargado. Linux: VTE (la de la Terminal de GNOME). Mac: tu shell en una pseudoterminal con su sesion.
# Uso: terminal.sh <lvm-instalador.sh>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
grep -qE "def nv_term_panel|final class TermSession" "$SRC" || { echo "  ok    (sin la terminal de la ventana)"; exit 0; }
if grep -q "LVM_SWIFT" "$SRC"; then
    check "Mac: Terminal abajo del menú lateral (1.60.10), marcado mientras se ve; sin Localhost" 'grep -qF "SideToolRow(text: \"Terminal\", on: model.termOpen," "$SRC" && grep -qF "action: { model.termOpen.toggle() }," "$SRC" && ! grep -q "Label(\"Localhost\", systemImage: \"globe\")" "$SRC"'
    check "Mac: abajo del contenido, solo a la vista si se ha pulsado" 'grep -q "                    if model.termOpen {" "$SRC" && grep -A1 "                    if model.termOpen {" "$SRC" | grep -q "TermPanel()"'
    check "Mac: tu shell en una pseudoterminal con su propia sesion (Ctrl+C y los trabajos, como en Terminal)" 'grep -q "posix_openpt(O_RDWR | O_NOCTTY)" "$SRC" && grep -q "let spawnFlags: Int32 = POSIX_SPAWN_SETSID | POSIX_SPAWN_CLOEXEC_DEFAULT" "$SRC" && grep -q "posix_spawnattr_setflags(&attr, Int16(truncatingIfNeeded: spawnFlags))" "$SRC" && grep -q "posix_spawn_file_actions_addchdir_np(&fa, cwd)" "$SRC"'
    check "Mac: se ve como texto (sin codigos de color ni de cursor) y sigue abierta al esconderla" 'grep -q "env\[\"TERM\"\] = \"dumb\"" "$SRC" && grep -q "Esconder la terminal (sigue abierta)" "$SRC" && grep -q "if termOpen { termStart() }" "$SRC"'
    check "Mac: copiar y pegar con ⌘C/⌘V (sin pasar por el menú Edición) y con el botón derecho" 'grep -q "override func performKeyEquivalent(with e: NSEvent) -> Bool {" "$SRC" && grep -q "case \"v\": paste(nil); return true" "$SRC" && grep -q "m.addItem(withTitle: \"Pegar\", action: #selector(paste(_:)), keyEquivalent: \"v\")" "$SRC"'
    check "Mac: el proyecto cargado (su nombre) se busca dentro de los proyectos; boton Vaciar DNS" 'grep -q "cur = (HTDOCS as NSString).appendingPathComponent(cur)" "$SRC" && grep -q "sudo dscacheutil -flushcache; sudo killall -HUP mDNSResponder" "$SRC" && grep -q "model.termFlushDns()" "$SRC"'
    check "Mac: + abre otra pestaña sin cerrar las demas; su x o exit la cierran (1.57.24)" 'grep -q "Button(action: { model.termNewTab() }) { TintIcon(\"plus\") }" "$SRC" && grep -q "func termClose(_ s: TermSession)" "$SRC" && grep -q "TermHost(session: model.term).id(ObjectIdentifier(model.term))" "$SRC" && ! grep -q "Terminal nueva (cierra la de ahora)" "$SRC"'
    check "Mac: pegada a la ventana, de lado a lado (1.41.1)" 'grep -q "^/// La terminal de abajo, pegada a la ventana" "$SRC" && sed -n "/^struct TermPanel: View {/,/^}/p" "$SRC" | grep -qF "TermHost(session: model.term)"'
else
    check "Linux: Terminal abajo del menú lateral (1.60.10), marcado mientras se ve; sin Localhost" 'grep -q "self.term_btn = css(Gtk.ToggleButton(" "$SRC" && grep -qF "self.side_tools.pack_start(self.term_btn, False, False, 0)" "$SRC" && grep -qF "button.flat.nv-lateral-boton:not(.titlebutton):checked, button.flat.nv-lateral-boton:not(.titlebutton):checked:hover {" "$SRC" && ! grep -qF "self.header.pack_end(self.term_btn)" "$SRC" && ! grep -q "nv_button(\"web-browser-symbolic\", \"Localhost\"" "$SRC"'
    check "Linux: abajo del contenido (se cambia de alto arrastrando), escondida hasta que se pulsa" 'grep -q "self.term_paned.pack2(self.nv_term_panel(), False, False)" "$SRC" && grep -A3 "        box.show_all()" "$SRC" | grep -q "box.set_no_show_all(True)"'
    check "Linux: VTE con tu shell en la carpeta del proyecto cargado; sin VTE, dice como ponerla" 'grep -q "t.spawn_async(Vte.PtyFlags.DEFAULT, cwd, \[shell\]" "$SRC" && grep -q "sudo apt install gir1.2-vte-2.91" "$SRC"'
    check "Linux: copiar y pegar con Ctrl+Mayús+C/V, Ctrl/Mayús+Insert y el botón derecho" 'grep -q "t.connect(\"key-press-event\", self.nv_term_key)" "$SRC" && grep -q "t.connect(\"button-press-event\", self.nv_term_click)" "$SRC" && grep -q "self.term_sw.paste_clipboard()" "$SRC"'
    check "Linux: el proyecto cargado (su nombre) se busca dentro de los proyectos; boton Vaciar DNS" 'grep -q "cur = os.path.join(HTDOCS, cur) if cur else" "$SRC" && grep -q "lambda \*_: self.nv_term_flush_dns(), flat=True)" "$SRC"'
    check "Linux: sin recuadro ni margen, sobre el fondo de la página y a lo ancho, como en el Mac (1.60.10)" 'grep -qF ".nv-terminal { background: none; border: none; border-radius: 0; box-shadow: none; margin: 0; padding: 0; }" "$SRC" && grep -qF ".nv-terminal-vte { border-radius: 0; }" "$SRC" && grep -qF "t = css(Vte.Terminal(margin=5), \"nv-terminal-vte\")" "$SRC" && grep -qF ".nv-terminal-fondo { background-color: #1D2228; }" "$SRC"'
    check "Linux: + abre otra pestaña sin cerrar las demas; su x o exit la cierran (1.57.24)" 'grep -q "lambda \*_: self.nv_term_spawn(new_tab=True), flat=True)" "$SRC" && grep -q "self.term_tabs.append_page(sw, self.nv_term_tab_label(sw, self.term_count))" "$SRC" && grep -q "GLib.idle_add(self.nv_term_exited, sw)" "$SRC" && ! grep -q "Terminal nueva (cierra la de ahora)" "$SRC"'
    check "Linux: ir al proyecto cargado escribe el cd, con la ruta entre comillas" 'grep -qF "self.nv_term_type(\"cd %s\" % shlex.quote(cwd))" "$SRC"'
    if python3 -c "import gi; gi.require_version('Vte','2.91')" 2> /dev/null; then
        S=$(mktemp -d "$TMPBASE/w-term.XXXX"); trap 'rm -rf "$S"' EXIT
        awk "/cat <<'LVM_GUI_PY'/{f=1;next} /^LVM_GUI_PY\$/{f=0} f" "$SRC" > "$S/gui.py"
        check "Linux: el codigo de la ventana compila" 'python3 -m py_compile "$S/gui.py"'
    fi
fi
exit $fail
