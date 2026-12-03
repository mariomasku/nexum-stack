import { useEffect, useId, useRef, useState, type MouseEvent, type ReactNode } from "react";
import { Icon, type IconName } from "./icons";

export const NOT_READY = "Aún no disponible";

interface ButtonProps {
  children?: ReactNode; icon?: ReactNode; label?: string; primary?: boolean; className?: string;
  disabled?: boolean; pending?: boolean; onClick?: (event: MouseEvent) => void; type?: "button" | "submit";
}
// pending: la función aún no existe. Sigue recibiendo el foco, para poder leer el motivo.
export function Button({ children, icon, label, primary, className = "", disabled, pending, onClick, type = "button" }: ButtonProps) {
  const name = label ?? (typeof children === "string" ? children : undefined);
  return <button type={pending ? "button" : type} className={`button ${primary ? "primary" : ""} ${children ? "" : "square"} ${className}`}
    disabled={disabled && !pending} aria-disabled={pending || undefined}
    aria-label={pending ? `${name ?? ""}. ${NOT_READY}` : children ? undefined : label}
    title={pending ? (children ? NOT_READY : `${label}. ${NOT_READY}`) : label}
    onClick={pending ? undefined : onClick}>{icon}{children && <span>{children}</span>}</button>;
}

export function Switch({ on, label, onChange: change, unavailable, disabled }: {
  on: boolean; label: string; onChange?: (on: boolean) => void; unavailable?: boolean; disabled?: boolean;
}) {
  const onChange = unavailable ? undefined : change;
  return <button type="button" role="switch" className="switch" disabled={disabled && !!onChange} aria-checked={on} aria-disabled={!onChange || undefined}
    aria-label={onChange ? label : `${label}. ${NOT_READY}`} title={onChange ? label : NOT_READY} onClick={() => onChange?.(!on)}><span /></button>;
}

export function Search({ value, onChange, label }: { value: string; onChange: (value: string) => void; label: string }) {
  return <div className={`search ${label.length > 18 ? "long" : ""}`}><Icon name="search" /><input type="search" value={value} aria-label={label} placeholder={label}
    onChange={event => onChange(event.target.value)} /></div>;
}

export const Dot = ({ on }: { on: boolean }) => <span className={`dot ${on ? "on" : ""}`} aria-hidden="true" />;
export const Tag = ({ children, tone = "" }: { children: ReactNode; tone?: string }) => <span className={`tag ${tone}`}>{children}</span>;

export function PageHead({ icon, brand, title, text, actions }: {
  icon?: ReactNode; brand?: ReactNode; title: string; text?: ReactNode; actions?: ReactNode;
}) {
  return <header className="page-head"><div><h1>{brand ? <>{brand}<span className="sr-only">{title}</span></> : <>{icon}{title}</>}</h1>
    {text && <p className="dim small">{text}</p>}</div>{actions && <div className="actions">{actions}</div>}</header>;
}

export const Group = ({ children }: { children: ReactNode }) => <div className="group">{children}</div>;
export function Row({ icon, title, text, children }: { icon?: ReactNode; title: ReactNode; text?: ReactNode; children?: ReactNode }) {
  return <div className="row">{icon && <span className="row-icon">{icon}</span>}<div className="row-text"><div>{title}</div>
    {text && <p className="dim small">{text}</p>}</div>{children && <div className="actions">{children}</div>}</div>;
}
export const Empty = ({ children }: { children: ReactNode }) => <div className="row dim">{children}</div>;

export function Stat({ title, value, text, fraction }: { title: string; value: string; text?: string; fraction?: number }) {
  return <div className="stat"><p className="dim small">{title}</p><strong>{value}</strong>
    {fraction !== undefined && <div className="bar"><span style={{ width: `${Math.round(fraction * 100)}%` }} /></div>}
    {text && <p className="dim small">{text}</p>}</div>;
}

export function Segmented<T extends string>({ value, options, onChange, label }: {
  value: T; options: [T, string][]; onChange: (value: T) => void; label: string;
}) {
  return <div className="segmented" role="group" aria-label={label}>{options.map(([key, text]) =>
    <button type="button" key={key} aria-pressed={key === value} onClick={() => onChange(key)}>{text}</button>)}</div>;
}

export interface MenuEntry { label: string; icon?: IconName; onClick?: () => void; disabled?: boolean; separator?: boolean }

