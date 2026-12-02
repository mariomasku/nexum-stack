# Validación y comprobaciones pendientes

## Revisión solicitada · 2 de diciembre de 2026

En Windows x64 se ejecutaron `cargo check --locked`, `npm run build` y
`npm run tauri -- dev --no-watch`: comprobación Rust y build frontend correctos;
ventana «Nexum Dev Stack» abierta y respondiendo según Windows. La ventana se cerró
normalmente; comando dev terminó con código 0 y se confirmó cierre de procesos
de la prueba y ausencia de escucha en puerto 1420.

Corregidos feature `macros` de Tokio, préstamo de stdin en transporte de tareas y
watcher de Vite sobre `src-tauri`. Permanecen avisos de código sin usar en Windows.
También pasó `npm run tauri -- build --no-bundle -- --locked`, generando
`src-tauri/target/release/nexum-desktop.exe`. No se generó instalador NSIS ni se
probó funcionalidad del ejecutable release.
Durante cierre, WebView2 registró `Failed to unregister class Chrome_WidgetWin_0`
(1412), sin impedir terminar con código 0; pendiente investigar si se repite.

Sin instalar motor ni arrancar servicios PHP/Apache/MariaDB; sin pruebas funcionales
de proyectos/BBDD, inspección visual detallada ni comprobaciones Linux/macOS.
Los escenarios siguientes siguen pendientes y requieren solicitud explícita.

## Compilación y contratos

1. `npm ci --ignore-scripts` y `npm run build` en `desktop`.
2. `cargo check --locked` en `desktop/src-tauri`.
3. Compilar paquetes mediante workflow manual en sus cinco destinos. La ejecución
   del workflow autoriza compilaciones; no ejecuta pruebas funcionales.
4. Comprobar parser con secciones `@@`, códigos parciales distintos de cero,
   campos vacíos, caracteres UTF-8, registros desconocidos y mensajes sin formato.
5. Comprobar IPC con operaciones no reconocidas, parámetros adicionales, versiones
   o BBDD inválidas, credenciales en URL y esquemas distintos de HTTP/HTTPS.

## Unix: datos descartables

- Motor ausente, archivo no normal, directorio modificable, APP_VERSION ausente,
  protocolo más antiguo y consulta sin soporte. Mostrar diagnóstico; no inventar éxito.
- Consultas simultáneas, salida excesiva y tiempo agotado: recolección del proceso
  y cierre de sus descendientes propios, sin cerrar servicios ajenos.
- Arrancar/parar/reiniciar, activar versión, cargar/desmontar proyecto y crear base.
  Contrastar resultados con CLI y configuración real del motor.
- Sudo válido, contraseña incorrecta, cancelación del diálogo y proceso terminado
  durante diálogo. Rechazar contraseña si ya no está esperando sudo autenticado.
- Marca falsa, eco activo en Linux, proceso de otro árbol y fragmentación de marca
  entre lecturas. Comprobar equivalencia de controles de seguridad macOS existentes.
- Cancelar durante operación larga; esperar cierre seguro. Cerrar ventana con tarea
  activa debe bloquear cierre. Matar padre en entorno descartable: puente debe detectar
  EOF, cancelar y recoger procesos. Revisar también descendientes con nueva sesión.
- Secretos partidos entre lecturas, líneas largas, tokens, URL con credenciales y
  contraseñas: no deben aparecer en eventos, registro ni mensajes de error.

## Windows: sin WSL

- Equipo sin WSL: abrir ventana, detectar directorio y mostrar ausencia de pilas.
- Preparar pila descartable con configuración solo loopback y datos nuevos. Verificar
  runtime Visual C++, compatibilidad TS de PHP/Apache y arranque real. Todavía no hay
  instalador automático: esta fase requiere preparación controlada.
- Activar pila, arrancar servicios, reiniciar y parar. Comprobar puertos y procesos;
  confirmar que Job Object recoge procesos hijos y no alcanza procesos ajenos.
- Configuración ausente, ejecutable ausente, puerto ocupado, salida temprana,
  credenciales de parada erróneas y timeout. No forzar MariaDB al fallar parada normal.
- Cerrar aplicación: parada normal y espera hasta 90 s; fallo mantiene ventana abierta.
- Abrir segunda instancia debe restaurar la primera. En macOS, salir mediante menú
  o Cmd+Q debe respetar mismo bloqueo de tarea y cierre que botón de ventana.
- Rutas con espacios/Unicode, registro de pila inválido, identificador inconsistente,
  carpeta redirigida o enlace y cambio de configuración mientras corre un servicio.
- No ejecutar con datos importantes: faltan provisión segura, auditoría de red,
  catálogo, operaciones BBDD y recuperación de interrupciones.

## Interfaz, recursos y rendimiento

- Comparar cada pantalla con GTK/Swift: navegación, tamaños, estados vacíos, tema,
  foco de teclado, contraseña, tablas largas y errores parciales.
- Sin puente Tauri, mostrar error real; nunca introducir datos de demostración como
  estado del equipo. Revisar reconexión de listeners e historial al recargar frontend.
- Medir arranque, memoria en reposo y operaciones comparables con mismo motor/datos.
  Registrar hardware, SO, versiones, tiempos y dispersión; no atribuir a Rust mejoras
  producidas por cambiar catálogo, disco o backend de servicios.

## Limpieza obligatoria

Cada sesión debe registrar sus PID/Job Objects, servicios, puertos y directorios
temporales. Finalizar en bloque de limpieza incluso si hay fallos. Parar MariaDB
normalmente antes de eliminar datos. Cerrar aplicación, Vite y cualquier proceso
de pruebas. Confirmar que no quedan procesos, escuchas ni tareas auxiliares creadas
durante esa sesión. No apagar servicios, contenedores o distribuciones ajenos.

Una prueba pendiente no cuenta como aprobada. Sustituir interfaces anteriores solo
cuando matriz de paridad y validación de destinos estén cerradas.
