// Nexum Dev Stack: copia local. El panel del icono: si la pestaña de delante es una copia local y el interruptor
// del aviso en la página (marco rojo y «COPIA LOCAL»), que se guarda y vale para todas las pestañas al momento.
const box = document.getElementById("aviso");
chrome.storage.local.get({aviso: true}, s => {
  box.checked = !!s.aviso;
});
box.addEventListener("change", () => {
  chrome.storage.local.set({aviso: box.checked});
});
chrome.tabs.query({active: true, currentWindow: true}, tabs => {
  if (!tabs || !tabs.length) return;
  chrome.runtime.sendMessage({nexum: "pestaña", tabId: tabs[0].id}, r => {
    if (chrome.runtime.lastError || !r || !r.host) return;
    const p = document.getElementById("estado");
    p.textContent = "Esta pestaña es tu copia local de " + r.host + ": no es la web real.";
    p.className = "local";
  });
});
