import { createContext, useContext } from "react";
import type { Diagnostic, Operation, Query } from "./api";
import type { Errors, Projects, Service, Stack, Store } from "./data";

export type Page = "projects" | "github" | "versions" | "databases" | "docker" | "node" | "nginx" | "hosts" | "settings";
export type SettingsTab = "general" | "vhosts" | "security" | "mail" | "admin" | "docker" | "nginx" | "tunnel" | "github"
  | "look" | "cleanup" | "folders" | "info";

export interface AppContext {
  page: Page; tab: SettingsTab; go: (page: Page, tab?: SettingsTab) => void;
  diagnostic: Diagnostic | null; store: Store; errors: Errors; stack: Stack; projects: Projects; services: Service[];
  busy: boolean; loading: boolean; native: boolean; ready: boolean;
  run: (operation: Operation) => void; open: (address: string) => void; refresh: () => void;
  // Abre el diálogo que confirma versión y base de datos antes de cargar.
  load: (folder: string, database?: string, version?: string) => void;
  theme: string; setTheme: (theme: string) => void;
  state: (query: Query) => "loading" | "error" | "ready";
}
export const Context = createContext<AppContext | null>(null);
export function useApp(): AppContext {
  const value = useContext(Context);
  if (!value) throw new Error("Falta el contexto de la aplicación.");
  return value;
}
