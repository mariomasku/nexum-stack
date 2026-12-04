import { readFile, writeFile } from "node:fs/promises";
import { createHash } from "node:crypto";
import { dirname, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const desktop = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const root = resolve(desktop, "..");
const roadmap = JSON.parse(await readFile(resolve(desktop, "migration/roadmap.json"), "utf8"));
const platforms = ["windows", "linux", "macos"];
const states = { pending: "Pendiente", partial: "Parcial", implemented: "Código conectado" };
const tasks = new Map(roadmap.tasks.map(task => [task.id, task]));
if (tasks.size !== roadmap.tasks.length) throw new Error("Hay identificadores de tarea repetidos.");
for (const task of tasks.values()) {
  for (const id of task.dependsOn) if (!tasks.has(id)) throw new Error(`${task.id}: dependencia desconocida ${id}.`);
  for (const state of Object.values(task.implementation)) if (!(state in states)) throw new Error(`${task.id}: estado desconocido ${state}.`);
}
const link = (output, path) => relative(dirname(output), resolve(root, path)).replaceAll("\\", "/");
const escape = text => String(text).replaceAll("|", "\\|").replaceAll("\n", " ");
const output = resolve(desktop, "ROADMAP.md");
const lines = ["# Roadmap de migración completa a Tauri", "",
  `Actualizado: ${roadmap.updated}. Rama: \`${roadmap.branch}\`.`, "",
  "Fuente de seguimiento: [migration/roadmap.json](migration/roadmap.json). Este documento se genera; editar fuente y ejecutar `npm run migration:update`.", "",
  "**Código conectado no significa validado. No hay porcentaje global de migración: las tareas tienen tamaños y riesgos distintos.**", "",
  "## Trabajo activo y siguiente entrega", ""];
for (const id of roadmap.active) {
  const task = tasks.get(id);
  if (!task) throw new Error(`Tarea activa desconocida: ${id}`);
  lines.push(`- **${id} · ${task.title}.** ${task.acceptance}`);
}
lines.push("", roadmap.next, "",
  "## Reglas y definición de terminado", "", ...roadmap.rules.map(rule => `- ${rule}`), "",
  "Una tarea se cierra únicamente con código, evidencia funcional/visual de los destinos afectados y actualización de [PARITY.md](PARITY.md). Las pruebas siguen bajo solicitud expresa; mientras no se pidan, el estado de validación permanece pendiente.", "");
for (const phase of roadmap.phases) {
  lines.push(`## ${phase.title}`, "", "| ID | Trabajo | Windows | Linux | macOS | Depende de |", "|---|---|---|---|---|---|");
  const selected = roadmap.tasks.filter(task => task.phase === phase.id);
  for (const task of selected) lines.push(`| ${task.id} | ${escape(task.title)} | ${platforms.map(platform => states[task.implementation[platform]] ?? "No aplica").join(" | ")} | ${task.dependsOn.join(", ") || "—"} |`);
  lines.push("");
  for (const task of selected) {
    lines.push(`**${task.id} — Cierre:** ${task.acceptance}`);
    if (task.evidence?.length) lines.push(`Fuentes: ${task.evidence.map(path => `[${path}](${link(output, path)})`).join(", ")}.`);
    lines.push("");
  }
}
lines.push("## Validación por destino", "", "| Destino | Evidencia actual |", "|---|---|");
for (const validation of roadmap.validation) lines.push(`| ${validation.target} | ${validation.state === "pending" ? "Pendiente" : `${validation.date}: ${escape(validation.note)} [Registro](${link(output, validation.evidence)})`} |`);
lines.push("", "## Registro de avances", "");
for (const update of roadmap.updates) lines.push(`- **${update.date}:** ${update.text}`);
lines.push("", "## Cobertura de los motores existentes", "",
  "[Inventario de comandos](migration/COMMANDS.md) generado desde los dispatchers Linux/macOS, con las operaciones nativas tipadas de provisión de Windows.", "",
  "Para continuar: leer este roadmap, revisar `git status`, escoger tarea por dependencias, implementar sin reemplazar cambios ajenos, actualizar estado/evidencia y regenerar documentos. No ejecutar pruebas ni declarar validación por inferencia.", "");

const sources = {
  linux: "src/linux/bash/28-phpmyadmin.sh",
  macos: "src/mac/bash/31-phpmyadmin.sh",
};
const queries = new Set(["gui-vuelta", "gui-datos", "gui-proyectos", "gui-servicios", "gui-hosts", "gui-docker", "gui-docker-conexion", "gui-node", "gui-nginx", "github", "tunel", "gui-limpieza", "componentes", "gui-ramas", "gui-fechas"]);
const operations = new Set(["use", "servicio", "cargar-proyecto", "desmontar-proyecto", "vaciar-cache", "crear-bd", "correo", "tunel-cerrar", "arrancar", "parar", "reiniciar", "instalar", "actualizar"]);
function owner(name) {
  if (/^(gui-ramas-proyecto|rama-proyecto|github|repo|repos)/u.test(name)) return "I03";
  if (/^docker-(copia|recuperar|postgres|nginx|reposo|bd|php|volumen)/u.test(name)) return "I05";
  if (/^(gui-docker|docker)/u.test(name)) return "I04";
  if (/^(gui-node|node-)/u.test(name)) return "I06";
  if (/^(gui-nginx|nginx-)/u.test(name)) return "I07";
  if (/^(gui-wp|wp-|ps-|media-|usuario-pruebas|admin-pruebas|vaciar-cache)/u.test(name)) return "P03";
  if (/^(gui-ramas|gui-parches|gui-fechas)/u.test(name)) return "V01";
  if (/^(instalar|instalador|install|add-php|add-xampp|panel)/u.test(name)) return "V02";
  if (/^(actualizar-a|actualizar-gestor|gui-paquete|gui-crear-acceso)/u.test(name)) return "R04";
  if (/^(actualizar|rehacer)$/u.test(name)) return "V03";
  if (/^(remove|desinstalar|add$|apartar|volver-oficial)/u.test(name)) return "V04";
  if (/^(asegurar|reparar-bd|actualizar-phpmyadmin|cerrar-procesos)/u.test(name)) return "P07";
  if (/^(importar-copias)/u.test(name)) return "R01";
  if (/^(importar-bd|crear-bd|gui-bd)/u.test(name)) return "P05";
  if (/^(exportar-bd|descargar-bd|copiar-bd|borrar-bd|marcar-bd|vincular-bd|gui-bbdd|list-db)/u.test(name)) return "P06";
  if (/^(actualizar-proyecto|exportar-proyecto|gui-exportar-proyecto|gui-proyecto-git|borrar-proyecto|gui-proyectos-tamanos)/u.test(name)) return "P04";
  if (/^montar-proyecto/u.test(name)) return "P02";
  if (/^(cargar-proyecto|desmontar-proyecto|gui-proyectos)/u.test(name)) return "P01";
  if (/^(arreglar-certificados|confiar-certificados|barrera-web)/u.test(name)) return "I02";
  if (/^(gui-hosts|hosts|vhosts|nuevo-dominio|editar-)/u.test(name)) return "I01";
  if (/^correo/u.test(name)) return "I08";
  if (/^tunel/u.test(name)) return "I09";
  if (/^(componentes|piezas-danadas|piezas-dañadas|descargas|limp|gui-limp|copias)/u.test(name)) return "I10";
  if (/^(ventana|gui$)/u.test(name)) return "D02";
  if (/^(manual|novedades|acerca|about)/u.test(name)) return "D05";
  if (/^(use|usar|disable|desactivar|arrancar|start|parar|stop|reiniciar|restart|servicio|procesos|status|estado|list$)/u.test(name)) return "V05";
  return "M02";
}
const inventory = new Map();
const signatures = [];
for (const [platform, source] of Object.entries(sources)) {
  const text = (await readFile(resolve(root, source), "utf8")).replaceAll("\r\n", "\n");
  const sourceLines = text.split("\n");
  const switches = sourceLines.flatMap((line, index) => line === 'case "$1" in' ? [index] : []);
  const start = switches.at(-1);
  if (start === undefined) throw new Error(`Dispatcher no encontrado: ${source}`);
  signatures.push(`${platform}: ${createHash("sha256").update(text).digest("hex")}`);
  for (let index = start + 1; index < sourceLines.length && sourceLines[index] !== "esac"; index += 1) {
    const match = /^ {4}([\p{L}\p{N}_|.-]+)\)/u.exec(sourceLines[index]);
    if (!match) continue;
    const aliases = match[1].split("|");
    const name = aliases[0];
    const item = inventory.get(name) ?? { name, aliases: new Set(), sources: {}, task: owner(name) };
    aliases.forEach(alias => item.aliases.add(alias));
    item.sources[platform] = { path: source, line: index + 1 };
    inventory.set(name, item);
  }
}
const commandsOutput = resolve(desktop, "migration/COMMANDS.md");
const commands = ["# Inventario de comandos y operaciones", "",
  "## Windows nativo", "",
  "| Contrato IPC | Bloque | Adaptador Windows |", "|---|---|---|",
  "| `nativeStackCatalog` | W01 | Consulta del manifiesto x64 y del runtime Visual C++ |",
  "| `installNativeStack` | W01/W02 | Descarga verificada, inicialización privada y registro de una pila |",
  "| `installPhpMyAdmin` | W03 | Instala el paquete verificado y activa el acceso local al arrancar Apache |",
  "| `installPerl` | W03 | Instala Strawberry Perl portable, verifica versión y configura CGI local |",
  "| `installFtp` | W03 | Prepara cuenta privada y raíz web para FTP nativo integrado |",
  "| `databases` | P05 | Lista bases de usuario en MariaDB de la pila activa gestionada |",
  "| `createDatabase` | P05 | Crea una base nueva con credenciales privadas de la pila activa |",
  "| `backupDatabase` | P05/P06 | Genera una copia SQL privada antes de continuar con reemplazos o exportación |",
  "| `select_sql_file` | P05 | Selector nativo SQL, gzip y ZIP |",
  "| `importDatabase` | P05 | Preparación de SQL/gzip/zip, copia previa, cuenta limitada, restauración y proyecto opcional |",
  "| `recoverDatabase` | P05 | Restaura una copia registrada o conserva datos y retira credenciales temporales |",
  "| `cancel_task` | M03 | Cancela preparación nativa y rechaza cancelación durante fases críticas |",
  "| `select_sql_export` | P06 | Selector nativo de destino para un SQL nuevo |",
  "| `exportDatabase` | P06 | Exporta desde una copia privada sin reemplazar destino |",
  "| `copyDatabase` | P06 | Duplica una base en un nombre nuevo de la pila activa |",
  "| `markDatabase` | P06 | Marca persistente por pila, sin borrar datos |",
  "| `deleteDatabase` | P06 | Confirmación por nombre, copia previa y registro recuperable antes de borrar |", "",
  "## Linux/macOS", "", "Generado desde los dispatchers fuente. La generación solo lee los archivos de origen.", "",
  "Cobertura del adaptador Unix. `consulta` significa comando consultable. `acción` significa operación tipada conectada. Varias órdenes tienen subacciones pendientes.", "",
  "| Comando principal | Alias | Linux | macOS | Bloque | Adaptador Unix |", "|---|---|---|---|---|---|"];
