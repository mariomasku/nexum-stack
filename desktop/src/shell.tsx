import { useApp, type Page } from "./context";
import { Icon, Logo } from "./icons";
import { notices, readHosts, versionName } from "./data";
import { Button, Dot, Empty, Group, Menu, Popover, Row } from "./ui";
import type { ReactNode } from "react";
import type { Service as ServiceKey } from "./api";

const sections: [string, { id: Page; label: string; icon: ReactNode }[]][] = [
  ["Entorno", [
    { id: "projects", label: "Proyectos", icon: <Icon name="folder" size={20} /> },
    { id: "github", label: "Repositorios", icon: <Logo name="github" size={20} mono /> },
    { id: "versions", label: "Versiones de PHP", icon: <Logo name="php" size={20} mono /> },
    { id: "databases", label: "Bases de datos", icon: <Logo name="bbdd" size={20} mono /> },
    { id: "docker", label: "Docker", icon: <Logo name="docker" size={20} mono /> },
    { id: "node", label: "Node", icon: <Logo name="node" size={20} mono /> },
    { id: "nginx", label: "Nginx", icon: <Logo name="nginx" size={20} mono /> },
  ]],
  ["Sistema", [
    { id: "hosts", label: "Dominios y hosts", icon: <Icon name="globe" size={20} /> },
    { id: "settings", label: "Configuración", icon: <Icon name="gear" size={20} /> },
  ]],
];

export function Sidebar() {
  const { page, go } = useApp();
  return <nav className="sidebar" aria-label="Secciones">{sections.map(([title, items]) => <div key={title}>
    <p className="section-label">{title}</p>
    <div className="nav">{items.map(item => <button type="button" key={item.id} aria-current={page === item.id ? "page" : undefined}
      onClick={() => go(item.id)}>{item.icon}<span>{item.label}</span></button>)}</div></div>)}</nav>;
}

const serviceNames: Record<string, string> = { apache: "Apache", mariadb: "MariaDB", ftp: "FTP (ProFTPD)" };

function Services() {
  const { services, busy, run, stack, native, state, errors } = useApp();
  return <Popover label="Servicios de la versión activa" align="left"
    trigger={["apache", "mariadb"].map(name => <span className="cell small" key={name} style={{ display: "flex", alignItems: "center", gap: 6 }}>
      <Dot on={services.some(service => service.name === name && service.running)} />{serviceNames[name]}</span>)}>
    {() => <Group>{!services.length && <Empty>{state("services") === "error" ? errors.services : state("services") === "loading" ? "Consultando servicios…" : "Sin servicios."}</Empty>}
      {services.map(service => <Row key={service.name} icon={<Dot on={service.running} />} title={serviceNames[service.name] ?? service.name}
        text={[service.running ? "En marcha" : "Parado", service.ports && `puertos: ${service.ports}`,
          native && service.open !== "127.0.0.1" ? "acceso a red sin verificar"
            : service.open === "1" ? "se puede entrar desde la red" : "solo este equipo",
          service.auto === "1" && "arranca con la versión", service.user && `usuario ${service.user}`].filter(Boolean).join(" · ")}>
        {service.name in serviceNames && <>
          <Button disabled={busy || !stack.active} onClick={() => run({ type: "service", service: service.name as ServiceKey, action: service.running ? "stop" : "start" })}>
            {service.running ? "Parar" : "Arrancar"}</Button>
          <Button disabled={busy || !stack.active} onClick={() => run({ type: "service", service: service.name as ServiceKey, action: "restart" })}>Reiniciar</Button></>}
      </Row>)}</Group>}
  </Popover>;
}

