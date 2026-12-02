#!/bin/bash
# Publica la version de lvm-instalador.sh (su APP_VERSION) en GitHub, para que «Buscar
# actualizaciones» la encuentre en todos los equipos:
#   1. comprueba que el repositorio esta limpio, en main y al dia con GitHub, que la comprobación de
#      GitHub de ese commit (con la ventana del Mac compilada y probada en un Mac) ha salido bien y que
#      la version es mas nueva que la ultima publicada
#   2. pasa la bateria de pruebas (pruebas/todas.sh): con algun fallo no se publica
#   3. crea el paquete en dist/ (empaquetar-deb.sh, nexum_<version>_all.deb) y lo firma con la clave
#      de UPDATE_KEY_FPR (pide su frase de contraseña)
#   4. si hay version de Mac (macos/lvm-instalador.sh) y esa version aun no esta en ninguna
#      publicacion, crea nexum-mac-<version>.zip y lo firma con la misma clave (la 1.57.11 va tambien
#      como lvm-instalador-mac-<version>.zip, el nombre que buscan los Mac de antes); y si esta
#      macos/nexum-mac-<version>.dmg (compilado en un Mac), tambien lo firma y lo sube
#   5. tras confirmarlo: pone al dia CHANGELOG.md y la version de README.md (commit), crea la
#      etiqueta vX.Y.Z, lo sube todo y crea la publicacion (Release) con el .deb, su firma, el .zip
#      de Mac y su firma (si va) y las novedades de esa version
# Necesita gh con la sesion iniciada (gh auth login) y la clave privada de las firmas en gpg.
#
# Uso: ./publicar.sh [--solo-linux]   (--solo-linux: sin la version de Mac, aunque sea nueva)

set -e -o pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
SRC=$HERE/lvm-instalador.sh
VERSION=$(grep -m1 '^APP_VERSION=' "$SRC" | cut -d'"' -f2)
FPR=$(grep -m1 '^UPDATE_KEY_FPR=' "$SRC" | cut -d'"' -f2)
REPO=$(grep -m1 '^UPDATE_REPO=' "$SRC" | cut -d'"' -f2)
TAG=v$VERSION
DIST=$HERE/dist
DEB=$DIST/nexum_${VERSION}_all.deb
SOLO_LINUX=0
[ "$1" == --solo-linux ] && SOLO_LINUX=1

function fail() {
    echo "No se publica: $*" >&2
    exit 1
}

# (desde la 1.57.5 los scripts se construyen desde src/: se publica solo lo que es de src/)
"$HERE/construir.sh" --comprobar > /dev/null || fail "los scripts no son los de src/: ejecuta ./construir.sh"

[ -n "$VERSION" ] && [ -n "$FPR" ] && [ -n "$REPO" ] || fail "faltan APP_VERSION, UPDATE_KEY_FPR o UPDATE_REPO en $SRC"
echo "== Nexum Dev Stack $VERSION → github.com/$REPO"

# --- 1. Comprobaciones ------------------------------------------------------------------------
command -v gh > /dev/null || fail "falta gh (sudo apt install gh)"
gh auth status > /dev/null 2>&1 || fail "gh no tiene la sesion iniciada (gh auth login)"
gpg --list-secret-keys "$FPR" > /dev/null 2>&1 || fail "no esta en este equipo la clave privada $FPR"
[ "$(git branch --show-current)" == main ] || fail "no estas en la rama main"
[ -z "$(git status --porcelain)" ] || fail "hay cambios sin commit (mira git status)"
git fetch -q origin main
[ "$(git rev-parse HEAD)" == "$(git rev-parse origin/main)" ] \
    || fail "main no esta igual que en GitHub (haz git pull o git push antes)"
