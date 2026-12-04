# Validación y comprobaciones pendientes

## Marcado y borrado P06 · 4 de diciembre de 2026

Marcas conectadas a cada base de la pila activa gestionada. Se guardan en
conf/database-marks.json con límite de 1 MiB, nombres ASCII validados,
rechazo de bases del sistema y redirecciones, temporal exclusivo, sincronización
y sustitución del registro. Consulta J de la pila activa alimenta etiquetas y
contadores existentes. Marcar o desmarcar no ejecuta SQL de modificación de datos.
No hay borrado automático ni por lotes al marcar.
Un registro de marcas dañado genera aviso al consultar y no oculta las bases
ni las copias recuperables; marcar y borrar requieren reparar antes ese registro.

Borrado exige el nombre exacto tanto en confirmación UI como en backend.
Comprueba pila activa y MariaDB supervisado, registro de marcas legible y nombre
no reservado. Guarda volcado SQL y definición de charset/collation sincronizados;
escribe registro deleting antes de DROP DATABASE. Si falla el volcado, definición
o registro previo, no envía DROP. Tras éxito registra deleted y retira la marca.
Una interrupción o error puede dejar deleting y requiere revisar el estado real.
Un fallo de registro o retirada de marca posterior al DROP se informa como tarea
fallida, conservando el SQL para recuperación. No existe transacción conjunta
entre el servidor y los archivos de seguimiento.

Copias deleted se muestran aparte de operaciones pendientes mediante registros E
en Recuperación SQL. Permiten restaurar, creando la base si falta y copiando antes
cualquier base existente con ese nombre, o resolver el aviso conservando el SQL.
Los archivos, ajustes y asociaciones de proyecto se conservan; la UI advierte
cuando reconoce proyecto asociado. Deben detenerse escrituras externas antes de
confirmar: el bloqueo del volcado termina antes de DROP y los cambios posteriores
no estarán incluidos en la copia. Nombres fuera del contrato ASCII siguen
consultables/exportables pero no admiten marcado/borrado/importación guiada.

Código implementado, sin compilación ni pruebas nuevas. Cuando se autorice:
marcar/desmarcar y reabrir, cambiar pila, alterar registro, simular disco lleno
y permisos insuficientes antes/después del volcado; comprobar que no se borra
si falla la preparación. Probar confirmación incorrecta por IPC, bases del sistema,
base desaparecida y cambio de pila entre diálogo y ejecución. Borrar base
descartable, restaurarla desde E, restaurar sobre base recreada y resolver aviso
sin perder SQL. Interrumpir entre registro y DROP y entre DROP y registro final;
revisar aparición R, recuperación y marcas. Cerrar todos los procesos propios.

Siguiente implementación: seleccionar una pila destino gestionada y comprobar
compatibilidad para copia SQL entre versiones, sin copiar datadir ni sobrescribir
bases. La validación funcional de este tramo y del anterior permanece pendiente.

## Exportación y duplicación P06 · 4 de diciembre de 2026

Exportación Windows conectada a selector de archivo y confirmación. Solo acepta
un SQL nuevo con ruta absoluta y carpetas normales, sin redirecciones. Exige
un volumen con ACL persistentes antes del volcado. Genera una copia privada,
copia a un temporal privado en el destino y sincroniza antes de publicar mediante
MoveFileW sin reemplazo. Un archivo aparecido durante la operación hace fallar
la publicación. La copia privada se conserva; el mensaje informa su ruta.
El SQL publicado conserva los permisos privados del temporal en el mismo volumen.
Un cierre forzado puede dejar una carpeta .nexum-export-* pendiente de retirar.

Duplicación limitada a una base nueva de la pila activa gestionada. Rechaza
origen y destino iguales y destinos existentes. Crea un volcado del origen,
conserva charset/collation por defecto y reutiliza la importación con cuenta
limitada y recuperación. Si falla después de crear el destino, lo conserva para
revisión junto al volcado del origen. Los objetos con DEFINER y referencias
explícitas al esquema original pueden impedir duplicación o requerir adaptación.
No se reescriben nombres dentro del SQL. Copia entre versiones sigue pendiente;
borrado protegido y marcas se describen en el tramo posterior, arriba.

