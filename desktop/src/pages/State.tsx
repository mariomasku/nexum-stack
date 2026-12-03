import type { Query } from "../api";
import { notices } from "../data";
import { useApp } from "../context";
import { Empty, Group } from "../ui";

// Carga, error y avisos de una consulta. Con datos, no estorba.
export function QueryState({ query }: { query: Query }) {
  const { state, errors, store, ready, diagnostic } = useApp();
  const now = state(query);
  if (diagnostic && !ready) return <Group><Empty>Motor no disponible. Instala Nexum para este sistema.</Empty></Group>;
  if (now === "loading") return <p className="dim" role="status">Consultando…</p>;
  return <>{now === "error" && errors[query] && <p className="notice error" role="alert">{errors[query]}</p>}
    {notices(store[query]).map((text, index) => <p className="notice" key={index}>{text}</p>)}</>;
}
