import { useApp } from "../context";
import { Icon, Logo } from "../icons";
import { readGithub, readHosts, readNginx, readNode, type Host } from "../data";
import { Button, Dot, Empty, Group, PageHead, Row, Switch } from "../ui";
import { QueryState } from "./State";

export function Repositories() {
  const { store, go } = useApp();
  const github = readGithub(store);
  return <div className="page">
    <PageHead icon={<Logo name="github" size={26} mono />} title="Repositorios" text={github?.account ? `${github.account} en GitHub` : "Tus repositorios de GitHub"}
      actions={<Button icon={<Icon name="refresh" />} label="Volver a leer la lista" pending />} />
    <QueryState query="github" />
    {github && <Group><Row icon={<Logo name="github" mono />} title={github.on ? `Conectado como ${github.login}` : "Sin conectar a GitHub"}
      text={github.on ? "La lista de repositorios aún no está disponible en esta versión." : "Hace falta conectar una cuenta para ver los repositorios."}>
      <Button onClick={() => go("settings", "github")}>Configuración</Button></Row></Group>}</div>;
}

export function Node() {
  const { store, open, state } = useApp();
  return <div className="page">
    <PageHead title="Node.js" brand={<><img className="brand-light" src="/marca-node-claro.svg" alt="" height="34" />
      <img className="brand-dark" src="/marca-node-oscuro.svg" alt="" height="34" /></>}
      text="Proyectos hechos con Astro, Next, Nuxt, SvelteKit o Vite. Cada uno con su servidor en este equipo y con la versión de Node que pide." />
    <QueryState query="node" />
    {state("node") === "ready" && <Group>{!readNode(store).length && <Empty>Ningún proyecto de Node.</Empty>}
      {readNode(store).map(item => <Row key={item.folder} icon={<Dot on={item.running} />} title={item.folder}
        text={[item.kind, item.need && `Node ${item.need}`, item.running ? `en marcha (${item.mode}): ${item.url}` : !item.deps && "sin dependencias instaladas"].filter(Boolean).join(" · ")}>
        <Button icon={<Icon name="code" />} label="Abrir en VS Code" pending /><Button icon={<Icon name="folder" />} label="Abrir su carpeta" pending />
        <Button icon={<Logo name="log" />} label="Registro" pending />
        {item.running ? <><Button icon={<Logo name="globo" />} onClick={() => open(item.url)}>Abrir web</Button><Button icon={<Icon name="stop" />} pending>Parar</Button></>
          : <><Button icon={<Icon name="play" />} pending>Arrancar</Button><Button icon={<Icon name="gear" />} pending>Compilar</Button></>}
        <Button icon={<Logo name="cloudflare" />} pending>Túnel</Button></Row>)}</Group>}</div>;
}

export function Nginx() {
  const { store, open, state } = useApp();
  const nginx = readNginx(store);
  return <div className="page">
    <PageHead title="Nginx" brand={<img src="/marca-nginx.svg" alt="" height="26" />}
      text="Otro servidor web, aparte de Apache, para los proyectos que le añadas (Laravel, Symfony, PHP…)."
      actions={<Button primary icon={<Icon name="plus" />} pending>Añadir proyecto…</Button>} />
    <QueryState query="nginx" />
    {state("nginx") === "ready" && <><Group><Row icon={<Dot on={nginx.running} />} title={nginx.installed ? `Nginx ${nginx.version}` : "Nginx no está instalado"}
      text={nginx.running ? `En marcha en este equipo: puertos ${nginx.http} (http) y ${nginx.https} (https)` : nginx.installed ? "Parado" : undefined}>
      {nginx.installed ? <><Button icon={<Logo name="log" />} label="Registro" pending /><Button icon={<Icon name="refresh" />} label="Reiniciar" pending />
        <Button icon={<Icon name={nginx.running ? "stop" : "play"} />} pending>{nginx.running ? "Parar" : "Arrancar"}</Button></>
        : <Button pending>Instalar</Button>}</Row></Group>
      <h3>Proyectos</h3><Group>{!nginx.projects.length && <Empty>Ningún proyecto añadido.</Empty>}{nginx.projects.map(item => {
        const url = `https://${item.host}:${nginx.https}/`;
        return <Row key={item.host} icon={<Dot on={nginx.running && item.exists} />} title={item.folder} text={`${url} · ${item.root ? `sirve ${item.root}` : "sirve la carpeta entera"}`}>
          <Button icon={<Icon name="code" />} label="Abrir en VS Code" pending /><Button icon={<Icon name="folder" />} label="Abrir su carpeta" pending />
          <Button icon={<Logo name="globo" />} disabled={!nginx.running} onClick={() => open(url)}>Abrir web</Button>
          <Button icon={<Icon name="minus" />} pending>Quitar</Button></Row>;
      })}</Group></>}</div>;
}

function HostRow({ host }: { host: Host }) {
  const { open } = useApp();
  return <Row icon={host.prestashop ? <Logo name="prestashop" /> : <Icon name="globe" size={18} />} text={host.folder}
    title={<>{host.name} <span className="dim">{host.prestashop ? "PrestaShop" : host.custom ? "Proyecto nuevo" : ""}</span></>}>
    {host.fake && <Button onClick={() => open(`${host.https ? "https" : "http"}://${host.name}`)}>Abrir</Button>}
    <Switch on={host.fake} label={`Falsear ${host.name}`} /></Row>;
}

export function Hosts() {
  const { store, state } = useApp();
  const hosts = readHosts(store);
  const fake = hosts.filter(host => host.fake);
  const rest = hosts.filter(host => !host.fake);
  return <div className="page">
    <PageHead icon={<Icon name="globe" size={26} />} title="Dominios y hosts" text="Los dominios de los vhosts y los que se llevan a este equipo"
      actions={<Button icon={<Icon name="file" />} pending>Ver fichero de hosts</Button>} />
    <QueryState query="hosts" />
    {state("hosts") === "ready" && <><div className="columns">
      <section className="block"><div className="hero-head flat"><Dot on={fake.length > 0} /><h2 className="section-label">Dominios y hosts falseados</h2>
        <span className="dim small push">{fake.length} {fake.length === 1 ? "lleva" : "llevan"} a este equipo</span></div>
        <Group>{fake.length ? fake.map(host => <HostRow key={host.name} host={host} />) : <Empty>Ninguno.</Empty>}</Group></section>
      <section className="block"><h3>Nuevo proyecto con dominio falseado</h3><Group>
        <Row icon={<Icon name="globe" />} title="Dominio" text="El de producción"><Button pending>mitienda.com</Button></Row>
        <Row icon={<Icon name="folder" />} title="Carpeta" text="Una que ya existe o nueva"><Button pending>Elige una carpeta</Button></Row>
        <Row icon={<Logo name="mariadb" />} title="BBDD"><Button pending>Sin BBDD</Button></Row>
        <Row title=""><Button primary pending>Crear y falsear</Button></Row></Group></section></div>
      <h3>Dominios de los vhosts</h3><Group>{rest.length ? rest.map(host => <HostRow key={host.name} host={host} />) : <Empty>No hay más dominios.</Empty>}</Group></>}</div>;
}
