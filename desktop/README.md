# Nexum Desktop · Tauri Preview

Migración en `feat/tauri-multiplatform`, desde `feat/windows-wsl-preview`.
Tauri 2, React, TypeScript y backend Rust. Esta entrega inicia la migración;
**todavía no sustituye Nexum actual ni ofrece paridad completa**.

## Seguimiento de migración

[ROADMAP.md](ROADMAP.md) es el punto de entrada: bloques por función con dependencias,
criterios de cierre y estado separado para Windows/Linux/macOS. El
[inventario de comandos](migration/COMMANDS.md) cubre los dispatchers Unix y el
contrato de provisión de Windows.

```sh
npm run migration:status
npm run migration:update
```

El primer comando solo informa; el segundo regenera documentos desde
`migration/roadmap.json` y los dispatchers. No ejecutan pruebas, compilaciones ni
servicios. Actualizar estado y evidencia en cada avance; el código conectado
permanece separado de la validación real por destino.

## Estado real

- Estructura de aplicación y paquetes para Windows x64, Linux x64/ARM64 y macOS Intel/Apple Silicon.
- Instancia única; segunda apertura restaura ventana existente.
- Diseño de la app Linux (cabecera, menú lateral, pantallas y logotipos), temas claro/oscuro/sistema.
  Lo que aún no funciona se muestra desactivado con «Aún no disponible».
- Contrato `Engine`: diagnóstico, consultas por dominio y operaciones tipadas.
- Adaptador Unix sobre motor instalado; parser de registros `gui-*` y secciones `gui-vuelta`.
- Acciones Unix iniciales: pila, versión activa, servicios, cargar/desmontar proyecto,
  vaciar caché, crear BBDD, activar/desactivar correo y cerrar túnel.
- Nuevo tramo del 3 de diciembre: catálogo PHP con soporte/fechas, selección múltiple,
  parche concreto por número, revisión de instalación y actualización con `--copia`
  conectados al motor Unix. XAMPP oficial solo en Linux. Cambios aún sin compilar ni probar.
- Puente PTY sin GTK/Swift: solicita sudo con comprobación de proceso, parentesco y terminal;
  progreso, cancelación, registro acotado en memoria y ocultación de credenciales.
- Adaptador Windows nativo sin WSL. Provisiona una pila x64 desde Versiones y supervisa
  Apache/MariaDB mediante procesos propios y Job Objects. Instalación, arranque
  y parada comprobados en un perfil descartable.
- Workflow de compilación exclusivamente manual. No se ha ejecutado.

Comprobados build frontend, `cargo check --locked`, build nativo release sin
instalador y arranque/cierre de `dev`
en Windows x64 durante revisión solicitada el 2 de diciembre de 2026.
En Windows x64 se validó también el recorrido de la primera pila. Linux/macOS
siguen pendientes de validación funcional. Los destinos
son objetivos de empaquetado, no plataformas ya certificadas. Consulta
[matriz de paridad](PARITY.md) y [validación pendiente](VALIDATION.md).

## Exportar, duplicar y borrar bases en Windows

En Bases de datos, con MariaDB activo, cada base de la pila activa permite crear
una copia SQL privada, exportarla a un archivo nuevo o duplicarla con otro nombre.
La exportación abre un selector y confirma destino; no sustituye archivos.
El destino debe admitir permisos privados de Windows. La duplicación crea una
base nueva en la misma pila; copiar entre versiones sigue pendiente.

Los volcados bloquean escrituras mientras se generan y se conservan en backups
dentro de la pila. Si una duplicación falla, el destino nuevo se conserva para
revisión. Objetos con DEFINER y referencias al esquema original requieren atención;
Nexum no reescribe el SQL. Estas acciones están conectadas en código, pendientes
de compilación y validación. El ejecutable release anterior no las incluye.
Consulta [VALIDATION.md](VALIDATION.md) antes de la siguiente sesión de pruebas.

El interruptor por base guarda una marca «Para borrar» entre sesiones. No borra
datos. La papelera abre una confirmación que exige escribir el nombre exacto;
Nexum guarda una copia SQL antes de enviar el borrado. Si la copia falla, no borra.
Detén escrituras del proyecto antes de confirmar: los cambios posteriores al
volcado no estarán en la copia. Archivos y configuración del proyecto se conservan.
Las copias de bases borradas aparecen en Recuperación SQL para restaurar o
resolver el aviso conservando el archivo. Marcado y borrado también están pendientes
de compilación y validación; no hay borrado automático de bases marcadas.

## Preparación y desarrollo

