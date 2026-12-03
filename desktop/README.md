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
  Apache/MariaDB mediante procesos propios y Job Objects. Instalación funcional pendiente de validar.
- Workflow de compilación exclusivamente manual. No se ha ejecutado.

Comprobados build frontend, `cargo check --locked`, build nativo release sin
instalador y arranque/cierre de `dev`
en Windows x64 durante revisión solicitada el 2 de diciembre de 2026.
Sin validación funcional de motores ni de Linux/macOS. Los destinos
son objetivos de empaquetado, no plataformas ya certificadas. Consulta
[matriz de paridad](PARITY.md) y [validación pendiente](VALIDATION.md).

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
restos, la cancelación nativa, phpMyAdmin/FTP/Perl, hosts/certificados y la
importación explícita de WSL siguen pendientes.

Windows intenta parada normal de Apache y MariaDB antes de cerrar aplicación. Si falla,
mantiene ventana abierta. Una terminación forzada del proceso o del sistema cierra Job
Objects; no equivale a parada limpia de MariaDB. El comportamiento debe validarse con
datos descartables antes de admitir bases reales.

## Recursos y licencias

Iconos derivados de `ayuda/img/nexum.png`; fuente de `ayuda/fuentes/Goldman-Regular.ttf`
con licencia OFL incluida. La migración no cambia licencia del proyecto existente.
Los futuros paquetes PHP/Apache/MariaDB deben conservar sus propias licencias.