export function Popover({ trigger, label, className = "", align = "right", children }: {
  trigger: ReactNode; label: string; className?: string; align?: "left" | "right"; children: (close: () => void) => ReactNode;
}) {
  const [open, setOpen] = useState(false);
  const root = useRef<HTMLDivElement>(null);
  const button = useRef<HTMLButtonElement>(null);
  const panel = useRef<HTMLDivElement>(null);
  const id = useId();
  useEffect(() => {
    if (!open) return;
    // Posición fija: los menús de las listas no se recortan.
    const place = button.current!.getBoundingClientRect();
    const box = panel.current!;
    const left = align === "right" ? place.right - box.offsetWidth : place.left;
    box.style.left = `${Math.max(8, Math.min(left, innerWidth - box.offsetWidth - 8))}px`;
    const below = place.bottom + 6;
    box.style.top = `${below + box.offsetHeight > innerHeight - 8 ? Math.max(8, place.top - box.offsetHeight - 6) : below}px`;
    const outside = (event: Event) => { if (!root.current?.contains(event.target as Node)) setOpen(false); };
    const key = (event: KeyboardEvent) => {
      if (event.key === "Escape") { setOpen(false); button.current?.focus(); }
      // Las flechas recorren los menús.
      const items = [...box.querySelectorAll<HTMLElement>(".menu-item:not(:disabled)")];
      if (!items.length || (event.key !== "ArrowDown" && event.key !== "ArrowUp")) return;
      event.preventDefault();
      const at = items.indexOf(document.activeElement as HTMLElement);
      const next = event.key === "ArrowDown" ? at + 1 : at < 0 ? -1 : at - 1;
      items[(next + items.length) % items.length].focus();
    };
    const hide = () => setOpen(false);
    const scroll = (event: Event) => { if (!root.current?.contains(event.target as Node)) setOpen(false); };
    document.addEventListener("pointerdown", outside);
    document.addEventListener("keydown", key);
    document.addEventListener("scroll", scroll, true);
    window.addEventListener("resize", hide);
    return () => {
      document.removeEventListener("pointerdown", outside);
      document.removeEventListener("keydown", key);
      document.removeEventListener("scroll", scroll, true);
      window.removeEventListener("resize", hide);
    };
  }, [open, align]);
  return <div className="popover-root" ref={root}>
    <button type="button" ref={button} className={className} aria-label={label} title={label} aria-expanded={open}
      aria-controls={open ? id : undefined} onClick={() => setOpen(value => !value)}>{trigger}</button>
    {open && <div className="popover" id={id} ref={panel}>{children(() => { setOpen(false); button.current?.focus(); })}</div>}
  </div>;
}

export function Menu({ entries, label, trigger = <Icon name="more" />, className = "button square" }: {
  entries: MenuEntry[]; label: string; trigger?: ReactNode; className?: string;
}) {
  return <Popover trigger={trigger} label={label} className={className}>{close => entries.map(entry => <div key={entry.label}>
    {entry.separator && <hr />}
    <button type="button" className="menu-item" disabled={entry.disabled} aria-disabled={!entry.onClick || undefined}
      title={entry.onClick ? undefined : NOT_READY} onClick={() => { if (entry.onClick) { close(); entry.onClick(); } }}>
      {entry.icon && <Icon name={entry.icon} />}<span>{entry.label}</span></button></div>)}</Popover>;
}

export function Dialog({ title, onClose, children, wide }: { title: string; onClose: () => void; children: ReactNode; wide?: boolean }) {
  const ref = useRef<HTMLDialogElement>(null);
  const id = useId();
  const before = useRef(document.activeElement);
  useEffect(() => {
    const dialog = ref.current!;
    const back = before.current;
    if (!dialog.open) dialog.showModal();
    // Al cerrar, el foco vuelve a donde estaba.
    return () => { if (back instanceof HTMLElement) setTimeout(() => { if (!document.querySelector("dialog[open]")) back.focus(); }); };
  }, []);
  return <dialog ref={ref} className={wide ? "wide" : ""} aria-labelledby={id} onCancel={event => { event.preventDefault(); onClose(); }}
    onKeyDown={event => { if (event.key === "Escape") { event.preventDefault(); onClose(); } }}>
    <h2 id={id}>{title}</h2>{children}</dialog>;
}
