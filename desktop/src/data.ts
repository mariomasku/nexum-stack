import type { EngineRecord, Query, QueryResult } from "./api";

// Rust separa la letra inicial: f[1] de los lectores de Linux es fields[0] aquí.
export type Store = Partial<Record<Query, QueryResult>>;
export type Errors = Partial<Record<Query, string>>;

export interface Version { folder: string; php: string; apache: string; mariadb: string; ftp: string; perl: string; pma: string; kind: string; owner: string; managed?: boolean }
export interface Project { name: string; db: string; php: string; kind: string }
export interface Service { name: string; running: boolean; ports: string; open: string; auto: string; user: string }
export interface Host { name: string; alias: string; folder: string; fake: boolean; https: boolean; prestashop: boolean; custom: boolean }
export interface Pair { version: Version; db: string }
export interface DockerProject { slug: string; folder: string; php: string; maria: string; domain: string; state: string; db: string; kind: string; versions: string[] }
export interface Container { name: string; image: string; state: string; status: string; ports: string; project: string; id: string }

export function rows(result: QueryResult | undefined, kind: string, least = 1): EngineRecord[] {
  return result?.sections.flatMap(section => section.records)
    .filter(record => record.kind === kind && record.fields.length >= least) ?? [];
}
export function notices(result: QueryResult | undefined): string[] {
  return result?.sections.flatMap(section => [
    ...(section.exitCode !== 0 ? [`${section.name}: consulta terminada con código ${section.exitCode}.`] : []),
    ...section.notices,
  ]) ?? [];
}

export function readStack(store: Store, platform?: string) {
  const result = store.versions;
  const active = rows(result, "A")[0]?.fields;
  const versions: Version[] = rows(result, "V", 8).map(({ fields: f }) => ({
    folder: f[0], php: f[1], apache: f[2], mariadb: f[3], ftp: f[4], perl: f[5], pma: f[6],
    kind: platform === "macos" ? "macOS" : f[7], owner: platform === "macos" ? f[0] : f[8] || f[0],
    managed: platform === "windows" && f[9] === "1",
  }));
  const mail = rows(result, "E", 7)[0]?.fields;
  return {
    loaded: result !== undefined,
    active: active?.[0] ?? "",
    running: active?.[1] === "1",
    phpMyAdminUrl: platform === "windows" ? active?.[2] ?? "" : "http://127.0.0.1/phpmyadmin/",
    versions,
    databases: rows(platform === "windows" ? store.databases : result, "D", 2)
      .filter(({ fields: f }) => platform !== "windows" || f[0] === active?.[0]).map(({ fields: f }) => ({
      version: f[0], name: f[1], changed: /^\d+$/.test(f[2] ?? "") ? Number(f[2]) : 0, imported: f[3] === "i",
    })),
    marks: new Set(rows(platform === "windows" ? store.databases : result, "J", 2)
      .filter(({ fields: f }) => platform !== "windows" || f[0] === active?.[0])
      .map(({ fields: f }) => `${f[0]}|${f[1]}`)),
    mail: mail ? {
      installed: mail[0] === "1", on: mail[1] === "1", running: mail[3] === "1", version: mail[4],
      url: mail[5]?.startsWith("http://127.0.0.1:") ? mail[5] : "http://127.0.0.1:8025/",
    } : null,
  };
}
export type Stack = ReturnType<typeof readStack>;

export function readProjects(store: Store) {
  const result = store.projects;
  const link = rows(result, "E", 2)[0]?.fields;
  const web = rows(result, "W")[0]?.fields[0] ?? "";
  const list: Project[] = rows(result, "P", 3).map(({ fields: f }) => ({ name: f[0], db: f[1], php: f[2], kind: f[3] ?? "" }));
  const current = (link?.[1] ?? "").replace(/\/+$/, "").split("/").pop() ?? "";
  const saved = new Map(rows(result, "R", 2).map(({ fields: f }) => [f[0], f.slice(1).join("|")]));
  const links = new Map(rows(result, "V", 3).map(({ fields: f }) => [`${f[0]}|${f[1]}`, f[2]]));
  return {
    loaded: result !== undefined,
    link: link?.[0] ?? "",
    web: /^https?:\/\/[A-Za-z0-9.-]+(:[0-9]{1,5})?\/$/.test(web) ? web : link?.[0] ? `http://${link[0]}/` : "",
    current: list.find(project => project.name === current) ?? null,
    list, saved, links,
  };
}
export type Projects = ReturnType<typeof readProjects>;

// Carpeta vinculada a una BBDD en una versión: "" = ninguna; undefined = sin vínculo.
export const linkOf = (projects: Projects, db: string, version: string) =>
  projects.links.get(`${db}|${version}`) ?? projects.saved.get(db);

