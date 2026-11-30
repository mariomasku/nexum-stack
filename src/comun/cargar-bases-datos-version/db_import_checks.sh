# Mientras se carga un volcado, sus funciones y procedimientos ya existen: si fueran SQL SECURITY
# INVOKER y la web (que entra como root) o phpMyAdmin los usaran a mitad de carga, se ejecutarian como
# root y podrian cambiar otras bases o darle permisos a su usuario. Este filtro cambia al vuelo la
# palabra INVOKER suelta por DEFINER (se ejecutan con el usuario de la base, que solo puede tocarla),
# este donde este: asi da igual como se escriba (comentarios en medio, /*!...*/, trozos). No toca los
# nombres que la llevan dentro (invoker_id, php-di/invoker...) y conserva el largo y las mayusculas
# (no rompe los datos serializados de PHP); un texto con la palabra suelta cambia (documentado).
# Por SQL dinamico (PREPARE) no se pueden crear rutinas, y una vista solo puede tocar lo que su
# creador puede (su base); lo que quede lo neutraliza la limpieza
INVOKER_PY='
import re, signal, sys
# (si el cliente se para por un error, se acaba sin mas: sin BrokenPipeError)
signal.signal(signal.SIGPIPE, signal.SIG_DFL)
# La palabra INVOKER suelta (no dentro de un nombre: invoker_id, $invoker, php-di/invoker,
# Vendor\Invoker, x.invoker), en mayusculas o minusculas, pasa a DEFINER con las mismas mayusculas
RX = re.compile(rb"(?<![A-Za-z0-9_$@.\\])(?<![^*]/)INVOKER(?![A-Za-z0-9_$.\\])", re.I)
NEW = b"DEFINER"
def swap(w):
    return bytes(d if 65 <= c <= 90 else d + 32 for c, d in zip(w, NEW))
CHUNK = int(sys.argv[1]) if len(sys.argv) > 1 else 1 << 20
inp, out = sys.stdin.buffer, sys.stdout.buffer
# buf[:skip] ya se ha escrito: solo sirve para mirar los dos caracteres de antes de una palabra
buf, skip = b"", 0
while True:
    data = inp.read(CHUNK)
    eof = not data
    buf += data
    # Las palabras que empiezan en los ultimos 8 bytes esperan al trozo siguiente
    cut = len(buf) if eof else max(skip, len(buf) - 8)
    parts, pos = [], skip
    for m in RX.finditer(buf, skip):
        if m.start() >= cut:
            break
        parts.append(buf[pos:m.start()])
        parts.append(swap(m.group()))
        pos = m.end()
    cut = max(cut, pos)
    parts.append(buf[pos:cut])
    out.write(b"".join(parts))
    if eof:
        break
    keep = max(0, cut - 2)
    buf, skip = buf[keep:], cut - keep
'

# Si una carga con el usuario de la base ha fallado por permisos (vistas o rutinas con DEFINER de
# otros usuarios, SUPER, otras bases, usuarios): sus errores, en <fichero>. db_import_denied <fichero>
function db_import_denied() {
    [ -s "$1" ] && grep -qiE "Access denied|command denied|SUPER privilege|definer does not exist|ERROR (1044|1142|1143|1227|1370|1419|1449)" "$1"
}

# --como-root: lo que se mira antes y despues de la carga, una linea por cosa (lo que se lee<TAB>su
# huella): cuentas y permisos (sin sus contraseñas), roles, servidores remotos (FEDERATED/Spider),
# plugins, eventos de todas las bases, las variables de los registros y del planificador y la lista de
# bases. Con --force: en una MariaDB con las tablas del sistema antiguas, lo que no este no para lo demas.
# db_root_snapshot <cliente como root...>
function db_root_snapshot() {
    "$@" -N --batch --raw --force -e "SELECT CONCAT('cuenta ', User, '@', Host, CHAR(9), MD5(Priv)) FROM mysql.global_priv;
        SELECT CONCAT('cuenta ', User, '@', Host, CHAR(9), MD5(CONCAT_WS(',', Password, Super_priv, Grant_priv, File_priv))) FROM mysql.user;
        SELECT CONCAT('permiso de ', User, '@', Host, ' en la base ', Db, CHAR(9), MD5(CONCAT_WS(',', Select_priv, Insert_priv, Update_priv, Delete_priv, Create_priv, Drop_priv, Grant_priv, Alter_priv))) FROM mysql.db;
        SELECT CONCAT('rol ', Role, ' de ', User, '@', Host, CHAR(9), Admin_option) FROM mysql.roles_mapping;
        SELECT CONCAT('servidor remoto ', Server_name, ' (', Host, ')', CHAR(9), MD5(CONCAT_WS(',', Host, Db, Username, Port, Wrapper))) FROM mysql.servers;
        SELECT CONCAT('plugin ', PLUGIN_NAME, ' (', PLUGIN_STATUS, ')', CHAR(9), IFNULL(PLUGIN_LIBRARY, '')) FROM information_schema.PLUGINS;
        SELECT CONCAT('evento ', EVENT_SCHEMA, '.', EVENT_NAME, ' (', STATUS, ', de ', DEFINER, ')', CHAR(9), MD5(EVENT_DEFINITION)) FROM information_schema.EVENTS;
        SELECT CONCAT('variable ', LOWER(VARIABLE_NAME), ' = ', VARIABLE_VALUE, CHAR(9), '') FROM information_schema.GLOBAL_VARIABLES
            WHERE LOWER(VARIABLE_NAME) LIKE 'general\\_log%' OR LOWER(VARIABLE_NAME) LIKE 'slow\\_query\\_log%'
            OR LOWER(VARIABLE_NAME) LIKE 'server\\_audit%' OR LOWER(VARIABLE_NAME) = 'event_scheduler';
        SELECT CONCAT('base ', SCHEMA_NAME, CHAR(9), '') FROM information_schema.SCHEMATA" < /dev/null 2> /dev/null | LC_ALL=C sort -u
}

