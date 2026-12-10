#!/bin/bash
# Seguridad (Linux y Mac 1.60.1): los volcados se cargan con el usuario de la base y como root solo con
# --como-root (tambien en copiar-bd y actualizar-proyecto), las variables de prueba no valen en el
# instalado de root, curl sin ficheros de configuracion (-q), el socket del MariaDB temporal solo para
# el dueño de los datos y para ti (Linux), el .tar de Actualizar proyecto sin pasar del espacio libre y,
# en el Mac, actualizar-gestor sin seguir enlaces y sin eval. Lo que necesita un MariaDB de verdad lo
# prueban cargas.sh y volcados.sh; el tunel, tunel.sh; el intermediario de imagenes,
# imagenes-intermediario.sh; actualizar-gestor, mac-actualizar.sh.
# Uso: seguridad-1601.sh <script>
SRC=$1 HERE=$(cd "$(dirname "$0")" && pwd)
. "$HERE/comun.sh"
MAC=0; grep -qE '^    BASE_DIR=(/Applications|/Library/Nexum)$' "$SRC" && MAC=1
W=$(mktemp -d "$TMPBASE/w-seg1601.XXXX") || exit 1
trap 'rm -rf "${W:?}"' EXIT
body() { awk -v n="$1" '$0 ~ "^function "n"\\(\\) \\{" {p=1} p {print} p && /^}/ {exit}' "$SRC"; }

# --- Volcados: con el usuario de la base; como root, solo con --como-root
imp=$(body import_database)
check "importar-bd: --como-root es una opcion y sale en su uso" 'grep -qF -- "--como-root) as_root=1 ;;" <<< "$imp" && grep -qF "[--como-root]\"" <<< "$imp"'
check "importar-bd: por defecto, con el usuario de la base (lvm_bd_<base>) y el filtro de INVOKER" 'grep -qF "imp_user=\"lvm_bd_\$db\"" <<< "$imp" && grep -qF "definer=(python3 -I -c \"\$INVOKER_PY\")" <<< "$imp"'
check "importar-bd: --como-root apaga el planificador y mira antes y despues lo de fuera de la base" 'grep -qF "sched=\$(db_scheduler_off" <<< "$imp" && grep -qF "before=\$(db_root_snapshot" <<< "$imp" && grep -qF "db_root_changes \"\$before\"" <<< "$imp" && grep -qF "db_scheduler_restore \"\$sched\"" <<< "$imp"'
check "importar-bd: el comentario dice que el sed no es una barrera" 'grep -q "El sed de abajo no es una barrera" <<< "$imp"'
check "importar-bd: siguen la linea del modo sandbox (las dos), SET GLOBAL a DO 0, --binary-mode, --local-infile=0 y el paquete" 'grep -qF "/^\\/\\*M?!999999\\\\-/d" <<< "$imp" && grep -qF "DO 0 /" <<< "$imp" && [ "$(grep -c -- "--binary-mode --local-infile=0" <<< "$imp")" -ge 2 ] && grep -qF -- "--max-allowed-packet=1G" <<< "$imp"'
check "copiar-bd: --como-root llega a importar-bd" 'body copy_database | grep -qF -- "--como-root) as_root=(--como-root); shift ;;" && body copy_database | grep -qF "load+=(\"\${as_root[@]}\")"'
check "actualizar-proyecto: --como-root llega a importar-bd" 'body project_update | grep -qF -- "--como-root) as_root=(--como-root) ;;" && body project_update | grep -qF "\"\${backup[@]}\" \"\${as_root[@]}\""'
extract "$SRC" db_import_denied || exit 1
printf "ERROR 1227 (42000) at line 3: Access denied; you need (at least one of) the SUPER privilege(s) for this operation\n" > "$W/e1"
printf "ERROR 1064 (42000) at line 2: You have an error in your SQL syntax near 'SQL SECURITY DEFINER'\n" > "$W/e2"
check "un error de permisos se reconoce (para decir --como-root); uno de sintaxis, no" 'db_import_denied "$W/e1" && ! db_import_denied "$W/e2" && ! db_import_denied "$W/no-esta"'