Código conectado, sin compilación ni pruebas nuevas. El release previo no incluye
este tramo. Cuando se solicite validar: exportar con rutas Unicode, permisos
insuficientes, disco lleno, volumen sin ACL y destino creado mientras se vuelca;
comprobar que ningún archivo previo se sustituye. Duplicar tablas y BLOB, comparar
datos y opciones del esquema, probar nombres reservados/existentes, DEFINER,
referencias entre bases y fallo de importación/restauración. Revisar copias,
temporales, cuentas y registros pendientes. Recoger procesos propios al terminar.

## Progreso y cancelación Windows M03 · 4 de diciembre de 2026

Contexto de tarea nativa conectado a eventos de progreso y cancelación cooperativa.
Las descargas cancelan espera HTTP y lectura. La extracción comprueba cancelación
entre entradas y bloques, y la preparación gzip/zip entre lecturas.
La espera de cada worker bloqueante termina antes de finalizar la tarea.
Los porcentajes corresponden a la fase actual. La descompresión informa MiB.

La entrada a fase crítica se sincroniza con las solicitudes de cancelación.
Si se aceptó cancelar primero, la tarea aborta antes de aplicar cambios.
Si la fase crítica empezó primero, el backend rechaza cancelación y la UI
deshabilita el botón. Copias, SQL, restauración y operaciones de servicio
deben terminar. La tarea queda activa hasta cierre y limpieza.

Sin compilación ni pruebas nuevas. Cuando se solicite validar, cancelar antes de
la descarga, durante espera HTTP, durante extracción ZIP y durante gzip grande.
Comprobar fichero temporal retirado, registro de pila intacto, ningún cliente
SQL iniciado antes de la fase crítica y tarea terminal cancelled.
Probar carreras entre cancelar y aplicar, petición de cancelación por IPC durante
restauración, tarea con identificador antiguo, fallo inesperado y siguiente tarea.
Confirmar liberación de exclusión y cierre de todos los procesos propios.

## Comprimidos y asociación al proyecto · 4 de diciembre de 2026

Importación ampliada a .sql.gz y ZIP con un único SQL. Preparación con memoria
acotada en un directorio privado .import-sql-*. El nombre del archivo interno del
ZIP se usa solo para seleccionar el SQL. La ruta de salida la fija Nexum.
Se admiten hasta 10 000 entradas de ZIP, 32 GiB de SQL descomprimido y treinta
minutos de preparación. Archivos cifrados, dañados, sin SQL o con varios SQL
producen error antes de crear la copia o reemplazar la base. El directorio
temporal se retira al terminar. Un cierre forzado puede dejar restos privados.

Proyecto opcional conectado a carpetas projects existentes y normales. El
registro por pila conf/project-links.json se actualiza tras importación correcta,
con sustitución atómica del fichero y conservación de otras asociaciones.
Si el proyecto desaparece durante la importación, la tarea informa del fallo
de asociación y conserva el resultado SQL. Los ajustes WordPress/PrestaShop
siguen pendientes. El campo folder es opcional en IPC para admitir clientes previos.

Dependencia flate2 resuelta mediante cargo metadata. Sin compilación ni pruebas
nuevas. Cuando se solicite validar, comprobar SQL, gzip de varios miembros, ZIP
con uno o varios SQL, CRC incorrecto, truncado, cifrado, ruta interna con traversal,
SQL vacío, falta de espacio y límites. Comprobar que estos errores previos no
modifican la base ni generan copia innecesaria. Verificar retiro de temporales,
asociación visible en la lista de bases, persistencia al reabrir, otras asociaciones
conservadas y registro de asociaciones manipulado o redirigido.

## Recuperación SQL desde interfaz · 4 de diciembre de 2026

