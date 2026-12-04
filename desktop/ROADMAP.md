# Roadmap de migración completa a Tauri

Actualizado: 2026-12-04. Rama: `feat/tauri-multiplatform`.

Fuente de seguimiento: [migration/roadmap.json](migration/roadmap.json). Este documento se genera; editar fuente y ejecutar `npm run migration:update`.

**Código conectado no significa validado. No hay porcentaje global de migración: las tareas tienen tamaños y riesgos distintos.**

## Trabajo activo y siguiente entrega

- **M01 · Reproducir diseño original en todas las pantallas y diálogos.** Comparación por pantalla con capturas originales; navegación, iconos, tamaños, foco y estados equivalentes.
- **M03 · Tareas, progreso, sudo, cancelación, exclusión y recuperación.** Cancelación y cierre seguro, secretos ocultos, bloqueos por recurso y recuperación tras interrupción; sin descendientes propios huérfanos.
- **V01 · Catálogo PHP, soporte, fechas y parche concreto.** Catálogo actualizado, soporte y fechas correctas; selector de parches publicados y errores de red recuperables.
- **V02 · Instalar versiones PHP y XAMPP compatibles.** Selección, revisión, ejecución real y resultado por versión; sin activar ni modificar instalaciones ajenas automáticamente.
- **W03 · Alternativas Windows para FTP/Perl/phpMyAdmin y componentes.** Equivalentes disponibles o limitación real documentada; componentes/licencias compatibles sin ocultar trabajo pendiente.
- **P05 · BBDD: consulta, autenticación e importación con copia.** SQL/gzip/zip grandes, progreso, copia antes de reemplazar, selección de proyecto y recuperación de fallo/interrupción.
- **P06 · BBDD: exportar, copiar, borrar y marcar.** Copias verificables, compatibilidad entre versiones y protección ante destino existente; nunca copiar datadir entre SO.

Continuar P06 con selección de pila destino gestionada y comprobación de compatibilidad para copia SQL entre versiones, sin sobrescribir bases existentes ni copiar datadir. Cuando se soliciten pruebas, validar marcas persistentes, borrado con copia previa y recuperación tras interrupción, además de exportación y duplicación. Código posterior al último release pendiente de compilar.

## Reglas y definición de terminado

- Conservar diseño y flujos originales; no confundir botones visibles con funciones migradas.
- Windows nativo sin WSL obligatorio. Linux/macOS reutilizan motores Bash durante transición.
- Unión de funciones existentes, catálogo de componentes según plataforma y arquitectura.
- Implementado significa código conectado; no significa probado ni apto para producción.
- Sin pruebas, compilaciones, arranque de aplicación o servicios hasta solicitud expresa. Cerrar todos los procesos propios al probar.
- No trasladar datos automáticamente ni copiar directorios MariaDB entre sistemas.
- Mantener interfaces anteriores hasta cierre de paridad, datos y validación por destino.
- Actualizar este archivo y regenerar ROADMAP.md/COMMANDS.md en cada avance. No publicar ni hacer push sin petición.

Una tarea se cierra únicamente con código, evidencia funcional/visual de los destinos afectados y actualización de [PARITY.md](PARITY.md). Las pruebas siguen bajo solicitud expresa; mientras no se pidan, el estado de validación permanece pendiente.

## 0 · Seguimiento y contratos

| ID | Trabajo | Windows | Linux | macOS | Depende de |
|---|---|---|---|---|---|
| M00 | Roadmap e inventario de comandos fuente | Código conectado | Código conectado | Código conectado | — |
| M01 | Reproducir diseño original en todas las pantallas y diálogos | Parcial | Parcial | Parcial | M00 |
| M02 | Normalizar protocolos y negociar versión/capacidades | Parcial | Parcial | Parcial | M00 |
| M03 | Tareas, progreso, sudo, cancelación, exclusión y recuperación | Parcial | Parcial | Parcial | M02 |

**M00 — Cierre:** Tareas con dependencias, fuentes y criterio de cierre; inventario regenerable de ambos motores.
Fuentes: [desktop/scripts/migration.mjs](scripts/migration.mjs), [desktop/migration/roadmap.json](migration/roadmap.json).

