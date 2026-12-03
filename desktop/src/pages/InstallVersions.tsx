import { useState, type FormEvent } from "react";
import { useApp } from "../context";
import { readVersionCatalog, supportLabel } from "../versionCatalog";
import { Button, Dialog, Group, Row, Tag } from "../ui";
import { QueryState } from "./State";

export function InstallVersions({ close }: { close: () => void }) {
  const { native } = useApp();
  return native ? <InstallNativeStack close={close} /> : <InstallUnixVersions close={close} />;
}

function InstallNativeStack({ close }: { close: () => void }) {
  const { store, stack, ready, busy, loading, run, refresh, open } = useApp();
  const [selected, setSelected] = useState(false);
  const [review, setReview] = useState(false);
  const record = store.nativeStackCatalog?.sections.flatMap(section => section.records).find(row => row.kind === "W");
  const [id, php, apache, mariadb, availability] = record?.fields ?? [];
  const installed = stack.versions.some(version => version.folder === id);
  const valid = ready && !busy && !loading && selected && !!id && !installed && availability === "disponible";
  function submit(event: FormEvent) {
    event.preventDefault();
    if (!valid) return;
    if (!review) { setReview(true); return; }
    run({ type: "installNativeStack", id });
    close();
  }
  return <Dialog wide title={review ? "Confirmar instalación" : "Instalar versiones de PHP"} onClose={close}>
    <form onSubmit={submit}>
      <QueryState query="nativeStackCatalog" />
      {!review && <div className="toolbar"><h3>Pila Windows x64</h3><span className="spacer" />
        <Button disabled={loading || busy} onClick={refresh}>Consultar de nuevo</Button></div>}
      {id && <Group><Row title={`PHP ${php}`} text={`Apache ${apache} · MariaDB ${mariadb}`}>
        {!review && (installed ? <span className="dim small">Ya instalada</span>
          : availability === "ocupada" ? <span className="dim small">Carpeta ocupada</span>
          : <label className="actions"><span className="sr-only">Instalar PHP {php}</span>
            <input type="checkbox" checked={selected} disabled={availability !== "disponible" || busy || loading}
              onChange={event => setSelected(event.target.checked)} /></label>)}
      </Row></Group>}
      {availability === "runtime" && <Button onClick={() => open("https://learn.microsoft.com/cpp/windows/latest-supported-vc-redist")}>
        Abrir descarga de Microsoft
      </Button>}
      {review && <p className="dim small">Se descargan y verifican los componentes y se inicializan datos nuevos.
        Puedes activar e iniciar la pila desde Versiones. Apache y MariaDB escucharán solo en 127.0.0.1.</p>}
      <div className="actions">{review && <Button onClick={() => setReview(false)}>Volver</Button>}
        <Button onClick={close}>Cancelar</Button>
        <Button primary type="submit" disabled={!valid}>{review ? "Instalar pila" : "Revisar instalación"}</Button>
      </div>
    </form>
  </Dialog>;
}

function InstallUnixVersions({ close }: { close: () => void }) {
  const { store, diagnostic, ready, busy, loading, run, refresh } = useApp();
  const catalog = readVersionCatalog(store, diagnostic?.platform);
  const [selected, setSelected] = useState<string[]>([]);
  const [patch, setPatch] = useState("");
  const [review, setReview] = useState(false);
  const explicit = patch.trim();
  const validPatch = !explicit || /^\d+\.\d+\.\d+$/.test(explicit);
  const php = [...new Set([...selected.filter(value => value.startsWith("php:")).map(value => value.slice(4)), ...(explicit ? [explicit] : [])])];
  const xampp = selected.filter(value => value.startsWith("xampp:")).map(value => value.slice(6));
  const count = php.length + xampp.length;
  const valid = ready && !busy && count > 0 && count <= 32 && validPatch;
  const toggle = (id: string) => {
    setReview(false);
    setSelected(previous => previous.includes(id) ? previous.filter(value => value !== id) : [...previous, id]);
  };
  function submit(event: FormEvent) {
    event.preventDefault();
    if (!valid) return;
    if (!review) { setReview(true); return; }
    run({ type: "installVersions", php, xampp });
    close();
  }
  return <Dialog wide title={review ? "Confirmar instalación" : "Instalar versiones de PHP"} onClose={close}>
    <form onSubmit={submit}>
        {review ? <>
          <p>Se instalarán las siguientes versiones junto a las existentes. No se activarán automáticamente.</p>
          <Group>{php.map(version => <Row key={`php:${version}`} title={`PHP ${version}`} />)}
            {xampp.map(version => <Row key={`xampp:${version}`} title={`XAMPP ${version}`} />)}</Group>
          <p className="dim small">El motor valida disponibilidad y descarga componentes. Las pilas propias se compilan en este equipo; puede tardar varios minutos y solicitar sudo.</p>
        </> : <>
          <QueryState query="versionCatalog" />
          <div className="toolbar"><h3>Ramas de PHP</h3><span className="spacer" /><Button disabled={loading} onClick={refresh}>Consultar de nuevo</Button></div>
          <Group>{catalog.branches.map(branch => <Row key={branch.branch} title={`PHP ${branch.latest}`}
            text={`Apache 2.4 · MariaDB ${branch.mariadb} · Perl ${branch.perl}${branch.date && branch.date !== "-" ? ` · ${branch.date}` : ""}`}>
            <Tag>{supportLabel(branch)}</Tag>{branch.securityRelease && <Tag>Parche de seguridad</Tag>}
            <label className="actions"><span className="sr-only">Instalar PHP {branch.latest}</span>
              {branch.state !== "nueva" ? <span className="dim small">{branch.state === "instalada" ? "Ya instalada" : branch.state === "actualizable" ? "Usa Actualizar" : "Carpeta ocupada"}</span>
                : <input type="checkbox" checked={selected.includes(`php:${branch.latest}`)} onChange={() => toggle(`php:${branch.latest}`)} />}</label>
          </Row>)}</Group>
          {!catalog.branches.length && !loading && <p className="dim">Sin catálogo disponible. Puedes reintentar o indicar un parche concreto publicado.</p>}
          <label className="field">Otro parche concreto<input value={patch} placeholder="Por ejemplo, 8.3.10" pattern="[0-9]+\.[0-9]+\.[0-9]+"
            onChange={event => { setPatch(event.target.value); setReview(false); }} /></label>
          <p className="dim small">Un parche anterior no incluye las correcciones posteriores. El motor comprobará que está publicado antes de instalarlo.</p>
          {!!catalog.xampp.length && <details><summary>XAMPP oficiales para proyectos antiguos</summary>
            <p className="dim small">Paquetes antiguos; no tienen las mismas correcciones de seguridad que una pila propia actual.</p>
            <Group>{catalog.xampp.map(release => <Row key={release.folder} title={`XAMPP ${release.release}`} text={`PHP ${release.php}`}>
              {release.installed ? <span className="dim small">Ya instalado</span> : <label><span className="sr-only">Instalar XAMPP {release.release}</span>
                <input type="checkbox" checked={selected.includes(`xampp:${release.folder}`)} onChange={() => toggle(`xampp:${release.folder}`)} /></label>}
            </Row>)}</Group></details>}
        </>}
      <div className="actions">{review && <Button onClick={() => setReview(false)}>Volver</Button>}<Button onClick={close}>Cancelar</Button>
        <Button primary type="submit" disabled={!valid}>{review ? `Instalar ${count} ${count === 1 ? "versión" : "versiones"}` : "Revisar instalación"}</Button></div>
    </form>
  </Dialog>;
}