Registros de importación pendientes expuestos como filas R en la consulta de
bases de la pila activa. La interfaz permite confirmar restauración o conservación
del contenido actual con retirada de la cuenta temporal. La restauración genera
una copia adicional del estado actual si la base existe. El registro original y
su copia se conservan. Se validan identificador, pila, base, cuenta temporal,
esquema, archivos normales y ausencia de redirecciones en las carpetas de copia.

Código posterior al release compilado del 4 de diciembre. Sin compilación ni
pruebas de este tramo. Cuando se solicite validar, interrumpir una importación
descartable, reabrir Nexum, arrancar MariaDB y comprobar ambas rutas de resolución.
Verificar base ausente, copia adicional, reintento tras fallo de restauración,
fallo de retirada de usuario y conservación del volcado original.
Intentar recuperar registros de otra pila, rutas con traversal, enlaces, base
del sistema y schema.sql manipulado. El contenido arbitrario de schema.sql
no debe ejecutarse. Confirmar retirada de usuario y fichero temporal, actualización
del estado y cierre de todos los procesos propios.

## Compilación preparada para prueba manual · 4 de diciembre de 2026

Ejecutado `tauri.cmd build --no-bundle -- --locked`. TypeScript, Vite y backend
Rust release terminaron correctamente. Incluye FTP integrado, Perl CGI, consultas,
copias e importación SQL. Permanecen nueve avisos de código sin usar en Windows.
La compilación acredita los cambios descritos en los tramos siguientes.
La validación funcional de FTP, Perl e importación SQL queda pendiente.

Ejecutable en src-tauri/target/release/nexum-desktop.exe. Preparado lanzador local
Iniciar-prueba.cmd que usa un perfil manual-profile junto al ejecutable y rechaza
arranque si detecta otra instancia. Preparados prueba-importacion.sql y
prueba-restauracion.sql en el mismo directorio. El segundo provoca un error SQL
para comprobar restauración de la copia previa en una base descartable.
Estos artefactos quedan en target, fuera del seguimiento Git.

## Importación SQL Windows · 4 de diciembre de 2026

Selector nativo .sql y confirmación de reemplazo conectados para una base
existente de la pila activa gestionada. Se crea copia antes de modificarla.
La importación usa una cuenta temporal con privilegios limitados a la base,
escapando comodines del nombre en GRANT. El cliente funciona con sandbox,
binary-mode y local-infile desactivado. No se envían contraseñas en argumentos
ni se propaga salida SQL a eventos. El fichero se transmite por stdin con memoria
acotada. Hasta treinta minutos para importación y otros treinta para restauración.

En fallo se intenta restaurar la copia previa. import.json conserva el estado y
la cuenta temporal, y las consultas posteriores muestran avisos de registros
interrumpidos. En cierre forzado puede quedar una base parcial y una cuenta
temporal. La recuperación guiada y la limpieza tras relanzar siguen pendientes.
La recreación conserva charset y collation del esquema de destino, registrados
también en schema.sql dentro de la carpeta de copia.

Dependencia rfd resuelta con cargo metadata. Sin compilación ni pruebas nuevas.
Cuando se solicite validar, usar perfiles descartables y comprobar carga correcta,
error SQL a mitad con restauración, intento de USE o modificación de otra base,
nombres con guiones bajos, comandos system/source del cliente y credenciales
temporales retiradas. Probar copia fallida, disco lleno, timeout, cierre forzado,
registro persistente, volcado con DEFINER, archivo vacío, enlace y rutas Unicode.
Contrastar datos y objetos restaurados con la copia antes del reemplazo.
Los objetos con DEFINER ajeno pueden ser rechazados por la cuenta limitada.
También se rechaza una importación que cree vistas, triggers, rutinas o eventos
dependientes de la cuenta temporal que se retirará al terminar. En ambos casos
se intenta restaurar la copia previa.
Progreso, cancelación y ajustes de conexión del proyecto siguen pendientes.

## Copia SQL Windows · 4 de diciembre de 2026