# La comprobación de GitHub de este commit (.github/workflows/comprobar.yml: la ventana del Mac compilada y
# probada en un Mac, ShellCheck, ruff y las pruebas de lo común) tiene que haber acabado bien. Si aún no ha
# acabado, se espera a que acabe
# (buscando su commit en las últimas: con --workflow y --commit a la vez, gh no devuelve nada)
HEAD_SHA=$(git rev-parse HEAD)
RUN=$(gh run list -R "$REPO" --workflow comprobar.yml --limit 30 --json databaseId,status,conclusion,headSha \
    -q "[.[] | select(.headSha == \"$HEAD_SHA\")][0] // empty | \"\\(.databaseId) \\(.status) \\(.conclusion)\"" 2> /dev/null || true)
[ -n "$RUN" ] || fail "GitHub no ha comprobado este commit: mira en Actions si la comprobación ha arrancado"
read -r RUN_ID RUN_STATUS RUN_RESULT <<< "$RUN"
if [ "$RUN_STATUS" != completed ]; then
    echo "   Esperando a la comprobación de GitHub (gh run watch $RUN_ID)..."
    gh run watch "$RUN_ID" -R "$REPO" > /dev/null 2>&1 || true
    RUN_RESULT=$(gh run view "$RUN_ID" -R "$REPO" --json conclusion -q .conclusion 2> /dev/null || true)
fi
[ "$RUN_RESULT" == success ] \
    || fail "la comprobación de GitHub de este commit no ha salido bien ($RUN_RESULT): gh run view $RUN_ID -R $REPO --log-failed"
echo "   Comprobación de GitHub: bien (Mac y Linux)"
git rev-parse -q --verify "refs/tags/$TAG" > /dev/null && fail "la etiqueta $TAG ya existe"
gh release view "$TAG" -R "$REPO" > /dev/null 2>&1 && fail "la $VERSION ya esta publicada"
LATEST=$(gh release view -R "$REPO" --json tagName -q .tagName 2> /dev/null || true)
if [ -n "$LATEST" ] && ! dpkg --compare-versions "$VERSION" gt "${LATEST#v}"; then
    fail "la $VERSION no es mas nueva que la ultima publicada ($LATEST): sube APP_VERSION"
fi
echo "   Ultima publicada: ${LATEST:-ninguna}"
# Version de Mac: solo si aun no esta en ninguna publicacion (el Mac busca la mas nueva en todas)
MAC_SRC=$HERE/macos/lvm-instalador.sh
MAC_ZIP="" MAC_ZIP_OLD="" MAC_DMG=""
if [ $SOLO_LINUX -eq 1 ]; then
    echo "   Mac: no se sube (--solo-linux)"
