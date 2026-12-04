# Inventario de comandos y operaciones

## Windows nativo

| Contrato IPC | Bloque | Adaptador Windows |
|---|---|---|
| `nativeStackCatalog` | W01 | Consulta del manifiesto x64 y del runtime Visual C++ |
| `installNativeStack` | W01/W02 | Descarga verificada, inicialización privada y registro de una pila |
| `installPhpMyAdmin` | W03 | Instala el paquete verificado y activa el acceso local al arrancar Apache |
| `installPerl` | W03 | Instala Strawberry Perl portable, verifica versión y configura CGI local |
| `installFtp` | W03 | Prepara cuenta privada y raíz web para FTP nativo integrado |
| `databases` | P05 | Lista bases de usuario en MariaDB de la pila activa gestionada |
| `createDatabase` | P05 | Crea una base nueva con credenciales privadas de la pila activa |
| `backupDatabase` | P05/P06 | Genera una copia SQL privada antes de continuar con reemplazos o exportación |
| `select_sql_file` | P05 | Selector nativo SQL, gzip y ZIP |
| `importDatabase` | P05 | Preparación de SQL/gzip/zip, copia previa, cuenta limitada, restauración y proyecto opcional |
| `recoverDatabase` | P05 | Restaura una copia registrada o conserva datos y retira credenciales temporales |
| `cancel_task` | M03 | Cancela preparación nativa y rechaza cancelación durante fases críticas |
| `select_sql_export` | P06 | Selector nativo de destino para un SQL nuevo |
| `exportDatabase` | P06 | Exporta desde una copia privada sin reemplazar destino |
| `copyDatabase` | P06 | Duplica una base en un nombre nuevo de la pila activa |
| `markDatabase` | P06 | Marca persistente por pila, sin borrar datos |
| `deleteDatabase` | P06 | Confirmación por nombre, copia previa y registro recuperable antes de borrar |

## Linux/macOS

Generado desde los dispatchers fuente. La generación solo lee los archivos de origen.

Cobertura del adaptador Unix. `consulta` significa comando consultable. `acción` significa operación tipada conectada. Varias órdenes tienen subacciones pendientes.