Copia privada conectada desde cada base de usuario de la pila activa. La tarea
comprueba existencia en el servidor y usa mariadb-dump con bloqueo de escrituras,
rutinas, eventos, triggers y datos binarios en hexadecimal. El volcado se escribe
como database.sql.partial dentro de una carpeta privada única, se sincroniza y
se publica como database.sql al terminar. metadata.json conserva pila, base y fecha.
Un cierre forzado puede dejar un fichero parcial, que debe tratarse como incompleto.

Corregido un signo + accidental que invalidaba SELECT en el listado de bases.
Sin compilación ni pruebas nuevas. Cuando se solicite validar, usar base
descartable con tablas InnoDB/MyISAM, blobs, vistas, rutinas, eventos y triggers.
Crear copia desde la UI, restaurarla en otro entorno descartable y contrastar
contenido. Revisar ACL, nombres Unicode, cambio de pila durante confirmación,
credenciales incorrectas, disco lleno, timeout y restos tras terminación forzada.
La operación puede bloquear escrituras de MariaDB durante el volcado y tiene
un máximo de treinta minutos. Cancelación y restauración desde la UI pendientes.

## Bases Windows P05 · 4 de diciembre de 2026

Consulta y creación conectadas a la pila activa gestionada. Solo admiten MariaDB
supervisado por Nexum. Comandos del cliente con host, puerto y protocolo locales
fijados. Credenciales leídas de conf/client.ini. Las bases del sistema se excluyen
del listado y sus nombres se rechazan al crear. Sin compilación ni pruebas nuevas.

Cuando se solicite validar, iniciar MariaDB en un perfil descartable. Consultar
desde Bases de datos y crear una base vacía. Confirmar aparición tras terminar la
tarea, charset utf8mb4, rechazo de duplicados y de nombres del sistema, nombres
inválidos y fallos de credenciales. Probar listado de bases con caracteres Unicode.
Parar MariaDB o cambiar de pila y comprobar que la UI no atribuye datos antiguos
a la pila nueva. Crear debe funcionar con Apache parado.

Comprobar también pila preparada antigua sin managed, configuración redirigida,
salida inesperada y cierre de procesos del cliente tras timeout. Terminar con parada
normal de MariaDB y cierre de todos los procesos propios. Importación, copias,
cancelación y progreso siguen pendientes.

## FTP y Perl CGI Windows W03 · 3 de diciembre de 2026

FTP integrado con libunftp 0.25.1, unftp-core 0.1.1 y unftp-sbe-fs 0.4.1.
Las versiones y checksums están en Cargo.lock. Se resolvieron dependencias con
`cargo metadata`. Sin compilar, ejecutar aplicación, iniciar servicios ni hacer
pruebas de este tramo. W03 conserva estado parcial.

Cuando se solicite validar, usar pila descartable. Preparar FTP desde Componentes,
arrancarlo desde Servicios y conectar como nexum con la contraseña del fichero
privado ftp/credentials.json. Comprobar login incorrecto y anónimo, listado,
subida, descarga, renombrado y borrado. Intentar salir de htdocs con rutas
absolutas, .. y enlaces o junctions. Revisar ACL de las credenciales y confirmar
control en 127.0.0.1:2121 y datos únicamente en loopback, puertos 50000–50009.
Verificar colisión de puertos y que una desconexión de la UI no deja tareas perdidas.

Parar FTP durante una transferencia, cambiar de pila y cerrar Nexum con sesiones
activas. Confirmar liberación de control, datos y tareas después del periodo de
gracia. FTP debe quedar parado al arrancar otra vez la pila. No cerrar procesos
ni servicios externos al perfil de prueba.

Instalar Perl con Apache parado. Iniciar Apache y comprobar
`http://127.0.0.1:8080/cgi-bin/nexum.cgi`, recursos phpMyAdmin si está instalado,
restricción de Host, rutas con espacios y Unicode y cierre del intérprete.
La instalación comprueba la sintaxis de Apache antes de registrar Perl.
El funcionamiento de la fábrica de almacenamiento FTP si desaparece htdocs
durante una conexión requiere revisión, junto con recuperación de componentes.

