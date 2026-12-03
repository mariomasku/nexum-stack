import { Fragment, useState, type FormEvent } from "react";
import { useApp } from "../context";
import { Icon, Logo } from "../icons";
import { date, linkOf, plural, projectPairs, versionName } from "../data";
import { Button, Dialog, Dot, Empty, Group, PageHead, Search, Stat, Switch, Tag } from "../ui";
import { QueryState } from "./State";

export function Databases() {
  const { stack, projects, busy, run, native, open, ready, load } = useApp();
  const [query, setQuery] = useState("");
  const [only, setOnly] = useState(false);
  const [expanded, setExpanded] = useState<string[]>([]);
  const [name, setName] = useState<string | null>(null);
  const active = stack.versions.find(version => version.folder === stack.active);
  const own = stack.databases.filter(db => stack.versions.some(version => version.folder === db.version && version.owner === db.version));
  const latest = own.reduce<(typeof own)[number] | null>((best, db) => db.changed > (best?.changed ?? 0) ? db : best, null);
  const used = projects.current ? projectPairs(stack, projects, projects.current).find(pair => pair.version.folder === stack.active)?.db : undefined;
  const text = query.trim().toLowerCase();
  const projectOf = (db: string, version: string) => {
    const linked = linkOf(projects, db, version);
    if (linked !== undefined) return linked;
    const users = projects.list.filter(project => project.db === db);
    return users.length === 1 ? users[0].name : "";
  };
  const shown = stack.versions.filter(version => !only || version.folder === stack.active).map(version => {
    const all = version.owner === version.folder ? own.filter(db => db.version === version.folder) : [];
    return { version, all, list: all.filter(db => !text || db.name.toLowerCase().includes(text)
      || projectOf(db.name, version.folder).toLowerCase().includes(text)) };
  }).filter(group => !text || group.list.length);
  function toggle(folder: string) {
    setExpanded(value => value.includes(folder) ? value.filter(item => item !== folder) : [...value, folder]);
  }
  function create(event: FormEvent) {
    event.preventDefault();
    if (name) run({ type: "createDatabase", name });
    setName(null);
  }
  return <div className="page">
    <PageHead title="Bases de datos" text="Cada versión con su MariaDB y sus BBDD (sin las del sistema)" actions={<>
      <Button icon={<Logo name="phpmyadmin" size={16} />} disabled={!active || !stack.running} pending={native} onClick={() => open("http://127.0.0.1/phpmyadmin/")}>phpMyAdmin</Button>
      <Button primary icon={<Icon name="plus" />} disabled={busy || !ready || !active} pending={native} onClick={() => setName("")}>Nueva BBDD…</Button></>} />
    <QueryState query="versions" />
    {native && <p className="notice">El motor de Windows aún no lee las bases de datos.</p>}
    <div className="stats">
      <Stat title="BBDD" value={native ? "—" : String(own.length)} text={native ? "" : plural(new Set(own.map(db => db.version)).size, "versión", "versiones")} />
      <Stat title="En la versión activa" value={active && !native ? String(own.filter(db => db.version === active.owner).length) : "—"}
        text={active ? `${versionName(active.folder, native)} · MariaDB ${active.mariadb}` : "ninguna activa"} />
      <Stat title="La última que ha cambiado" value={latest?.name ?? "—"} text={latest ? `${versionName(latest.version, native)} · ${date(latest.changed)}` : ""} />
      <Stat title="Ocupan las BBDD" value="—" text="Aún no disponible" /></div>
    <section className="sunken"><div className="toolbar"><Icon name="send" /><strong>Subir o actualizar una BBDD</strong>
      {active && <span className="dim small">en {versionName(active.folder, native)} · MariaDB {active.mariadb}</span>}</div>
      <div className="import"><div className="block"><span className="dim small">FICHERO SQL</span><Button pending>Elegir…</Button></div>
        <div className="block"><span className="dim small">BBDD DE DESTINO</span><Button pending>Elige una BBDD</Button></div>
        <div className="block"><span className="dim small">PROYECTO (OPCIONAL)</span><Button pending>Ninguno</Button></div>
        <Button primary pending>Cargar</Button></div></section>
    <div className="toolbar"><Search value={query} onChange={setQuery} label="Buscar una BBDD o su proyecto" /><span className="spacer" />
      <span className="dim small">Solo la versión activa</span><Switch on={only} label="Solo la versión activa" onChange={setOnly} /></div>
    <Group>{!shown.length ? <Empty>{text ? `Ninguna BBDD con «${query}»` : "No hay versiones con BBDD"}</Empty> : <div className="table"><table>
      <thead><tr><th>Nombre</th><th>Proyecto</th><th>Tamaño</th><th>Cambiada</th><th>Acciones</th></tr></thead>
      <tbody>{shown.map(({ version, all, list }) => {
        const opened = !!text || expanded.includes(version.folder);
        const isActive = version.folder === stack.active;
        const marked = all.filter(db => stack.marks.has(`${version.folder}|${db.name}`)).length;
        return <Fragment key={version.folder}><tr>
          <td><button type="button" className="expand" aria-expanded={opened} onClick={() => toggle(version.folder)}>
            <Icon name="chevron" /><span className="box-icon"><Logo name="mariadb" size={14} /></span>
            <span className="mono">{versionName(version.folder, native)}</span>{isActive && <Tag tone="blue">Activa</Tag>}</button></td>
          <td className="dim small">PHP {version.php} · MariaDB {version.mariadb}</td><td className="dim">—</td>
          <td className="dim small">{native ? "—" : version.owner === version.folder ? plural(all.length, "BBDD", "BBDD")
            : `usa las de ${versionName(version.owner, native)}`}{marked > 0 && ` · ${marked} para borrar`}</td>
          <td>{isActive && <div className="actions start">
            <Button icon={<Icon name="disk" />} label="Abrir phpMyAdmin" disabled={!stack.running} pending={native} onClick={() => open("http://127.0.0.1/phpmyadmin/")} />
            <Button icon={<Icon name="plus" />} label="Crear una BBDD vacía aquí" disabled={busy} pending={native} onClick={() => setName("")} /></div>}</td></tr>
          {opened && list.map(db => {
            const project = projectOf(db.name, version.folder);
            return <tr className="child" key={db.name}><td><div className="cell"><Dot on={isActive && db.name === used} />
              {db.name.startsWith("wp_") && <Logo name="wordpress" size={14} />}{db.name.startsWith("ps_") && <Logo name="prestashop" size={14} />}
              <span className="mono small">{db.name}</span>{stack.marks.has(`${version.folder}|${db.name}`) && <Tag tone="red">Para borrar</Tag>}</div></td>
              <td className="small">{project || "—"}</td><td className="dim">—</td>
              <td className="mono small">{db.changed ? `${date(db.changed)}${db.imported ? " · importada" : ""}` : "—"}</td>
              <td><div className="actions start"><Button icon={<Icon name="copy" />} label="Copiar en otra versión" pending />
                <Button icon={<Icon name="file" />} label="Descargar" pending />
                <Button icon={<Icon name="folder" />} label="Cargar su proyecto" disabled={busy || !project} pending={native}
                  onClick={() => load(project, db.name, version.folder)} />
                <Button icon={<Icon name="trash" />} label="Borrar la BBDD" pending /></div></td></tr>;
          })}</Fragment>;
      })}</tbody></table></div>}</Group>
    {name !== null && <Dialog title="Nueva base de datos" onClose={() => setName(null)}><form onSubmit={create}>
      <label className="field">Nombre<input autoFocus required maxLength={64} pattern="[A-Za-z0-9_][A-Za-z0-9_\-]*" value={name} placeholder="nombre_base"
        onChange={event => setName(event.target.value)} /></label>
      <div className="actions"><Button onClick={() => setName(null)}>Cancelar</Button><Button primary type="submit" disabled={busy}>Crear base</Button></div></form></Dialog>}
  </div>;
}