**M01 — Cierre:** Comparación por pantalla con capturas originales; navegación, iconos, tamaños, foco y estados equivalentes.
Fuentes: [desktop/src/shell.tsx](src/shell.tsx), [desktop/src/pages](src/pages), [ayuda/img/linux](../ayuda/img/linux).

**M02 — Cierre:** UI habilita acciones por capacidad real y versión compatible; schemas Linux/macOS y registros desconocidos tratados sin inventar datos.
Fuentes: [desktop/src-tauri/src/model.rs](src-tauri/src/model.rs), [desktop/src-tauri/src/protocol.rs](src-tauri/src/protocol.rs), [desktop/src/versionCatalog.ts](src/versionCatalog.ts).

**M03 — Cierre:** Cancelación y cierre seguro, secretos ocultos, bloqueos por recurso y recuperación tras interrupción; sin descendientes propios huérfanos.
Fuentes: [desktop/src-tauri/src/tasks.rs](src-tauri/src/tasks.rs), [desktop/src-tauri/resources/unix_task.py](src-tauri/resources/unix_task.py), [desktop/src-tauri/src/process.rs](src-tauri/src/process.rs).

## 1 · Pilas, instalación y Windows nativo

| ID | Trabajo | Windows | Linux | macOS | Depende de |
|---|---|---|---|---|---|
| V01 | Catálogo PHP, soporte, fechas y parche concreto | Pendiente | Parcial | Parcial | M02 |
| V02 | Instalar versiones PHP y XAMPP compatibles | Pendiente | Código conectado | Código conectado | V01, M03 |
| V03 | Actualizar pila con copia cuando cambie MariaDB | Pendiente | Código conectado | Código conectado | V02 |
| V04 | Desinstalar, registrar y recuperar pilas con protección de datos | Pendiente | Pendiente | Pendiente | V03, P05 |
| V05 | Activación, arranque y configuración de servicios | Parcial | Parcial | Parcial | M03 |
| W01 | Provisión Windows: catálogo verificable y descarga | Código conectado | No aplica | No aplica | M02, M03 |
| W02 | Provisión Windows: configuración e inicialización privadas | Código conectado | No aplica | No aplica | W01 |
| W03 | Alternativas Windows para FTP/Perl/phpMyAdmin y componentes | Parcial | No aplica | No aplica | W02 |

**V01 — Cierre:** Catálogo actualizado, soporte y fechas correctas; selector de parches publicados y errores de red recuperables.
Fuentes: [desktop/src/versionCatalog.ts](src/versionCatalog.ts), [desktop/src/pages/InstallVersions.tsx](src/pages/InstallVersions.tsx), [src/linux/ventana/10-app-instalar.py](../src/linux/ventana/10-app-instalar.py).

**V02 — Cierre:** Selección, revisión, ejecución real y resultado por versión; sin activar ni modificar instalaciones ajenas automáticamente.
Fuentes: [desktop/src/pages/InstallVersions.tsx](src/pages/InstallVersions.tsx), [desktop/src-tauri/src/engine/unix.rs](src-tauri/src/engine/unix.rs).

**V03 — Cierre:** Confirmación y --copia; fallo de copia impide continuar; componentes y datos coherentes al terminar.
Fuentes: [desktop/src/pages/Versions.tsx](src/pages/Versions.tsx), [desktop/src-tauri/src/engine/unix.rs](src-tauri/src/engine/unix.rs).

**V04 — Cierre:** Bloqueos de dependencia, revisión de impacto, copia/restauración y eliminación limitada a pila seleccionada.
Fuentes: [src/linux/bash/15-administrador-pruebas-paneles.sh](../src/linux/bash/15-administrador-pruebas-paneles.sh), [src/mac/bash/28-bbdd-xampp-x-docker.sh](../src/mac/bash/28-bbdd-xampp-x-docker.sh).

**V05 — Cierre:** Solo pila activa, puertos y exposición reales, parada MariaDB normal, FTP opcional y colisiones explícitas.
Fuentes: [desktop/src-tauri/src/engine/windows.rs](src-tauri/src/engine/windows.rs), [src/linux/bash/12-correo-pruebas.sh](../src/linux/bash/12-correo-pruebas.sh).

