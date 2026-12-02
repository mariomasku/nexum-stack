# ¿Responde un MariaDB en ese socket? db_socket_alive <socket>
function db_socket_alive() {
    python3 -I -c 'import socket, sys
s = socket.socket(socket.AF_UNIX)
s.settimeout(2)
try:
    s.connect(sys.argv[1])
except OSError:
    sys.exit(1)' "$1" 2> /dev/null
}
