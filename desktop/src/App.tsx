import { useCallback, useEffect, useMemo, useRef, useState, type FormEvent } from "react";
import { listen } from "@tauri-apps/api/event";
import { api, errorText, terminalTask, type Diagnostic, type Operation, type Query, type TaskEvent } from "./api";
import { Context, type AppContext, type Page, type SettingsTab } from "./context";
import { projectPairs, readProjects, readServices, readStack, versionName, type Errors, type Store } from "./data";
import { Sidebar, StatusBar, Topbar } from "./shell";
import { Button, Dialog } from "./ui";
import { Projects } from "./pages/Projects";
import { Versions } from "./pages/Versions";
import { Databases } from "./pages/Databases";
import { Docker } from "./pages/Docker";
import { Hosts, Nginx, Node, Repositories } from "./pages/Simple";
import { Settings } from "./pages/Settings";

// Lo que necesitan la cabecera y la barra inferior en todas las pantallas.
const core: Query[] = ["versions", "projects", "services"];
const pageQueries: Partial<Record<Page, Query[]>> = { projects: ["hosts", "docker"], github: ["github"], versions: ["versionCatalog", "versionDates"], docker: ["docker"], node: ["node"], nginx: ["nginx"], hosts: ["hosts"] };
const tabQueries: Partial<Record<SettingsTab, Query[]>> = { general: ["components"], tunnel: ["tunnel"], cleanup: ["cleanup"], github: ["github"], docker: ["docker"], nginx: ["nginx"] };
const pages = { projects: Projects, github: Repositories, versions: Versions, databases: Databases, docker: Docker, node: Node, nginx: Nginx, hosts: Hosts };
const taskStates: Record<string, string> = { starting: "Iniciando…", running: "En marcha", output: "En marcha", progress: "En marcha",
  password: "Espera la contraseña", critical: "Aplicando cambios", cancelling: "Cancelando…", succeeded: "Terminada bien", failed: "Ha fallado", cancelled: "Cancelada" };

