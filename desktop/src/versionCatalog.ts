import type { Store } from "./data";
import { rows } from "./data";

export interface PhpBranch {
  branch: string; latest: string; mariadb: string; perl: string; state: string;
  folder: string; support: string; activeUntil: string; securityUntil: string;
  date: string; securityRelease: boolean;
}
export interface XamppRelease { folder: string; release: string; php: string; installed: boolean }

export function readVersionCatalog(store: Store, platform: string | undefined) {
  const mac = platform === "macos";
  const branches: PhpBranch[] = rows(store.versionCatalog, "B", mac ? 11 : 12).map(({ fields: f }) => {
    // macOS has no folder column: its directory uses the complete PHP version.
    const supportAt = mac ? 6 : 7;
    return {
      branch: f[0], latest: f[1], mariadb: f[3], perl: f[4], state: f[5],
      folder: mac ? f[1] : f[6], support: f[supportAt], activeUntil: f[supportAt + 1],
      securityUntil: f[supportAt + 2], date: f[supportAt + 3], securityRelease: f[supportAt + 4] === "1",
    };
  }).sort((a, b) => b.branch.localeCompare(a.branch, "en", { numeric: true }));
  const xampp: XamppRelease[] = rows(store.versionCatalog, "X", 4).map(({ fields: f }) => ({
    folder: f[0], release: f[1], php: f[2], installed: f[3] === "1",
  }));
  const dates = new Map(rows(store.versionDates, "F", 3).map(({ fields: f }) => [f[0], { php: f[1], date: f[2] }]));
  return { branches, xampp, dates };
}

export function supportLabel(branch: PhpBranch | undefined) {
  if (!branch) return "Sin consultar";
  return ({ stable: "Estable", security: "Solo seguridad", eol: "Sin soporte" } as Record<string, string>)[branch.support]
    ?? "Soporte sin confirmar";
}
