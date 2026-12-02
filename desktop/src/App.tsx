import { useCallback, useEffect, useRef, useState, type FormEvent } from "react";
import { listen } from "@tauri-apps/api/event";
import { api, errorText, terminalTask, type Diagnostic, type EngineRecord, type Operation,
  type Query, type QueryResult, type Service, type TaskEvent } from "./api";

const pages: { id: Query | "settings"; label: string; glyph: string }[] = [
  { id: "projects", label: "Proyectos", glyph: "▣" },
  { id: "github", label: "Repositorios", glyph: "⑂" },
  { id: "versions", label: "Versiones de PHP", glyph: "◇" },
  { id: "databases", label: "Bases de datos", glyph: "▤" },
  { id: "services", label: "Servicios", glyph: "◉" },
  { id: "docker", label: "Docker", glyph: "▦" },
  { id: "node", label: "Node.js", glyph: "⬡" },
  { id: "nginx", label: "Nginx", glyph: "N" },
  { id: "hosts", label: "Dominios y hosts", glyph: "◎" },
  { id: "mail", label: "Correo de pruebas", glyph: "✉" },
  { id: "tunnel", label: "Túneles", glyph: "↗" },
  { id: "cleanup", label: "Limpieza", glyph: "⌁" },
  { id: "components", label: "Componentes", glyph: "⚙" },
  { id: "settings", label: "Configuración", glyph: "☷" },
];

const labels: Partial<Record<Query, Record<string, string[]>>> = {
  projects: { P: ["Proyecto", "Base de datos", "PHP", "Tipo"], E: ["Enlace", "Proyecto cargado"], W: ["Dirección"] },
  versions: { V: ["Versión", "PHP", "Apache", "MariaDB", "FTP", "Perl", "phpMyAdmin", "Tipo", "Datos", "Aviso"] },
  databases: { D: ["Versión", "Base de datos", "Fecha", "Tipo"], J: ["Versión", "Base marcada"] },
  services: { S: ["Servicio", "Estado", "Puertos", "Acceso a red", "Inicio automático", "Usuario"] },
  hosts: { F: ["Dominio", "Alias", "Carpeta", "Falseado", "HTTPS", "Certificado", "PrestaShop", "Personalizado"] },
  docker: {
    P: ["Proyecto", "Carpeta", "PHP", "MariaDB", "Dominio", "Estado", "BBDD", "Puerto", "Modo", "PHP elegida", "Tipo", "Versiones"],
    C: ["Contenedor", "Imagen", "Estado", "Detalle", "Puertos", "Proyecto"],
    I: ["Imagen", "Tamaño", "Creada"], O: ["Volumen", "Driver"],
    S: ["Instalado", "Conectado", "Versión", "LAMPP", "Docker de sistema"],
    B: ["Motor", "Distribución", "Preferencia"],
  },
  github: { G: ["Conectado", "Usuario", "Origen", "Cuenta", "Prefijos"] },
  mail: { E: ["Instalado", "Activado", "WordPress", "En marcha", "Versión", "Web", "Disponible"] },
};

const visibleKinds: Partial<Record<Query, string[]>> = {
  projects: ["P", "E", "W"], versions: ["V"], databases: ["D", "J"],
  services: ["S"], hosts: ["F"], mail: ["E"],
};