elif [ -f "$MAC_SRC" ]; then
    MAC_VERSION=$(grep -m1 '^APP_VERSION=' "$MAC_SRC" | cut -d'"' -f2)
    [ -n "$MAC_VERSION" ] || fail "falta APP_VERSION en $MAC_SRC"
    # (desde la 1.57.5, las dos llevan el mismo número: lo mismo en Linux y en Mac)
    [ "$MAC_VERSION" == "$VERSION" ] || fail "la versión de Mac ($MAC_VERSION) no es la de Linux ($VERSION): súbelas a la vez"
    [ "$(grep -m1 '^UPDATE_KEY_FPR=' "$MAC_SRC" | cut -d'"' -f2)" == "$FPR" ] \
        || fail "$MAC_SRC no lleva la misma UPDATE_KEY_FPR que $SRC"
    MAC_ASSETS=$(gh api --paginate "repos/$REPO/releases?per_page=100" -q '.[].assets[].name') \
        || fail "no se ha podido consultar las publicaciones de $REPO"
    if grep -qxE "(nexum|lvm-instalador)-mac-${MAC_VERSION//./\\.}\.zip" <<< "$MAC_ASSETS"; then
        echo "   Mac $MAC_VERSION: ya publicada, no se sube otra vez"
    else
        MAC_ZIP=$DIST/nexum-mac-$MAC_VERSION.zip
        # La 1.57.11 (la orden pasa a ser nexum) va tambien con el nombre de antes: los Mac con la
        # 1.57.10 o anterior buscan lvm-instalador-mac-*.zip, y asi actualizan desde la ventana. Desde
        # ella, el gestor busca nexum-mac-*.zip
        [ "$MAC_VERSION" == 1.57.11 ] && MAC_ZIP_OLD=$DIST/lvm-instalador-mac-$MAC_VERSION.zip
        echo "   Mac $MAC_VERSION: se sube con esta publicacion${MAC_ZIP_OLD:+ (tambien como lvm-instalador-mac-$MAC_VERSION.zip)}"
        # El .dmg lo compila un Mac (empaquetar-dmg.sh) y se deja en macos/: va con el .zip si esta
        if [ -f "$HERE/macos/nexum-mac-$MAC_VERSION.dmg" ]; then
            MAC_DMG=$DIST/nexum-mac-$MAC_VERSION.dmg
            echo "   Mac $MAC_VERSION: con su .dmg"
        else
            echo "   Mac $MAC_VERSION: sin .dmg (no esta macos/nexum-mac-$MAC_VERSION.dmg)"
        fi
    fi
fi

# --- 2. Pruebas -------------------------------------------------------------------------------
echo "== Pruebas (pruebas/todas.sh)"
# (sin la entrada: alguna prueba la leeria y se comeria la respuesta de la confirmacion del final)
if ! RESULT=$(LVM_SCRIPT=$SRC LVM_EMPAQUETAR=$HERE/empaquetar-deb.sh "$HERE/pruebas/todas.sh" 2>&1 < /dev/null); then
    echo "$RESULT" | tail -40
    fail "fallan pruebas"
fi
echo "   $(echo "$RESULT" | tail -1)"

# --- 3. Paquete y firma -----------------------------------------------------------------------
echo "== Paquete y firma"
mkdir -p "$DIST"
rm -f "$DEB" "$DEB.sig"
"$HERE/empaquetar-deb.sh" "$DIST" > /dev/null
[ -f "$DEB" ] || fail "empaquetar-deb.sh no ha creado $DEB"
gpg --local-user "$FPR" --detach-sign --output "$DEB.sig" "$DEB"
# Comprobada como la comprobara el programa: con la clave que lleva el script y su huella
CHECK=$(mktemp -d)
trap 'rm -rf "$CHECK"' EXIT
sed -n "/^UPDATE_KEY_B64='/,/^'$/p" "$SRC" | sed '1d;$d' | base64 -d > "$CHECK/firma.gpg"
GNUPGHOME=$CHECK gpgv --status-fd 1 --keyring "$CHECK/firma.gpg" "$DEB.sig" "$DEB" 2> /dev/null \
    > "$CHECK/estado" || true
grep -q "^\[GNUPG:\] VALIDSIG $FPR " "$CHECK/estado" || fail "la firma no se comprueba con la clave del script"
echo "   $DEB"
echo "   SHA-256: $(sha256sum "$DEB" | cut -d' ' -f1)"
if [ -n "$MAC_ZIP" ]; then
    bash -n "$MAC_SRC" || fail "error de sintaxis en $MAC_SRC"
    rm -f "$MAC_ZIP" "$MAC_ZIP.sig"
    # Sin carpetas dentro: el Mac solo saca de el lvm-instalador.sh (actualizar-gestor; el fichero se
    # sigue llamando asi dentro del .zip y en /Library/Nexum/gestor)
    python3 -I - "$MAC_ZIP" "$HERE/macos" lvm-instalador.sh README.md empaquetar-dmg.sh instalador.swift PRUEBA-VENTANA.md << 'EOF'
import os, sys, zipfile
dst, src = sys.argv[1:3]
with zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED) as z:
    for name in sys.argv[3:]:
        path = os.path.join(src, name)
        if os.path.isfile(path):
            info = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0))
            info.external_attr = (0o100755 if name.endswith(".sh") else 0o100644) << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            with open(path, "rb") as f:
                z.writestr(info, f.read())
