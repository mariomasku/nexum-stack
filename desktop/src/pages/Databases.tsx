import { Fragment, useState, type FormEvent } from "react";
import { useApp } from "../context";
import { Icon, Logo } from "../icons";
import { date, linkOf, plural, projectPairs, rows, versionName } from "../data";
import { Button, Dialog, Dot, Empty, Group, PageHead, Search, Stat, Switch, Tag } from "../ui";
import { QueryState } from "./State";
import { api, errorText } from "../api";

export function Databases() {
  const { stack, store, projects, services, state, busy, run, native, open, ready, load } = useApp();
  const [query, setQuery] = useState("");
  const [only, setOnly] = useState(false);
  const [expanded, setExpanded] = useState<string[]>([]);
  const [name, setName] = useState<string | null>(null);
  const [backup, setBackup] = useState<{ version: string; name: string } | null>(null);
  const [sqlFile, setSqlFile] = useState("");
  const [importTarget, setImportTarget] = useState<{ version: string; name: string } | null>(null);
  const [importReview, setImportReview] = useState<{ version: string; name: string; path: string; folder?: string } | null>(null);
  const [importFolder, setImportFolder] = useState("");
  const [selecting, setSelecting] = useState(false);
  const [fileError, setFileError] = useState("");
  const [recovery, setRecovery] = useState<{ backup: string; name: string; version: string; restore: boolean; deleted?: boolean } | null>(null);
  const [deleteReview, setDeleteReview] = useState<{ version: string; name: string; confirmation: string } | null>(null);
  const [exportReview, setExportReview] = useState<{ version: string; name: string; path: string } | null>(null);
  const [copyReview, setCopyReview] = useState<{ version: string; name: string; target: string } | null>(null);
  const active = stack.versions.find(version => version.folder === stack.active);
  const phpMyAdmin = stack.phpMyAdminUrl;
  const databaseRunning = services.some(service => service.name === "mariadb" && service.running);
  const canCreate = ready && !!active && (!native || (!!active.managed && databaseRunning));
  const known = !native || (state("databases") === "ready" && !!active?.managed && databaseRunning);
  const recoveries = native ? [...rows(store.databases, "R", 4), ...rows(store.databases, "E", 4)]
    .filter(row => row.fields[3] === stack.active) : [];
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
    if (name && canCreate && !busy) run({ type: "createDatabase", name });
    else return;
    setName(null);
  }
  async function selectSql() {
    setSelecting(true);
    setFileError("");
    try {
      const path = await api.selectSql();
      if (path) setSqlFile(path);
    } catch (error) {
      setFileError(errorText(error));
    } finally {
      setSelecting(false);
    }
  }
  async function selectExport(version: string, name: string) {
    if (busy || selecting) return;
    setSelecting(true);
    setFileError("");
    try {
      const path = await api.selectSqlExport();
      if (path) setExportReview({ version, name, path });
    } catch (error) {
      setFileError(errorText(error));
    } finally {
      setSelecting(false);
    }
  }
  return <div className="page">
    <PageHead title="Bases de datos" text="Cada versión con su MariaDB y sus BBDD (sin las del sistema)" actions={<>
      <Button icon={<Logo name="phpmyadmin" size={16} />} disabled={!active || !stack.running || !phpMyAdmin}
        onClick={() => open(phpMyAdmin)}>phpMyAdmin</Button>
      <Button primary icon={<Icon name="plus" />} disabled={busy || !canCreate} onClick={() => setName("")}>Nueva BBDD…</Button></>} />
    <QueryState query="versions" />
    {native && <QueryState query="databases" />}
    {!!recoveries.length && <section className="sunken">
      <h3>Recuperación SQL</h3>
      <Group>{recoveries.map(({ kind, fields: [backup, name, status, version] }) => <div className="block" key={backup}>
        <strong>{name}</strong><span className="dim small">{kind === "E" ? "Copia previa al borrado" : status === "deleting"
          ? "Borrado interrumpido: revisar estado" : "Operación pendiente de revisión"}</span>
        <div className="actions">
          <Button disabled={busy || !known} onClick={() => setRecovery({ backup, name, version, restore: true, deleted: kind === "E" })}>Restaurar copia previa…</Button>
          <Button disabled={busy || !known} onClick={() => setRecovery({ backup, name, version, restore: false, deleted: kind === "E" })}>
            {kind === "E" ? "Ocultar aviso de copia…" : "Conservar estado actual…"}</Button>
        </div>
      </div>)}</Group>
    </section>}
    {native && active?.managed && !phpMyAdmin && <p className="dim">Instala phpMyAdmin desde Versiones de PHP › Componentes.</p>}
    <div className="stats">
      <Stat title={native ? "BBDD de la pila activa" : "BBDD"} value={known ? String(own.length) : "—"} text={native ? "" : plural(new Set(own.map(db => db.version)).size, "versión", "versiones")} />
      <Stat title="En la versión activa" value={active && known ? String(own.filter(db => db.version === active.owner).length) : "—"}
        text={active ? `${versionName(active.folder, native)} · MariaDB ${active.mariadb}` : "ninguna activa"} />
      <Stat title="La última que ha cambiado" value={latest?.name ?? "—"} text={latest ? `${versionName(latest.version, native)} · ${date(latest.changed)}` : ""} />
      <Stat title="Ocupan las BBDD" value="—" text="Aún no disponible" /></div>
    <section className="sunken"><div className="toolbar"><Icon name="send" /><strong>Subir o actualizar una BBDD</strong>
      {active && <span className="dim small">en {versionName(active.folder, native)} · MariaDB {active.mariadb}</span>}</div>
      <div className="import"><div className="block"><span className="dim small">FICHERO SQL</span>
        <Button pending={!native} disabled={busy || selecting} onClick={() => void selectSql()}>Elegir…</Button>
        {native && sqlFile && <span className="dim small" title={sqlFile}>{sqlFile.split(/[\\/]/).at(-1)}</span>}</div>
        <div className="block"><span className="dim small">BBDD DE DESTINO</span>
          {native ? <select aria-label="Base de destino" disabled={busy || !known} value={importTarget?.version === stack.active ? importTarget.name : ""}
            onChange={event => setImportTarget(event.target.value ? { version: stack.active, name: event.target.value } : null)}>
            <option value="">Elige una BBDD</option>
            {own.filter(db => db.version === stack.active).map(db => <option key={db.name} value={db.name}>{db.name}</option>)}
          </select> : <Button pending>Elige una BBDD</Button>}</div>
        <div className="block"><span className="dim small">PROYECTO (OPCIONAL)</span>
          {native ? <select aria-label="Proyecto de la importación" disabled={busy || selecting} value={importFolder}
            onChange={event => setImportFolder(event.target.value)}>
            <option value="">Conservar asociación actual</option>
            {projects.list.map(project => <option key={project.name} value={project.name}>{project.name}</option>)}
          </select> : <Button pending>Ninguno</Button>}</div>
        <Button primary pending={!native} disabled={busy || selecting || !known || !sqlFile || !importTarget
            || importTarget.version !== stack.active} onClick={() => {
          if (importTarget) setImportReview({ ...importTarget, path: sqlFile, folder: importFolder || undefined });
        }}>Cargar</Button></div>
        {fileError && <p className="notice error" role="alert">{fileError}</p>}
      </section>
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
          <td className="dim small">{native ? (isActive && known ? plural(all.length, "BBDD", "BBDD") : "Sin consultar") : version.owner === version.folder ? plural(all.length, "BBDD", "BBDD")
            : `usa las de ${versionName(version.owner, native)}`}{marked > 0 && ` · ${marked} para borrar`}</td>
          <td>{isActive && <div className="actions start">
            <Button icon={<Icon name="disk" />} label="Abrir phpMyAdmin" disabled={!stack.running || !phpMyAdmin}
              onClick={() => open(phpMyAdmin)} />
            <Button icon={<Icon name="plus" />} label="Crear una BBDD vacía aquí" disabled={busy || !canCreate} onClick={() => setName("")} /></div>}</td></tr>
          {opened && list.map(db => {
            const project = projectOf(db.name, version.folder);
            return <tr className="child" key={db.name}><td><div className="cell"><Dot on={isActive && db.name === used} />
              {db.name.startsWith("wp_") && <Logo name="wordpress" size={14} />}{db.name.startsWith("ps_") && <Logo name="prestashop" size={14} />}
              <span className="mono small">{db.name}</span>{stack.marks.has(`${version.folder}|${db.name}`) && <Tag tone="red">Para borrar</Tag>}</div></td>
              <td className="small">{project || "—"}</td><td className="dim">—</td>
              <td className="mono small">{db.changed ? `${date(db.changed)}${db.imported ? " · importada" : ""}` : "—"}</td>
              <td><div className="actions start"><Button icon={<Icon name="copy" />} label={native ? "Duplicar base" : "Copiar en otra versión"}
                  pending={!native} disabled={busy || !known || !isActive}
                  onClick={() => setCopyReview({ version: version.folder, name: db.name, target: "" })} />
                {native && <Button icon={<Icon name="send" />} label="Exportar SQL a un archivo nuevo"
                  disabled={busy || selecting || !known || !isActive}
                  onClick={() => void selectExport(version.folder, db.name)} />}
                <Button icon={<Icon name="file" />} label={native ? "Crear copia SQL" : "Descargar"}
                  pending={!native} disabled={busy || !known || !isActive}
                  onClick={() => setBackup({ version: version.folder, name: db.name })} />
                <Button icon={<Icon name="folder" />} label="Cargar su proyecto" disabled={busy || !project} pending={native}
                  onClick={() => load(project, db.name, version.folder)} />
                {native && <Switch on={stack.marks.has(`${version.folder}|${db.name}`)} label={`Marcar ${db.name} para borrar`}
                  disabled={busy || !known || !isActive} onChange={() => run({ type: "markDatabase", version: version.folder,
                    name: db.name, marked: !stack.marks.has(`${version.folder}|${db.name}`) })} />}
                <Button icon={<Icon name="trash" />} label="Borrar la BBDD" pending={!native}
                  disabled={busy || !known || !isActive}
                  onClick={() => setDeleteReview({ version: version.folder, name: db.name, confirmation: "" })} /></div></td></tr>;
          })}</Fragment>;
      })}</tbody></table></div>}</Group>
    {deleteReview && <Dialog title="Borrar base de datos" onClose={() => setDeleteReview(null)}>
      <form onSubmit={event => {
        event.preventDefault();
        if (busy || !known || deleteReview.version !== stack.active || deleteReview.confirmation !== deleteReview.name) return;
        run({ type: "deleteDatabase", ...deleteReview });
        setDeleteReview(null);
      }}>
        <p>Se eliminará la base <strong>{deleteReview.name}</strong> de
          <strong> {versionName(deleteReview.version, native)}</strong>, incluyendo todos sus datos y objetos.</p>
        <p>Primero se guardará una copia SQL privada. Si la copia falla, no se borrará la base.
          MariaDB bloqueará escrituras mientras genera el volcado.</p>
        <p>Detén las escrituras del proyecto antes de continuar. Los cambios posteriores al volcado no estarán en la copia.</p>
        {projectOf(deleteReview.name, deleteReview.version) && <p className="notice">
          Proyecto asociado: <strong>{projectOf(deleteReview.name, deleteReview.version)}</strong>.
          Podría dejar de funcionar al borrar su base.</p>}
        <p>Los archivos, ajustes y asociación del proyecto se conservarán. La copia aparecerá en Recuperación SQL.</p>
        <label className="field">Escribe el nombre exacto de la base para confirmar
          <input autoFocus required autoComplete="off" value={deleteReview.confirmation}
            onChange={event => setDeleteReview({ ...deleteReview, confirmation: event.target.value })} /></label>
        <div className="actions"><Button onClick={() => setDeleteReview(null)}>Cancelar</Button>
          <Button primary type="submit" disabled={busy || !known || deleteReview.version !== stack.active
            || deleteReview.confirmation !== deleteReview.name}>Crear copia y borrar base</Button></div>
      </form>
    </Dialog>}
    {exportReview && <Dialog title="Exportar SQL" onClose={() => setExportReview(null)}>
      <p>Se exportará <strong>{exportReview.name}</strong> de la pila
        <strong> {versionName(exportReview.version, native)}</strong> al archivo nuevo:</p>
      <p className="mono small">{exportReview.path}</p>
      <p>MariaDB bloqueará escrituras durante el volcado. Se conservará además una copia privada en la pila.</p>
      <div className="actions"><Button onClick={() => setExportReview(null)}>Cancelar</Button>
        <Button primary disabled={busy || !known || exportReview.version !== stack.active} onClick={() => {
          run({ type: "exportDatabase", ...exportReview });
          setExportReview(null);
        }}>Exportar SQL</Button></div>
    </Dialog>}
    {copyReview && <Dialog title="Duplicar base en la pila activa" onClose={() => setCopyReview(null)}>
      <form onSubmit={event => {
        event.preventDefault();
        if (busy || !known || copyReview.version !== stack.active || !copyReview.target.trim()) return;
        run({ type: "copyDatabase", ...copyReview, target: copyReview.target.trim() });
        setCopyReview(null);
      }}>
        <p>Se creará una base nueva a partir de <strong>{copyReview.name}</strong> en
          <strong> {versionName(copyReview.version, native)}</strong>.</p>
        <label className="field">Nombre nuevo<input autoFocus required maxLength={64}
          pattern="[A-Za-z0-9_][A-Za-z0-9_\-]*" value={copyReview.target}
          onChange={event => setCopyReview({ ...copyReview, target: event.target.value })} /></label>
        <p>Se guardará un volcado privado del origen. MariaDB bloqueará escrituras mientras lo genera.
          Si la carga falla, el destino nuevo quedará disponible para revisión.</p>
        <p className="dim small">Los objetos con DEFINER pueden requerir tratamiento adicional.</p>
        <div className="actions"><Button onClick={() => setCopyReview(null)}>Cancelar</Button>
          <Button primary type="submit" disabled={busy || !known || copyReview.version !== stack.active}>Crear copia</Button></div>
      </form>
    </Dialog>}
    {name !== null && <Dialog title="Nueva base de datos" onClose={() => setName(null)}><form onSubmit={create}>
      <label className="field">Nombre<input autoFocus required maxLength={64} pattern="[A-Za-z0-9_][A-Za-z0-9_\-]*" value={name} placeholder="nombre_base"
        onChange={event => setName(event.target.value)} /></label>
      <div className="actions"><Button onClick={() => setName(null)}>Cancelar</Button><Button primary type="submit" disabled={busy || !canCreate}>Crear base</Button></div></form></Dialog>}
    {backup && <Dialog title="Crear copia SQL" onClose={() => setBackup(null)}>
      <p>Se copiará <strong>{backup.name}</strong> de la pila <strong>{versionName(backup.version, native)}</strong>,
        incluyendo datos, rutinas, eventos y triggers.</p>
      <p>MariaDB bloqueará las escrituras mientras genera el volcado. La copia se guardará en la carpeta privada
        <code> backups </code> de la pila. La tarea indicará la ruta al terminar.</p>
      <div className="actions"><Button onClick={() => setBackup(null)}>Cancelar</Button>
        <Button primary disabled={busy || !known || !databaseRunning || backup.version !== stack.active}
          onClick={() => {
            run({ type: "backupDatabase", version: backup.version, name: backup.name });
            setBackup(null);
          }}>Crear copia</Button></div>
    </Dialog>}
    {importReview && <Dialog title="Confirmar importación SQL" onClose={() => setImportReview(null)}>
      <p>Se reemplazará el contenido completo de <strong>{importReview.name}</strong> en
        <strong> {versionName(importReview.version, native)}</strong> con el fichero seleccionado.</p>
      <p className="dim small">{importReview.path}</p>
      {importReview.folder && <p>La base quedará asociada al proyecto <strong>{importReview.folder}</strong> en Nexum.
        Los ajustes de conexión de WordPress/PrestaShop siguen pendientes.</p>}
      <p>Primero se guardará una copia SQL privada. Si la importación falla, Nexum intentará
        restaurar esa copia. Un cierre forzado o un fallo de restauración requerirá recuperación.</p>
      <p className="dim small">El volcado debe contener únicamente objetos de esta base. Admite .sql, .sql.gz y ZIP con un único SQL.
        La descompresión admite hasta 32 GiB.
        Las escrituras se bloquean durante la copia previa.</p>
      <div className="actions"><Button onClick={() => setImportReview(null)}>Cancelar</Button>
        <Button primary disabled={busy || !known || !databaseRunning || importReview.version !== stack.active}
          onClick={() => {
            run({ type: "importDatabase", version: importReview.version, name: importReview.name, path: importReview.path, folder: importReview.folder });
            setImportReview(null);
          }}>Crear copia e importar</Button></div>
    </Dialog>}
    {recovery && <Dialog title={recovery.restore ? "Restaurar copia previa" : recovery.deleted ? "Ocultar aviso de copia" : "Conservar estado actual"} onClose={() => setRecovery(null)}>
      {recovery.restore ? <>
        <p>Se reemplazará el contenido de <strong>{recovery.name}</strong> en
          <strong> {versionName(recovery.version, native)}</strong> con la copia SQL seleccionada.
          Si la base fue borrada, se creará de nuevo.</p>
        <p>Si la base todavía existe, primero se guardará una copia de su estado actual.
          La restauración puede bloquear escrituras mientras se genera esa copia.</p>
      </> : recovery.deleted ? <p>Se ocultará este aviso de copia de <strong>{recovery.name}</strong>.
        El archivo SQL se conserva y no se modifica ninguna base de datos.</p>
        : <p>Se conservará el estado actual de <strong>{recovery.name}</strong> y se retirarán
          la cuenta y las credenciales temporales si existen. Comprueba los datos antes de confirmar.
          Una operación interrumpida puede haber dejado la base incompleta o borrada.</p>}
      <p className="dim small">La copia original se conserva en <code>backups/{recovery.backup}</code> dentro de esta pila.</p>
      <div className="actions"><Button onClick={() => setRecovery(null)}>Cancelar</Button>
        <Button primary disabled={busy || !known || recovery.version !== stack.active} onClick={() => {
          run({ type: "recoverDatabase", version: recovery.version, backup: recovery.backup, restore: recovery.restore });
          setRecovery(null);
        }}>{recovery.restore ? "Crear copia y restaurar" : recovery.deleted ? "Ocultar aviso y conservar SQL" : "Conservar estado y resolver"}</Button></div>
    </Dialog>}
  </div>;
}