**W01 — Cierre:** Manifest por arquitectura con origen, versión, licencia y SHA-256; descarga acotada, extracción segura y runtime C++ diagnosticado.
Fuentes: [desktop/migration/windows-x64.json](migration/windows-x64.json), [desktop/src-tauri/src/engine/windows/provision.rs](src-tauri/src/engine/windows/provision.rs), [desktop/src/pages/InstallVersions.tsx](src/pages/InstallVersions.tsx).

**W02 — Cierre:** Apache/PHP/MariaDB operativos sin configuración manual, loopback, secretos protegidos, instalación atómica y reversión al fallar.
Fuentes: [desktop/src-tauri/src/engine/windows/provision.rs](src-tauri/src/engine/windows/provision.rs), [desktop/src-tauri/src/engine/windows.rs](src-tauri/src/engine/windows.rs), [desktop/VALIDATION.md](VALIDATION.md).

**W03 — Cierre:** Equivalentes disponibles o limitación real documentada; componentes/licencias compatibles sin ocultar trabajo pendiente.
Fuentes: [desktop/migration/windows-x64.json](migration/windows-x64.json), [desktop/src-tauri/src/engine/windows/provision.rs](src-tauri/src/engine/windows/provision.rs), [desktop/src/pages/Versions.tsx](src/pages/Versions.tsx).

## 2 · Proyectos y bases de datos

| ID | Trabajo | Windows | Linux | macOS | Depende de |
|---|---|---|---|---|---|
| P01 | Descubrir, cargar, desmontar y vincular entornos | Parcial | Parcial | Parcial | V05 |
| P02 | Nuevo proyecto, carpetas existentes y clonado | Pendiente | Pendiente | Pendiente | P01, I03 |
| P03 | WordPress/PrestaShop, administrador, caché y medios | Pendiente | Parcial | Parcial | P01, P05 |
| P04 | Actualizar, exportar, medir y borrar proyectos | Pendiente | Pendiente | Pendiente | P02, P05 |
| P05 | BBDD: consulta, autenticación e importación con copia | Parcial | Parcial | Parcial | V05, M03 |
| P06 | BBDD: exportar, copiar, borrar y marcar | Parcial | Pendiente | Pendiente | P05 |
| P07 | Seguridad/reparación de pilas y BBDD del sistema | Pendiente | Pendiente | Pendiente | P05, I02 |

**P01 — Cierre:** Selección de versión/BBDD/dominio coherente; mismo proyecto, rutas con espacios y rollback al cancelar.
Fuentes: [desktop/src/pages/Projects.tsx](src/pages/Projects.tsx), [desktop/src/data.ts](src/data.ts).

**P02 — Cierre:** Asistente de repositorio/carpeta, PHP y BBDD, con cancelación y sin sobrescribir carpetas ocupadas.

**P03 — Cierre:** Configuración local, panel/admin de pruebas, caché e imágenes equivalentes; secretos fuera de logs.

**P04 — Cierre:** Cambios Git revisables, exportación completa, tamaños reales y borrado con impacto/copia explícitos.

**P05 — Cierre:** SQL/gzip/zip grandes, progreso, copia antes de reemplazar, selección de proyecto y recuperación de fallo/interrupción.
Fuentes: [desktop/src/pages/Databases.tsx](src/pages/Databases.tsx), [desktop/src-tauri/src/engine/windows/databases.rs](src-tauri/src/engine/windows/databases.rs), [src/linux/bash/25-cargar-bases-datos-version.sh](../src/linux/bash/25-cargar-bases-datos-version.sh).

**P06 — Cierre:** Copias verificables, compatibilidad entre versiones y protección ante destino existente; nunca copiar datadir entre SO.
Fuentes: [desktop/src-tauri/src/engine/windows/databases.rs](src-tauri/src/engine/windows/databases.rs), [desktop/src/pages/Databases.tsx](src/pages/Databases.tsx).

**P07 — Cierre:** Avisos reales, copia antes de reparación, phpMyAdmin y tablas de sistema protegidos; no exponer servicios a red.

## 3 · Integraciones y seguridad