EOF
    gpg --local-user "$FPR" --detach-sign --output "$MAC_ZIP.sig" "$MAC_ZIP"
    GNUPGHOME=$CHECK gpgv --status-fd 1 --keyring "$CHECK/firma.gpg" "$MAC_ZIP.sig" "$MAC_ZIP" 2> /dev/null \
        > "$CHECK/estado-mac" || true
    grep -q "^\[GNUPG:\] VALIDSIG $FPR " "$CHECK/estado-mac" || fail "la firma del .zip de Mac no se comprueba"
    echo "   $MAC_ZIP"
    echo "   SHA-256: $(sha256sum "$MAC_ZIP" | cut -d' ' -f1)"
    if [ -n "$MAC_ZIP_OLD" ]; then
        # El mismo .zip con el nombre de antes, con su firma
        rm -f "$MAC_ZIP_OLD" "$MAC_ZIP_OLD.sig"
        cp "$MAC_ZIP" "$MAC_ZIP_OLD"
        gpg --local-user "$FPR" --detach-sign --output "$MAC_ZIP_OLD.sig" "$MAC_ZIP_OLD"
        GNUPGHOME=$CHECK gpgv --status-fd 1 --keyring "$CHECK/firma.gpg" "$MAC_ZIP_OLD.sig" "$MAC_ZIP_OLD" 2> /dev/null \
            > "$CHECK/estado-mac-antes" || true
        grep -q "^\[GNUPG:\] VALIDSIG $FPR " "$CHECK/estado-mac-antes" || fail "la firma del .zip de Mac (nombre de antes) no se comprueba"
        echo "   $MAC_ZIP_OLD (el mismo)"
    fi
fi
if [ -n "$MAC_DMG" ]; then
    rm -f "$MAC_DMG" "$MAC_DMG.sig"
    cp "$HERE/macos/nexum-mac-$MAC_VERSION.dmg" "$MAC_DMG"
    gpg --local-user "$FPR" --detach-sign --output "$MAC_DMG.sig" "$MAC_DMG"
    GNUPGHOME=$CHECK gpgv --status-fd 1 --keyring "$CHECK/firma.gpg" "$MAC_DMG.sig" "$MAC_DMG" 2> /dev/null \
        > "$CHECK/estado-dmg" || true
    grep -q "^\[GNUPG:\] VALIDSIG $FPR " "$CHECK/estado-dmg" || fail "la firma del .dmg de Mac no se comprueba"
    echo "   $MAC_DMG"
    echo "   SHA-256: $(sha256sum "$MAC_DMG" | cut -d' ' -f1)"
fi

# Novedades de esta version (las de la publicacion)
NOTES=$DIST/novedades-$VERSION.md
# (todas las versiones desde la última publicada, cada una con su título: si hubo versiones sin publicar
# entre medias, sus novedades también llegan a la publicación)
bash "$SRC" novedades | awk -v head="## $VERSION " -v stop="## ${LATEST#v} " \
        'index($0, head) == 1 { on = 1 } on && stop != "## " && index($0, stop) == 1 { exit } on { sub(/^## /, "### "); print }' \
    | sed '/./,$!d' > "$NOTES"
[ -s "$NOTES" ] || fail "no hay novedades de la $VERSION"
# Las de Mac, desde su última versión publicada (las saca del texto de VERSIONES de su script)
if [ -n "$MAC_ZIP" ]; then
    MAC_LAST=$(grep -oE '^(nexum|lvm-instalador)-mac-[0-9.]+\.zip$' <<< "$MAC_ASSETS" | sed -E 's/^(nexum|lvm-instalador)-mac-//; s/\.zip$//' | sort -V | tail -1)
    python3 -I - "$MAC_SRC" "$MAC_VERSION" "$MAC_LAST" >> "$NOTES" << 'EOF_MAC' || fail "no se han podido leer las novedades de Mac"
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
text = text[text.index("\nVERSIONES\n") + 11:]
want, last = sys.argv[2], sys.argv[3]
out, on = [], False
for block in re.split(r"\n(?=\d+\.\d+\.\d+ \()", text):
    m = re.match(r"(\d+\.\d+\.\d+) \(([^)]*)\)\n", block)
    if not m:
        continue
    if m.group(1) == want:
        on = True
    if not on or m.group(1) == last:
        if on:
            break
        continue
    items = re.split(r"\n- ", "\n" + block[m.end():].split("\n\n")[0])
    out.append("### Mac %s · %s\n" % (m.group(1), m.group(2)))
    for it in items:
        it = " ".join(x.strip() for x in it.strip().lstrip("- ").splitlines()).strip()
        if it:
            title, sep, rest = it.partition(": ")
            out.append("- **%s:** %s" % (title, rest) if sep and len(title) < 60 else "- " + it)
    out.append("")
