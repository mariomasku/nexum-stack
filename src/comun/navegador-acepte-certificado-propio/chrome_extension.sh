# extension-chrome: la extension de Chrome que avisa, en la propia pagina, de que una web de verdad es tu
# copia local (su dominio falseado en /etc/hosts): un marco rojo con «COPIA LOCAL» y su icono en
# rojo. Lo sabe por la direccion a la que se conecta Chrome (este equipo), sin preguntar nada a Nexum ni
# cambiar nada de la web. Sus ficheros (CHROME_EXT_MANIFEST, CHROME_EXT_BACKGROUND, CHROME_EXT_PAGE y los del panel, de
# src/comun/extension-chrome) se dejan en CHROME_EXT_DIR y se carga una vez en Chrome: chrome://extensions,
# «Modo de desarrollador», «Cargar descomprimida». Chrome la lee de esa carpeta: volver a ejecutar esto la
# pone al dia (y luego, en chrome://extensions, su boton de recargar). El marco y la etiqueta de la pagina se
# apagan y se encienden desde el panel de su icono (CHROME_EXT_PANEL y CHROME_EXT_PANEL_JS)
CHROME_EXT_DIR="$HOME/nexum-extension-chrome"
function chrome_extension() {
    local dir=$CHROME_EXT_DIR f b
    if [ -L "$dir" ] || { [ -e "$dir" ] && [ ! -d "$dir" ]; }; then
        echo "$dir no es una carpeta (o es un enlace): no se escribe nada en ella."

        return 1
    fi
    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] la extension de Chrome en $dir (manifest.json, fondo.js, aviso.js, panel.html y panel.js)"
    else
        mkdir -p -m 755 "$dir" || return 1
        # (sin seguir enlaces: lo que haya con esos nombres se quita y se escribe de nuevo)
        for f in manifest.json fondo.js aviso.js panel.html panel.js; do
            rm -f "${dir:?}/$f" || return 1
        done
        { printf '%s\n' "$CHROME_EXT_MANIFEST" > "$dir/manifest.json" && printf '%s\n' "$CHROME_EXT_BACKGROUND" > "$dir/fondo.js" \
            && printf '%s\n' "$CHROME_EXT_PAGE" > "$dir/aviso.js" && printf '%s\n' "$CHROME_EXT_PANEL" > "$dir/panel.html" \
            && printf '%s\n' "$CHROME_EXT_PANEL_JS" > "$dir/panel.js"; } || return 1
    fi
    echo "Extension de Chrome lista en $dir"
    echo "Para ponerla (una sola vez en cada Chrome):"
    echo "  1. Abre chrome://extensions"
    echo "  2. Enciende «Modo de desarrollador» (arriba a la derecha)"
    echo "  3. Pulsa «Cargar descomprimida» y elige la carpeta $dir"
    echo "Si ya la tenias, pulsa su boton de recargar (la flecha en circulo) en chrome://extensions."
    echo "Desde entonces, una web de verdad que se vea desde este equipo (su dominio falseado) sale con un marco"
    echo "rojo y «COPIA LOCAL», y el icono de la extension en rojo («LOC»). El marco y la etiqueta se apagan desde"
    echo "su icono (pulsandolo); «LOC» sale siempre. No borres la carpeta: Chrome la lee de ahi."
    [ "$DRY" -eq 1 ] && return 0
    # (chrome://extensions, en el Chrome que haya; si no se abre, se abre a mano)
    if [ "$(uname -s)" == Darwin ]; then
        [ -d "/Applications/Google Chrome.app" ] && open -a "Google Chrome" "chrome://extensions" > /dev/null 2>&1
    else
        for b in google-chrome google-chrome-stable chromium chromium-browser; do
            if command -v "$b" > /dev/null; then
                setsid "$b" "chrome://extensions" < /dev/null > /dev/null 2>&1 &
                break
            fi
        done
    fi

    return 0
}
