import type { CSSProperties } from "react";
import { logoBox, logoColors, logoParts, logoPaths, logoStroked } from "./logos";

const tint = (colors: [string, string]) => ({ "--light": colors[0], "--dark": colors[1] }) as CSSProperties;

// Como logo_frame de Linux: todos los logotipos ocupan la misma superficie.
export function Logo({ name, size = 18, mono = false }: { name: string; size?: number; mono?: boolean }) {
  const [x, y, w, h] = logoBox[name] ?? [0, 0, 24, 24];
  const extra = Math.min(1.2, Math.sqrt(Math.max(w, h) / Math.min(w, h)));
  const side = Math.max(w, h) / extra;
  const wide = w >= h;
  const box = wide ? [x, y + h / 2 - side / 2, w, side] : [x + w / 2 - side / 2, y, side, h];
  const long = Math.round(size * extra);
  const stroked = logoStroked.includes(name);
  const parts = !mono && logoParts[name];
  return <svg className="logo" aria-hidden="true" viewBox={box.join(" ")} width={wide ? long : size} height={wide ? size : long}>
    {parts ? parts.map(([path, colors], index) => <path key={index} className="tinted" style={tint(colors)} d={path} />)
      : <path className={mono ? "" : "tinted"} style={mono ? undefined : tint(logoColors[name])} d={logoPaths[name]}
          {...(stroked ? { fill: "none", strokeWidth: 1.5, strokeLinecap: "round", strokeLinejoin: "round" } : {})}
          stroke={stroked ? "currentColor" : undefined} data-stroked={stroked || undefined} />}
  </svg>;
}

const glyphs = {
  folder: <path d="M2 4.5c0-1 .6-1.5 1.5-1.5h3l1.5 2h5c1 0 1.5.5 1.5 1.5v5c0 1-.5 1.5-1.5 1.5h-9.500c-1 0-1.500-.5-1.500-1.500zM2 6.500h12.300" />,
  globe: <><circle cx="8" cy="8" r="6.500" /><path d="M1.500 8h13M8 1.500c4.200 4 4.200 9 0 13M8 1.500c-4.200 4-4.200 9 0 13" /></>,
  gear: <><circle cx="8" cy="8" r="2.600" /><circle cx="8" cy="8" r="5.200" /><path d="M8 1v1.800M8 13.200V15M1 8h1.800M13.200 8H15M3 3l1.300 1.300M11.700 11.700 13 13M13 3l-1.300 1.300M4.300 11.700 3 13" /></>,
  plus: <path d="M8 3v10M3 8h10" />,
  minus: <path d="M3 8h10" />,
  search: <><circle cx="7" cy="7" r="4.500" /><path d="m10.500 10.500 3.500 3.500" /></>,
  chevron: <path d="m6 3.500 4.500 4.500L6 12.500" />,
  menu: <path d="M1 3h14M1 8h14M1 13h14" strokeWidth="2" />,
  more: <g fill="currentColor" stroke="none"><circle cx="8" cy="3" r="1.300" /><circle cx="8" cy="8" r="1.300" /><circle cx="8" cy="13" r="1.300" /></g>,
  play: <path d="M4 2.500v11l9-5.500z" fill="currentColor" stroke="none" />,
  stop: <path d="M3 3h10v10H3z" fill="currentColor" stroke="none" />,
  refresh: <path d="M13 5.500A5.700 5.700 0 1 0 13.700 8M13.500 2v3.700H9.800" />,
  eject: <path d="M8 3 3 9h10zM3 11h10v2H3z" fill="currentColor" stroke="none" />,
  terminal: <><rect x="1.500" y="2.500" width="13" height="11" rx="1.500" /><path d="m4 6 2 2-2 2M8 10h3" /></>,
  warning: <path d="M8 1.500 15 14H1zM8 6v4M8 11.500v.5" />,
  link: <path d="M6.500 9.500 9.500 6.500M7 5l2-2a2.800 2.800 0 0 1 4 4l-2 2M9 11l-2 2a2.800 2.800 0 0 1-4-4l2-2" />,
  trash: <path d="M2.500 4h11M6 4V2.500h4V4M4 4l.5 10h7L12 4M6.500 6.500v5M9.500 6.500v5" />,
  file: <path d="M4 1.500h5.500L13 5v9.500H4zM9 1.500V5h4M6 8h5M6 11h5" />,
  copy: <path d="M5 4.500h8v9.500H5zM3 11.500V2h7.500" />,
  code: <path d="M5 4 1.500 8 5 12M11 4l3.500 4L11 12" />,
  send: <path d="M14.500 1.500 1.500 7l5 2.500 2.500 5zM6.500 9.500l8-8" />,
  disk: <><rect x="3" y="1.500" width="10" height="13" rx="1.500" /><circle cx="8" cy="7.500" r="3" /></>,
  shield: <path d="M8 1.500 13.500 3v5c0 3.500-3 5.500-5.500 6.500C5.500 13.500 2.500 11.500 2.500 8V3z" />,
  mail: <path d="M1.500 3.500h13v9h-13zM1.500 4 8 9l6.500-5" />,
  person: <><circle cx="8" cy="5" r="3" /><path d="M2.500 14.500c0-6 11-6 11 0" /></>,
  tunnel: <path d="M5 13V3L2.500 5.500M11 3v10l2.500-2.500" />,
  look: <><rect x="1.500" y="2.500" width="13" height="9" rx="1" /><path d="M5 14.500h6M6 9l5-5" /></>,
  broom: <path d="m9 2 4.500 4.500L8 12H5L2.500 9.500zM5.500 6.500l4.500 4M2 14.500h12" />,
  info: <><circle cx="8" cy="8" r="6.500" /><path d="M8 7v4.500M8 4.500v.5" /></>,
  key: <><circle cx="4.500" cy="8" r="3" /><path d="M7.500 8H15M12 8v3" /></>,
  moon: <path d="M13.500 10A6 6 0 0 1 6 2.500 6 6 0 1 0 13.500 10z" />,
  close: <path d="m3.500 3.500 9 9M12.500 3.500l-9 9" />,
};
export type IconName = keyof typeof glyphs;

export function Icon({ name, size = 16 }: { name: IconName; size?: number }) {
  return <svg className="icon" aria-hidden="true" viewBox="0 0 16 16" width={size} height={size} fill="none" stroke="currentColor"
    strokeWidth="1.300" strokeLinecap="round" strokeLinejoin="round">{glyphs[name]}</svg>;
}

export function KindIcon({ kind, size = 18 }: { kind: string; size?: number }) {
  if (kind === "wp") return <Logo name="wordpress" size={size} />;
  if (kind === "ps") return <Logo name="prestashop" size={size} />;
  return <Icon name="folder" size={size} />;
}
