import { useState } from "react";
import { useApp } from "../context";
import { Icon, KindIcon, Logo } from "../icons";
import { plural, projectPairs, readDocker, readHosts, shortPhp, versionName } from "../data";
import { Button, Dot, Empty, Group, Menu, Search, Switch, Tag } from "../ui";
import { QueryState } from "./State";

const kinds: Record<string, string> = { wp: "WordPress", ps: "PrestaShop" };

export function Projects() {
  const { projects, stack, store, busy, native, run, open, load, go } = useApp();
  const [query, setQuery] = useState("");
  const [filter, setFilter] = useState("all");
  const docker = readDocker(store);
  const loaded = projects.current;
  const hosts = loaded ? readHosts(store).filter(host => host.folder === loaded.name && !host.name.toLowerCase().endsWith(".local")) : [];
  const pairs = loaded ? projectPairs(stack, projects, loaded) : [];
  const current = pairs.find(pair => pair.version.folder === stack.active) ?? pairs[0];
  const text = query.trim().toLowerCase();
  const list = projects.list.filter(project => (filter === "all" || project.kind === (filter === "other" ? "" : filter))
    && (!text || [project.name, project.db, ...projectPairs(stack, projects, project).map(pair => pair.db)]
      .some(value => value.toLowerCase().includes(text))));

  return <div className="page">
    <div className="hero-head"><Dot on={!!loaded} /><span className="section-label">{loaded ? "Proyecto cargado" : "Ningún proyecto cargado"}</span>
      {loaded && <span className="dim small push">{stack.mail?.on && stack.mail.installed ? "su correo va a Mailpit · " : ""}en {projects.link}</span>}</div>
    <section className="card" aria-label="Proyecto cargado">{!loaded ? <p className="dim">Elige un proyecto de la lista para cargarlo.</p> : <>
      <div className="hero-top"><KindIcon kind={loaded.kind} size={48} />
        <div className="hero-name"><h2>{loaded.name}</h2>{kinds[loaded.kind] && <Tag>{kinds[loaded.kind]}</Tag>}</div>
        <div className="sunken selectors">
          <span /><label className="dim small" htmlFor="environment">Entorno (versión de PHP)</label><span className="dim small">BBDD</span><span />
          <Button icon={<Icon name="plus" />} label="Añadir entorno" pending />
          <select id="environment" value={current?.version.folder ?? ""} disabled={busy || !pairs.length || native}
            onChange={event => load(loaded.name, pairs.find(pair => pair.version.folder === event.target.value)?.db, event.target.value)}>
            {!pairs.length && <option value="">Sin entornos</option>}
            {pairs.map(pair => <option key={`${pair.version.folder}|${pair.db}`} value={pair.version.folder}>
              PHP {pair.version.php} · {versionName(pair.version.folder, native)}</option>)}
          </select>
          <span className="mono">{(current?.db ?? loaded.db) || "—"}</span>
          <Button icon={<Icon name="link" />} label="Opciones de la BBDD" pending /></div></div>
      <div className="hero-actions"><div className="buttons">
        <Button icon={<Logo name="globo" />} disabled={!projects.web} onClick={() => open(projects.web)}>Abrir web</Button>
        <Button icon={<Icon name="code" />} pending>VS Code</Button>
        <Button icon={<Logo name="phpmyadmin" />} disabled={!current || !stack.running || !stack.phpMyAdminUrl}
          onClick={() => open(stack.phpMyAdminUrl)}>phpMyAdmin</Button>
        {loaded.kind && <Button icon={<KindIcon kind={loaded.kind} />} pending>Panel</Button>}
        <Button icon={<Logo name="docker" />} pending>Docker</Button>
        <Button icon={<Logo name="cloudflare" />} pending>Compartir</Button>
        <Button icon={<Logo name="log" />} pending>Log</Button>
        <Button icon={<Logo name="actualizar" />} pending>Actualizar</Button>
        <Button icon={<Icon name="eject" />} label="Desmontar el proyecto" disabled={busy} pending={native} onClick={() => run({ type: "unloadProject" })} /></div>
        {hosts.map(host => <div className="host" key={host.name}><div>{host.fake ? "Host falseado" : "Falsear Host"}<p className="dim small">{host.name}</p></div>
          <Switch on={host.fake} label={`Falsear ${host.name}`} /></div>)}
        <Menu label={`Más acciones de ${loaded.name}`} entries={[
          { label: "Vaciar caché", icon: "broom", disabled: busy, onClick: native ? undefined : () => run({ type: "clearCache", folder: loaded.name }) },
          { label: "Abrir su carpeta", icon: "folder" },
          { label: "Túnel de Cloudflare", icon: "tunnel", onClick: () => go("settings", "tunnel") }]} /></div>
    </>}</section>
    <div className="toolbar"><h2>Proyectos</h2><span className="spacer" /><Search value={query} onChange={setQuery} label="Buscar proyecto" />
      <select aria-label="Tipo de proyecto" value={filter} onChange={event => setFilter(event.target.value)}>
        <option value="all">Todos</option><option value="wp">WordPress</option><option value="ps">PrestaShop</option><option value="other">Otros</option></select>
      <Button primary icon={<Icon name="plus" />} pending>Nuevo proyecto…</Button></div>
    <QueryState query="projects" />
    {projects.loaded && <><Group>{!list.length ? <Empty>{projects.list.length ? "Ningún proyecto coincide." : "No hay proyectos."}</Empty> : <div className="table"><table>
      <thead><tr><th>Proyecto</th><th>Tamaño</th><th>BBDD</th><th>Versiones</th><th><span className="sr-only">Acciones</span></th></tr></thead>
      <tbody>{list.map(project => {
        const own = projectPairs(stack, projects, project);
        const target = own.find(pair => pair.version.folder === stack.active) ?? own[0];
        const isLoaded = project.name === loaded?.name;
        return <tr key={project.name} className={isLoaded ? "loaded" : ""}>
          <td><div className="cell"><KindIcon kind={project.kind} />{project.name}</div></td>
          <td className="mono small dim">—</td>
          <td className="mono small dim">{own[0]?.db || project.db || "sin BBDD"}</td>
          <td><div className="chips">{own.map(pair => <span className="chip mono" key={`${pair.version.folder}|${pair.db}`}
            title={`${versionName(pair.version.folder, native)} · ${pair.db}`}>{shortPhp(pair.version.php)}</span>)}
            {docker.projects.filter(item => item.folder === project.name).map(item =>
              <span className="chip docker mono" key={item.slug}><Logo name="docker" size={13} />Docker {item.php}</span>)}</div></td>
          <td><div className="actions">{isLoaded ? <Tag tone="blue">Cargado</Tag> : <>
            <Button primary className="on-hover" disabled={busy} pending={native}
              onClick={() => load(project.name, target?.db ?? project.db, target?.version.folder)}>Cargar</Button>
            <Menu className="button square on-hover" label={`Más acciones de ${project.name}`} entries={[
              { label: "Vaciar caché", icon: "broom", disabled: busy, onClick: native ? undefined : () => run({ type: "clearCache", folder: project.name }) },
              { label: "Montar en Docker" }, { label: "Abrir su carpeta", icon: "folder" }]} /></>}</div></td></tr>;
      })}</tbody></table></div>}</Group><p className="dim small">{plural(projects.list.length, "proyecto", "proyectos")}</p></>}
  </div>;
}
