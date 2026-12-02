#!/usr/bin/env python3
"""Private JSON-lines/PTY transport. Never interprets frontend shell text.

stdin accepts only password/cancel messages. EOF cancels the owned task. stdout
contains JSON events; terminal output is bounded and credentials are redacted.
"""
import codecs
import fcntl
import json
import os
import re
import selectors
import signal
import struct
import subprocess
import sys
import tempfile
import termios
import time

MARK = "[NEXUM_TAURI_SUDO]"
TOKEN = re.compile(r"\b(?:gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,})")
SECRET = re.compile(r"(?i)((?:password|passwd|token|secret|authorization)\s*[:=]\s*)\S+")
URL_SECRET = re.compile(r"(://[^/\s:@]+:)[^@\s/]+@")
SECRET_VALUES = []


def redact(text):
    for value in SECRET_VALUES:
        text = text.replace(value, "[oculto]")
    text = TOKEN.sub("[oculto]", text)
    text = SECRET.sub(r"\1[oculto]", text)
    return URL_SECRET.sub(r"\1[oculto]@", text)


def emit(state, message="", progress=None, exit_code=None):
    print(json.dumps({"state": state, "message": redact(message)[:16384],
                      "progress": progress, "exitCode": exit_code}), flush=True)


def process_table():
    """pid -> (parent, effective uid, controlling terminal, command)."""
    result = {}
    if sys.platform == "darwin":
        data = subprocess.run(["/bin/ps", "-axo", "pid=,ppid=,uid=,tty=,comm="],
                              capture_output=True, text=True, timeout=3, check=True).stdout
        for line in data.splitlines():
            fields = line.split(None, 4)
            if len(fields) == 5:
                result[int(fields[0])] = (int(fields[1]), fields[2], fields[3], fields[4])
    else:
        for name in os.listdir("/proc"):
            if not name.isdigit():
                continue
            try:
                with open("/proc/%s/stat" % name, encoding="ascii", errors="replace") as stream:
                    stat = stream.read()
                with open("/proc/%s/status" % name, encoding="ascii") as stream:
                    status = stream.read()
                rest = stat[stat.rfind(")") + 2:].split()
                uid = next(line.split()[2] for line in status.splitlines() if line.startswith("Uid:"))
                tty = int(rest[4])
                device = os.makedev((tty >> 8) & 0xfff, (tty & 0xff) | ((tty >> 12) & 0xfff00))
                result[int(name)] = (int(rest[1]), uid, device, stat[stat.find("(") + 1:stat.rfind(")")])
            except (OSError, ValueError, IndexError, StopIteration):
                continue
    return result


def sudo_asking(root, tty, master):
    try:
        table = process_table()
        children = {}
        for pid, row in table.items():
            children.setdefault(row[0], []).append(pid)
        task_tty = table.get(root, (None, None, None, None))[2] if sys.platform == "darwin" else tty
        if task_tty in (None, "??", "?"):
            return False
        stack, seen = [root], set()
        while stack:
            pid = stack.pop()
            if pid in seen:
                continue
            seen.add(pid)
            stack.extend(children.get(pid, []))
            row = table.get(pid)
            if not row:
                continue
            _, uid, process_tty, command = row
            trusted_sudo = command in ("sudo", "/usr/bin/sudo")
            if uid == "0" and trusted_sudo and process_tty == task_tty and not children.get(pid):
                # Linux exposes ECHO; macOS follows the existing engine's
                # effective-uid/ancestry/tty check (the PTY is exclusive).
                if sys.platform == "darwin":
                    wait = subprocess.run(["/bin/ps", "-o", "wchan=", "-p", str(pid)],
                                          capture_output=True, text=True, timeout=3, check=True).stdout.strip()
                    return not wait or wait == "-" or wait.startswith("ttyin")
                if not termios.tcgetattr(master)[3] & termios.ECHO:
                    return True
    except (OSError, ValueError, subprocess.SubprocessError):
        return False
    return False