export function App() {
  const [page, setPage] = useState<Page>("projects");
  const [tab, setTab] = useState<SettingsTab>("general");
  const [diagnostic, setDiagnostic] = useState<Diagnostic | null>(null);
  const [store, setStore] = useState<Store>({});
  const [errors, setErrors] = useState<Errors>({});
  const [error, setError] = useState("");
  const [loading, setLoading] = useState(true);
  const [starting, setStarting] = useState(false);
  const [task, setTask] = useState<TaskEvent | null>(null);
  const [events, setEvents] = useState<TaskEvent[]>([]);
  const [password, setPassword] = useState("");
  const [passwordBusy, setPasswordBusy] = useState(false);
  const [taskOpen, setTaskOpen] = useState(false);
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
    const live = () => mounted.current && generation.current === current;
    setLoading(true);
    setError("");
    try {
      const state = await api.diagnose();
      if (!live()) return;
      setDiagnostic(state);
      if (!state.ready) { setStore({}); setErrors({}); return; }
      // En Windows, Proyectos no pide dominios ni Docker: su motor aún no los tiene.
      const extra = page === "settings" ? tabQueries[tab]
        : state.platform === "windows" && page === "projects" ? []
        : state.platform === "windows" && page === "databases" ? ["databases" as const]
        : state.platform === "windows" && page === "versions" ? ["nativeStackCatalog" as const] : pageQueries[page];
      // Cada consulta se pinta al llegar: una lenta o rota no para a las demás.
      await Promise.all([...core, ...(extra ?? [])].map(async query => {
        try {
          const result = await api.query(query);
          if (!live()) return;
          setStore(previous => ({ ...previous, [query]: result }));
          setErrors(previous => { const next = { ...previous }; delete next[query]; return next; });
        } catch (reason) {
          if (!live()) return;
          setStore(previous => { const next = { ...previous }; delete next[query]; return next; });
          setErrors(previous => ({ ...previous, [query]: errorText(reason) }));
        }
      }));
    } catch (reason) {
      if (live()) setError(errorText(reason));
    } finally {
      if (live()) setLoading(false);
    }
  }, [page, tab]);

  useEffect(() => {
    mounted.current = true;
    return () => { mounted.current = false; generation.current += 1; };
  }, []);

  useEffect(() => { void refresh(); }, [refresh]);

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
  const cancel = (id: string) => void api.cancel(id).catch(reason => setError(errorText(reason)));

  const stack = useMemo(() => readStack(store, diagnostic?.platform), [store, diagnostic?.platform]);
  const projects = useMemo(() => readProjects(store), [store]);
  const services = useMemo(() => readServices(store), [store]);
  const taskText = events.filter(event => event.id === task?.id && event.message).map(event => event.message).join("\n");

  const context: AppContext = {
    page, tab, go: (next, nextTab) => { setPage(next); if (nextTab) setTab(nextTab); },
    diagnostic, store, errors, stack, projects, services, busy, loading, native, ready: diagnostic?.ready ?? false,
    run: operation => void run(operation), open: address => void api.openWeb(address).catch(reason => setError(errorText(reason))),
    refresh: () => void refresh(), theme, setTheme,
    load: (folder, database, version) => {
      const item = projects.list.find(entry => entry.name === folder);
      const target = version || stack.active || stack.versions[0]?.folder || "";
      const pair = item && projectPairs(stack, projects, item).find(entry => entry.version.folder === target);
      setProject({ type: "loadProject", folder, database: database ?? pair?.db ?? item?.db ?? "", version: target });
    },
    state: query => errors[query] !== undefined ? "error" : store[query] !== undefined ? "ready" : loading ? "loading" : "error",
  };
  const Current = page === "settings" ? null : pages[page];

  return <Context.Provider value={context}><div className="app">
    <Topbar error={error} taskOpen={taskOpen} setTaskOpen={setTaskOpen} progress={task?.progress ?? null} />
    <div className="body"><Sidebar />{Current ? <main key={page}><Current /></main> : <Settings />}</div>
    <StatusBar onTask={() => setTaskOpen(open => !open)} />
    {project && <Dialog title={`Cargar ${project.folder}`} onClose={() => setProject(null)}>
      <form onSubmit={event => { event.preventDefault(); const operation = project; setProject(null); void run(operation); }}>
        <p className="dim">Se activa la versión elegida y se actualizan el dominio y la configuración del proyecto.</p>
        <label className="field">Versión instalada<select required value={project.version} onChange={event => setProject({ ...project, version: event.target.value })}>
          <option value="" disabled>Selecciona versión</option>
          {stack.versions.map(version => <option key={version.folder} value={version.folder}>PHP {version.php} · {versionName(version.folder, native)}</option>)}</select></label>
        <label className="field">Base de datos<input maxLength={64} pattern="[A-Za-z0-9_][A-Za-z0-9_\-]*" value={project.database}
          onChange={event => setProject({ ...project, database: event.target.value })} /></label>
        <div className="actions"><Button onClick={() => setProject(null)}>Cancelar</Button>
          <Button primary type="submit" disabled={busy || !project.version}>Cargar proyecto</Button></div>
      </form></Dialog>}
    {(taskOpen || error) && <aside className="task-panel" aria-label="Tarea actual"><div className="task-title"><h2>Tarea</h2>
      <Button onClick={() => { setTaskOpen(false); setError(""); }}>Ocultar</Button></div>
      {error && <p className="notice error" role="alert">{error}</p>}
      <p className="dim">{task ? taskStates[task.state] ?? task.state : starting ? "Iniciando…" : "Sin tareas"}</p>
      <pre aria-live="polite">{taskText || "La salida de la tarea aparecerá aquí."}</pre>
      {busy && task && <div className="actions"><Button disabled={native && ["critical", "cancelling"].includes(task.state)} onClick={() => cancel(task.id)}>Cancelar tarea</Button></div>}
      {busy && native && task?.state === "critical" && <p className="dim">La fase actual debe terminar para proteger los datos.</p>}
    </aside>}
    {task?.state === "password" && <Dialog title="Permiso de administrador" onClose={() => { setPassword(""); cancel(task.id); }}><form onSubmit={sendPassword}>
      <p className="dim">La tarea pide la contraseña de sudo. Solo se envía al proceso de esta tarea.</p>
      <label className="field">Contraseña<input autoFocus type="password" autoComplete="off" value={password} onChange={event => setPassword(event.target.value)} maxLength={4096} /></label>
      <div className="actions"><Button onClick={() => { setPassword(""); cancel(task.id); }}>Cancelar</Button>
        <Button primary type="submit" disabled={passwordBusy}>Continuar</Button></div>
    </form></Dialog>}
  </div></Context.Provider>;
}
