// Nexum Dev Stack: copia local. Si esta página es la copia local de una web de verdad (lo sabe fondo.js), un
// marco rojo alrededor y la etiqueta «COPIA LOCAL», a la derecha: en la barra de administración de WordPress
// o en la cabecera del back office de PrestaShop, justo antes del nombre del usuario; en el editor de Elementor,
// abajo a la derecha (arriba están sus barras); en lo demás, arriba a la derecha. Se apaga y se enciende desde
// el icono de la extensión (el aviso del icono, «LOC», sale siempre). Va encima de todo y los clics lo
// atraviesan (no tapa ningún botón). Fuera de la página: en su propio elemento, con sus estilos cerrados (ni
// los de la web lo cambian ni los suyos cambian la web), y con estilos puestos desde aquí, no con una hoja (lo
// que una web prohíbe con su Content-Security-Policy no le afecta). No cambia nada de la web.
(() => {
  if (window.top !== window) return;

  // Lo que está a la derecha de la barra de arriba y no hay que tapar (el nombre del usuario y lo que lleva al
  // lado): la etiqueta va a la izquierda del primero que se vea
  const ANCHORS = [
    // WordPress: la parte derecha de su barra (la búsqueda y «Hola, …»)
    "#wp-admin-bar-top-secondary",
    // PrestaShop 1.7, 8 y 9: depuración, mantenimiento, «Ver mi tienda», notificaciones y el empleado
    "#header-debug-mode-container", "#header-maintenance-mode-container", "#header-shop-list-container",
    "#header-notifications-container", "#header-employee-container", ".employee-dropdown",
    // PrestaShop 1.6: la tienda y el empleado
    "#header_shop", "#header_employee_box", "#employee_infos",
  ];
  const MARGIN = 10;

  const set = (el, css) => {
    for (const [k, v] of Object.entries(css)) el.style.setProperty(k, v, "important");
  };
  let box = null, tag = null, timer = 0;

  function anchor() {
    // (de los que se ven arriba, en la mitad derecha, el de más a la izquierda)
    let best = null;
    for (const s of ANCHORS) {
      const el = document.querySelector(s);
      if (!el) continue;
      const r = el.getBoundingClientRect();
      if (r.width > 0 && r.height > 0 && r.top < 80 && r.bottom > 0 && r.left > innerWidth / 2 && (!best || r.left < best.left)) {
        best = r;
      }
    }
    return best;
  }

  function place() {
    if (!tag) return;
    const h = tag.offsetHeight || 20;
    const r = anchor();
    const pos = {top: "auto", bottom: "auto", left: "auto", right: "auto"};
    if (r) {
      pos.right = Math.max(MARGIN, innerWidth - r.left + MARGIN) + "px";
      pos.top = Math.max(0, r.top + (r.height - h) / 2) + "px";
    } else if (document.body && document.body.classList.contains("elementor-editor-active")) {
      pos.right = MARGIN + "px";
      pos.bottom = MARGIN + "px";
    } else {
      pos.right = MARGIN + "px";
      pos.top = "6px";
    }
    set(tag, pos);
  }

  function draw() {
    if (box) return;
    box = document.createElement("nexum-copia-local");
    set(box, {all: "initial", position: "fixed", inset: "0", "pointer-events": "none", "z-index": "2147483647",
              display: "block", margin: "0", padding: "0"});
    const root = box.attachShadow({mode: "closed"});
    const frame = document.createElement("div");
    set(frame, {position: "absolute", inset: "0", border: "3px solid #d93025", "box-sizing": "border-box",
                "pointer-events": "none"});
    tag = document.createElement("div");
    set(tag, {position: "absolute", background: "#d93025", color: "#fff", font: "700 11px/1.7 system-ui, sans-serif",
              padding: "0 9px", "border-radius": "10px", "white-space": "nowrap", "pointer-events": "none",
              "letter-spacing": "0.04em", "box-shadow": "0 1px 3px rgba(0, 0, 0, .3)"});
    tag.textContent = "COPIA LOCAL";
    root.append(frame, tag);
    const put = () => {
      if (box && !box.isConnected && document.documentElement) document.documentElement.appendChild(box);
      place();
    };
    put();
    // (la barra de la web puede llegar después o moverse; y si la web rehace la página entera y lo quita, vuelve)
    timer = setInterval(put, 1000);
    addEventListener("resize", place);
  }

  function clear() {
    if (!box) return;
    clearInterval(timer);
    removeEventListener("resize", place);
    box.remove();
    box = tag = null;
  }

  try {
    chrome.runtime.sendMessage({nexum: "estado"}, r => {
      if (chrome.runtime.lastError || !r || !r.host || r.host !== location.hostname.toLowerCase()) return;
      // (encendido salvo que se haya apagado desde el icono; al cambiarlo, al momento)
      chrome.storage.local.get({aviso: true}, s => {
        if (!chrome.runtime.lastError && s.aviso) draw();
      });
      chrome.storage.onChanged.addListener((changes, area) => {
        if (area === "local" && changes.aviso) changes.aviso.newValue ? draw() : clear();
      });
    });
  } catch (e) {
    // (la extensión se ha recargado o quitado: esta página ya no puede hablar con ella)
  }
})();
