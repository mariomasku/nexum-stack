// Nexum Dev Stack: copia local. Una web de verdad (ni .local, ni .test, ni localhost) cuya página se ha
// traído de este mismo equipo (127.x o ::1) tiene su dominio falseado en /etc/hosts: es la copia local de
// Nexum, no la web real. Se mira en cada página que se abre, con la dirección a la que se ha conectado el
// navegador: no se pregunta nada a Nexum ni se lee ningún fichero. No se cambia nada de lo que manda la web.

const NOT_REAL = /(^|\.)(local|test|localhost)$/;

function realDomain(host) {
  // (un nombre con punto, que no es una dirección IP ni uno de los de este equipo)
  return host.includes(".") && !NOT_REAL.test(host) && !/^[0-9.]+$/.test(host) && !host.includes(":");
}

function loopback(ip) {
  ip = (ip || "").toLowerCase().replace(/^\[|\]$/g, "");
  return ip.startsWith("127.") || ip === "::1" || ip.startsWith("::ffff:127.");
}

// Pestaña -> dominio falseado que se ve en ella ("" si ninguno), y dominio -> falseado la última vez que se vio
// (para una página que sale de la caché del navegador, sin dirección). En la sesión del navegador: el
// proceso de fondo de una extensión se para y vuelve a arrancar solo
const tabs = {};
const hosts = {};
const ready = chrome.storage.session.get(null).then(s => {
  Object.assign(tabs, s.tabs || {});
  Object.assign(hosts, s.hosts || {});
});

function save() {
  chrome.storage.session.set({tabs, hosts}).catch(() => {});
}

function show(tabId, host) {
  const p = [
    chrome.action.setBadgeText({tabId, text: host ? "LOC" : ""}),
    chrome.action.setBadgeBackgroundColor({tabId, color: "#d93025"}),
    chrome.action.setTitle({tabId, title: host ? "COPIA LOCAL: " + host + " se está viendo desde este equipo (dominio falseado). No es la web real."
                                               : "Nexum Dev Stack: esta pestaña no es una copia local"}),
  ];
  // (la pestaña puede haberse cerrado entretanto)
  Promise.all(p).catch(() => {});
}

chrome.webRequest.onResponseStarted.addListener(d => {
  if (d.tabId < 0) return;
  let host;
  try {
    host = new URL(d.url).hostname.toLowerCase();
  } catch (e) {
    return;
  }
  ready.then(() => {
    let fake;
    if (d.ip) {
      fake = realDomain(host) && loopback(d.ip);
      hosts[host] = fake;
    } else {
      fake = hosts[host] === true;
    }
    tabs[d.tabId] = fake ? host : "";
    save();
    show(d.tabId, tabs[d.tabId]);
  });
}, {urls: ["http://*/*", "https://*/*"], types: ["main_frame"]});

// La página (aviso.js) pregunta al empezar a cargarse: si es una copia local, su dominio. Y entonces vuelve a
// poner el aviso del icono (Chrome lo quita de la pestaña al cambiar de página)
chrome.runtime.onMessage.addListener((msg, sender, reply) => {
  // (el panel del icono: si la pestaña de delante es una copia local)
  if (msg && msg.nexum === "pestaña" && !sender.tab && Number.isInteger(msg.tabId)) {
    ready.then(() => reply({host: tabs[msg.tabId] || ""}));
    return true;
  }
  if (!msg || msg.nexum !== "estado" || !sender.tab || sender.frameId !== 0) return false;
  ready.then(() => {
    const host = tabs[sender.tab.id] || "";
    show(sender.tab.id, host);
    reply({host});
  });
  return true;
});

chrome.tabs.onRemoved.addListener(tabId => {
  ready.then(() => {
    delete tabs[tabId];
    save();
  });
});