# --- LVM_PRUEBA no vale en el instalado de root
if [ $MAC -eq 1 ]; then
    a=$(grep -n '^\[ "$BOOT_ME" == "$TRUSTED_SCRIPT" \] && unset LVM_PRUEBA$' "$SRC" | head -1 | cut -d: -f1)
    b=$(grep -n '^if \[ -n "$LVM_PRUEBA" \]; then$' "$SRC" | head -1 | cut -d: -f1)
    check "Mac: en el gestor de root, LVM_PRUEBA se quita antes de mirarla" '[ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ] && grep -q "^TEST_DIR=\${LVM_PRUEBA:-}$" "$SRC" && grep -qF "[ \"\$SELF\" == \"\$TRUSTED_SCRIPT\" ] && TEST_DIR=\"\"" "$SRC"'
else
    a=$(grep -n '^\[ "$SELF" == /opt/nexum/nexum.sh \] && unset LVM_PRUEBA$' "$SRC" | head -1 | cut -d: -f1)
    b=$(grep -n 'LVM_PRUEBA:-}" \] && settings_migrate' "$SRC" | head -1 | cut -d: -f1)
    check "Linux: en /opt/nexum/nexum.sh, LVM_PRUEBA se quita antes de mirarla" '[ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ] && grep -qF "[ \"\$SELF\" == /opt/nexum/nexum.sh ] && TEST_DIR=\"\"" "$SRC"'
fi
# (como lo hace el script: con la ruta del instalado, LVM_PRUEBA no queda; con la del repositorio, si)
guard=$(grep -m1 -E '^\[ "\$(SELF|BOOT_ME)" == (/opt/nexum/nexum.sh|"\$TRUSTED_SCRIPT") \] && unset LVM_PRUEBA$' "$SRC")
out=$(LVM_PRUEBA=/tmp/x SELF=/opt/nexum/nexum.sh BOOT_ME=/Library/Nexum/gestor/lvm-instalador.sh \
    TRUSTED_SCRIPT=/Library/Nexum/gestor/lvm-instalador.sh bash -c "$guard; echo \"[\${LVM_PRUEBA:-}]\"")
out2=$(LVM_PRUEBA=/tmp/x SELF=$HERE/../lvm-instalador.sh BOOT_ME=$HERE/../macos/lvm-instalador.sh \
    TRUSTED_SCRIPT=/Library/Nexum/gestor/lvm-instalador.sh bash -c "$guard; echo \"[\${LVM_PRUEBA:-}]\"")
check "LVM_PRUEBA: el instalado la ignora; la copia del repositorio (las pruebas) la sigue usando" '[ -n "$guard" ] && [ "$out" == "[]" ] && [ "$out2" == "[/tmp/x]" ]'

# --- curl sin ~/.curlrc (-q) en lo que descarga cloudflared y en el intermediario de imagenes
cf=$(body tunnel_install)
check "cloudflared: curl -q" '[ -n "$cf" ] && ! grep -E "(^|[^-])curl " <<< "$cf" | grep -v "curl -q" | grep -q . '
check "intermediario de imagenes: todos sus curl con -q, sin --location y con --max-redirs 0" '! grep -qE "\"curl\", \"-s\"" "$SRC" && grep -qF "\"curl\", \"-q\", \"-s\", \"--proto\", \"=https\", \"--fail\", \"--max-redirs\", \"0\"," "$SRC" && ! grep -qF "\"--location\", \"--max-redirs\", \"3\"" "$SRC"'

# --- Mac: actualizar-gestor sin seguir enlaces y sin eval
if [ $MAC -eq 1 ]; then
    check "Mac: actualizar-gestor copia el .zip y la firma con UPDATE_COPY_PY (O_NOFOLLOW, tuyo, 600)" 'body install_update | grep -qF "UPDATE_COPY_PY\" \"\$zip\" \"\$work/nuevo.zip\"" && body install_update | grep -qF "UPDATE_COPY_PY\" \"\$zip.sig\" \"\$work/nuevo.zip.sig\"" && ! body install_update | grep -qF "install -m 644 \"\$zip\"" && grep -qF "os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK" "$SRC" && grep -qF "st.st_uid != uid" "$SRC"'
    check "Mac: sin eval para la carpeta de tu usuario" '! grep -qF "eval echo \"~" "$SRC"'
fi

# --- Linux: la carpeta del socket del MariaDB temporal, 700 (y una ACL para ti si es de otro)
if [ $MAC -eq 0 ]; then
    extract "$SRC" db_temp_start db_socket_alive || exit 1
    mkdir -p "$W/v/var/mysql" "$W/v/sbin" "$W/v/etc"
    # (un servidor de mentira: abre el socket que se le pide y espera)
    cat > "$W/v/sbin/mysqld" <<'EOF'