export function projectPairs(stack: Stack, projects: Projects, project: Project): Pair[] {
  const all = stack.versions.flatMap(version => stack.databases
    .filter(db => db.version === version.folder).map(db => ({ version, db: db.name })));
  const linked = all.filter(pair => linkOf(projects, pair.db, pair.version.folder) === project.name);
  if (linked.length || !project.db) return linked;
  return all.filter(pair => pair.db === project.db && linkOf(projects, pair.db, pair.version.folder) === undefined);
}

export const readServices = (store: Store): Service[] => rows(store.services, "S", 2).map(({ fields: f }) => ({
  name: f[0], running: f[1] === "1", ports: f[2] ?? "", open: f[3] ?? "", auto: f[4] ?? "", user: f[5] ?? "",
}));

export const readHosts = (store: Store): Host[] => rows(store.hosts, "F", 7).map(({ fields: f }) => ({
  name: f[0], alias: f[1], folder: f[2], fake: f[3] === "1", https: f[4] === "1", prestashop: f[6] === "1", custom: f[7] === "1",
}));

export function readDocker(store: Store) {
  const result = store.docker;
  const status = rows(result, "S", 4)[0]?.fields;
  const web = rows(result, "W", 5)[0]?.fields;
  return {
    loaded: result !== undefined,
    installed: status?.[0] === "1", ready: status?.[1] === "1", version: status?.[2] ?? "",
    desktop: rows(result, "B", 2)[0]?.fields[0] === "desktop",
    web: web ? { ip: web[0], http: web[1], https: web[2], running: web[3] === "running" } : null,
    projects: rows(result, "P", 8).map(({ fields: f }): DockerProject => {
      const own = f.length >= 12 && f[8] === "web";
      return { slug: f[0], folder: f[1], php: f[2], maria: f[3], domain: f[4], state: f[5], db: f[6],
        kind: own ? f[10] : "", versions: own ? f[11].split(" ").filter(Boolean) : [f[2]] };
    }),
    containers: rows(result, "C", 6).map(({ fields: f }): Container => ({
      name: f[0], image: f[1], state: f[2], status: f[3], ports: f[4], project: f[5], id: (f[6] ?? "").slice(0, 12),
    })),
    images: rows(result, "I", 5).map(({ fields: f }) => ({ repo: f[0], tag: f[1], id: f[2].slice(0, 12), size: f[3], created: f[4] })),
    volumes: rows(result, "O", 2).map(({ fields: f }) => ({ name: f[0], driver: f[1] })),
  };
}

export const readNode = (store: Store) => rows(store.node, "P", 8).map(({ fields: f }) => ({
  folder: f[0], kind: f[1], running: f[2] === "marcha", mode: f[3], url: f[4], need: f[5], deps: f[6] === "1",
}));

export function readNginx(store: Store) {
  const n = rows(store.nginx, "N", 7)[0]?.fields;
  return {
    installed: n?.[0] === "1", version: n?.[1] ?? "", running: n?.[3] === "1", http: n?.[4] ?? "", https: n?.[5] ?? "",
    projects: rows(store.nginx, "P", 4).map(({ fields: f }) => ({ folder: f[0], root: f[1], host: f[2], exists: f[3] === "1" })),
  };
}

export function readGithub(store: Store) {
  const g = rows(store.github, "G", 5)[0]?.fields;
  return g ? { on: g[0] === "1", login: g[1], source: g[2], account: g[3], prefixes: g[4] } : null;
}

export function readUpdates(store: Store): string[] {
  const of = (kind: string, least: number) => rows(store.components, kind, least);
  return [
    ...of("L", 4).map(({ fields: f }) => `lampp-${f[0]}: ${f[1]} ${f[2]} → ${f[3]}`),
    ...of("K", 2).map(({ fields: f }) => `${f[0]} (${f[1]}): versión nueva en Docker Hub`),
    ...of("X", 3).map(({ fields: f }) => `${f[0]}: ${f[1]} → ${f[2]}`),
  ];
}

export const readCleanup = (store: Store) => new Map(rows(store.cleanup, "L", 3)
  .filter(({ fields: f }) => /^\d+$/.test(f[1]) && /^\d+$/.test(f[2]))
  .map(({ fields: f }) => [f[0], { bytes: Number(f[1]), files: Number(f[2]) }]));

export function size(bytes: number): string {
  let value = bytes, unit = 0;
  while (value >= 1024 && unit < 4) { value /= 1024; unit += 1; }
  return `${value.toLocaleString("es", { maximumFractionDigits: 1, minimumFractionDigits: unit ? 1 : 0 })} ${["B", "kB", "MB", "GB", "TB"][unit]}`;
}
export const plural = (count: number, one: string, many: string) => `${count} ${count === 1 ? one : many}`;
export const shortPhp = (php: string) => php.split(".").slice(0, 2).join(".");
export const versionName = (folder: string, native: boolean) => native ? folder : `lampp-${folder}`;
export const date = (seconds: number) => new Date(seconds * 1000).toLocaleString("es", {
  day: "2-digit", month: "2-digit", year: "numeric", hour: "2-digit", minute: "2-digit" }).replace(",", "");
