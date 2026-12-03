import { Fragment, useState } from "react";
import { useApp } from "../context";
import { Icon, Logo } from "../icons";
import { plural, readDocker, type Container } from "../data";
import { Button, Dot, Empty, Group, PageHead, Row, Search, Segmented, Stat, Switch } from "../ui";
import { QueryState } from "./State";

type View = "containers" | "images" | "volumes";

export function Docker() {
  const { store } = useApp();
  const docker = readDocker(store);
  const [view, setView] = useState<View>("containers");
  const [query, setQuery] = useState("");
  const [only, setOnly] = useState(false);
  const [expanded, setExpanded] = useState<string[]>([]);
  const text = query.trim().toLowerCase();
  const match = (...values: string[]) => !text || values.some(value => value.toLowerCase().includes(text));
  const up = docker.containers.filter(item => item.state === "running").length;
  const groups = new Map<string, Container[]>();
  for (const item of docker.containers) {
    if ((only && item.state !== "running") || !match(item.name, item.image, item.project)) continue;
    const key = item.project || item.name;
    groups.set(key, [...(groups.get(key) ?? []), item]);
  }
  // Un proyecto sin contenedores también se ve.
  if (!only) for (const project of docker.projects) {
    if (!docker.containers.some(item => item.project === project.slug) && match(project.slug, project.folder)) groups.set(project.slug, []);
  }
  const images = docker.images.filter(item => match(item.repo, item.tag));
  const volumes = docker.volumes.filter(item => match(item.name));
  const status = !docker.loaded ? undefined : !docker.ready ? docker.installed ? "Docker no está conectado" : "Docker no está instalado"
    : docker.desktop ? `Docker Desktop ${docker.version} · Windows, conectado por WSL` : `Docker ${docker.version} · sin root, con tu usuario`;

  const containersTable = !groups.size ? <Empty>No hay contenedores.</Empty> : <div className="table"><table>
    <thead><tr><th>Nombre</th><th>ID</th><th>Imagen</th><th>Puertos</th><th>Acciones</th></tr></thead>
    <tbody>{[...groups].map(([key, items]) => {
      const project = docker.projects.find(item => item.slug === key);
      const opened = expanded.includes(key);
      const running = items.some(item => item.state === "running");
      return <Fragment key={key}><tr><td><button type="button" className="expand" aria-expanded={opened}
        onClick={() => setExpanded(value => value.includes(key) ? value.filter(item => item !== key) : [...value, key])}><Icon name="chevron" />
        <span className="box-icon"><Logo name="docker" size={16} /></span>{project?.folder ?? key}{running && <Dot on />}</button></td><td />
        <td>{project ? <span className="chip">PHP {project.versions.join(" · ") || project.php}</span>
          : <span className="dim small">{plural(items.length, "contenedor", "contenedores")}</span>}</td>
        <td className="mono small">{project?.domain || "—"}</td>
        <td><div className="actions start">
          <Button icon={<span className={running ? "red" : "green"}><Icon name={running ? "stop" : "play"} /></span>} label={running ? "Parar" : "Arrancar"} pending />
          {project && <><Button icon={<Icon name="globe" />} label="Abrir web" pending /><Button icon={<Icon name="disk" />} label="Abrir phpMyAdmin" pending />
            <Button icon={<Icon name="key" />} label="Contraseña de la BBDD" pending /><Button icon={<Icon name="file" />} label="Ver registro" pending />
            <Button icon={<Icon name="trash" />} label="Borrar" pending /></>}</div></td></tr>
        {opened && items.map(item => <tr className="child" key={item.name}><td><div className="cell"><Dot on={item.state === "running"} />{item.name}</div></td>
          <td className="mono small dim">{item.id || "—"}</td><td className="small">{item.image}</td><td className="mono small">{item.ports || "—"}</td>
          <td className="dim small">{item.status}</td></tr>)}</Fragment>;
    })}</tbody></table></div>;
  const imagesTable = !images.length ? <Empty>No hay imágenes.</Empty> : <div className="table"><table>
    <thead><tr><th>Imagen</th><th>ID</th><th>Tamaño</th><th>Creada</th></tr></thead>
    <tbody>{images.map((item, index) => <tr key={index}><td>{item.repo}:{item.tag}</td><td className="mono small dim">{item.id}</td>
      <td>{item.size}</td><td className="dim">{item.created}</td></tr>)}</tbody></table></div>;
  const volumesTable = !volumes.length ? <Empty>No hay volúmenes.</Empty> : <div className="table"><table>
    <thead><tr><th>Volumen</th><th>Driver</th></tr></thead>
    <tbody>{volumes.map(item => <tr key={item.name}><td>{item.name}</td><td className="dim">{item.driver}</td></tr>)}</tbody></table></div>;

  return <div className="page">
    <PageHead title="Docker" brand={<img src="/marca-docker.svg" alt="" height="34" />} text={status}
      actions={<><Button icon={<span className="red"><Icon name="stop" /></span>} pending>Parar Nexum</Button>
        <Button primary icon={<Icon name="plus" />} pending>Proyecto en Docker…</Button></>} />
    <QueryState query="docker" />
    {docker.loaded && <>
      {docker.web && <Group><Row icon={<Dot on={docker.web.running} />} title={docker.web.running ? "Apache de Docker en marcha" : "Apache de Docker parado"}
        text={`En ${docker.web.ip} (http ${docker.web.http}, https ${docker.web.https})`}><Button pending>{docker.web.running ? "Parar" : "Arrancar"}</Button></Row></Group>}
      <div className="stats"><Stat title="Uso de CPU de los contenedores" value="—" text="Aún no disponible" />
        <Stat title="Memoria de los contenedores" value="—" text="Aún no disponible" />
        <Stat title="En marcha" value={`${up} de ${docker.containers.length}`} fraction={docker.containers.length ? up / docker.containers.length : 0}
          text={plural(docker.projects.length, "proyecto", "proyectos")} /></div>
      <div className="toolbar"><Segmented label="Qué ver" value={view} onChange={setView}
        options={[["containers", "Contenedores"], ["images", "Imágenes"], ["volumes", "Volúmenes"]]} />
        <span className="spacer" /><Search value={query} onChange={setQuery} label="Buscar" />
        {view === "containers" && <><span className="dim small">Solo en marcha</span><Switch on={only} label="Solo en marcha" onChange={setOnly} /></>}</div>
      <Group>{view === "containers" ? containersTable : view === "images" ? imagesTable : volumesTable}</Group>
    </>}
  </div>;
}