## Strawberry Perl Windows W03 · 3 de diciembre de 2026

Instalador opcional conectado a **Versiones de PHP › Componentes**. Manifiesto
con Strawberry Perl portable x64 5.42.3.1, tamaño y SHA-256 de
`https://strawberryperl.com/releases.json`. Se inspeccionó el índice remoto del
ZIP, con 23 022 entradas y 1 034 502 031 bytes extraídos. El código comprueba
la versión del intérprete antes de registrar la instalación. Compilación y
ejecución del instalador pendientes de solicitud de pruebas.

Validar instalación desde Componentes, versión mostrada, ejecución de
`perl/perl/bin/perl.exe -e "print $^V"` y conservación de avisos de licencia.
Repetir con carpeta ocupada, corte de red, SHA-256 incorrecto y rutas con espacios
y Unicode. Verificar limpieza del área temporal y ausencia de procesos propios.
El contrato no permite elegir ejecutables ni argumentos desde la interfaz.
La integración CGI de Perl y FTP está conectada y pendiente de validar.

## phpMyAdmin Windows W03 · 3 de diciembre de 2026

Implementación de phpMyAdmin 5.2.3 conectada desde **Versiones de PHP ›
Componentes**. El manifiesto fija el ZIP oficial, su tamaño y SHA-256. Composer
declara PHP 8.x. El ZIP incluye SQL Parser 5.11.1, y ese componente anunció
soporte explícito para PHP 8.6 en la versión 5.11.2. El uso real con PHP 8.6.0
se comprobó en el recorrido descrito debajo.

Pasaron el build del frontend, `cargo check --locked` y la prueba
`windows_stack_serves_php_and_stops` con `NEXUM_VALIDATE_PHPMYADMIN=1`.
La prueba instaló la pila y phpMyAdmin mediante operaciones nativas, inició Apache
y MariaDB y comprobó login por cookie, una consulta SELECT y logout sobre PHP
8.6.0. También comprobó recursos CSS/JS, rechazo de configuración, setup, vendor,
librerías y composer.json y rechazo de Host ajeno. Al terminar cerró servicios
y retiró el perfil descartable. La inspección posterior confirmó ausencia de
procesos propios, perfiles temporales y escuchas en 8080/3307.

El script reproducible es `scripts/phpmyadmin-probe.py`. Recibe credenciales por
stdin durante la prueba y las conserva únicamente en memoria.

Para ampliar la validación visual, usar una pila gestionada x64 ya provisionada y
Apache parado. Instalar phpMyAdmin, arrancar la pila, abrirlo desde **Bases de
datos** y comprobar el formulario, el login con MariaDB, una consulta y el cierre
de sesión. Verificar los recursos de la interfaz y que los archivos internos, el
instalador web y solicitudes con un `Host` distinto se rechazan.

Comprobar también rechazo con Apache iniciado, duplicado, fallo de descarga y
limpieza del área temporal. Parar Apache y MariaDB y confirmar que no quedan
procesos ni escuchas. FTP y Perl siguen pendientes.

## Provisión Windows W01/W02 · 3 de diciembre de 2026

Implementación conectada desde **Versiones de PHP › Instalar versión…**. Se
consultaron los tamaños y SHA-256 publicados y el índice de los ZIP para
identificar los binarios.

En Windows x64 pasaron el build del frontend, `cargo check --locked` y la
compilación de depuración con el frontend integrado. La comprobación de puertos
se corrigió para usar una dirección `Ipv4Addr`.

La aplicación abrió en un perfil descartable con Visual C++ x64 14.51.36247.
Se comprobó el catálogo desde Versiones, el aviso de runtime, el control de
confirmación deshabilitado y el rechazo de la misma instalación mediante IPC.
El rechazo no creó directorio de pilas. Se recogieron la aplicación, el WebView
y el perfil temporal y se confirmó que no dejaron puertos escuchando.

