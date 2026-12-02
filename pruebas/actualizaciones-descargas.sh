#!/bin/bash
# Actualizaciones (1.65.0): el Mac pregunta también por la última publicación (releases/latest), por si la
# lista de GitHub tarda en traerla, y un .zip del Mac o un .deb de Linux bajado a mano a Descargas se ofrece
# aunque no tenga su .sig al lado (la de esa versión se baja de GitHub), con la firma comprobada, sin
# empaquetar nada. GitHub y las firmas, simulados. Uso: actualizaciones-descargas.sh
HERE=$(cd "$(dirname "$0")" && pwd) ROOT=$(cd "$(dirname "$0")/.." && pwd)
. "$HERE/comun.sh"
L=$ROOT/lvm-instalador.sh M=$ROOT/macos/lvm-instalador.sh
W=$(mktemp -d "$TMPBASE/actualizaciones-descargas.XXXXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT

# Una publicación de GitHub (JSON) con el .zip del Mac y su firma
release() {  # release <version>
    printf '{"tag_name":"v%s","published_at":"2026-12-02T16:34:40Z","draft":false,"prerelease":false,"assets":[' "$1"
    printf '{"name":"nexum-mac-%s.zip","browser_download_url":"https://github.com/r/n/releases/download/v%s/nexum-mac-%s.zip"},' "$1" "$1" "$1"
    printf '{"name":"nexum-mac-%s.zip.sig","browser_download_url":"https://github.com/r/n/releases/download/v%s/nexum-mac-%s.zip.sig"}]}' "$1" "$1" "$1"
}
# curl simulado: la lista (LIST, con su código), la última (LATEST) y las descargas (-o <fichero>: su URL dentro)
mac_env() {
    eval "$(awk '/^MAC_RELEASE_PY=/,/^'"'"'$/' "$M")"
    extract "$M" github_update downloads_zip_update gui_package mac_version_gt || exit 1
    # (cada caso, con su carpeta de usuario: nada de uno pasa al siguiente)
    HOME=$(mktemp -d "$W/h.XXXXXX"); UPDATE_REPO=r/n APP_VERSION=1.60.5 UPDATES_DIR=$HOME/.nexum/actualizaciones
    mkdir -p "$HOME/Downloads"
    curl() {
        local a out="" url=""
        for a in "$@"; do [ "$prev" == -o ] && out=$a; prev=$a; [[ "$a" == https://* ]] && url=$a; done
        if [ -n "$out" ]; then [ "${NO_SIG:-0}" == 1 ] && [[ "$url" == *.sig ]] && return 22; echo "$url" > "$out"; return 0; fi
        case "$url" in
            *releases/latest) [ -n "$LATEST" ] && echo "$LATEST" || return 22 ;;
            *releases\?per_page=30) printf '%s\n%s' "$LIST" "${LIST_CODE:-200}" ;;
        esac
    }
    update_signed() { [ -f "$1" ] && [ -f "$1.sig" ] && [ "${BAD_SIG:-0}" != 1 ]; }
    stat() { echo 1764693280; }; date() { echo "02/12/2026 17:34"; }; shasum() { echo "abc  $1"; }
}

out=$(mac_env; LIST="[$(release 1.60.5)]" LATEST=$(release 1.64.0); github_update)
check "Mac: la lista de GitHub sin la nueva, y releases/latest con ella: se ofrece la nueva" '[[ "$out" == "U|1.64.0|"*"/nexum-mac-1.64.0.zip" ]]' || echo "$out"
out=$(mac_env; LIST="[$(release 1.64.0),$(release 1.60.5)]" LATEST=""; github_update)
check "Mac: sin releases/latest, la de la lista (como antes)" '[[ "$out" == "U|1.64.0|"* ]]' || echo "$out"
out=$(mac_env; LIST="" LIST_CODE=000 LATEST=$(release 1.64.0); github_update)
check "Mac: la lista no responde, pero releases/latest sí: se ofrece" '[[ "$out" == "U|1.64.0|"* ]]' || echo "$out"
out=$(mac_env; LIST="" LIST_CODE=000 LATEST=""; github_update)
check "Mac: GitHub no responde: lo dice" 'grep -q "^I|No se ha podido consultar GitHub" <<< "$out"' || echo "$out"

# Un .zip en Descargas, sin su .sig: la de GitHub, y se ofrece la copia privada
out=$(mac_env; touch "$HOME/Downloads/nexum-mac-1.64.0.zip"; LIST="[$(release 1.60.5)]" LATEST=""; gui_package; echo "--"; cat "$UPDATES_DIR/descargas/nexum-mac-1.64.0.zip.sig" 2> /dev/null)
check "Mac: un .zip en Descargas sin su .sig: la firma se baja de su publicación y se ofrece su copia privada" \
    '[[ "$(head -1 <<< "$out")" == "U|1.64.0|"*"/.nexum/actualizaciones/descargas/nexum-mac-1.64.0.zip" ]] && grep -qx "https://github.com/r/n/releases/download/v1.64.0/nexum-mac-1.64.0.zip.sig" <<< "$out"' || echo "$out"
out=$(mac_env; touch "$HOME/Downloads/nexum-mac-1.64.0.zip"; LIST="[$(release 1.60.5)]" LATEST="" BAD_SIG=1; gui_package; ls "$UPDATES_DIR/descargas")
check "Mac: con una firma que no es buena, no se ofrece y no se queda la copia" '! grep -q "^U|" <<< "$out" && grep -q "no lleva la firma de quien publica el programa" <<< "$out" && ! grep -q "nexum-mac" <<< "$(tail -n +2 <<< "$out")"' || echo "$out"
out=$(mac_env; touch "$HOME/Downloads/nexum-mac-1.64.0.zip"; LIST="[$(release 1.60.5)]" LATEST="" NO_SIG=1; gui_package)
check "Mac: sin .sig y sin poder bajarla: lo dice" 'grep -q "^I|En Descargas está nexum-mac-1.64.0.zip, pero no su firma" <<< "$out" && ! grep -q "^U|" <<< "$out"' || echo "$out"
out=$(mac_env; touch "$HOME/Downloads/nexum-mac-1.64.0.zip"; LIST="[$(release 1.65.0)]" LATEST=""; gui_package)
check "Mac: si en GitHub hay una más nueva que la de Descargas, la de GitHub" '[ "$(grep -c "^U|" <<< "$out")" = 1 ] && grep -q "^U|1.65.0|" <<< "$out"' || echo "$out"
out=$(mac_env; touch "$HOME/Downloads/nexum-mac-1.59.0.zip"; LIST="[$(release 1.60.5)]" LATEST=""; gui_package)
check "Mac: un .zip más viejo que la que tienes: nada" '! grep -q "^U|" <<< "$out"' || echo "$out"

# Linux: un .deb en Descargas sin su .sig
lin_env() {
    extract "$L" update_with_github_sig || exit 1
    HOME=$(mktemp -d "$W/l.XXXXXX"); UPDATE_REPO=r/n UPDATES_DIR=$HOME/.nexum/actualizaciones
    mkdir -p "$HOME/Descargas"
    curl() { local a out=""; for a in "$@"; do [ "$prev" == -o ] && out=$a; prev=$a; done; [ "${NO_SIG:-0}" == 1 ] && return 22; echo "${@: -1}" > "$out"; }
    update_signed() { [ -f "$1" ] && [ -f "$1.sig" ] && ! grep -q malo "$1"; }
}
out=$(lin_env; echo bueno > "$HOME/Descargas/nexum_1.64.0_all.deb"; update_with_github_sig "$HOME/Descargas/nexum_1.64.0_all.deb" 1.64.0; echo "--"; cat "$UPDATES_DIR/descargas/nexum_1.64.0_all.deb.sig")
check "Linux: un .deb sin su .sig: su copia en actualizaciones/descargas, con la firma de su publicación" '[[ "$(head -1 <<< "$out")" == "$W"/l.*/.nexum/actualizaciones/descargas/nexum_1.64.0_all.deb ]] && grep -qx "https://github.com/r/n/releases/download/v1.64.0/nexum_1.64.0_all.deb.sig" <<< "$out"' || echo "$out"
out=$(lin_env; echo malo > "$HOME/Descargas/nexum_1.64.0_all.deb"; update_with_github_sig "$HOME/Descargas/nexum_1.64.0_all.deb" 1.64.0; echo "rc=$?"; ls "$UPDATES_DIR/descargas")
check "Linux: si la firma no es la de ese .deb (uno hecho aquí con el mismo número), no se ofrece ni se queda" '[ "$(head -1 <<< "$out")" = rc=1 ] && [ -z "$(tail -n +2 <<< "$out")" ]' || echo "$out"
out=$(lin_env; mkdir -p "$UPDATES_DIR"; echo bueno > "$UPDATES_DIR/nexum_1.64.0_all.deb"; echo f > "$UPDATES_DIR/nexum_1.64.0_all.deb.sig"
      echo malo > "$HOME/Descargas/nexum_1.64.0_all.deb"; update_with_github_sig "$HOME/Descargas/nexum_1.64.0_all.deb" 1.64.0; cat "$UPDATES_DIR/nexum_1.64.0_all.deb")
check "Linux: la copia buena que ya había bajado de GitHub no se toca" '[ "$out" = bueno ]' || echo "$out"

# Las ventanas dicen de dónde viene: de GitHub o de Descargas (la copia de actualizaciones/descargas)
check "ventana de Linux: «Descargas» para lo de actualizaciones/descargas, «GitHub» para lo que baja ella" \
    'grep -qF "os.path.join(LOG_DIR, \"actualizaciones\", \"descargas\")" "$ROOT/src/linux/ventana/05-app-programa.py" && grep -qF "where = \"Descargas: %s, del %s\"" "$ROOT/src/linux/ventana/05-app-programa.py" && grep -qF "where = \"GitHub, publicada el %s\"" "$ROOT/src/linux/ventana/05-app-programa.py"'
check "ventana del Mac: «en Descargas está» para lo de actualizaciones/descargas, «en GitHub está» para lo demás" \
    'grep -qF "path.contains(\"/actualizaciones/descargas/\")" "$ROOT/src/mac/ventana/08-modelo-actualizaciones-cargar.swift" && grep -qF "\"en Descargas está la " "$ROOT/src/mac/ventana/08-modelo-actualizaciones-cargar.swift" && ! grep -qF "\"Tienes la \\(current); en GitHub está" "$ROOT/src/mac/ventana/08-modelo-actualizaciones-cargar.swift"'
check "las dos copias de Descargas van a actualizaciones/descargas (la carpeta que reconocen las ventanas)" \
    'grep -q "dir=\$UPDATES_DIR/descargas" "$ROOT/src/mac/bash/15-paso-library-nexum.sh" && grep -q "dir=\$UPDATES_DIR/descargas" "$ROOT/src/linux/bash/20-ventana.sh"'

exit $fail