export function Topbar({ error, taskOpen, setTaskOpen, progress }: {
  error: string; taskOpen: boolean; setTaskOpen: (open: boolean) => void; progress: number | null;
}) {
  const { stack, services, busy, run, open, go, refresh, native, diagnostic, store, theme, setTheme } = useApp();
  const version = stack.versions.find(item => item.folder === stack.active);
  const localApache = native ? services.find(service => service.name === "apache" && service.open === "127.0.0.1") : undefined;
  const localhost = localApache ? `http://127.0.0.1:${localApache.ports}/` : "http://localhost/";
  const dark = theme === "dark" || (theme === "system" && matchMedia("(prefers-color-scheme: dark)").matches);
  const warnings = [...(error ? [error] : []), "Migración en curso. Esta versión todavía no ofrece todas las funciones.",
    ...(diagnostic?.notices ?? []), ...notices(store.versions), ...notices(store.services)];
  return <header className="topbar">
    <div className="brand"><img src="/nexum.png" alt="" width="34" height="34" /><div>
      <div className="brand-name"><b>NEXUM</b><span>Dev Stack</span></div>
      <small className="dim small">Entornos LAMPP y Docker · v{diagnostic?.appVersion ?? "—"}</small></div></div>
    <div className="center">
      {busy && <button type="button" className="task-badge" onClick={() => setTaskOpen(!taskOpen)}><Logo name="descarga" size={16} mono />
        En marcha…{progress !== null && ` ${Math.round(progress)} %`}</button>}
      <Popover label="Avisos" className="plain" align="left" trigger={<><span className="warn-icon"><Icon name="warning" /></span><span className="count">{warnings.length}</span></>}>
        {() => <Group>{warnings.map((text, index) => <Row key={index} title={text} />)}</Group>}</Popover>
      <div className="pill"><Logo name="php" size={18} />
        <span>{version ? `PHP ${version.php}` : stack.loaded ? "Sin versión activa" : "…"}</span>
        {version && <span className="mono small dim folder">{versionName(version.folder, native)}</span>}
        <span className="sep" /><Services />
        <button type="button" disabled={busy || !stack.active} className={stack.running ? "red" : "green"}
          aria-label={stack.running ? "Parar la versión" : "Arrancar la versión"} title={stack.running ? "Parar la versión" : "Arrancar la versión"}
          onClick={() => run({ type: "stack", action: stack.running ? "stop" : "start" })}><Icon name={stack.running ? "stop" : "play"} size={18} /></button>
        <span className="sep usage" /><span className="mono small dim usage" title="Aún no disponible">CPU — · RAM —</span>
      </div>
      <Menu label="Menú" className="plain" trigger={<Icon name="menu" size={20} />} entries={[
        { label: dark ? "Tema claro" : "Tema oscuro", icon: "moon", onClick: () => setTheme(dark ? "light" : "dark") },
        { label: "Abrir localhost", icon: "globe", separator: true, onClick: () => open(localhost) },
        { label: "Arrancar la versión", icon: "play", disabled: busy || !stack.active, onClick: () => run({ type: "stack", action: "start" }) },
        { label: "Parar la versión", icon: "stop", disabled: busy || !stack.active, onClick: () => run({ type: "stack", action: "stop" }) },
        { label: "Editar vhosts", icon: "file", separator: true }, { label: "Editar fichero de hosts", icon: "globe" },
        { label: "Volver a leer los datos", icon: "refresh", separator: true, onClick: refresh },
        { label: "Buscar actualizaciones", icon: "refresh" }, { label: "Carpeta de registros", icon: "folder" },
        { label: "Acerca de Nexum Dev Stack", icon: "info", separator: true, onClick: () => go("settings", "info") }]} />
    </div>
    <div className="actions right">
      {stack.mail?.on && stack.mail.installed && <Button icon={<Logo name="mailpit" />} disabled={!stack.mail.running} label="Abrir la bandeja de correo"
        onClick={() => open(stack.mail!.url)}>Correo</Button>}
      <Button icon={<Icon name="terminal" />} label="Terminal" pending>Terminal</Button></div>
  </header>;
}

export function StatusBar({ onTask }: { onTask: () => void }) {
  const { projects, store, diagnostic } = useApp();
  const fakes = projects.current ? readHosts(store).filter(host => host.folder === projects.current!.name && host.fake && !host.name.endsWith(".local")) : [];
  const target = fakes.length ? `dominio falseado · ${fakes.map(host => host.name).join(", ")}` : projects.current?.name;
  return <footer className="statusbar"><span className="mono">{projects.link || "web.local"}</span>
    <span className={`chevrons ${target ? "linked" : ""}`} aria-hidden="true">{[0, 1, 2, 3, 4].map(index =>
      <svg key={index} style={{ animationDelay: `${index * .32 - 1.6}s` }} viewBox="0 0 14 14" width="14" height="14" fill="none" stroke="currentColor" strokeWidth="2"
        strokeLinecap="round" strokeLinejoin="round"><path d="m4 3 4.500 4L4 11" /></svg>)}</span>
    <span className={`mono ${target ? "" : "dim"}`}>{target ?? "sin enlace"}</span>
    <button type="button" onClick={onTask}>{diagnostic && !diagnostic.ready ? "Motor sin conectar · " : ""}Registro de tarea</button></footer>;
}