| ID | Trabajo | Windows | Linux | macOS | Depende de |
|---|---|---|---|---|---|
| I01 | Dominios, hosts, vhosts, alias y puertos | Pendiente | Parcial | Parcial | V05 |
| I02 | Certificados HTTPS, confianza y barrera entre webs | Pendiente | Pendiente | Pendiente | I01 |
| I03 | GitHub, llavero, cuentas, repositorios y ramas | Pendiente | Parcial | Parcial | M03 |
| I04 | Docker: motor, proyectos y contenedores | Pendiente | Parcial | Parcial | I01, P01 |
| I05 | Docker avanzado: FPM, BBDD, PostgreSQL, copias, DNS y reposo | Pendiente | Pendiente | Pendiente | I04, P06 |
| I06 | Node: versiones, tareas y proyectos | Pendiente | Parcial | Parcial | P01 |
| I07 | Nginx: instalación, proyectos y HTTPS | Pendiente | Parcial | Parcial | I02, P01 |
| I08 | Correo de pruebas Mailpit y visor | Pendiente | Parcial | Parcial | P03 |
| I09 | Túneles Cloudflare y duración | Pendiente | Parcial | Parcial | P01, M03 |
| I10 | Limpieza, descargas, componentes y copias | Pendiente | Parcial | Parcial | P06 |

**I01 — Cierre:** Alta/edición/falseado de dominios y restauración conservan entradas ajenas; Windows usa ayudante UAC restringido.
Fuentes: [desktop/src/pages/Simple.tsx](src/pages/Simple.tsx), [windows/configure-hosts.py](../windows/configure-hosts.py).

**I02 — Cierre:** Confianza limitada a dominios locales activos, claves privadas protegidas, baja de confianza y reglas entre webs equivalentes.

**I03 — Cierre:** Tokens fuera de argumentos/logs, almacén seguro por SO, SSH/HTTPS y cambios/rama coherentes con Git.
Fuentes: [src/comun/repositorios-github/github_command.sh](../src/comun/repositorios-github/github_command.sh), [desktop/src/pages/Simple.tsx](src/pages/Simple.tsx).

**I04 — Cierre:** Backend opcional diagnosticado, acciones limitadas al recurso elegido, sin cambiar almacenes ni imponer WSL a Nexum.
Fuentes: [desktop/src/pages/Docker.tsx](src/pages/Docker.tsx), [windows/COMPATIBILIDAD.md](../windows/COMPATIBILIDAD.md).

**I05 — Cierre:** Sockets/montajes, UID/GID, dominios y HTTPS acreditados en cada backend; recuperación tras cambio de almacén.

**I06 — Cierre:** Instalación verificada, selección por engines, arranque/parada, logs y puertos de cada proyecto.

**I07 — Cierre:** Configuración, puertos y proyectos equivalentes, sin modificar Apache ni procesos ajenos.

**I08 — Cierre:** Instalación, activación, correos no leídos, visor y política WordPress sin enviar correo real.

**I09 — Cierre:** Instalar, abrir, temporizar y cerrar túnel; advertir dirección compartida y recoger procesos propios.

**I10 — Cierre:** Tamaños reales y selección revisable; eliminación solo de artefactos gestionados, con espacio y copias coherentes.

## 4 · Escritorio y operación continua

| ID | Trabajo | Windows | Linux | macOS | Depende de |
|---|---|---|---|---|---|
| D01 | Terminal interactiva PTY/ConPTY | Pendiente | Pendiente | Pendiente | M03 |
| D02 | Bandeja, autoinicio, instancia única y cierre | Parcial | Parcial | Parcial | M03 |
| D03 | Carpetas, navegador, editor, VS Code y registros | Parcial | Parcial | Parcial | P01 |
| D04 | Historial persistente, diagnóstico y progreso reanudable | Parcial | Parcial | Parcial | M03 |
| D05 | Preferencias, apariencia, accesibilidad y manual | Parcial | Parcial | Parcial | M01 |

**D01 — Cierre:** Pestañas, entrada/salida, tamaño y cierre de sesiones; no confundir registro de tarea con terminal.

**D02 — Cierre:** Restauración, inicio oculto, menús y salida segura según comportamiento original.
Fuentes: [desktop/src-tauri/src/main.rs](src-tauri/src/main.rs).

