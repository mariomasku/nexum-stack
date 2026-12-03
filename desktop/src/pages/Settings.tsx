import type { ReactNode } from "react";
import { useApp, type SettingsTab } from "../context";
import { Icon, Logo } from "../icons";
import { cleanItems } from "../cleanItems";
import { plural, readCleanup, readDocker, readGithub, readNginx, readUpdates, rows, size } from "../data";
import { Button, Group, PageHead, Row, Switch } from "../ui";
import { QueryState } from "./State";

const tabs: [SettingsTab, string, (size: number) => ReactNode, string][] = [
  ["general", "General", s => <Icon name="gear" size={s} />, "Los registros y los parches nuevos de lo que usa Nexum"],
  ["vhosts", "Vhosts y hosts", s => <Icon name="globe" size={s} />, "Los ficheros de configuración de los dominios"],
  ["security", "Seguridad entre webs", s => <Icon name="shield" size={s} />, "Qué webs pueden hacer peticiones a las tuyas"],
  ["mail", "Correo de pruebas", s => <Icon name="mail" size={s} />, "Mailpit recoge los correos de tus webs locales para que no lleguen a nadie"],
  ["admin", "Administrador de pruebas", s => <Icon name="person" size={s} />, "El usuario con el que entras en los paneles"],
  ["docker", "Docker", s => <Logo name="docker" size={s} mono />, "El motor de Docker que usa Nexum"],
  ["nginx", "Nginx", s => <Logo name="nginx" size={s} mono />, "El otro servidor web"],
  ["tunnel", "Túnel de Cloudflare", s => <Icon name="tunnel" size={s} />, "Para enseñar una web local fuera de este equipo"],
  ["github", "GitHub", s => <Logo name="github" size={s} mono />, "La cuenta de la que salen los repositorios"],
  ["look", "Apariencia", s => <Icon name="look" size={s} />, "Cómo se ve la ventana. Se guarda al momento."],
  ["cleanup", "Limpieza", s => <Icon name="broom" size={s} />, "Lo que Nexum va dejando con el uso y se puede borrar para recuperar espacio"],
  ["folders", "Carpetas", s => <Icon name="folder" size={s} />, "Dónde está cada cosa"],
  ["info", "Información", s => <Icon name="info" size={s} />, "La aplicación, el motor y lo que falta por migrar"],
];
const capabilityNames: Record<string, string> = { projects: "Proyectos", versions: "Versiones de PHP", databases: "Bases de datos", services: "Servicios",
  hosts: "Dominios y hosts", docker: "Docker", node: "Node", nginx: "Nginx", github: "Repositorios", mail: "Correo de pruebas", tunnel: "Túneles",
  cleanup: "Limpieza", components: "Componentes" };

function Block({ title, text, children }: { title: string; text?: string; children: ReactNode }) {
  return <section className="block"><div><h3>{title}</h3>{text && <p className="dim small">{text}</p>}</div><Group>{children}</Group></section>;
}

function General() {
  const { store, state, busy, refresh } = useApp();
  const updates = readUpdates(store);
  const failed = rows(store.components, "E").map(item => item.fields[0]);
  return <>
    <Block title="Registro de errores" text="Si una web da un error, el motivo está aquí.">
      <Row icon={<Logo name="apache" />} title="error_log de Apache"><Button pending>Ver el final</Button><Button pending>Abrir</Button></Row></Block>
    <Block title="Registro de tareas" text="En esta versión solo se guarda mientras la ventana está abierta.">
      <Row title="Tareas guardadas"><Button pending>Abrir la carpeta</Button></Row></Block>
    <QueryState query="components" />
    {state("components") === "ready" && <Block title="Parches nuevos">
      <Row icon={<Icon name="refresh" />} title="Componentes" text={failed.length ? `No se ha podido consultar: ${failed.join(", ")}`
        : updates.length ? undefined : "Todo al día: no hay parches nuevos."}><Button disabled={busy} onClick={refresh}>Buscar de nuevo</Button></Row>
      {updates.map(item => <Row key={item} title={item} />)}
      {rows(store.components, "N", 3).map(({ fields: f }) => <Row key={f[0]} title={`${f[0]} ${f[2]} publicado (Nexum pone el ${f[1]})`} />)}</Block>}
  </>;
}

function Cleanup() {
  const { store, state } = useApp();
  const sizes = readCleanup(store);
  const total = [...sizes.values()].reduce((sum, item) => sum + item.bytes, 0);
  return <><QueryState query="cleanup" />{state("cleanup") === "ready" && <Group>
    <Row icon={<Icon name="broom" />} title="Lo que se puede limpiar" text={`Total: ${size(total)}`}><Button pending>Limpiar lo marcado…</Button></Row>
    {cleanItems.map(item => {
      const got = sizes.get(item.key);
      return <Row key={item.key} title={item.title} text={item.text}><span className="dim">
        {got?.files ? `${size(got.bytes)} · ${plural(got.files, "fichero", "ficheros")}` : got ? "Vacío" : "—"}</span></Row>;
    })}</Group>}</>;
}

