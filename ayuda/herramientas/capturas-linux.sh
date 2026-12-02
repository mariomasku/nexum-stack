#!/bin/bash
# Capturas de la ventana de Linux para el manual, con datos inventados (demo-linux.py): la abre en
# simulación (no cambia nada), con una carpeta personal temporal (ni tus ajustes de la ventana ni tus
# proyectos), pasa por cada página y cada apartado de Configuración y guarda una captura de cada uno.
#
# Uso: ayuda/herramientas/capturas-linux.sh [carpeta de salida, por defecto ayuda/img/linux]
#      (con el script construido de la raíz: ./construir.sh antes si has cambiado src/)
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
OUT=$(mkdir -p "${1:-$ROOT/ayuda/img/linux}" && cd "${1:-$ROOT/ayuda/img/linux}" && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/nexum-capturas.XXXXXX")
trap 'rm -rf "${W:?}"' EXIT

python3 -I "$HERE/demo-linux.py" "$W/demo" > /dev/null
mkdir -p "$W/home" "$W/capturas"
# (con Nginx encendido, para que salga su pestaña: apagado de serie)
mkdir -p "$W/home/.nexum/nginx" && : > "$W/home/.nexum/nginx/usar"
# (y una web permitida en la barrera entre webs, inventada)
printf '%s\n' erp.ejemplo-empresa.com > "$W/home/.nexum/barrera-webs-permitidas"
# (y la carpeta de los espacios de trabajo de VS Code, inventada)
printf '%s\n' "/home/ana/Espacios de VS Code" > "$W/home/.nexum/vscode-espacios"

# Correo de pruebas: un Mailpit solo para la demostración (otros puertos y su base en la carpeta temporal: el
# tuyo, en el 8025, no se toca), con unos correos inventados. Sin Mailpit instalado, la bandeja sale vacía
MAILPIT=/opt/config/mailpit/mailpit CORREO_ID=""
if [ -x "$MAILPIT" ]; then
    "$MAILPIT" --listen 127.0.0.1:18025 --smtp 127.0.0.1:11025 --database "$W/correo.db" --disable-version-check \
        > "$W/mailpit.log" 2>&1 &
    MAILPIT_PID=$!
    trap 'kill "$MAILPIT_PID" 2> /dev/null; rm -rf "${W:?}"' EXIT
    CORREO_ID=$(python3 -I "$HERE/correos-demo.py" 2> "$W/correos.log") || CORREO_ID=""
fi
echo "Abriendo la ventana en demostración (tarda un minuto: no la toques ni pases el ratón por encima)..."
env HOME="$W/home" LVM_DEMO="$W/demo" LVM_HTDOCS="$W/demo/htdocs" LVM_CAPTURA="$W/capturas" LVM_DEMO_CORREO_ID="$CORREO_ID" \
    timeout 480 dbus-run-session -- "$ROOT/lvm-instalador.sh" --simular ventana > "$W/ventana.log" 2>&1 || true
n=$(find "$W/capturas" -name '*.png' | wc -l)
if [ "$n" -eq 0 ]; then
    echo "No ha salido ninguna captura. Lo que dijo la ventana:"
    tail -20 "$W/ventana.log"
    exit 1
fi
# La ventana ya sale sin la sombra de alrededor (la captura se recorta a la barra y el contenido): aquí, solo las
# esquinas redondeadas, transparentes. Sin Pillow (python3-pil), tal cual
python3 -I - "$W/capturas" "$OUT" << 'PY'
import glob, os, shutil, sys
src, out = sys.argv[1:3]
try:
    from PIL import Image, ImageDraw
except ImportError:
    for f in glob.glob(os.path.join(src, "*.png")):
        shutil.copy(f, out)
    sys.exit(0)

for f in sorted(glob.glob(os.path.join(src, "*.png"))):
    im = Image.open(f).convert("RGBA")
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, im.size[0] - 1, im.size[1] - 1), radius=12, fill=255)
    im.putalpha(mask)
    im.save(os.path.join(out, os.path.basename(f)), optimize=True)
PY
echo "$n capturas en $OUT"