**D03 — Cierre:** Abrir recurso correcto por SO; enlaces HTTP/HTTPS, rutas con espacios y editor sin interpolación shell.

**D04 — Cierre:** Historial saneado con límite/retención, recuperación al recargar UI y no perder estado de contraseña/tarea.

**D05 — Cierre:** Tema, escala, iconos, foco/teclado y documentación equivalentes; persistencia y migración sin perder ajustes.

## 5 · Compatibilidad, validación y distribución

| ID | Trabajo | Windows | Linux | macOS | Depende de |
|---|---|---|---|---|---|
| R01 | Migración explícita de datos/configuración previos | Pendiente | Pendiente | Pendiente | P06, D05 |
| R02 | Validación Windows x64, Linux x64/ARM64 y macOS Intel/ARM64 | Parcial | Pendiente | Pendiente | W03, P07, I05, I10, D01, D04, R01 |
| R03 | Paquetes, firmas, notarización y desinstalación | Parcial | Parcial | Parcial | R02 |
| R04 | Actualización firmada de app y motor; reemplazo de interfaces | Pendiente | Pendiente | Pendiente | R03, M02 |

**R01 — Cierre:** Importación revisable desde instalaciones anteriores/WSL, backups y rollback; nunca mutación automática de datos del usuario.

**R02 — Cierre:** Compilación, pruebas funcionales y visuales por arquitectura; mediciones de arranque/memoria/operaciones y limpieza total.
Fuentes: [desktop/VALIDATION.md](VALIDATION.md).

**R03 — Cierre:** NSIS/.deb/.dmg instalables con firmas apropiadas y desinstalación conservando datos; licencias incluidas.
Fuentes: [.github/workflows/tauri-manual.yml](../.github/workflows/tauri-manual.yml).

**R04 — Cierre:** Versiones app/motor compatibles, actualización recuperable y matriz sin trabajo oculto antes de retirar GTK/Swift.

## Validación por destino

| Destino | Evidencia actual |
|---|---|
| Windows x64 | 2026-12-03: W01/W02 con instalación desde Versiones, activación, PHP y autenticación MariaDB en loopback, parada y limpieza verificadas. Casos de fallo y otras funciones Windows pendientes. [Registro](VALIDATION.md) |
| Linux x64 | Pendiente |
| Linux ARM64 | Pendiente |
| macOS Intel | Pendiente |
| macOS Apple Silicon | Pendiente |

## Registro de avances