| Comando principal | Alias | Linux | macOS | Bloque | Adaptador Unix |
|---|---|---|---|---|---|
| `-h` | `-h`, `--help`, `--ayuda` | [línea 473](../../src/linux/bash/28-phpmyadmin.sh#L473) | [línea 474](../../src/mac/bash/31-phpmyadmin.sh#L474) | M02 | pendiente |
| `acerca` | `acerca`, `about` | [línea 462](../../src/linux/bash/28-phpmyadmin.sh#L462) | [línea 463](../../src/mac/bash/31-phpmyadmin.sh#L463) | D05 | pendiente |
| `actualizar-a` | `actualizar-a` | [línea 458](../../src/linux/bash/28-phpmyadmin.sh#L458) | — | R04 | pendiente |
| `actualizar-gestor` | `actualizar-gestor` | — | [línea 422](../../src/mac/bash/31-phpmyadmin.sh#L422) | R04 | pendiente |
| `actualizar-phpmyadmin` | `actualizar-phpmyadmin` | [línea 432](../../src/linux/bash/28-phpmyadmin.sh#L432) | [línea 432](../../src/mac/bash/31-phpmyadmin.sh#L432) | P07 | pendiente |
| `actualizar-proyecto` | `actualizar-proyecto` | [línea 394](../../src/linux/bash/28-phpmyadmin.sh#L394) | [línea 403](../../src/mac/bash/31-phpmyadmin.sh#L403) | P04 | pendiente |
| `add` | `add` | [línea 444](../../src/linux/bash/28-phpmyadmin.sh#L444) | — | V04 | pendiente |
| `add-php` | `add-php` | [línea 445](../../src/linux/bash/28-phpmyadmin.sh#L445) | — | V02 | pendiente |
| `add-xampp` | `add-xampp` | [línea 460](../../src/linux/bash/28-phpmyadmin.sh#L460) | — | V02 | pendiente |
| `admin-pruebas` | `admin-pruebas` | [línea 402](../../src/linux/bash/28-phpmyadmin.sh#L402) | [línea 411](../../src/mac/bash/31-phpmyadmin.sh#L411) | P03 | pendiente |
| `apartar` | `apartar` | — | [línea 345](../../src/mac/bash/31-phpmyadmin.sh#L345) | V04 | pendiente |
| `arrancar` | `arrancar`, `start` | [línea 334](../../src/linux/bash/28-phpmyadmin.sh#L334) | [línea 348](../../src/mac/bash/31-phpmyadmin.sh#L348) | V05 | acción |
| `arreglar-certificados` | `arreglar-certificados` | [línea 430](../../src/linux/bash/28-phpmyadmin.sh#L430) | [línea 430](../../src/mac/bash/31-phpmyadmin.sh#L430) | I02 | pendiente |
| `asegurar` | `asegurar` | [línea 413](../../src/linux/bash/28-phpmyadmin.sh#L413) | [línea 428](../../src/mac/bash/31-phpmyadmin.sh#L428) | P07 | pendiente |
| `barrera-web` | `barrera-web`, `barrera-webs` | [línea 427](../../src/linux/bash/28-phpmyadmin.sh#L427) | [línea 447](../../src/mac/bash/31-phpmyadmin.sh#L447) | I02 | pendiente |
| `borrar-bd` | `borrar-bd` | [línea 386](../../src/linux/bash/28-phpmyadmin.sh#L386) | [línea 353](../../src/mac/bash/31-phpmyadmin.sh#L353) | P06 | pendiente |
| `borrar-bd-marcadas` | `borrar-bd-marcadas` | [línea 388](../../src/linux/bash/28-phpmyadmin.sh#L388) | [línea 355](../../src/mac/bash/31-phpmyadmin.sh#L355) | P06 | pendiente |
| `borrar-proyecto` | `borrar-proyecto` | [línea 400](../../src/linux/bash/28-phpmyadmin.sh#L400) | [línea 409](../../src/mac/bash/31-phpmyadmin.sh#L409) | P04 | pendiente |
| `cargar-proyecto` | `cargar-proyecto` | [línea 398](../../src/linux/bash/28-phpmyadmin.sh#L398) | [línea 407](../../src/mac/bash/31-phpmyadmin.sh#L407) | P01 | acción |
| `cerrar-procesos` | `cerrar-procesos` | [línea 433](../../src/linux/bash/28-phpmyadmin.sh#L433) | [línea 440](../../src/mac/bash/31-phpmyadmin.sh#L440) | P07 | pendiente |
| `componentes` | `componentes` | [línea 455](../../src/linux/bash/28-phpmyadmin.sh#L455) | [línea 458](../../src/mac/bash/31-phpmyadmin.sh#L458) | I10 | consulta |
| `componentes-actualizar` | `componentes-actualizar` | [línea 457](../../src/linux/bash/28-phpmyadmin.sh#L457) | [línea 460](../../src/mac/bash/31-phpmyadmin.sh#L460) | I10 | pendiente |
| `confiar-certificados` | `confiar-certificados` | [línea 431](../../src/linux/bash/28-phpmyadmin.sh#L431) | [línea 431](../../src/mac/bash/31-phpmyadmin.sh#L431) | I02 | pendiente |
| `construir-pila` | `construir-pila` | [línea 414](../../src/linux/bash/28-phpmyadmin.sh#L414) | — | M02 | pendiente |
| `copiar-bd` | `copiar-bd` | [línea 390](../../src/linux/bash/28-phpmyadmin.sh#L390) | [línea 445](../../src/mac/bash/31-phpmyadmin.sh#L445) | P06 | pendiente |
| `copias` | `copias` | [línea 464](../../src/linux/bash/28-phpmyadmin.sh#L464) | [línea 465](../../src/mac/bash/31-phpmyadmin.sh#L465) | I10 | pendiente |
| `copias-ficheros` | `copias-ficheros` | [línea 465](../../src/linux/bash/28-phpmyadmin.sh#L465) | [línea 466](../../src/mac/bash/31-phpmyadmin.sh#L466) | I10 | pendiente |
| `correo` | `correo` | [línea 428](../../src/linux/bash/28-phpmyadmin.sh#L428) | [línea 448](../../src/mac/bash/31-phpmyadmin.sh#L448) | I08 | acción |
| `crear-bd` | `crear-bd` | [línea 385](../../src/linux/bash/28-phpmyadmin.sh#L385) | [línea 352](../../src/mac/bash/31-phpmyadmin.sh#L352) | P05 | acción |
| `descargas` | `descargas` | [línea 459](../../src/linux/bash/28-phpmyadmin.sh#L459) | [línea 461](../../src/mac/bash/31-phpmyadmin.sh#L461) | I10 | pendiente |
| `desmontar-proyecto` | `desmontar-proyecto` | [línea 399](../../src/linux/bash/28-phpmyadmin.sh#L399) | [línea 408](../../src/mac/bash/31-phpmyadmin.sh#L408) | P01 | acción |
| `disable` | `disable`, `desactivar` | [línea 330](../../src/linux/bash/28-phpmyadmin.sh#L330) | [línea 342](../../src/mac/bash/31-phpmyadmin.sh#L342) | V05 | pendiente |
| `docker-arrancar` | `docker-arrancar`, `docker-parar`, `docker-registros`, `docker-borrar` | [línea 347](../../src/linux/bash/28-phpmyadmin.sh#L347) | [línea 389](../../src/mac/bash/31-phpmyadmin.sh#L389) | I04 | pendiente |
| `docker-bd` | `docker-bd` | [línea 453](../../src/linux/bash/28-phpmyadmin.sh#L453) | [línea 457](../../src/mac/bash/31-phpmyadmin.sh#L457) | I05 | pendiente |
| `docker-clave` | `docker-clave` | — | [línea 401](../../src/mac/bash/31-phpmyadmin.sh#L401) | I04 | pendiente |
| `docker-contenedor` | `docker-contenedor` | [línea 374](../../src/linux/bash/28-phpmyadmin.sh#L374) | [línea 391](../../src/mac/bash/31-phpmyadmin.sh#L391) | I04 | pendiente |
| `docker-copia` | `docker-copia` | [línea 371](../../src/linux/bash/28-phpmyadmin.sh#L371) | [línea 398](../../src/mac/bash/31-phpmyadmin.sh#L398) | I05 | pendiente |
| `docker-crear` | `docker-crear` | [línea 346](../../src/linux/bash/28-phpmyadmin.sh#L346) | [línea 380](../../src/mac/bash/31-phpmyadmin.sh#L380) | I04 | pendiente |
| `docker-imagen` | `docker-imagen` | [línea 368](../../src/linux/bash/28-phpmyadmin.sh#L368) | [línea 395](../../src/mac/bash/31-phpmyadmin.sh#L395) | I04 | pendiente |
| `docker-imagenes` | `docker-imagenes` | [línea 375](../../src/linux/bash/28-phpmyadmin.sh#L375) | [línea 392](../../src/mac/bash/31-phpmyadmin.sh#L392) | I04 | pendiente |
| `docker-instalar` | `docker-instalar` | [línea 345](../../src/linux/bash/28-phpmyadmin.sh#L345) | [línea 369](../../src/mac/bash/31-phpmyadmin.sh#L369) | I04 | pendiente |
| `docker-migrar` | `docker-migrar` | — | [línea 394](../../src/mac/bash/31-phpmyadmin.sh#L394) | I04 | pendiente |
| `docker-motor` | `docker-motor` | [línea 344](../../src/linux/bash/28-phpmyadmin.sh#L344) | — | I04 | pendiente |
| `docker-nginx` | `docker-nginx` | [línea 373](../../src/linux/bash/28-phpmyadmin.sh#L373) | [línea 400](../../src/mac/bash/31-phpmyadmin.sh#L400) | I05 | pendiente |
| `docker-nuevo` | `docker-nuevo` | [línea 348](../../src/linux/bash/28-phpmyadmin.sh#L348) | [línea 381](../../src/mac/bash/31-phpmyadmin.sh#L381) | I04 | pendiente |
| `docker-parar-todo` | `docker-parar-todo` | [línea 354](../../src/linux/bash/28-phpmyadmin.sh#L354) | [línea 387](../../src/mac/bash/31-phpmyadmin.sh#L387) | I04 | pendiente |
| `docker-pasar` | `docker-pasar` | [línea 353](../../src/linux/bash/28-phpmyadmin.sh#L353) | [línea 386](../../src/mac/bash/31-phpmyadmin.sh#L386) | I04 | pendiente |
| `docker-php` | `docker-php` | [línea 366](../../src/linux/bash/28-phpmyadmin.sh#L366) | [línea 390](../../src/mac/bash/31-phpmyadmin.sh#L390) | I05 | pendiente |
| `docker-php-anadir` | `docker-php-anadir` | [línea 349](../../src/linux/bash/28-phpmyadmin.sh#L349) | [línea 382](../../src/mac/bash/31-phpmyadmin.sh#L382) | I05 | pendiente |
| `docker-php-añadir` | `docker-php-añadir` | [línea 350](../../src/linux/bash/28-phpmyadmin.sh#L350) | [línea 383](../../src/mac/bash/31-phpmyadmin.sh#L383) | I05 | pendiente |
| `docker-php-elegir` | `docker-php-elegir` | [línea 352](../../src/linux/bash/28-phpmyadmin.sh#L352) | [línea 385](../../src/mac/bash/31-phpmyadmin.sh#L385) | I05 | pendiente |
| `docker-php-quitar` | `docker-php-quitar` | [línea 351](../../src/linux/bash/28-phpmyadmin.sh#L351) | [línea 384](../../src/mac/bash/31-phpmyadmin.sh#L384) | I05 | pendiente |
| `docker-postgres` | `docker-postgres` | [línea 370](../../src/linux/bash/28-phpmyadmin.sh#L370) | [línea 397](../../src/mac/bash/31-phpmyadmin.sh#L397) | I05 | pendiente |
| `docker-recuperar` | `docker-recuperar` | [línea 372](../../src/linux/bash/28-phpmyadmin.sh#L372) | [línea 399](../../src/mac/bash/31-phpmyadmin.sh#L399) | I05 | pendiente |
| `docker-reposo` | `docker-reposo` | [línea 454](../../src/linux/bash/28-phpmyadmin.sh#L454) | [línea 456](../../src/mac/bash/31-phpmyadmin.sh#L456) | I05 | pendiente |
| `docker-usuario-pruebas` | `docker-usuario-pruebas` | [línea 367](../../src/linux/bash/28-phpmyadmin.sh#L367) | [línea 402](../../src/mac/bash/31-phpmyadmin.sh#L402) | I04 | pendiente |
| `docker-volumen-borrar` | `docker-volumen-borrar` | [línea 376](../../src/linux/bash/28-phpmyadmin.sh#L376) | [línea 393](../../src/mac/bash/31-phpmyadmin.sh#L393) | I05 | pendiente |
| `docker-web` | `docker-web` | [línea 355](../../src/linux/bash/28-phpmyadmin.sh#L355) | [línea 388](../../src/mac/bash/31-phpmyadmin.sh#L388) | I04 | pendiente |
| `docker-wp-cli` | `docker-wp-cli` | [línea 369](../../src/linux/bash/28-phpmyadmin.sh#L369) | [línea 396](../../src/mac/bash/31-phpmyadmin.sh#L396) | I04 | pendiente |
| `exportar-bd` | `exportar-bd`, `descargar-bd` | [línea 389](../../src/linux/bash/28-phpmyadmin.sh#L389) | [línea 444](../../src/mac/bash/31-phpmyadmin.sh#L444) | P06 | pendiente |
| `exportar-proyecto` | `exportar-proyecto` | [línea 396](../../src/linux/bash/28-phpmyadmin.sh#L396) | [línea 405](../../src/mac/bash/31-phpmyadmin.sh#L405) | P04 | pendiente |
| `github` | `github` | [línea 447](../../src/linux/bash/28-phpmyadmin.sh#L447) | [línea 451](../../src/mac/bash/31-phpmyadmin.sh#L451) | I03 | consulta |
| `github-conectar` | `github-conectar` | [línea 448](../../src/linux/bash/28-phpmyadmin.sh#L448) | [línea 452](../../src/mac/bash/31-phpmyadmin.sh#L452) | I03 | pendiente |
| `github-desconectar` | `github-desconectar` | [línea 449](../../src/linux/bash/28-phpmyadmin.sh#L449) | [línea 453](../../src/mac/bash/31-phpmyadmin.sh#L453) | I03 | pendiente |
| `github-llavero-instalar` | `github-llavero-instalar` | [línea 450](../../src/linux/bash/28-phpmyadmin.sh#L450) | — | I03 | pendiente |
| `gui-al-dia` | `gui-al-dia` | [línea 381](../../src/linux/bash/28-phpmyadmin.sh#L381) | [línea 361](../../src/mac/bash/31-phpmyadmin.sh#L361) | M02 | pendiente |
| `gui-bbdd-tamanos` | `gui-bbdd-tamanos` | [línea 378](../../src/linux/bash/28-phpmyadmin.sh#L378) | [línea 364](../../src/mac/bash/31-phpmyadmin.sh#L364) | P06 | pendiente |
| `gui-bd-comprobar` | `gui-bd-comprobar` | [línea 383](../../src/linux/bash/28-phpmyadmin.sh#L383) | [línea 362](../../src/mac/bash/31-phpmyadmin.sh#L362) | P05 | pendiente |
| `gui-bd-info` | `gui-bd-info` | [línea 391](../../src/linux/bash/28-phpmyadmin.sh#L391) | [línea 363](../../src/mac/bash/31-phpmyadmin.sh#L363) | P05 | pendiente |
| `gui-crear-acceso` | `gui-crear-acceso` | [línea 382](../../src/linux/bash/28-phpmyadmin.sh#L382) | — | R04 | pendiente |
| `gui-datos` | `gui-datos` | [línea 337](../../src/linux/bash/28-phpmyadmin.sh#L337) | [línea 356](../../src/mac/bash/31-phpmyadmin.sh#L356) | M02 | consulta |
| `gui-docker` | `gui-docker` | [línea 342](../../src/linux/bash/28-phpmyadmin.sh#L342) | [línea 367](../../src/mac/bash/31-phpmyadmin.sh#L367) | I04 | consulta |
| `gui-docker-conexion` | `gui-docker-conexion` | [línea 343](../../src/linux/bash/28-phpmyadmin.sh#L343) | — | I04 | consulta |
| `gui-docker-estadisticas` | `gui-docker-estadisticas` | [línea 377](../../src/linux/bash/28-phpmyadmin.sh#L377) | [línea 368](../../src/mac/bash/31-phpmyadmin.sh#L368) | I04 | pendiente |
| `gui-exportar-proyecto` | `gui-exportar-proyecto` | [línea 397](../../src/linux/bash/28-phpmyadmin.sh#L397) | [línea 406](../../src/mac/bash/31-phpmyadmin.sh#L406) | P04 | pendiente |
| `gui-fechas` | `gui-fechas` | [línea 341](../../src/linux/bash/28-phpmyadmin.sh#L341) | [línea 360](../../src/mac/bash/31-phpmyadmin.sh#L360) | V01 | consulta |
| `gui-hosts` | `gui-hosts` | [línea 410](../../src/linux/bash/28-phpmyadmin.sh#L410) | [línea 419](../../src/mac/bash/31-phpmyadmin.sh#L419) | I01 | consulta |
| `gui-limpiar-proyecto` | `gui-limpiar-proyecto` | [línea 469](../../src/linux/bash/28-phpmyadmin.sh#L469) | [línea 470](../../src/mac/bash/31-phpmyadmin.sh#L470) | I10 | pendiente |
| `gui-limpieza` | `gui-limpieza` | [línea 467](../../src/linux/bash/28-phpmyadmin.sh#L467) | [línea 468](../../src/mac/bash/31-phpmyadmin.sh#L468) | I10 | consulta |
| `gui-nginx` | `gui-nginx` | [línea 364](../../src/linux/bash/28-phpmyadmin.sh#L364) | [línea 378](../../src/mac/bash/31-phpmyadmin.sh#L378) | I07 | consulta |
| `gui-node` | `gui-node` | [línea 363](../../src/linux/bash/28-phpmyadmin.sh#L363) | [línea 377](../../src/mac/bash/31-phpmyadmin.sh#L377) | I06 | consulta |
| `gui-paquete` | `gui-paquete` | [línea 339](../../src/linux/bash/28-phpmyadmin.sh#L339) | [línea 421](../../src/mac/bash/31-phpmyadmin.sh#L421) | R04 | pendiente |
| `gui-parches` | `gui-parches` | [línea 380](../../src/linux/bash/28-phpmyadmin.sh#L380) | [línea 359](../../src/mac/bash/31-phpmyadmin.sh#L359) | V01 | pendiente |
| `gui-proyecto-git` | `gui-proyecto-git` | [línea 395](../../src/linux/bash/28-phpmyadmin.sh#L395) | [línea 404](../../src/mac/bash/31-phpmyadmin.sh#L404) | P04 | pendiente |
| `gui-proyectos` | `gui-proyectos` | [línea 392](../../src/linux/bash/28-phpmyadmin.sh#L392) | [línea 366](../../src/mac/bash/31-phpmyadmin.sh#L366) | P01 | consulta |
| `gui-proyectos-tamanos` | `gui-proyectos-tamanos` | [línea 379](../../src/linux/bash/28-phpmyadmin.sh#L379) | [línea 365](../../src/mac/bash/31-phpmyadmin.sh#L365) | P04 | pendiente |
| `gui-ramas` | `gui-ramas` | [línea 340](../../src/linux/bash/28-phpmyadmin.sh#L340) | [línea 358](../../src/mac/bash/31-phpmyadmin.sh#L358) | V01 | consulta |
| `gui-ramas-proyecto` | `gui-ramas-proyecto` | [línea 405](../../src/linux/bash/28-phpmyadmin.sh#L405) | [línea 414](../../src/mac/bash/31-phpmyadmin.sh#L414) | I03 | pendiente |
| `gui-servicios` | `gui-servicios` | [línea 411](../../src/linux/bash/28-phpmyadmin.sh#L411) | [línea 420](../../src/mac/bash/31-phpmyadmin.sh#L420) | M02 | consulta |
| `gui-vuelta` | `gui-vuelta` | [línea 338](../../src/linux/bash/28-phpmyadmin.sh#L338) | [línea 357](../../src/mac/bash/31-phpmyadmin.sh#L357) | M02 | consulta |
| `gui-wp-produccion` | `gui-wp-produccion` | [línea 438](../../src/linux/bash/28-phpmyadmin.sh#L438) | [línea 436](../../src/mac/bash/31-phpmyadmin.sh#L436) | P03 | pendiente |
| `hosts` | `hosts`, `editar-hosts` | [línea 443](../../src/linux/bash/28-phpmyadmin.sh#L443) | [línea 443](../../src/mac/bash/31-phpmyadmin.sh#L443) | I01 | pendiente |
| `hosts-enlace` | `hosts-enlace` | [línea 440](../../src/linux/bash/28-phpmyadmin.sh#L440) | [línea 438](../../src/mac/bash/31-phpmyadmin.sh#L438) | I01 | pendiente |
| `hosts-falsear` | `hosts-falsear` | [línea 435](../../src/linux/bash/28-phpmyadmin.sh#L435) | [línea 433](../../src/mac/bash/31-phpmyadmin.sh#L433) | I01 | pendiente |
| `importar-bd` | `importar-bd` | [línea 384](../../src/linux/bash/28-phpmyadmin.sh#L384) | [línea 351](../../src/mac/bash/31-phpmyadmin.sh#L351) | P05 | pendiente |
| `importar-copias` | `importar-copias` | — | [línea 347](../../src/mac/bash/31-phpmyadmin.sh#L347) | R01 | pendiente |
| `instalar` | `instalar`, `instalador`, `install`, `panel` | [línea 316](../../src/linux/bash/28-phpmyadmin.sh#L316) | [línea 328](../../src/mac/bash/31-phpmyadmin.sh#L328) | V02 | acción |
| `instalar-gestor` | `instalar-gestor` | — | [línea 424](../../src/mac/bash/31-phpmyadmin.sh#L424) | V02 | pendiente |
| `limpiar` | `limpiar` | [línea 468](../../src/linux/bash/28-phpmyadmin.sh#L468) | [línea 469](../../src/mac/bash/31-phpmyadmin.sh#L469) | I10 | pendiente |
| `limpiar-proyecto` | `limpiar-proyecto` | [línea 470](../../src/linux/bash/28-phpmyadmin.sh#L470) | [línea 471](../../src/mac/bash/31-phpmyadmin.sh#L471) | I10 | pendiente |
| `limpieza` | `limpieza` | [línea 466](../../src/linux/bash/28-phpmyadmin.sh#L466) | [línea 467](../../src/mac/bash/31-phpmyadmin.sh#L467) | I10 | pendiente |
| `list` | `list` | [línea 327](../../src/linux/bash/28-phpmyadmin.sh#L327) | [línea 339](../../src/mac/bash/31-phpmyadmin.sh#L339) | V05 | pendiente |
| `list-db` | `list-db` | [línea 328](../../src/linux/bash/28-phpmyadmin.sh#L328) | [línea 340](../../src/mac/bash/31-phpmyadmin.sh#L340) | P06 | pendiente |
| `manual` | `manual` | [línea 471](../../src/linux/bash/28-phpmyadmin.sh#L471) | [línea 472](../../src/mac/bash/31-phpmyadmin.sh#L472) | D05 | pendiente |
| `marcar-bd` | `marcar-bd` | [línea 387](../../src/linux/bash/28-phpmyadmin.sh#L387) | [línea 354](../../src/mac/bash/31-phpmyadmin.sh#L354) | P06 | pendiente |
| `media-produccion` | `media-produccion` | [línea 436](../../src/linux/bash/28-phpmyadmin.sh#L436) | [línea 434](../../src/mac/bash/31-phpmyadmin.sh#L434) | P03 | pendiente |
| `media-proyecto` | `media-proyecto` | [línea 437](../../src/linux/bash/28-phpmyadmin.sh#L437) | [línea 435](../../src/mac/bash/31-phpmyadmin.sh#L435) | P03 | pendiente |
| `migrar` | `migrar` | — | [línea 423](../../src/mac/bash/31-phpmyadmin.sh#L423) | M02 | pendiente |
| `montar-proyecto` | `montar-proyecto` | [línea 403](../../src/linux/bash/28-phpmyadmin.sh#L403) | [línea 412](../../src/mac/bash/31-phpmyadmin.sh#L412) | P02 | pendiente |
| `nginx-usar` | `nginx-usar`, `nginx-instalar`, `nginx-arrancar`, `nginx-parar`, `nginx-reiniciar`, `nginx-anadir`, `nginx-quitar`, `nginx-puertos`, `nginx-registro`, `nginx-confiar` | [línea 365](../../src/linux/bash/28-phpmyadmin.sh#L365) | [línea 379](../../src/mac/bash/31-phpmyadmin.sh#L379) | I07 | pendiente |
| `node-arrancar` | `node-arrancar` | [línea 360](../../src/linux/bash/28-phpmyadmin.sh#L360) | [línea 374](../../src/mac/bash/31-phpmyadmin.sh#L374) | I06 | pendiente |
| `node-parar` | `node-parar` | [línea 361](../../src/linux/bash/28-phpmyadmin.sh#L361) | [línea 375](../../src/mac/bash/31-phpmyadmin.sh#L375) | I06 | pendiente |
| `node-registro` | `node-registro` | [línea 362](../../src/linux/bash/28-phpmyadmin.sh#L362) | [línea 376](../../src/mac/bash/31-phpmyadmin.sh#L376) | I06 | pendiente |
| `novedades` | `novedades` | [línea 463](../../src/linux/bash/28-phpmyadmin.sh#L463) | [línea 464](../../src/mac/bash/31-phpmyadmin.sh#L464) | D05 | pendiente |
| `nuevo-dominio` | `nuevo-dominio` | [línea 441](../../src/linux/bash/28-phpmyadmin.sh#L441) | [línea 439](../../src/mac/bash/31-phpmyadmin.sh#L439) | I01 | pendiente |
| `parar` | `parar`, `stop` | [línea 335](../../src/linux/bash/28-phpmyadmin.sh#L335) | [línea 349](../../src/mac/bash/31-phpmyadmin.sh#L349) | V05 | acción |
| `pasar-version` | `pasar-version` | — | [línea 446](../../src/mac/bash/31-phpmyadmin.sh#L446) | M02 | pendiente |
| `piezas-danadas` | `piezas-danadas` | [línea 456](../../src/linux/bash/28-phpmyadmin.sh#L456) | [línea 459](../../src/mac/bash/31-phpmyadmin.sh#L459) | I10 | pendiente |
| `preparar-firma` | `preparar-firma` | — | [línea 426](../../src/mac/bash/31-phpmyadmin.sh#L426) | M02 | pendiente |
| `procesos` | `procesos` | [línea 434](../../src/linux/bash/28-phpmyadmin.sh#L434) | [línea 441](../../src/mac/bash/31-phpmyadmin.sh#L441) | V05 | pendiente |
| `ps-imagenes` | `ps-imagenes` | [línea 439](../../src/linux/bash/28-phpmyadmin.sh#L439) | [línea 437](../../src/mac/bash/31-phpmyadmin.sh#L437) | P03 | pendiente |
| `rama-proyecto` | `rama-proyecto` | [línea 404](../../src/linux/bash/28-phpmyadmin.sh#L404) | [línea 413](../../src/mac/bash/31-phpmyadmin.sh#L413) | I03 | pendiente |
| `rehacer` | `rehacer`, `actualizar` | [línea 446](../../src/linux/bash/28-phpmyadmin.sh#L446) | [línea 450](../../src/mac/bash/31-phpmyadmin.sh#L450) | V03 | acción |
| `reiniciar` | `reiniciar`, `restart` | [línea 336](../../src/linux/bash/28-phpmyadmin.sh#L336) | [línea 350](../../src/mac/bash/31-phpmyadmin.sh#L350) | V05 | acción |
| `remove` | `remove`, `desinstalar` | [línea 331](../../src/linux/bash/28-phpmyadmin.sh#L331) | [línea 343](../../src/mac/bash/31-phpmyadmin.sh#L343) | V04 | pendiente |
| `reparar-bd-sistema` | `reparar-bd-sistema` | [línea 429](../../src/linux/bash/28-phpmyadmin.sh#L429) | [línea 429](../../src/mac/bash/31-phpmyadmin.sh#L429) | P07 | pendiente |
| `repo-traer` | `repo-traer` | [línea 452](../../src/linux/bash/28-phpmyadmin.sh#L452) | [línea 455](../../src/mac/bash/31-phpmyadmin.sh#L455) | I03 | pendiente |
| `repos` | `repos` | [línea 451](../../src/linux/bash/28-phpmyadmin.sh#L451) | [línea 454](../../src/mac/bash/31-phpmyadmin.sh#L454) | I03 | pendiente |
| `servicio` | `servicio` | [línea 412](../../src/linux/bash/28-phpmyadmin.sh#L412) | [línea 427](../../src/mac/bash/31-phpmyadmin.sh#L427) | V05 | acción |
| `status` | `status`, `estado` | [línea 329](../../src/linux/bash/28-phpmyadmin.sh#L329) | [línea 341](../../src/mac/bash/31-phpmyadmin.sh#L341) | V05 | pendiente |
| `tunel` | `tunel` | [línea 356](../../src/linux/bash/28-phpmyadmin.sh#L356) | [línea 370](../../src/mac/bash/31-phpmyadmin.sh#L370) | I09 | consulta |
| `tunel-abrir` | `tunel-abrir` | [línea 358](../../src/linux/bash/28-phpmyadmin.sh#L358) | [línea 372](../../src/mac/bash/31-phpmyadmin.sh#L372) | I09 | pendiente |
| `tunel-cerrar` | `tunel-cerrar` | [línea 359](../../src/linux/bash/28-phpmyadmin.sh#L359) | [línea 373](../../src/mac/bash/31-phpmyadmin.sh#L373) | I09 | acción |
| `tunel-instalar` | `tunel-instalar` | [línea 357](../../src/linux/bash/28-phpmyadmin.sh#L357) | [línea 371](../../src/mac/bash/31-phpmyadmin.sh#L371) | I09 | pendiente |
| `use` | `use`, `usar` | [línea 326](../../src/linux/bash/28-phpmyadmin.sh#L326) | [línea 338](../../src/mac/bash/31-phpmyadmin.sh#L338) | V05 | acción |
| `usuario-pruebas` | `usuario-pruebas` | [línea 401](../../src/linux/bash/28-phpmyadmin.sh#L401) | [línea 410](../../src/mac/bash/31-phpmyadmin.sh#L410) | P03 | pendiente |
| `vaciar-cache` | `vaciar-cache` | [línea 406](../../src/linux/bash/28-phpmyadmin.sh#L406) | [línea 415](../../src/mac/bash/31-phpmyadmin.sh#L415) | P03 | acción |
| `ventana` | `ventana`, `gui`, `ventana-nueva` | [línea 333](../../src/linux/bash/28-phpmyadmin.sh#L333) | [línea 344](../../src/mac/bash/31-phpmyadmin.sh#L344) | D02 | pendiente |
| `version` | `version`, `--version`, `-v` | [línea 461](../../src/linux/bash/28-phpmyadmin.sh#L461) | [línea 462](../../src/mac/bash/31-phpmyadmin.sh#L462) | M02 | pendiente |
| `vhosts` | `vhosts`, `editar-vhosts` | [línea 442](../../src/linux/bash/28-phpmyadmin.sh#L442) | [línea 442](../../src/mac/bash/31-phpmyadmin.sh#L442) | I01 | pendiente |
| `vhosts-sin-carpeta` | `vhosts-sin-carpeta` | [línea 472](../../src/linux/bash/28-phpmyadmin.sh#L472) | [línea 473](../../src/mac/bash/31-phpmyadmin.sh#L473) | I01 | pendiente |
| `vincular-bd` | `vincular-bd` | [línea 393](../../src/linux/bash/28-phpmyadmin.sh#L393) | [línea 449](../../src/mac/bash/31-phpmyadmin.sh#L449) | P06 | pendiente |
| `volver-oficial` | `volver-oficial` | — | [línea 346](../../src/mac/bash/31-phpmyadmin.sh#L346) | V04 | pendiente |
| `wp-config` | `wp-config` | [línea 409](../../src/linux/bash/28-phpmyadmin.sh#L409) | [línea 418](../../src/mac/bash/31-phpmyadmin.sh#L418) | P03 | pendiente |

## Huellas de fuentes

- `linux: 89130222902c9f86e4e8dc951dd0433c5720119cd8c2e3641e519b99239a0e97`
- `macos: e9d2f072abbe7c91515de0e0da16ec90ad618a760035aa26a3ea9665bf510dfd`

Los bloques son agrupaciones de trabajo; confirmar cada subacción y plataforma antes de marcarla migrada. Comandos internos de compilación/CLI no necesitan exponerse como shell arbitrario a la UI.
