# Matriz de paridad Tauri

Estado de código, con build frontend, comprobación Rust y arranque/cierre de `dev`
verificados en Windows x64; **sin validación funcional de motores ni de Linux/macOS**. “Consulta” significa
petición conectada al motor existente; no equivale a pantalla completa. “Pendiente”
no se considera incompatibilidad permanente ni función descartada.

| Capacidad / aceptación | Linux/macOS | Windows nativo |
|---|---|---|
| Ventana, navegación actual, tema, tipografía | Implementado, sin validar visualmente | Implementado, sin validar visualmente |
| Diagnóstico y versión del motor | Ruta instalada, permisos y APP_VERSION | Adaptador nativo y directorio privado |
| Descubrir versiones instaladas | Consulta `gui-datos`, tabla y activar | `stack.json`, tabla y activar pila preparada |
| Instalar PHP/parches/XAMPP y componentes | Pendiente UI y operaciones | Pendiente catálogo, descarga, SHA-256, extracción e inicialización |
| Actualizar/desinstalar versiones con copias | Pendiente | Pendiente |
| Arrancar/parar/reiniciar pila y servicios | Operación tipada sobre motor actual | Supervisor de Apache/MariaDB propios; sin provisión |
| FTP/Perl/phpMyAdmin y configuración de pila | Datos parciales; acciones pendientes | Pendiente alternativas y catálogo por plataforma |
| Listar proyectos WordPress/PrestaShop/otros | Consulta `gui-proyectos` | Directorio `projects`, tipo por archivos |
| Cargar/desmontar proyecto y vaciar caché | Operaciones conectadas | Pendiente |
| Nuevo proyecto, importación de carpetas, clonado | Pendiente asistente | Pendiente |
| Configuración WordPress/PrestaShop y medios | Motor conservado; UI pendiente | Pendiente port nativo |
| BBDD: listado y creación | Consulta `gui-datos`, operación crear | Pendiente |
| BBDD: importar/exportar/copiar/borrar/vincular | Pendiente UI con confirmación y copias | Pendiente |
| Avisos, reparaciones y seguridad | Registros disponibles; presentación/acciones pendientes | Pendiente políticas equivalentes |
| Dominios/hosts/vhosts/certificados | Consulta `gui-hosts`; edición y confianza pendientes | Pendiente ayudante UAC y configuración |
| Docker: proyectos, contenedores, imágenes, volúmenes | Consulta; tablas iniciales, acciones pendientes | Pendiente integración con motor opcional |
| Docker: PostgreSQL, copias, reposo, PHP-FPM, DNS | Pendiente UI y paridad por plataforma | Pendiente diseño sin dependencia WSL de Nexum |
| Node.js y Nginx | Consulta; componentes visuales/acciones pendientes | Pendiente |
| GitHub: cuenta, token seguro, repositorios y ramas | Estado conectado; asistentes pendientes | Pendiente Credential Manager y operaciones Git |
| Correo de pruebas y visor Mailpit | Consulta, activar/desactivar | Pendiente |
| Túneles: instalar/abrir/cerrar y duración | Estado y cerrar; resto pendiente | Pendiente |
| Limpieza, componentes, copias y configuración avanzada | Consultas; acciones pendientes | Pendiente |
| PTY, sudo, cancelación y salida de tareas | Puente implementado; requiere revisar equivalencia de seguridad | Operaciones Rust cortas; cancelación y progreso granular pendientes |
| Terminal interactiva integrada | Pendiente | Pendiente ConPTY |
| Bandeja, restauración de ventana y autoinicio | Pendiente | Pendiente |
| Navegador, carpetas y VS Code | HTTP/HTTPS conectado; carpetas/editor pendientes | HTTP/HTTPS conectado; carpetas/editor pendientes |
| Historial de tareas | Acotado en memoria, no persistente | Acotado en memoria, no persistente |
| Negociación de compatibilidad motor/UI | APP_VERSION detectado; negociación pendiente | Versión local inicial; negociación pendiente |
| Actualizar app y motor con firmas | Pendiente | Pendiente |
| Paquetes .deb/.dmg/NSIS | Configuración y workflow manual, sin ejecutar | Configuración y workflow manual, sin ejecutar |
| Importación desde instalaciones previas | Motores/datos conservados, sin traslado | Pendiente importación explícita desde WSL por archivos |
| Arquitecturas adicionales | Linux ARM64 y Mac Intel sin acreditar componentes | x64 sin acreditar componentes |

## Orden siguiente

1. Compilar y revisar seguridad del puente cuando el usuario solicite validación;
   corregir fallos antes de usar datos reales.
2. Completar provisión Windows nativa con catálogo verificable y configuración privada.
3. Portar operaciones de proyectos y BBDD, con copias y recuperación ante interrupción.
4. Completar asistentes Unix y Windows, integraciones y funciones restantes de matriz.
5. Validar visualmente, empaquetar, firmar y negociar actualizaciones antes de reemplazar
   interfaces actuales. No declarar paridad mientras queden entradas pendientes.
