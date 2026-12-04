import { useState } from "react";
import { useApp } from "../context";
import { Icon, Logo } from "../icons";
import { versionName } from "../data";
import { Button, Dialog, Dot, Empty, Group, Menu, PageHead, Tag } from "../ui";
import { QueryState } from "./State";
import { InstallVersions } from "./InstallVersions";
import { readVersionCatalog, supportLabel } from "../versionCatalog";

export function Versions() {
  const { stack, busy, run, native, ready, store, diagnostic } = useApp();
  const [components, setComponents] = useState(false);
  const [install, setInstall] = useState(false);
  const [update, setUpdate] = useState<string | null>(null);
  const [installPma, setInstallPma] = useState<string | null>(null);
  const [installPerl, setInstallPerl] = useState<string | null>(null);
  const [installFtp, setInstallFtp] = useState<string | null>(null);
  const catalog = readVersionCatalog(store, diagnostic?.platform);
  return <div className="page">
    <PageHead icon={<Logo name="php" size={34} />} title="Versiones de PHP" text="Cada versión con su Apache, MariaDB y sus propias BBDD" actions={<>
      <Button icon={<Logo name="apache" size={16} />} onClick={() => setComponents(true)}>Componentes</Button>
      <Button primary icon={<Icon name="plus" />} disabled={busy || !ready} onClick={() => setInstall(true)}>Instalar versión…</Button></>} />
    <QueryState query="versions" />
    {stack.loaded && <Group>{!stack.versions.length ? <Empty>No hay versiones instaladas.</Empty> : <div className="table"><table>
      <thead><tr><th>Versión</th><th>PHP</th><th>Soporte</th><th>Último parche</th><th>BBDD</th><th><span className="sr-only">Acciones</span></th></tr></thead>
      <tbody>{stack.versions.map(version => {
        const active = version.folder === stack.active;
        const name = versionName(version.folder, native);
        const activate = () => run({ type: "activate", version: version.folder });
        const branch = catalog.branches.find(item => version.php.startsWith(`${item.branch}.`));
        const published = catalog.dates.get(version.folder);
        return <tr key={version.folder}>
          <td><div className="cell"><Dot on={active && stack.running} /><span className="mono">{name}</span>
            <Tag>{["XAMPP", "propia", "nativa", "macOS"].includes(version.kind) ? version.kind : "sobre XAMPP"}</Tag></div></td>
          <td className="mono">{version.php}</td>
          <td className="dim" title={branch?.securityUntil ? `Seguridad hasta ${branch.securityUntil}` : undefined}>{native ? "—" : supportLabel(branch)}</td>
          <td className="mono small" title={published ? `PHP instalado publicado el ${published.date}` : undefined}>{branch?.latest ?? "—"}</td>
          <td className="dim">{native ? "—" : stack.databases.filter(db => db.version === version.owner).length}</td>
          <td><div className="actions">{active ? <span className="button outline">Activa</span>
            : <Button className="on-hover" disabled={busy} onClick={activate}>Activar</Button>}
            <Menu label={`Más acciones de ${name}`} entries={[
              { label: "Activar", icon: "play", disabled: busy || active, onClick: activate },
              { label: "Actualizar", icon: "refresh", disabled: busy, onClick: native ? undefined : () => setUpdate(version.folder) }, { label: "Abrir su carpeta", icon: "folder" },
              { label: "Desinstalar", icon: "trash", separator: true }]} /></div></td></tr>;
      })}</tbody></table></div>}</Group>}
    {components && !installPma && !installPerl && !installFtp && <Dialog wide title="Componentes" onClose={() => setComponents(false)}>
      <Group><div className="table"><table>
        <thead><tr>{["Versión", "PHP", "Apache", "MariaDB", "FTP", "Perl", "phpMyAdmin"].map(name => <th key={name}>{name}</th>)}</tr></thead>
        <tbody>{stack.versions.map(version => <tr key={version.folder}><td className="mono">{versionName(version.folder, native)}</td>
          {[version.php, version.apache, version.mariadb].map((value, index) =>
            <td className="mono small" key={index}>{value || "—"}</td>)}
          <td className="mono small">{version.ftp || (version.managed
            ? <Button disabled={busy} onClick={() => setInstallFtp(version.folder)}>Preparar…</Button> : "—")}</td>
          <td className="mono small">{version.perl || (version.managed
            ? <Button disabled={busy || (version.folder === stack.active && stack.running)}
                onClick={() => setInstallPerl(version.folder)}>Instalar…</Button> : "—")}</td>
          <td className="mono small">{version.pma || (version.managed
            ? <Button disabled={busy || (version.folder === stack.active && stack.running)}
                onClick={() => setInstallPma(version.folder)}>Instalar…</Button> : "—")}</td></tr>)}</tbody></table></div></Group>
      {native && stack.running && <p className="dim small">Para Apache de la pila activa antes de añadir phpMyAdmin o Perl.</p>}
      <div className="actions"><Button onClick={() => setComponents(false)}>Cerrar</Button></div></Dialog>}
    {installPerl && <Dialog title="Instalar Perl" onClose={() => setInstallPerl(null)}>
      <p>Se descargará Strawberry Perl portable para {versionName(installPerl, native)}. Descarga de unos 305 MB y aproximadamente 1 GB extraído.</p>
      <p className="dim small">El intérprete quedará en <code>perl/perl/bin/perl.exe</code> dentro de esta pila.
        Apache ejecutará los scripts de <code>perl/cgi-bin</code> en <code>/cgi-bin/</code>, con acceso local.</p>
      <div className="actions"><Button onClick={() => setInstallPerl(null)}>Cancelar</Button>
        <Button primary disabled={busy || (installPerl === stack.active && stack.running)} onClick={() => {
          run({ type: "installPerl", version: installPerl });
          setInstallPerl(null);
          setComponents(false);
        }}>Instalar Perl</Button></div>
    </Dialog>}
    {installFtp && <Dialog title="Preparar FTP" onClose={() => setInstallFtp(null)}>
      <p>Se creará una cuenta privada para {versionName(installFtp, native)}. FTP dará acceso a su carpeta web.</p>
      <p className="dim small">Arranque manual desde Servicios. Conexión en 127.0.0.1:2121 y modo pasivo, puertos 50000–50009.
        Usuario y contraseña en <code>ftp/credentials.json</code> dentro de esta pila.</p>
      <div className="actions"><Button onClick={() => setInstallFtp(null)}>Cancelar</Button>
        <Button primary disabled={busy} onClick={() => {
          run({ type: "installFtp", version: installFtp });
          setInstallFtp(null);
          setComponents(false);
        }}>Preparar FTP</Button></div>
    </Dialog>}
    {installPma && <Dialog title="Instalar phpMyAdmin" onClose={() => setInstallPma(null)}>
      <p>Se descargará y verificará phpMyAdmin para {versionName(installPma, native)}. El acceso será desde este equipo.</p>
      <p className="dim small">El acceso pedirá credenciales de MariaDB. Las de la pila están en su fichero privado <code>conf/client.ini</code>.</p>
      <div className="actions"><Button onClick={() => setInstallPma(null)}>Cancelar</Button>
        <Button primary disabled={busy || (installPma === stack.active && stack.running)} onClick={() => {
          run({ type: "installPhpMyAdmin", version: installPma });
          setInstallPma(null);
          setComponents(false);
        }}>Instalar phpMyAdmin</Button></div>
    </Dialog>}
    {install && <InstallVersions close={() => setInstall(false)} />}
    {update && <Dialog title={`Actualizar ${versionName(update, native)}`} onClose={() => setUpdate(null)}>
      <p>Se consultarán los componentes actuales y se actualizará esta pila. El motor puede detener sus servicios mientras trabaja.</p>
      <p className="dim small">Se solicita copia de las BBDD si cambia la rama de MariaDB. El motor comprobará si esta versión admite actualización.</p>
      <div className="actions"><Button onClick={() => setUpdate(null)}>Cancelar</Button><Button primary disabled={busy} onClick={() => {
        run({ type: "updateVersion", version: update }); setUpdate(null);
      }}>Actualizar con copia</Button></div>
    </Dialog>}
  </div>;
}