#!/bin/bash
for a in "$@"; do case $a in --socket=*) s=${a#--socket=} ;; esac; done
exec python3 -I -c 'import socket, sys, time
s = socket.socket(socket.AF_UNIX); s.bind(sys.argv[1]); s.listen(1); time.sleep(5)' "$s"
EOF
    chmod +x "$W/v/sbin/mysqld"
    fakesudo() {
        case $1 in
            chown) echo "$*" >> "$W/sudo.log"; return 0 ;;
            setfacl) echo "$*" >> "$W/sudo.log"; [ "${ACL_RC:-0}" -eq 0 ] ;;
            stat) echo "${DUENO:-$(id -un)}" ;;
            *) "$@" ;;
        esac
    }
    try_temp() {
        : > "$W/sudo.log"
        DB_TMP="" DRY=0 TEST_DIR="${1:-}" SUDO=fakesudo
        db_temp_start "$W/v" > "$W/out" 2>&1; rc=$?
        mode=$(command stat -c %a "$DB_TMP" 2> /dev/null)
        kill "$DB_TMP_PID" 2> /dev/null; wait "$DB_TMP_PID" 2> /dev/null
        rm -rf "$DB_TMP"
        TEST_DIR="" SUDO=""
    }
    try_temp "$W"
    check "MariaDB temporal tuyo: carpeta 700, sin ACL" '[ $rc -eq 0 ] && [ "$mode" == 700 ] && ! grep -q setfacl "$W/sudo.log"' || cat "$W/out"
    DUENO=mysql try_temp
    check "MariaDB temporal de mysql: carpeta 700 suya y una ACL solo para ti (no tu grupo)" '[ $rc -eq 0 ] && [ "$mode" == 700 ] && grep -qx "chown mysql /tmp/lvm-mysql-.*" "$W/sudo.log" && grep -qx "setfacl -m u:$(id -un):rx /tmp/lvm-mysql-.*" "$W/sudo.log"' || cat "$W/out" "$W/sudo.log"
    DUENO=mysql ACL_RC=1 try_temp
    check "MariaDB temporal sin ACL: como antes, 750 con tu grupo" '[ $rc -eq 0 ] && [ "$mode" == 750 ] && grep -qx "chown mysql:$(id -gn) /tmp/lvm-mysql-.*" "$W/sudo.log"' || cat "$W/out" "$W/sudo.log"
fi

# --- Actualizar proyecto: un .tar.gz que dice traer mas de lo que cabe no se abre
eval "$(sed -n "/^GROUP_FILES_PY='/,/^'\$/p; /^PROJECT_CODE_PY='/,/^'\$/p" "$SRC")"
python3 -I - "$W/grande.tar.gz" <<'EOF'
import gzip, sys, tarfile
i = tarfile.TarInfo("web/enorme.bin")
i.size = 1 << 50
with gzip.open(sys.argv[1], "wb") as f:
    f.write(i.tobuf(format=tarfile.GNU_FORMAT))
EOF
mkdir -p "$W/proyecto" "$W/tmp"
out=$(python3 -I -c "$GROUP_FILES_PY$PROJECT_CODE_PY" "$W/proyecto" "$W/grande.tar.gz" fusionar "" "$W/tmp" 0 2>&1); rc=$?
check "actualizar-proyecto: un .tar.gz mas grande que el espacio libre no se abre" '[ $rc -ne 0 ] && grep -q "No cabe" <<< "$out" && [ -z "$(ls -A "$W/proyecto")" ]' || echo "$out" | tail -3

if grep -q "^def copy_check(warn=" "$SRC"; then
    check "ventana: «Cargar como root» en subir una BBDD y en Actualizar proyecto con volcado; copiar una BBDD tuya, como root (1.60.1)" 'grep -qF "extra = copy_check(as_root=True)" "$SRC" && grep -qF "([\"--como-root\"] if as_root else [])" "$SRC" && grep -qF "extra = copy_check(as_root=bool(sql))" "$SRC" && grep -qF "chosen[\"folder\"], \"--como-root\"]" "$SRC" && grep -qF "([\"--desde-fichero\", sql] if sql else [\"--como-root\"])" "$SRC"'
fi
exit $fail
