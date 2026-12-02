# Nexum Desktop · Tauri Preview

Migración en `feat/tauri-multiplatform`, desde `feat/windows-wsl-preview`.
Tauri 2, React, TypeScript y backend Rust. Esta entrega inicia la migración;
**todavía no sustituye Nexum actual ni ofrece paridad completa**.

## Estado real

- Estructura de aplicación y paquetes para Windows x64, Linux x64/ARM64 y macOS Intel/Apple Silicon.
- Instancia única; segunda apertura restaura ventana existente.
- Navegación compartida basada en interfaz Linux, tipografía Goldman, temas claro/oscuro/sistema.
- Contrato `Engine`: diagnóstico, consultas por dominio y operaciones tipadas.
- Adaptador Unix sobre motor instalado; parser de registros `gui-*` y secciones `gui-vuelta`.
- Acciones Unix iniciales: pila, versión activa, servicios, cargar/desmontar proyecto,
  vaciar caché, crear BBDD, activar/desactivar correo y cerrar túnel.
- Puente PTY sin GTK/Swift: solicita sudo con comprobación de proceso, parentesco y terminal;
  progreso, cancelación, registro acotado en memoria y ocultación de credenciales.
- Adaptador Windows nativo, sin WSL: descubre pilas preparadas y proyectos; supervisa
  Apache/MariaDB mediante procesos propios y Job Objects. **Instalador automático pendiente.**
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

No llama `wsl.exe`, Bash ni adaptadores GTK. Usa `%LOCALAPPDATA%\Nexum`:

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
    logs/
```

`stack.json` contiene `id`, `php`, `apache` y `mariadb` como cadenas. La supervisión
solo admite esta disposición local preparada; no descarga ni inicializa componentes.
La configuración Apache debe definir rutas absolutas y PidFile propio; MariaDB requiere
datos ya inicializados y `client.ini` con credenciales de parada. Se debe limitar escucha
a loopback. La UI muestra puertos/exposición como no verificados: no los deduce de memoria.

No se debe preparar manualmente una pila con datos importantes para probar esta preview.
La provisión segura, catálogo con SHA-256, runtime Visual C++, configuración generada,
hosts/certificados con UAC e importación de datos siguen pendientes. No se ha trasladado
ningún dato de WSL a Windows ni se han instalado servicios globales.

Windows intenta parada normal de Apache y MariaDB antes de cerrar aplicación. Si falla,
mantiene ventana abierta. Una terminación forzada del proceso o del sistema cierra Job
Objects; no equivale a parada limpia de MariaDB. El comportamiento debe validarse con
datos descartables antes de admitir bases reales.

## Recursos y licencias

Iconos derivados de `ayuda/img/nexum.png`; fuente de `ayuda/fuentes/Goldman-Regular.ttf`
con licencia OFL incluida. La migración no cambia licencia del proyecto existente.
Los futuros paquetes PHP/Apache/MariaDB deben conservar sus propias licencias.