def main():
    if len(sys.argv) < 3:
        raise ValueError("Motor y operación requeridos.")
    master, slave = os.openpty()
    fcntl.ioctl(slave, termios.TIOCEXCL)
    fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack("HHHH", 50, 160, 0, 0))
    tty = os.fstat(slave).st_rdev
    environment = dict(os.environ, LVM_TAREA="1", SUDO_PROMPT=MARK)
    progress_fd, progress_path = tempfile.mkstemp(prefix="nexum-progress-")
    os.close(progress_fd)
    environment["LVM_PROGRESO"] = progress_path

    def controlling_terminal():
        fcntl.ioctl(1, termios.TIOCSCTTY, 0)

    process = None
    selector = selectors.DefaultSelector()
    cancelled = False
    deadline = None
    pending = ""
    input_buffer = b""
    prompt = False
    last_progress = None
    decoder = codecs.getincrementaldecoder("utf-8")("replace")
    log_pending = ""
    suppress_line = False

    def output(text, flush=False):
        # Redact complete lines, so tokens split between PTY reads cannot leak.
        nonlocal log_pending, suppress_line
        log_pending += text
        while "\n" in log_pending:
            line, log_pending = log_pending.split("\n", 1)
            if not suppress_line:
                emit("output", line + "\n")
            suppress_line = False
        if len(log_pending) > 65536:
            emit("output", "[línea excesiva omitida]\n")
            log_pending = ""
            suppress_line = True
        if flush and log_pending:
            if not suppress_line:
                emit("output", log_pending)
            log_pending = ""
            suppress_line = False

    def cancel(*_args):
        nonlocal cancelled, deadline
        if cancelled:
            return
        cancelled, deadline = True, time.monotonic() + 90
        emit("cancelling", "Cancelando; esperando cierre seguro de la tarea.")
        if process and process.poll() is None:
            try:
                os.killpg(process.pid, signal.SIGINT)
            except ProcessLookupError:
                pass

    for signum in (signal.SIGTERM, signal.SIGHUP, signal.SIGINT):
        signal.signal(signum, cancel)
    try:
        process = subprocess.Popen(["/bin/bash", *sys.argv[1:]], stdin=subprocess.DEVNULL,
                                   stdout=slave, stderr=slave, env=environment,
                                   start_new_session=True, preexec_fn=controlling_terminal)
        os.close(slave)
        slave = None
        os.set_blocking(master, False)
        os.set_blocking(0, False)
        selector.register(master, selectors.EVENT_READ, "output")
        selector.register(0, selectors.EVENT_READ, "input")
        emit("running")
        while process.poll() is None or any(key.data == "output" for key in selector.get_map().values()):
            for key, _ in selector.select(0.15):
                if key.data == "output":
                    try:
                        data = os.read(master, 16384)
                    except BlockingIOError:
                        continue
                    except OSError:
                        data = b""
                    if not data:
                        selector.unregister(master)
                        continue
                    pending += decoder.decode(data)
                    while MARK in pending:
                        before, pending = pending.split(MARK, 1)
                        if before:
                            output(before, flush=True)
                        if sudo_asking(process.pid, tty, master):
                            prompt = True
                            emit("password", "Contraseña de administrador requerida.")
                        else:
                            emit("output", "Solicitud de contraseña no autenticada; tarea cancelada.")
                            cancel()
                    # Preserve a partial marker, including one split across PTY reads.
                    keep = max((i for i in range(1, len(MARK)) if pending.endswith(MARK[:i])), default=0)
                    if len(pending) > keep:
                        chunk, pending = (pending[:-keep], pending[-keep:]) if keep else (pending, "")
                        output(chunk)
                else:
                    data = os.read(0, 8192)
                    if not data:
                        selector.unregister(0)
                        cancel()
                        continue
                    input_buffer += data
                    if len(input_buffer) > 32768:
                        cancel()
                        input_buffer = b""
                    while b"\n" in input_buffer:
                        line, input_buffer = input_buffer.split(b"\n", 1)
                        try:
                            message = json.loads(line)
                        except (ValueError, UnicodeError):
                            cancel()
                            continue
                        if message.get("type") == "cancel":
                            cancel()
                        elif message.get("type") == "password" and prompt and not cancelled:
                            password = message.pop("value", "")
                            if not isinstance(password, str) or any(c in password for c in "\r\n\x00"):
                                cancel()
                            elif sudo_asking(process.pid, tty, master):
                                if password:
                                    SECRET_VALUES.append(password)
                                os.write(master, (password + "\n").encode())
                                prompt = False
                            else:
                                cancel()
                            password = ""
                        line = b""
            try:
                with open(progress_path, encoding="utf-8") as stream:
                    progress = stream.read(4096).strip()
                if progress and progress != last_progress:
                    last_progress = progress
                    # Preserve engine-specific progress text; never invent a percentage.
                    emit("progress", progress)
            except OSError:
                pass
            if deadline and time.monotonic() > deadline and process.poll() is None:
                os.killpg(process.pid, signal.SIGKILL)
                deadline = None
        output(pending + decoder.decode(b"", final=True), flush=True)
        code = process.wait()
        emit("cancelled" if cancelled else "succeeded" if code == 0 else "failed", exit_code=code)
        return 0
    finally:
        # EOF from the parent, errors and signals all dispose the owned process group.
        if process:
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            process.wait()
        selector.close()
        os.close(master)
        if slave is not None:
            os.close(slave)
        os.unlink(progress_path)
        SECRET_VALUES.clear()


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        emit("failed", str(error), exit_code=1)
        sys.exit(1)