function Records({ page, records, busy, native, run, loadProject }: {
  page: Query; records: EngineRecord[]; busy: boolean; native: boolean;
  run: (operation: Operation) => void;
  loadProject: (record: EngineRecord) => void;
}) {
  const allowed = visibleKinds[page];
  const selected = allowed ? records.filter(record => allowed.includes(record.kind)) : records;
  const kinds = [...new Set(selected.map(record => record.kind))];
  if (!kinds.length) return <div className="empty"><span>◇</span><h2>Sin elementos</h2>
    <p>Motor no devuelve elementos para esta sección.</p></div>;
  return <>{kinds.map(kind => {
    const rows = selected.filter(record => record.kind === kind);
    const count = Math.max(...rows.map(row => row.fields.length));
    const headings = labels[page]?.[kind];
    const actions = (page === "projects" && kind === "P") || (page === "versions" && kind === "V") || page === "services";
    return <section className="card" key={kind}>
      <div className="table-scroll"><table><thead><tr>{Array.from({ length: count }, (_, index) =>
        <th key={index}>{headings?.[index] ?? `Dato ${index + 1}`}</th>)}{actions && <th>Acciones</th>}</tr></thead>
        <tbody>{rows.map((row, index) => <tr key={`${row.fields[0]}-${index}`}>
          {Array.from({ length: count }, (_, field) => <td key={field}>{page === "services" && field === 1
            ? <span className={`badge ${row.fields[field] === "1" ? "green" : ""}`}>{row.fields[field] === "1" ? "En marcha" : "Parado"}</span>
            : row.fields[field] || "—"}</td>)}
          {actions && <td className="row-actions">
            {page === "projects" && !native && <>
              <button disabled={busy} onClick={() => loadProject(row)}>Cargar</button>
              <button disabled={busy} onClick={() => run({ type: "clearCache", folder: row.fields[0] })}>Vaciar caché</button>
            </>}
            {page === "versions" && <button disabled={busy} onClick={() => run({ type: "activate", version: row.fields[0] })}>Activar</button>}
            {page === "services" && ["apache", "mariadb", "ftp"].includes(row.fields[0]) && <>
              <button disabled={busy} onClick={() => run({ type: "service", service: row.fields[0] as Service, action: row.fields[1] === "1" ? "stop" : "start" })}>
                {row.fields[1] === "1" ? "Parar" : "Arrancar"}</button>
              <button disabled={busy} onClick={() => run({ type: "service", service: row.fields[0] as Service, action: "restart" })}>Reiniciar</button>
            </>}
          </td>}
        </tr>)}</tbody></table></div>
    </section>;
  })}</>;
}