# --como-root: compara la foto de antes con la de ahora y avisa de lo que ha aparecido, cambiado o
# desaparecido (y si root ya no entra). db_root_changes <foto de antes> <cliente como root...>
function db_root_changes() {
    local before=$1 after new gone
    shift
    if [ "$("$@" -N -e "SELECT 1" < /dev/null 2> /dev/null)" != 1 ]; then
        echo "ATENCION: despues de cargar el volcado como root, root ya no puede entrar en MariaDB."
        echo "Revisa sus cuentas (el volcado puede haber cambiado la contraseña o los permisos de root)."
        return 1
    fi
    after=$(db_root_snapshot "$@")
    # (solo lo que se lee: las huellas no se ensenan; caracteres raros de los nombres, como ?)
    new=$(LC_ALL=C comm -13 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | cut -f1 | grep . \
        | LC_ALL=C tr -c '[:alnum:]_ .,:=@()/%\n-' '?' | LC_ALL=C sort -u)
    gone=$(LC_ALL=C comm -23 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | cut -f1 | grep . \
        | LC_ALL=C tr -c '[:alnum:]_ .,:=@()/%\n-' '?' | LC_ALL=C sort -u)
    # (lo que ha cambiado sale en las dos listas: se dice como cambiado)
    gone=$(LC_ALL=C comm -23 <(printf '%s\n' "$gone") <(printf '%s\n' "$new"))
    [ -z "$new" ] && [ -z "$gone" ] && { echo "Repaso de MariaDB despues de cargar como root: nada nuevo (cuentas, permisos, plugins, eventos, registros y bases como antes)."; return 0; }
    echo "ATENCION: el volcado, cargado como root, ha cambiado cosas de MariaDB fuera de su base:"
    [ -n "$new" ] && printf '%s\n' "$new" | head -40 | sed 's/^/  nuevo o cambiado: /'
    [ -n "$gone" ] && printf '%s\n' "$gone" | head -40 | sed 's/^/  ya no esta: /'
    echo "Revisalo en phpMyAdmin (Cuentas de usuario, Eventos, Variables) si no lo esperabas."
    return 0
}

# --como-root: el planificador de eventos se apaga mientras dura la carga (un evento del volcado no se
# ejecuta como root a mitad) y despues se deja como estaba. db_scheduler_off <cliente como root...>
# escribe como estaba (ON, OFF o DISABLED)
function db_scheduler_off() {
    local was
    was=$("$@" -N -e "SELECT @@GLOBAL.event_scheduler" < /dev/null 2> /dev/null)
    [ "$was" == ON ] && "$@" -e "SET GLOBAL event_scheduler = OFF" < /dev/null 2> /dev/null
    echo "$was"
}

# db_scheduler_restore <como estaba> <cliente como root...>
function db_scheduler_restore() {
    local was=$1 now
    shift
    now=$("$@" -N -e "SELECT @@GLOBAL.event_scheduler" < /dev/null 2> /dev/null)
    if [ "$now" == ON ] && [ "$was" != ON ]; then
        echo "ATENCION: el volcado ha encendido el planificador de eventos de MariaDB: se vuelve a apagar."
    fi
    if [ "$was" == ON ] && [ "$now" != ON ]; then
        "$@" -e "SET GLOBAL event_scheduler = ON" < /dev/null 2> /dev/null
    elif [ "$was" != ON ] && [ "$now" == ON ]; then
        "$@" -e "SET GLOBAL event_scheduler = OFF" < /dev/null 2> /dev/null
    fi
    return 0
}
