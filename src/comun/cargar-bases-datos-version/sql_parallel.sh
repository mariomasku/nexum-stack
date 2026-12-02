# Cargar un volcado con varias conexiones a la vez: python3 -I -c "$SQL_PARALLEL_PY" <conexiones> <orden de mysql...>,
# con el volcado (ya filtrado) por la entrada. MariaDB carga cada conexion con un solo nucleo: con varias, varias
# tablas a la vez (asvarta, 579 MB: de 2 min 43 s a 1 min 31 s con 4). Solo un volcado de mysqldump o de
# mariadb-dump (su primera linea lo dice), que va tabla a tabla y con las comprobaciones de claves apagadas: cada
# tabla, entera, a la conexion menos cargada, con la cabecera del volcado (sus SET) en todas; las vistas, las
# rutinas y los eventos del final, cuando estan todas las tablas, en otra. Cualquier otro (phpMyAdmin...), por una
# sola conexion, como siempre. El volcado no se guarda entero en memoria: va a cada conexion por trozos, y si una
# se retrasa, se espera. Si una falla, se para y se sale con su error (lo que diga mysql va a la salida de errores)
SQL_PARALLEL_PY='
import queue, re, subprocess, sys, threading

n, cmd = int(sys.argv[1]), sys.argv[2:]
inp = sys.stdin.buffer
TABLE = re.compile(rb"^-- (Table structure for table|Temporary (view|table) structure for view) `")
TAIL = re.compile(rb"^-- (Final view structure for view|Dumping routines|Dumping events)")
# (la linea del modo sandbox ya la ha quitado el filtro de antes: la primera es la de mysqldump o mariadb-dump)
DUMP = re.compile(rb"^-- (MySQL|MariaDB) dump")
BLOCK = 1 << 20


def single(first):
    """Por una sola conexion, como siempre (lo leido ya, y despues el resto)."""
    p = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    try:
        p.stdin.write(first)
        while True:
            data = inp.read(BLOCK)
            if not data:
                break
            p.stdin.write(data)
        p.stdin.close()
    except BrokenPipeError:
        pass
    return p.wait()


# (si no es de mysqldump o mariadb-dump, o se ha pedido una sola conexion, como siempre)
first = inp.readline()
if n < 2 or not DUMP.match(first):
    sys.exit(single(first))

head, failed = [first], []
line = b""
for line in inp:
    if TABLE.match(line) or TAIL.match(line):
        break
    head.append(line)
else:
    line = b""
header = b"".join(l for l in head if not l.startswith(b"--"))


class Worker:
    def __init__(self):
        self.proc = subprocess.Popen(cmd, stdin=subprocess.PIPE)
        self.queue = queue.Queue(maxsize=64)
        self.pending = 0
        self.lock = threading.Lock()
        self.thread = threading.Thread(target=self.run, daemon=True)
        self.thread.start()
        self.put(header)

    def put(self, data):
        with self.lock:
            self.pending += len(data)
        self.queue.put(data)

    def run(self):
        try:
            while True:
                data = self.queue.get()
                if data is None:
                    break
                with self.lock:
                    self.pending -= len(data)
                if not failed:
                    self.proc.stdin.write(data)
            self.proc.stdin.close()
        except BrokenPipeError:
            failed.append(True)
        # (lo que quede en la cola, fuera: si ha fallado, no se espera a que la lea nadie)
        while not self.queue.empty():
            self.queue.get_nowait()

    def finish(self):
        self.queue.put(None)
        self.thread.join()
        return self.proc.wait()


workers = [Worker() for _ in range(n)]
cur, buf, tail = None, [], []


def flush():
    global buf
    if cur is not None and buf:
        cur.put(b"".join(buf))
    buf = []


size = 0
while line:
    if TAIL.match(line):
        flush()
        tail.append(line)
        tail.extend(inp)
        break
    if TABLE.match(line):
        flush()
        # (cada tabla, entera, a la conexion que menos tiene pendiente)
        cur = min(workers, key=lambda w: w.pending)
        size = 0
    buf.append(line)
    size += len(line)
    if size >= BLOCK:
        flush()
        size = 0
    if failed:
        break
    line = inp.readline()
flush()
rc = 0
for w in workers:
    rc = max(rc, w.finish())
if failed and not rc:
    rc = 1
if not rc and tail:
    p = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    p.communicate(header + b"".join(tail))
    rc = p.returncode
sys.exit(rc)
'