export function App() {
  const [page, setPage] = useState<Query | "settings">("projects");
  const [diagnostic, setDiagnostic] = useState<Diagnostic | null>(null);
  const [data, setData] = useState<QueryResult | null>(null);
  const [overview, setOverview] = useState<QueryResult | null>(null);
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(false);
  const [starting, setStarting] = useState(false);
  const [task, setTask] = useState<TaskEvent | null>(null);
  const [events, setEvents] = useState<TaskEvent[]>([]);
  const [password, setPassword] = useState("");
  const [passwordBusy, setPasswordBusy] = useState(false);
  const [taskOpen, setTaskOpen] = useState(false);
  const [database, setDatabase] = useState("");
  const [project, setProject] = useState<Extract<Operation, { type: "loadProject" }> | null>(null);
  const [theme, setTheme] = useState(() => {
    try { return localStorage.getItem("nexum.theme") ?? "system"; } catch { return "system"; }
  });
  const generation = useRef(0);
  const mounted = useRef(true);
  const busy = starting || (task !== null && !terminalTask(task.state));
  const native = diagnostic?.platform === "windows";

  useEffect(() => {
    document.documentElement.dataset.theme = theme;
    try { localStorage.setItem("nexum.theme", theme); } catch { /* appearance remains session-local */ }
  }, [theme]);

  const refresh = useCallback(async () => {
    const current = ++generation.current;
    setLoading(true);
    setError("");
    try {
      const state = await api.diagnose();
      if (!mounted.current || generation.current !== current) return;
      setDiagnostic(state);
      if (page === "settings" || !state.ready) { setData(null); return; }
      const [result, summary] = await Promise.allSettled([
        api.query(page), api.query("versions"),
      ]);
      if (!mounted.current || generation.current !== current) return;
      if (result.status === "fulfilled") setData(result.value);
      else { setData(null); setError(errorText(result.reason)); }
      if (summary.status === "fulfilled") setOverview(summary.value);
    } catch (reason) {
      if (mounted.current && generation.current === current) setError(errorText(reason));
    } finally {
      if (mounted.current && generation.current === current) setLoading(false);
    }
  }, [page]);

  useEffect(() => {
    mounted.current = true;
    return () => { mounted.current = false; generation.current += 1; };
  }, []);

  useEffect(() => { setData(null); void refresh(); }, [refresh]);

  useEffect(() => {
    let disposed = false;
    const subscriptions: (() => void)[] = [];
    async function subscribe() {
      const taskUnlisten = await listen<TaskEvent>("nexum:task", ({ payload }) => {
        if (disposed) return;
        setTask(previous => (payload.state === "output" || payload.state === "progress") && previous?.id === payload.id
          ? { ...previous, message: payload.message, progress: payload.progress } : payload);
        setEvents(previous => [...previous, payload].slice(-200));
        if (payload.state === "password") setTaskOpen(true);
      });
      if (disposed) { taskUnlisten(); return; }
      subscriptions.push(taskUnlisten);
      const closeUnlisten = await listen<string>("nexum:close-blocked", ({ payload }) => { if (!disposed) setError(payload); });
      if (disposed) { closeUnlisten(); return; }
      subscriptions.push(closeUnlisten);
      const history = await api.history();
      if (!disposed) {
        setEvents(previous => {
          const known = new Set(previous.map(event => JSON.stringify(event)));
          return [...history.filter(event => !known.has(JSON.stringify(event))), ...previous].slice(-200);
        });
        const last = history.at(-1);
        const restored = [...history].reverse().find(event => event.id === last?.id
          && event.state !== "output" && event.state !== "progress") ?? last;
        setTask(previous => previous ?? restored ?? null);
      }
    }
    void subscribe().catch(reason => { if (!disposed) setError(errorText(reason)); });
    return () => { disposed = true; subscriptions.forEach(unlisten => unlisten()); };
  }, []);

  useEffect(() => { if (task && terminalTask(task.state)) void refresh(); }, [task?.id, task?.state, refresh]);

  async function run(operation: Operation) {
    if (busy) return;
    setStarting(true);
    setError("");
    setTaskOpen(true);
    try {
      const id = await api.start(operation);
      setTask(previous => previous?.id === id ? previous : { id, state: "starting", message: "Iniciando tarea…", progress: null, exitCode: null });
    } catch (reason) { setError(errorText(reason)); }
    finally { setStarting(false); }
  }

  async function sendPassword(event: FormEvent) {
    event.preventDefault();
    if (!task || passwordBusy) return;
    setPasswordBusy(true);
    const value = password;
    setPassword("");
    try {
      await api.password(task.id, value);
      setTask(previous => previous?.state === "password" ? { ...previous, state: "running" } : previous);
    } catch (reason) { setError(errorText(reason)); }
    finally { setPasswordBusy(false); }
  }

  const records = data?.sections.flatMap(section => section.records) ?? [];
  const overviewRecords = overview?.sections.flatMap(section => section.records) ?? [];
  const active = overviewRecords.find(record => record.kind === "A")?.fields[0];
  const version = overviewRecords.find(record => record.kind === "V" && record.fields[0] === active)?.fields[1];
  const capability = diagnostic?.capabilities.find(item => item.id === page);
  const title = pages.find(item => item.id === page)?.label ?? "Nexum";
  const currentEvents = events.filter(event => event.id === task?.id);
  const taskText = currentEvents.filter(event => event.message).map(event => event.message).join("\n");

  return <div className="app-shell">
    <aside className="sidebar">
      <div className="brand"><strong>nexum</strong><span>Dev Stack</span></div>
      <p className="nav-caption">ENTORNO DE DESARROLLO</p>
      <nav aria-label="Secciones">{pages.map(item => <button key={item.id} className={page === item.id ? "selected" : ""}
        onClick={() => setPage(item.id)} aria-current={page === item.id ? "page" : undefined}>
        <span aria-hidden="true">{item.glyph}</span>{item.label}</button>)}</nav>
      <div className="sidebar-bottom"><span className="badge">Tauri Preview</span>
        <small>{diagnostic ? `${diagnostic.platform} · ${diagnostic.architecture}` : "Conectando…"}</small></div>
    </aside>
    <div className="workspace">
      <header className="topbar">
        <div className="active-version"><span className="status-dot" /><div><strong>{version ? `PHP ${version}` : active || "Ninguna versión activa"}</strong>
          <small>{active || "Selecciona una versión instalada"}</small></div></div>
        <div className="toolbar">
          <button disabled={busy || !active} onClick={() => void run({ type: "stack", action: "start" })}>Arrancar</button>
          <button disabled={busy || !active} onClick={() => void run({ type: "stack", action: "stop" })}>Parar</button>
          <span className="separator" />
          <button onClick={() => void api.openWeb("http://localhost/").catch(reason => setError(errorText(reason)))}>Localhost ↗</button>
          <button onClick={() => void api.openWeb("http://127.0.0.1/phpmyadmin/").catch(reason => setError(errorText(reason)))}>phpMyAdmin ↗</button>
        </div>
      </header>
      <main>
        <div className="page-heading"><div><p className="eyebrow">NEXUM DEV STACK</p><h1>{title}</h1></div>
          <button disabled={loading} onClick={() => void refresh()}>{loading ? "Actualizando…" : "Actualizar"}</button></div>
        <div className="notice">Migración en curso. Esta versión todavía no ofrece paridad completa.</div>
        {diagnostic?.notices.map((notice, index) => <div className="notice" key={index}>{notice}</div>)}
        {error && <div className="error" role="alert">{error}</div>}
        {capability && <p className="muted">{capability.reason}</p>}
        {data?.sections.flatMap(section => [
          ...(section.exitCode !== 0 ? [`${section.name}: consulta terminada con código ${section.exitCode}.`] : []),
          ...section.notices,
        ]).map((notice, index) => <div className="notice" key={index}>{notice}</div>)}
        {page === "settings" ? <>
          <section className="card settings"><h2>Apariencia</h2><label>Tema
            <select value={theme} onChange={event => setTheme(event.target.value)}>
              <option value="system">Sistema</option><option value="light">Claro</option><option value="dark">Oscuro</option>
            </select></label></section>
          <section className="card settings"><h2>Motor y aplicación</h2><dl>
            <dt>Aplicación</dt><dd>{diagnostic?.appVersion ?? "—"}</dd>
            <dt>Motor</dt><dd>{diagnostic?.engineVersion ?? "No detectado"}</dd>
            <dt>Ubicación</dt><dd>{diagnostic?.enginePath ?? "—"}</dd>
          </dl><p>Configuración avanzada y actualizaciones todavía pendientes de migración.</p></section>
          <section className="card settings"><h2>Estado de migración</h2>
            <table><thead><tr><th>Función</th><th>Estado</th></tr></thead><tbody>
              {diagnostic?.capabilities.map(item => <tr key={item.id}><td>{pages.find(page => page.id === item.id)?.label ?? item.id}</td><td>{item.status === "connected" ? "Consulta conectada" : item.status === "partial" ? "Parcial" : "Pendiente"}</td></tr>)}
            </tbody></table></section>
        </> : <>
          {page === "databases" && !native && <form className="inline-form" onSubmit={event => { event.preventDefault(); void run({ type: "createDatabase", name: database }); }}>
            <label>Nueva base de datos<input required maxLength={64} pattern="[A-Za-z0-9_][A-Za-z0-9_-]*" value={database} onChange={event => setDatabase(event.target.value)} placeholder="nombre_base" /></label>
            <button disabled={busy || !diagnostic?.ready} type="submit">Crear base</button>
          </form>}
          {page === "mail" && !native && <div className="page-actions">
            <button disabled={busy} onClick={() => void run({ type: "mail", enabled: true })}>Activar correo de pruebas</button>
            <button disabled={busy} onClick={() => void run({ type: "mail", enabled: false })}>Desactivar</button>
          </div>}
          {page === "projects" && !native && <div className="page-actions">
            <button disabled={busy} onClick={() => void run({ type: "unloadProject" })}>Desmontar proyecto</button></div>}
          {page === "tunnel" && !native && <div className="page-actions">
            <button disabled={busy} onClick={() => void run({ type: "closeTunnel" })}>Cerrar túnel</button></div>}
          {loading && !data ? <p className="muted" role="status">Consultando motor…</p> : data &&
            <Records page={page} records={records} busy={busy} native={native} run={operation => void run(operation)}
              loadProject={record => setProject({ type: "loadProject", folder: record.fields[0], database: record.fields[1] ?? "",
                version: active || overviewRecords.find(item => item.kind === "V")?.fields[0] || "" })} />}
          {!diagnostic?.ready && !loading && <div className="empty"><h2>Motor no disponible</h2><p>Instala Nexum para este sistema. Los datos existentes no se migran automáticamente.</p></div>}
        </>}
      </main>
      <footer><span>{diagnostic?.ready ? "Motor detectado" : "Motor sin conectar"}</span>
        <button onClick={() => setTaskOpen(open => !open)}>{busy ? "Tarea en marcha" : "Registro de tarea"}</button>
        <span>Aplicación {diagnostic?.appVersion ?? "0.1.0"}</span></footer>
    </div>
    {project && <div className="modal-backdrop"><form className="password-dialog" role="dialog" aria-modal="true" aria-labelledby="project-title"
      onSubmit={event => { event.preventDefault(); const operation = project; setProject(null); void run(operation); }}>
      <h2 id="project-title">Cargar {project.folder}</h2>
      <p>Se activa la versión elegida y el motor actualiza dominio y configuración del proyecto.</p>
      <label>Versión instalada<select required value={project.version} onChange={event => setProject({ ...project, version: event.target.value })}>
        <option value="" disabled>Selecciona versión</option>
        {overviewRecords.filter(record => record.kind === "V").map(record => <option key={record.fields[0]} value={record.fields[0]}>PHP {record.fields[1]} · {record.fields[0]}</option>)}
      </select></label>
      <label>Base de datos<input maxLength={64} pattern="[A-Za-z0-9_][A-Za-z0-9_-]*" value={project.database} onChange={event => setProject({ ...project, database: event.target.value })} /></label>
      <div className="page-actions"><button type="button" onClick={() => setProject(null)}>Cancelar</button><button type="submit" disabled={busy || !project.version}>Cargar proyecto</button></div>
    </form></div>}
    {taskOpen && <aside className="task-panel" aria-label="Tarea actual"><div className="task-title"><h2>Tarea</h2>
      <button onClick={() => setTaskOpen(false)} aria-label="Ocultar registro">×</button></div>
      <p className="muted">{task?.state ?? (starting ? "Iniciando…" : "Sin tareas")}</p>
      <pre aria-live="polite">{taskText || "La salida de la tarea aparecerá aquí."}</pre>
      {busy && task && <button disabled={native} onClick={() => void api.cancel(task.id).catch(reason => setError(errorText(reason)))}>Cancelar tarea</button>}
      {busy && native && <p className="muted">Esperando operación nativa; cierre seguro antes de salir.</p>}
    </aside>}
    {task?.state === "password" && <div className="modal-backdrop"><form className="password-dialog" role="dialog" aria-modal="true" aria-labelledby="password-title" onSubmit={sendPassword}>
      <h2 id="password-title">Permiso de administrador</h2><p>La tarea solicita contraseña de sudo. Se enviará únicamente al proceso autenticado de esta tarea.</p>
      <label>Contraseña<input autoFocus type="password" autoComplete="off" value={password} onChange={event => setPassword(event.target.value)} maxLength={4096} /></label>
      <div className="page-actions"><button type="button" onClick={() => { setPassword(""); void api.cancel(task.id).catch(reason => setError(errorText(reason))); }}>Cancelar</button>
        <button type="submit" disabled={passwordBusy}>Continuar</button></div>
    </form></div>}
  </div>;
}