function Content() {
  const { tab, store, stack, diagnostic, native, busy, run, open, theme, setTheme, state } = useApp();
  if (tab === "general") return <General />;
  if (tab === "cleanup") return <Cleanup />;
  if (tab === "mail") return <><QueryState query="versions" /><Group><Row icon={<Logo name="mailpit" />} title="Correo de pruebas"
    text={stack.mail ? [stack.mail.installed ? `Mailpit ${stack.mail.version}` : "Mailpit sin instalar", stack.mail.on ? "activado" : "desactivado",
      stack.mail.running ? "en marcha" : "parado"].join(" · ") : "Sin datos del motor"}>
    {stack.mail?.running && <Button onClick={() => open(stack.mail!.url)}>Abrir bandeja</Button>}
    <Switch on={stack.mail?.on ?? false} label="Correo de pruebas" unavailable={native || !stack.mail} disabled={busy}
      onChange={on => run({ type: "mail", enabled: on })} /></Row></Group></>;
  // El estado del túnel llega como texto libre: se enseña tal cual.
  if (tab === "tunnel") return <><QueryState query="tunnel" /><Group>
    {store.tunnel?.sections.flatMap(section => section.records).map((record, index) => <Row key={index} title={record.fields.filter(Boolean).join(" · ") || "—"} />)}
    <Row icon={<Logo name="cloudflare" />} title="Cerrar el túnel" text="Si hay uno abierto, la web deja de verse desde fuera.">
      <Button disabled={busy} pending={native} onClick={() => run({ type: "closeTunnel" })}>Cerrar túnel</Button></Row></Group></>;
  if (tab === "github") {
    const github = readGithub(store);
    return <><QueryState query="github" />{github && <Group>
      <Row icon={<Logo name="github" mono />} title="Conexión" text={github.on ? `Conectado como ${github.login}` : "Sin conectar"}><Button pending>Conectar con un token…</Button></Row>
      <Row title="Cuenta" text={github.account || "—"}><Button pending>Cambiar</Button></Row>
      <Row title="Prefijos" text={github.prefixes || "—"}><Button pending>Cambiar</Button></Row></Group>}</>;
  }
  if (tab === "docker") {
    const docker = readDocker(store);
    return <><QueryState query="docker" />{docker.loaded && <Group><Row icon={<Logo name="docker" />} title={docker.installed ? `Docker ${docker.version}` : "Docker no está instalado"}
      text={docker.ready ? "Conectado" : "Sin conectar"}><Button pending>{docker.installed ? "Cambiar motor" : "Instalar"}</Button></Row></Group>}</>;
  }
  if (tab === "nginx") {
    const nginx = readNginx(store);
    return <><QueryState query="nginx" />{state("nginx") === "ready" && <Group><Row icon={<Logo name="nginx" />} title={nginx.installed ? `Nginx ${nginx.version}` : "Nginx no está instalado"}
      text={nginx.running ? "En marcha" : "Parado"}><Button pending>{nginx.installed ? "Actualizar" : "Instalar"}</Button></Row></Group>}</>;
  }
  if (tab === "look") return <>
    <Block title="Tema"><Row title="Tema de la ventana" text="Sistema usa el mismo que tu equipo"><select aria-label="Tema" value={theme} onChange={event => setTheme(event.target.value)}>
      <option value="system">Sistema</option><option value="light">Claro</option><option value="dark">Oscuro</option></select></Row></Block>
    <Block title="Iconos del menú lateral"><Row title="Iconos en color"><Switch on={false} label="Iconos en color" /></Row>
      <Row title="Logotipos de Docker, Node y PHP"><Switch on={false} label="Logotipos" /></Row></Block>
    <Block title="Tamaño y aspecto"><Row title="Tamaño de la ventana"><Button pending>100 %</Button></Row><Row title="Cristal"><Switch on={false} label="Cristal" /></Row></Block></>;
  if (tab === "info") return <>
    <Group><dl><dt className="dim">Aplicación</dt><dd>{diagnostic?.appVersion ?? "—"}</dd><dt className="dim">Motor</dt><dd>{diagnostic?.engineVersion ?? "No detectado"}</dd>
      <dt className="dim">Ubicación</dt><dd>{diagnostic?.enginePath ?? "—"}</dd><dt className="dim">Sistema</dt>
      <dd>{diagnostic ? `${diagnostic.platform} · ${diagnostic.architecture}` : "—"}</dd></dl></Group>
    {diagnostic?.notices.map((text, index) => <p className="notice" key={index}>{text}</p>)}
    <Block title="Estado de la migración">{diagnostic?.capabilities.map(item => <Row key={item.id} title={capabilityNames[item.id] ?? item.id} text={item.reason}>
      <span className="dim small">{item.status === "connected" ? "Consulta conectada" : item.status === "partial" ? "Parcial" : "Pendiente"}</span></Row>)}</Block></>;
  const pending: Partial<Record<SettingsTab, [string, string][]>> = {
    vhosts: [["Fichero de vhosts", "Editar"], ["Fichero de hosts", "Editar"]], security: [["Barrera entre webs", "Configurar"], ["Webs permitidas", "Editar"]],
    admin: [["Usuario y contraseña de pruebas", "Cambiar"]], folders: [["Proyectos", "Abrir"], ["Copias de seguridad", "Abrir"], ["Registros", "Abrir"]],
  };
  return <Group>{pending[tab]?.map(([title, action]) => <Row key={title} title={title}><Button pending>{action}</Button></Row>)}</Group>;
}

export function Settings() {
  const { tab, go } = useApp();
  const current = tabs.find(item => item[0] === tab)!;
  return <><nav className="subnav" aria-label="Apartados de Configuración"><p className="section-label">Configuración</p>
    {tabs.map(([id, title, icon]) => <button type="button" key={id} aria-current={tab === id ? "page" : undefined}
      onClick={() => go("settings", id)}>{icon(16)}<span>{title}</span></button>)}</nav>
    <main key={tab}><div className="page"><PageHead icon={current[2](26)} title={current[1]} text={current[3]} /><Content /></div></main></>;
}