for (const item of [...inventory.values()].sort((a, b) => a.name.localeCompare(b.name, "es"))) {
  const locations = ["linux", "macos"].map(platform => {
    const source = item.sources[platform];
    return source ? `[línea ${source.line}](${link(commandsOutput, source.path)}#L${source.line})` : "—";
  });
  const aliases = [...item.aliases];
  const coverage = aliases.some(alias => operations.has(alias)) ? "acción"
    : aliases.some(alias => queries.has(alias)) ? "consulta" : "pendiente";
  commands.push(`| \`${item.name}\` | ${[...item.aliases].map(alias => `\`${escape(alias)}\``).join(", ")} | ${locations.join(" | ")} | ${item.task} | ${coverage} |`);
}
commands.push("", "## Huellas de fuentes", "", ...signatures.map(signature => `- \`${signature}\``), "",
  "Los bloques son agrupaciones de trabajo; confirmar cada subacción y plataforma antes de marcarla migrada. Comandos internos de compilación/CLI no necesitan exponerse como shell arbitrario a la UI.", "");

if (process.argv.includes("--write")) {
  await writeFile(output, lines.join("\n"), "utf8");
  await writeFile(commandsOutput, commands.join("\n"), "utf8");
  console.log(`Roadmap e inventario actualizados: ${roadmap.tasks.length} bloques, ${inventory.size} comandos principales.`);
} else {
  console.log(`Nexum Tauri · ${roadmap.updated} · ${roadmap.branch}`);
  for (const platform of platforms) {
    const counts = Object.keys(states).map(state => `${states[state]}: ${roadmap.tasks.filter(task => task.implementation[platform] === state).length}`);
    console.log(`${platform}: ${counts.join(" · ")}`);
  }
  console.log(`Trabajo activo: ${roadmap.active.join(", ")}. Inventario: ${inventory.size} comandos principales.`);
  console.log("Implementación y validación se siguen por separado. Sin porcentaje global ni ejecución de pruebas.");
}