if out:
    print("\n## Nexum Dev Stack para Mac %s\n" % want)
    print("\n".join(out).rstrip())
EOF_MAC
fi
cat >> "$NOTES" << EOF

---

**Actualizar:** en Nexum Dev Stack, menú ☰ → *Buscar actualizaciones* (comprueba la firma antes de instalarla).
**Instalar en la terminal:** descarga \`nexum_${VERSION}_all.deb\` y ejecuta \`sudo apt install ./nexum_${VERSION}_all.deb\`.
EOF
[ -n "$MAC_ZIP" ] && cat >> "$NOTES" << EOF
**Mac:** incluye Nexum Dev Stack para Mac $MAC_VERSION (\`nexum-mac-$MAC_VERSION.zip\`). En la ventana, menú Gestor → *Buscar actualizaciones* (comprueba la firma antes de instalarla).
EOF
[ -n "$MAC_DMG" ] && cat >> "$NOTES" << EOF
**Mac, instalación nueva:** \`nexum-mac-$MAC_VERSION.dmg\` (ábrelo y abre «Instalar Nexum Dev Stack»).
EOF

# --- 5. Publicar ------------------------------------------------------------------------------
echo
echo "Novedades de la $VERSION:"
sed 's/^/   /' "$NOTES"
echo
read -r -p "¿Publicar la $VERSION en GitHub? Se sube y la veran todos los equipos [s/N] " answer
[[ $answer =~ ^[sS]$ ]] || fail "cancelado (el paquete firmado queda en $DIST)"

{ head -6 CHANGELOG.md; bash "$SRC" novedades; } > CHANGELOG.md.nuevo
mv CHANGELOG.md.nuevo CHANGELOG.md
sed -i -E "s/^\*\*Versión actual: [0-9.]+\*\*/**Versión actual: $VERSION**/" README.md
grep -q "^\*\*Versión actual: $VERSION\*\*" README.md || fail "no se encuentra «Versión actual» en README.md"
git add CHANGELOG.md README.md
git diff --cached --quiet || git commit -q -m "Versión $VERSION"
git tag -a "$TAG" -m "Nexum Dev Stack $VERSION"
git push -q origin main "$TAG"
if ! gh release create "$TAG" -R "$REPO" --verify-tag --title "Nexum Dev Stack $VERSION" \
        --notes-file "$NOTES" "$DEB" "$DEB.sig" ${MAC_ZIP:+"$MAC_ZIP" "$MAC_ZIP.sig"} \
        ${MAC_ZIP_OLD:+"$MAC_ZIP_OLD" "$MAC_ZIP_OLD.sig"} ${MAC_DMG:+"$MAC_DMG" "$MAC_DMG.sig"}; then
    echo "La etiqueta $TAG ya esta en GitHub, pero no se ha creado la publicacion. Para reintentarlo:" >&2
    echo "  gh release create $TAG -R $REPO --verify-tag --title \"Nexum Dev Stack $VERSION\" --notes-file $NOTES $DEB $DEB.sig${MAC_ZIP:+ $MAC_ZIP $MAC_ZIP.sig}${MAC_ZIP_OLD:+ $MAC_ZIP_OLD $MAC_ZIP_OLD.sig}${MAC_DMG:+ $MAC_DMG $MAC_DMG.sig}" >&2
    exit 1
fi
echo "Publicada: https://github.com/$REPO/releases/tag/$TAG"