Requiere Node.js 22, Rust estable y [prerrequisitos Tauri](https://v2.tauri.app/start/prerequisites/).
Las dependencias JS y Rust tienen archivos de bloqueo versionados.

```sh
cd desktop
npm ci --ignore-scripts
npm run tauri -- dev
```

El último comando abre la aplicación y mantiene Vite activo: ejecutarlo únicamente
cuando se solicite probarla. Al terminar, cerrar aplicación y detener Vite.
`npm run dev` solo abre servidor frontend: no incluye puente Rust ni datos simulados.

Para empaquetar, cuando se solicite:

```sh
npm run tauri -- build -- --locked
```

También puede despacharse `.github/workflows/tauri-manual.yml` seleccionando esta
rama. Genera artefactos de preview; no publica releases ni instala servicios.
macOS usa firma ad hoc de desarrollo, sin notarización. Firma Windows pendiente.

## Motores existentes

Linux usa `/opt/nexum/nexum.sh`. macOS usa
`/Library/Nexum/gestor/lvm-instalador.sh`. Se comprueba propietario root y ausencia
de escritura de grupo/otros en ruta resuelta y directorios padres antes de ejecutarlos.
La aplicación no instala, actualiza ni rebaja estos motores automáticamente.

La UI envía nombres de operaciones y parámetros tipados mediante IPC. Rust elige
ejecutable y argumentos sin interpolación shell. Las consultas tienen tiempo y
salida limitados; se permiten dos en paralelo. Las tareas modificadoras se serializan
globalmente en esta primera implementación. Los refrescos son manuales y al terminar
una tarea; aún no hay sondeo periódico.

La compatibilidad completa entre versiones del motor todavía no está negociada:
se detecta `APP_VERSION`, se muestran errores de consulta y se conserva la información
desconocida. No asumir que una consulta conectada implica acciones totalmente migradas.

En Linux/macOS sigue siendo necesario Python 3 para puente y motor. La versión macOS
actual del motor está centrada en Apple Silicon; portar/validar sus componentes para
Intel sigue pendiente aunque la aplicación tenga destino Intel.

## Windows nativo

En **Versiones de PHP › Instalar versión…**, selecciona y confirma la pila PHP
8.6.0 TS, Apache 2.4.71 y MariaDB 11.4.12. Si falta Visual C++ Redistributable x64
14.52.37029 o posterior, el diálogo ofrece acceso a la descarga de Microsoft.

El [manifiesto x64](migration/windows-x64.json) fija URL, licencia, tamaño y
SHA-256 publicado de cada ZIP. Nexum verifica los tres archivos y limita la
extracción a una carpeta temporal privada. Genera la configuración, inicializa
MariaDB sin escucha y registra la pila con un renombrado atómico dentro de
`%LOCALAPPDATA%\Nexum\stacks`. La carpeta y el fichero de credenciales quedan
limitados al usuario y SYSTEM mediante ACL de Windows. Cada pila conserva los
avisos de licencia de sus distribuciones.

Activa la pila desde **Versiones** y arráncala desde la cabecera. La primera pila
usa `127.0.0.1:8080` para Apache y `127.0.0.1:3307` para MariaDB. **Abrir
localhost** en el menú abre la página local de PHP. No requiere WSL ni registra
servicios del sistema.

Para añadir phpMyAdmin 5.2.3, para Apache y usa **Versiones de PHP › Componentes**.
Nexum verifica el ZIP oficial y añade la configuración privada. Al arrancar Apache,
**Bases de datos › phpMyAdmin** abre `http://127.0.0.1:8080/phpmyadmin/`. Usa las
credenciales del `conf/client.ini` de esa pila. Login, consulta SELECT, logout
y restricciones HTTP comprobados con PHP 8.6.0 en un perfil descartable.

En **Componentes**, la columna **Perl** permite instalar Strawberry Perl portable
5.42.3.1 para cada pila gestionada. El instalador verifica el ZIP oficial y ejecuta
una comprobación de versión antes de registrar el componente. El intérprete queda
en `perl/perl/bin/perl.exe` dentro de la pila y conserva las licencias incluidas.
Descarga de 305 MB, con aproximadamente 1 GB extraído. Para Apache antes de
instalar Perl. Tras instalar e iniciar Apache, la página
`http://127.0.0.1:8080/cgi-bin/nexum.cgi` ejecuta el intérprete. Los scripts
se guardan en `perl/cgi-bin` dentro de la pila. Código pendiente de compilar y validar.

La columna **FTP** de Componentes prepara una cuenta privada por pila. El servidor
libunftp viene integrado en el backend Rust. Arráncalo manualmente desde
**Servicios** y conecta en modo pasivo a `127.0.0.1:2121`, con puertos de datos
50000–50009. La cuenta está en `ftp/credentials.json` y la raíz es `htdocs`.
Al parar la pila, cambiar la activa o cerrar Nexum, FTP solicita el cierre de
sesiones con diez segundos de gracia. Cada arranque de FTP es manual.
Implementación pendiente de compilación y validación funcional en Windows.

En **Bases de datos**, el listado y **Nueva BBDD…** operan sobre la pila activa
gestionada con MariaDB iniciado por Nexum. Se usan las credenciales privadas de
la pila. Las bases del sistema se excluyen del listado y se protegen al crear.
Apache puede estar parado. Las pilas paradas quedan como **Sin consultar**.
Cada base de usuario ofrece **Crear copia SQL**. Después de confirmar, Nexum
genera el volcado en `backups/database-<identificador>/database.sql` dentro de
la pila. Incluye datos, rutinas, eventos y triggers. La tarea muestra la ruta.
MariaDB bloquea escrituras mientras dura el volcado. El fichero se publica al
terminar correctamente y conserva metadatos de origen. Código pendiente de
compilación y validación.

El bloque **Subir o actualizar una BBDD** permite elegir un fichero .sql, .sql.gz o ZIP local y
una base existente de la pila activa. La confirmación reemplaza su contenido
después de completar una copia privada. El cliente recibe el volcado por stdin,
con sandbox y una cuenta temporal limitada a la base. Si falla, Nexum intenta
restaurar la copia previa. El directorio de copia conserva import.json con estado,
origen y cuenta temporal. Las operaciones interrumpidas muestran un aviso al
consultar las bases. Los comprimidos se preparan en fichero privado antes de
crear la copia y reemplazar datos. Admite ZIP con un único SQL, hasta 32 GiB
descomprimidos y treinta minutos de preparación. Implementación sin validar.

El selector **Proyecto** permite asociar la base a una carpeta de projects
existente. Se guarda la asociación por pila en conf/project-links.json tras una
importación correcta. La opción predeterminada conserva la asociación actual.
Los ajustes de conexión de WordPress/PrestaShop y carga del proyecto siguen pendientes.
Los volcados con vistas, triggers, rutinas o eventos pueden requerir tratamiento
de DEFINER todavía pendiente. Si dependen de la cuenta temporal, la operación
falla e intenta restaurar la copia.

Las operaciones interrumpidas aparecen en **Bases de datos › Importaciones
pendientes de revisión**. Puedes restaurar la copia previa, guardando antes otra
del estado actual, o confirmar conservación de los datos actuales y retirada de
la cuenta temporal. La copia original permanece en backups. Cambios posteriores
al último release, pendientes de compilación y prueba.

```text
Nexum/
  active                         # identificador de pila activa
  projects/                      # proyectos nativos, aún sin alta desde UI
  stacks/<identificador>/
    stack.json
    apache/bin/httpd.exe
    php/
    mariadb/bin/mariadbd.exe
    mariadb/bin/mariadb-admin.exe
    conf/httpd.conf
    conf/my.ini
    conf/client.ini
    data/
    htdocs/
    logs/
```

`stack.json` contiene `id`, `php`, `apache` y `mariadb` como cadenas. Las pilas
creadas por el instalador incluyen `managed: true`. Para pilas registradas
previamente, la UI sigue mostrando puerto y exposición como no verificados.

La operación limpia su carpeta temporal al fallar. Un cierre forzado puede dejar
una carpeta privada `.install-*` fuera del inventario. La recuperación de esos
restos, validación de cancelación nativa, FTP y Perl CGI, hosts/certificados y la
importación explícita de WSL siguen pendientes.

Windows intenta parada normal de Apache y MariaDB antes de cerrar aplicación. Si falla,
mantiene ventana abierta. Una terminación forzada del proceso o del sistema cierra Job
Objects; no equivale a parada limpia de MariaDB. El comportamiento debe validarse con
datos descartables antes de admitir bases reales.

## Recursos y licencias

Las tareas Windows muestran progreso por fase. Descargas y extracción usan
porcentajes del componente actual. La preparación de comprimidos informa MiB.
Cancelar tarea interrumpe preparación y descargas de forma cooperativa.
La copia previa, la aplicación de cambios y la restauración bloquean cancelación
hasta terminar. Estos cambios requieren recompilación y validación.

Iconos derivados de `ayuda/img/nexum.png`; fuente de `ayuda/fuentes/Goldman-Regular.ttf`
con licencia OFL incluida. La migración no cambia licencia del proyecto existente.
Los futuros paquetes PHP/Apache/MariaDB deben conservar sus propias licencias.
