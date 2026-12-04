import { invoke } from "@tauri-apps/api/core";

export type Query = "overview" | "projects" | "versions" | "databases" | "services" | "hosts"
  | "docker" | "dockerConnection" | "node" | "nginx" | "github" | "mail" | "tunnel" | "cleanup" | "components"
  | "versionCatalog" | "versionDates" | "nativeStackCatalog";
export interface EngineError { code: string; message: string }
export interface EngineRecord { kind: string; fields: string[] }
export interface Section { name: string; exitCode: number; records: EngineRecord[]; notices: string[] }
export interface QueryResult { sections: Section[] }
export interface Capability { id: string; status: "connected" | "partial" | "pending"; reason: string }
export interface Diagnostic {
  platform: string; architecture: string; enginePath: string | null; engineVersion: string | null;
  appVersion: string; ready: boolean; capabilities: Capability[]; notices: string[];
}
export type Service = "apache" | "mariadb" | "ftp";
export type Action = "start" | "stop" | "restart";
export type Operation =
  | { type: "stack"; action: Action }
  | { type: "activate"; version: string }
  | { type: "installVersions"; php: string[]; xampp: string[] }
  | { type: "installNativeStack"; id: string }
  | { type: "installPhpMyAdmin"; version: string }
  | { type: "installPerl"; version: string }
  | { type: "installFtp"; version: string }
  | { type: "updateVersion"; version: string }
  | { type: "service"; service: Service; action: Action }
  | { type: "loadProject"; folder: string; database: string; version: string }
  | { type: "unloadProject" }
  | { type: "clearCache"; folder: string }
  | { type: "createDatabase"; name: string }
  | { type: "backupDatabase"; version: string; name: string }
  | { type: "exportDatabase"; version: string; name: string; path: string }
  | { type: "copyDatabase"; version: string; name: string; target: string }
  | { type: "markDatabase"; version: string; name: string; marked: boolean }
  | { type: "deleteDatabase"; version: string; name: string; confirmation: string }
  | { type: "importDatabase"; version: string; name: string; path: string; folder?: string }
  | { type: "recoverDatabase"; version: string; backup: string; restore: boolean }
  | { type: "mail"; enabled: boolean }
  | { type: "closeTunnel" };
export interface TaskEvent {
  id: string; state: string; message: string; progress: number | null; exitCode: number | null;
}
export const terminalTask = (state: string) => ["succeeded", "failed", "cancelled"].includes(state);
export const api = {
  selectSql: () => invoke<string | null>("select_sql_file"),
  selectSqlExport: () => invoke<string | null>("select_sql_export"),
  diagnose: () => invoke<Diagnostic>("diagnose"),
  query: (query: Query) => invoke<QueryResult>("query_engine", { query }),
  start: (operation: Operation) => invoke<string>("start_operation", { operation }),
  password: (id: string, password: string) => invoke<void>("task_password", { id, password }),
  cancel: (id: string) => invoke<void>("cancel_task", { id }),
  history: () => invoke<TaskEvent[]>("task_history"),
  openWeb: (address: string) => invoke<void>("open_web", { address }),
};
export function errorText(error: unknown): string {
  if (typeof error === "object" && error !== null && "message" in error) return String(error.message);
  return String(error);
}