- **2026-12-02:** Base Tauri y correcciones de macros, préstamos Rust y watcher Windows. Commit de4dcf8; validación inicial documentada.
- **2026-12-03:** Conservada reconstrucción visual existente sin commit. Roadmap, inventario fuente, catálogo PHP y acciones Unix de instalación/actualización conectados. Sin nuevas pruebas.
- **2026-12-03:** W01/W02 conectados en Windows x64. Catálogo con SHA-256 publicado, provisión en área privada, inicialización de MariaDB sin escucha y registro al completar. M03 sigue parcial por cancelación nativa, progreso y recuperación tras terminación forzada.
- **2026-12-03:** Commit 77b608a con W01/W02 y reconstrucción visual. Validación posterior: compilación, catálogo/rechazo con Visual C++ antiguo, verificación y extracción de los ZIP reales e inicialización de MariaDB sin escucha.
- **2026-12-03:** Primera pila Windows x64 instalada desde Versiones con Visual C++ 14.52.37029. Arranque, autenticación de MariaDB y PHP en loopback, parada y limpieza comprobados. Parada de Apache corregida con el evento WinNT del proceso propio.
- **2026-12-03:** W03 parcial. Instalador opcional de phpMyAdmin 5.2.3 conectado a Componentes en Windows x64, con ZIP verificado, instalación privada, acceso HTTP local y login por cookie. Compilación y compatibilidad funcional con PHP 8.6 pendientes. FTP y Perl pendientes.
- **2026-12-03:** Validación W03 en Windows x64. Build frontend, check Rust y prueba funcional con PHP 8.6.0 correctos. phpMyAdmin instala, autentica, ejecuta SELECT y cierra sesión. Recursos y restricciones de rutas/Host comprobados. Procesos, puertos y perfiles temporales recogidos.
- **2026-12-03:** Strawberry Perl portable 5.42.3.1 conectado a Componentes con tamaño y SHA-256 publicados, extracción privada y comprobación de versión antes del registro. Sin compilar ni probar este tramo.
- **2026-12-03:** W03 ampliado con FTP nativo integrado mediante libunftp 0.25.1 y almacenamiento restringido a htdocs. Cuenta privada por pila, arranque manual, control loopback, modo pasivo y cierre con periodo de gracia. Perl CGI conectado a Apache mediante configuración privada. Dependencias Rust resueltas sin compilar. Validación funcional pendiente.
- **2026-12-04:** P05 parcial en Windows. Consulta y creación de bases conectadas a MariaDB supervisado de la pila activa gestionada, usando credenciales privadas. Bases del sistema excluidas y protegidas. UI muestra alcance y disponibilidad sin atribuir bases a pilas paradas. Sin compilación ni pruebas nuevas.
- **2026-12-04:** Copia SQL privada conectada desde Bases de datos para la pila activa, con confirmación, bloqueo de escrituras durante volcado, metadatos y publicación del fichero tras éxito. Corregido carácter accidental en SELECT del listado. Sin compilar ni probar este tramo.
- **2026-12-04:** Importación .sql conectada a selector Windows y confirmación de reemplazo. Copia previa, cuenta temporal limitada a la base, cliente sandbox, lectura en flujo y restauración automática al fallar. Registro persistente y avisos de operaciones interrumpidas. gzip/zip y recuperación guiada pendientes.
- **2026-12-04:** Compilación Windows x64 release completada con frontend integrado y archivo de bloqueo. Incluye W03 y cambios SQL P05. Nueve avisos de código sin usar. Lanzador con perfil aislado y dos SQL de ejemplo preparados en target/release para pruebas manuales. Validación funcional pendiente.
- **2026-12-04:** Recuperación SQL conectada desde registros persistentes en Bases de datos. Confirmación para restaurar copia previa o conservar datos actuales y retirar cuenta temporal. Copia adicional del estado actual antes de restaurar. Validación de identificador, pila, base, rutas y definición del esquema. Sin compilar ni probar estos cambios posteriores al release.
- **2026-12-04:** P05 ampliado con .sql.gz y ZIP de un único SQL, preparación en flujo a fichero privado antes de modificar bases, límites de tamaño y tiempo y limpieza al terminar. Selección de proyecto con asociación persistente por pila tras éxito. Sin compilar ni probar. P06 refleja la copia SQL ya conectada, quedando otras acciones pendientes.
- **2026-12-04:** M03 ampliado en Windows con contexto de tarea, progreso por fase y cancelación cooperativa de descargas, extracción y preparación de comprimidos. Fases críticas bloquean cancelación antes de modificar datos. Terminal cancelled conectado y recogida de fallos inesperados de la tarea. Compilación y pruebas pendientes.
- **2026-12-04:** P06 ampliado con selector de exportación SQL a archivo nuevo y publicación que rechaza destinos ocupados. Duplicación en base nueva de la pila activa reutiliza copia, cuenta limitada, importación y recuperación. Sin compilar ni probar. Copia entre versiones, borrado y marcado pendientes.
- **2026-12-04:** P06 ampliado con marcado persistente por pila y borrado con confirmación exacta del nombre en UI y backend, volcado previo sincronizado y registro antes de DROP DATABASE. Copias de bases borradas disponibles en Recuperación SQL; interrupciones quedan para revisión. Protegidas bases del sistema y cambio de pila activa. Marcar no borra datos. Contratos, consulta J/E e inventario actualizados. Sin compilar ni probar; copia entre versiones pendiente.

## Cobertura de los motores existentes

[Inventario de comandos](migration/COMMANDS.md) generado desde los dispatchers Linux/macOS, con las operaciones nativas tipadas de provisión de Windows.

Para continuar: leer este roadmap, revisar `git status`, escoger tarea por dependencias, implementar sin reemplazar cambios ajenos, actualizar estado/evidencia y regenerar documentos. No ejecutar pruebas ni declarar validación por inferencia.