Pasaron `cargo test --locked windows_zip_rejects_reserved_components` y
`cargo test --locked windows_catalog_downloads_and_extracts -- --ignored`.
La segunda prueba usó el descargador y extractor de Nexum con los tres ZIP
oficiales. Verificó tamaño y SHA-256, localizó los binarios y eliminó el área de prueba.
También pasó `cargo test --locked windows_mariadb_initializes_without_listener -- --ignored`.
Ejecutó la inicialización y el bootstrap privados de MariaDB sin escucha. Comprobó
las tablas y la generación de la configuración y del fichero de credenciales.
Después se instaló Microsoft Visual C++ x64 14.52.37029 con firma Authenticode
válida. El instalador devolvió `3010` y quedó pendiente reiniciar Windows.

Pasó `cargo test --locked windows_stack_serves_php_and_stops -- --ignored`.
La prueba instaló y activó una pila nueva, recibió PHP por HTTP en
`127.0.0.1:8080`, autenticó MariaDB en `127.0.0.1:3307` con el fichero privado,
rechazó root sin contraseña y verificó que ambos puertos dejaron de responder.
La primera ejecución detectó que `httpd -k shutdown` fallaba en esta pila de
consola. Se corrigió usando el evento WinNT del PID supervisado.

En un segundo perfil descartable se completó el recorrido desde **Versiones**.
Nexum instaló la pila, la mostró en la lista, la activó con confirmación del
usuario y arrancó y paró los servicios desde la cabecera. La página respondió
con PHP 8.6.0. Windows mostró exclusivamente `127.0.0.1:8080` y
`127.0.0.1:3307` para Apache y MariaDB. Se cerraron la aplicación y WebView2 y
se eliminaron los perfiles de prueba. La comprobación final verificó ausencia
de procesos propios y puertos abiertos.

Pendientes para cobertura ampliada de Windows x64: reinicio de la pila, persistencia
al reabrir, auditoría de ACL del fichero `client.ini`, colisión de puertos,
permisos insuficientes, fallo de red, SHA-256 incorrecto, rollback durante
inicialización, rutas con espacios o Unicode y terminación forzada. Siguen
pendientes cancelación nativa, progreso granular y recuperación de temporales.

## Tramo Unix · 3 de diciembre de 2026

Roadmap e inventario regenerados desde fuentes, sin ejecutar motores. Catálogo,
instalación y actualización Unix añadidos al frontend/Rust; **sin compilar, probar
ni abrir aplicación en este tramo**. Las comprobaciones del día 2 no acreditan
estos cambios ni la reconstrucción visual posterior.

Cuando se solicite validar este tramo: contrastar offsets diferentes de `B` en
Linux/macOS, fechas ausentes, errores parciales de red, selección de versiones ya
instaladas, parche inválido, XAMPP en macOS, resumen/confirmación, cancelación de
sudo y copia en actualización. Comprobar que Windows no ejecuta instaladores Unix.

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
- Usar el flujo automático W01/W02 de arriba para provisionar la pila descartable.
- Activar pila, arrancar servicios, reiniciar y parar. Comprobar puertos y procesos;
  confirmar que Job Object recoge procesos hijos y no alcanza procesos ajenos.
- Configuración ausente, ejecutable ausente, puerto ocupado, salida temprana,
  credenciales de parada erróneas y timeout. No forzar MariaDB al fallar parada normal.
- Cerrar aplicación: parada normal y espera hasta 90 s; fallo mantiene ventana abierta.
- Abrir segunda instancia debe restaurar la primera. En macOS, salir mediante menú
  o Cmd+Q debe respetar mismo bloqueo de tarea y cierre que botón de ventana.
- Rutas con espacios/Unicode, registro de pila inválido, identificador inconsistente,
  carpeta redirigida o enlace y cambio de configuración mientras corre un servicio.
- Usar datos descartables hasta validar instalación, exposición de red, operaciones
  de BBDD y recuperación de interrupciones.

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
