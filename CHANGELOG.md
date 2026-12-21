# Novedades de Nexum Stack

Todo lo que ha incluido cada versión de Nexum Stack para Linux (antes LAMPP Version Manager y PHP Version Manager), de la más reciente a la primera. Es la misma lista que se ve en la ventana (menú ☰ → Novedades) y con `lvm-instalador novedades`.

[← Volver al README](README.md)

## 1.67.14 · 21 dic 2026

- Unificar ya no desinstala la versión de antes por su cuenta. Cuando la nueva tiene sus BBDD y sus proyectos, se comprueba que todo está: que la nueva responde, que tiene todas las BBDD de la de antes, cada una con su proyecto vinculado, que es la activa si lo era la de antes y que Docker ya no usa la de antes. Si falta algo, se dice qué y la de antes se queda.
- Con todo comprobado, se pregunta si se desinstala la de antes (con una copia de sus BBDD en `~/nexum-backups`). Con «Dejar las dos», se quedan las dos; el botón de la tarea la sigue ofreciendo.
- En la terminal, unificar también pregunta. Para quitarla más adelante: unificar-quitar <versión> <php>, que antes vuelve a comprobarlo todo.

## 1.67.13 · 20 dic 2026

- **Sin cambios en Linux:** lo nuevo es para el Mac.

## 1.67.12 · 20 dic 2026

- El informe de un error al instalar dice siempre el motivo, también si falla la firma de una descarga.

## 1.67.11 · 20 dic 2026

- **Nuevo proyecto y En otra versión de PHP:** los pasos vuelven a la izquierda, en su propio panel, con el de ahora en azul.
- **Proyectos, Versiones de PHP y Bases de datos:** pulsa una cabecera de la tabla para ordenar por ella (nombre, tamaño, fecha…) y otra vez para darle la vuelta. Se recuerda al volver a abrir.
- Los textos de alerta que quedaban en rojo, en naranja.
- **Menú ☰:** fuera «Volver a leer las versiones»: se leen solas al abrir.

## 1.67.10 · 20 dic 2026

- **Nuevo proyecto y En otra versión de PHP:** ventanas más anchas que altas, con los pasos arriba y la BBDD y el código uno al lado del otro.
- **Versiones de PHP:** pulsa una cabecera de la tabla para ordenar por ella y otra vez para darle la vuelta. Se recuerda al volver a abrir.

## 1.67.9 · 19 dic 2026

- «Nueva versión», En otra versión de PHP: en una sola ventana con sus pasos, como Nuevo proyecto. Primero, a qué versión y con qué nombre de BBDD; después, si quieres, una BBDD de producción más nueva y el código de producción (con su git pull y su copia, en casillas). La copia se ve dentro, sin más preguntas.
- **Bases de datos:** fuera el recuadro de subir o actualizar una BBDD (y «Importar SQL…» en los proyectos): se hace con Actualizar, en el visor del proyecto. «Nueva BBDD…» sigue arriba.
- El menú ⋮ de los visores ya no repite lo que tienes a la vista en el de arriba o en el de Proyectos. Si ocultas un botón en «Personalizar los botones», su opción vuelve al menú.

## 1.67.8 · 18 dic 2026

- Nuevo proyecto, en una sola ventana, como un instalador: los pasos a la izquierda (repositorio, versión de PHP, dominio, montar, rama, BBDD y código, listo) y cada uno a la derecha. El montaje se ve dentro, sin ventanas aparte. Después de elegir la rama, pregunta por la BBDD y el código de producción (arrástralos o «Saltar»): la BBDD se crea con el nombre que elijas y el código se fusiona sobre el clon.
- Nexum ya no se queda bloqueado con una ventana escondida: si pulsas la ventana principal (o Nuevo proyecto) mientras hay otra abierta que no deja usarla, como «Montando el proyecto», esa vuelve encima al momento, en lugar de quedarse detrás sin verse.
- Borrar un proyecto pregunta por cada BBDD suya, en cada versión de PHP (ninguna marcada). La de la versión activa se borra ya (con copia si la pides); las de otras versiones se marcan y se borran la próxima vez que cargues esa versión.
- **Unificar versiones de PHP:** cada versión lleva el número entero de su PHP en el nombre (lampp-8.5.14, nunca lampp-8.5). Al salir un parche de una rama, o si tienes dos de la misma rama, Nexum pregunta si se unifican en la del último PHP: se instala, se le pasan las BBDD con sus proyectos (si cambia la MariaDB, avisa y se copian a la nueva; las que estén en las dos, eliges cuál se queda), se activa si era la activa y la de antes se desinstala con una copia de sus BBDD. Si dices «Ahora no», vuelve a preguntar con el siguiente parche. También en el menú ⋮ de la versión. En la terminal: unificar <versión> <php>.
- Las versiones con el número entero se ponen al día en su carpeta (Apache, MariaDB y demás) como las de antes.
- Al montar o cargar un WordPress, DISALLOW_FILE_MODS de producción se comenta en su `wp-config.php`: en local se puede actualizar WordPress, sus plugins y sus temas.

## 1.67.7 · 18 dic 2026

- **Nuevo proyecto:** en el primer paso, el botón azul «Añadir BBDD y Código (opcional)» despliega dos zonas donde arrastrar (o elegir) el volcado y el código. Al añadir el volcado se pregunta ahí el nombre de la BBDD nueva; sin él, el proyecto se monta sin BBDD. El código se fusiona sobre el clon antes de cargarlo: queda como cambios sin commit. En la terminal: montar-proyecto … --codigo <zip o carpeta>.
- **El asistente pasa a tres pasos:** ya no hay uno para la BBDD.
- Al cancelar un diálogo (elegir un fichero, una confirmación), la ventana de debajo (Nuevo proyecto, Actualizar proyecto, una tarea) ya no se queda escondida detrás de la de Nexum: vuelve al frente con el foco.
- Los avisos de los diálogos y del asistente, en naranja (el de los bordes) en lugar de en rojo; con el tema claro, uno más oscuro.

## 1.67.6 · 16 dic 2026

- **Actualizar proyecto:** el cuadro vuelve a tener dos columnas. «En git» es lo que sale en git status (nuevos y modificados) e «Ignorados», lo que no sale. Lo de dentro de otro repositorio (un vendor con su .git) ya no cuenta como «En git».
- **Debajo del cuadro, sin explicaciones:** solo los primeros ficheros que salen en git status. Lo que quita el git pull, también en pocas líneas.

## 1.67.5 · 10 dic 2026

- **Actualizar proyecto:** el registro explica en palabras sencillas, debajo del cuadro resumen, qué ha pasado con cada grupo de ficheros, por qué y qué hay que hacer. También lo que quita el git pull de tu ordenador.
- El cuadro separa lo guardado en git, lo que aún no se le ha añadido (antes contaba como «en git» sin estarlo) y lo ignorado. Un fichero nuevo en una carpeta de ignorados ya no sale como ignorado si no lo es.
- Sobrescribir ya no quita de tu carpeta los accesos directos (enlaces, como los de node_modules/.bin) que también vienen en el código.
- El resumen del git pull junta los ficheros por la carpeta que comparten (todo node_modules, en una línea) y dice si quedan más.

## 1.67.4 · 9 dic 2026

- Al acabar de montar un proyecto, «Más tarde» en «¿En qué rama empiezas a trabajar?» ya no deja la ventana de Nexum sin poder usarse: la de «Montando el proyecto» se quedaba detrás, escondida, y la bloqueaba. Ahora, al cerrarse un diálogo, la ventana que había debajo vuelve al frente, con su botón «Cerrar».

## 1.67.3 · 9 dic 2026

- Las ventanas de las tareas ya no se quedan escondidas detrás de la de Nexum, bloqueándola sin que se vea por qué: al acabar de montar un proyecto, se cerraba «Nuevo proyecto» y la de la tarea, que colgaba de ella, pasaba detrás. Ahora, cuando se cierra una ventana, lo que tenía abierto encima pasa a la de debajo y se trae al frente.
- Y al volver a abrir Nexum desde el icono junto al reloj, los diálogos que se quedaron abiertos vuelven encima de la ventana.

## 1.67.2 · 8 dic 2026

- Una ventana que se abre con otra delante ya no se queda debajo de ella sin poder usarse (había que cerrar el programa): al acabar «Abriendo el túnel», su ventana se cierra antes de abrirse la de la dirección y la contraseña.
- **[linux] Y en general:** lo que se abre con una ventana a la vista (un aviso desde un diálogo, una tarea que vuelve de segundo plano) va siempre encima de la que tiene el control.
- **[linux] Proyectos:** los chips de las versiones de PHP y de Docker pasan a una segunda línea si no caben, y la ventana se puede estrechar más.
- **[linux] Docker:** con el aviso de las BBDD perdidas («Docker se ha quedado sin las BBDD de…»), la ventana ya no se ensancha más que la pantalla: los textos de los avisos de arriba se parten en varias líneas, como en el Mac.

## 1.67.1 · 4 dic 2026

- **Dominios y hosts:** arriba, junto a «Aviso en Chrome», los botones «Virtual hosts» y «Hosts del sistema», que abren cada fichero para editarlo (se aplica con la contraseña). Ya no está «Ver fichero de hosts» ni el bloque de abajo con los dos ficheros.
- **Node:** cada proyecto lleva delante el logotipo de con qué está hecho (Astro, Next, Nuxt, SvelteKit o Vite; si no, el de Node), como en Proyectos.

## 1.67.0 · 4 dic 2026

- **Ajustes y Mantenimiento, ordenados:** en Ajustes, todo lo que se configura, por grupos (Programa: General, Apariencia y Carpetas; Servidor y dominios: Seguridad entre webs, Nginx, Docker y el túnel; Pruebas: el correo y el administrador; Cuentas: GitHub). La pestaña Sistema pasa a llamarse Mantenimiento y tiene lo que solo se mira, se comprueba o se limpia: Registro de tareas, Registro de errores (ahora aparte), Actualizaciones (parches nuevos y el programa), Limpieza, XAMPP sin registrar/oficial e Información.
- Los vhosts y el fichero de hosts se editan en Dominios y hosts (antes, Vhosts y hosts de Ajustes).
- Correo, en el menú lateral, abre solo la bandeja de Mailpit, en su página, con Vaciar y «Ajustes del correo»; su configuración sigue en Ajustes, Correo de pruebas. Con el correo de pruebas apagado, el botón no sale.
- Registro de tareas, a mano en el menú lateral, encima del Correo. El menú lateral, algo más ancho.
- **Apariencia:** «Logotipos en el menú lateral» ya no cambia el de PHP. Al pulsar la fila se despliega de cuáles: Docker y Node, con una casilla cada uno.

## 1.66.2 · 4 dic 2026

- **Aviso en Chrome:** la etiqueta solo dice «COPIA LOCAL» y va a la derecha, sin tapar nada: en la barra de administración de WordPress, antes de «Hola, …»; en el back office de PrestaShop, antes de «Ver mi tienda», las notificaciones y el empleado; en el editor de Elementor, abajo a la derecha (arriba están sus barras). Al pulsar el icono de la extensión, un interruptor apaga o enciende el marco y la etiqueta en todas las pestañas al momento; «LOC» en el icono sale siempre. Para tenerla al día: «Aviso en Chrome» otra vez y, en chrome://extensions, la flecha de recargar de la extensión.

## 1.66.1 · 3 dic 2026

- **Túnel de Cloudflare:** si Cloudflare no lo da porque se le han pedido demasiados túneles rápidos (su error 429), se vuelve a pedir solo dos veces, tras 20 y 40 segundos, y se ve que está esperando. Si aun así no lo da, el aviso lo dice claro (antes: «sin conexión a Internet, o Cloudflare no da túneles rápidos»).
- **Dominios falseados:** dejar de falsear uno ya no falla con «La copia editada lleva dominios a otros equipos» en un `/etc/hosts` que comenta sus líneas con «;» en vez de «#» (el dominio se quedaba falseado).
- Cargar un proyecto con dominio propio (una tienda PrestaShop, o uno de «Nuevo proyecto con dominio falseado») ya no falsea su dominio: todos llevan a la web real, y lo falseas tú en Hosts (o con su interruptor en Proyectos) cuando quieras verlo en local con él. Al cargarlo se dice. Una tienda PrestaShop solo se ve con su dominio: hasta que lo falsees, abrirla lleva a la tienda real.
- **Dominio falseado, siempre a la vista:** mientras haya uno, el icono de Nexum junto al reloj se pone en aviso, lleva su nombre al lado y lo dice lo primero de su menú. Al falsearlo (aquí o en la terminal) sale un aviso del sistema: «tienda.es: ahora es tu copia local».
- Aviso en Chrome (en Dominios y hosts, o nexum extension-chrome): una extensión de Chrome que, en una web de verdad que se está viendo desde este equipo, pone un marco rojo con «COPIA LOCAL · tienda.es — no es la web real» y su icono en rojo. Lo sabe por la dirección a la que se conecta Chrome, sin cambiar nada de la web (los clics atraviesan el marco). Se carga una vez en Chrome: chrome://extensions, «Modo de desarrollador» y «Cargar descomprimida» con la carpeta `~/nexum-extension-chrome`.

## 1.66.0 · 2 dic 2026

- **Proyectos:** cada proyecto lleva en la lista el logotipo de con qué está hecho (y su nombre al pasar el ratón): WordPress, PrestaShop, Laravel, Symfony, Astro, Next.js, React, Vue, Vite, Node.js, PHP, HTML… Nuevos: Vite, Remix, Gatsby, Solid, Qwik, Preact, NestJS, Express, CodeIgniter, CakePHP, y PHP y HTML sueltos. Lo mira el programa una sola vez para las dos ventanas (antes, cada una por su cuenta y solo arriba).

## 1.65.1 · 2 dic 2026

- El aviso de una versión nueva dice de dónde viene: de GitHub o, si la has bajado tú, de Descargas (con el nombre del fichero y su fecha). Antes, en el Mac, decía «en GitHub» aunque viniera de Descargas.

## 1.65.0 · 2 dic 2026

- **Buscar actualizaciones:** un `nexum_X.Y.Z_all.deb` que bajes tú de GitHub a Descargas sin su firma (.sig) se ofrece igual: se baja la de esa versión de GitHub, y solo se ofrece si es buena.

## 1.64.0 · 2 dic 2026

- **Por dentro:** la versión y las novedades de Linux y del Mac se escriben en un solo sitio. Al construir el programa salen de ahí el número de la versión, esta lista, la de la web del proyecto (CHANGELOG) y el número de los README, y se comprueba que todo coincide. Lo que haces no cambia.
- **Por dentro:** cada cambio se comprueba solo en GitHub, también en un Mac de verdad (su ventana se compila y su parte del programa se prueba con macOS), y una versión no se publica si esa comprobación no sale bien.

## 1.63.0 · 2 dic 2026

- **Por dentro:** las dos ventanas leen lo que les da el programa (los proyectos de Docker, las ramas de PHP y el avance de las tareas) por el nombre de cada dato, de una sola lista para Linux y el Mac, y no por su posición. Las ramas de PHP del Mac llevan ahora sus datos en el mismo sitio que en Linux. Lo que haces no cambia.

## 1.62.0 · 2 dic 2026

- **Por dentro:** las órdenes del programa (nexum <orden>) están en una sola tabla para Linux y el Mac, con lo que hace cada una y si pide la contraseña de administrador. Al construir el programa se comprueba que cada orden llama a algo que existe en ese sistema y que las ventanas solo piden órdenes que están en la tabla. Lo que haces no cambia.

## 1.61.0 · 2 dic 2026

- **Por dentro:** lo de las BBDD y phpMyAdmin que era igual en Linux y en el Mac está ahora una sola vez para los dos, y un arreglo vale para los dos a la vez. Lo que cambia de un sistema a otro (las rutas y el nombre de las versiones, lampp- o XAMPP-) va aparte. Lo que haces no cambia.
- **Mac:** la copia de una BBDD que se guarda antes de cargar otra encima se hace como en Linux y como al borrarla, sin el administrador de pruebas ni los cambios del correo de pruebas, que son de este equipo.
- **Linux:** los tamaños al cargar una BBDD salen como en el Mac (1,5 MB).
- **Reparar las tablas del sistema de MariaDB:** si su registro de errores no se puede vaciar, se dice cómo hacerlo a mano y la tarea acaba con error (antes, en el Mac, acababa bien sin vaciarlo).

## 1.60.20 · 2 dic 2026

- **Actualizar proyecto:** lo que va «en git» y «fuera de git» se mira antes de copiar nada, con el .gitignore de tu proyecto. Si el código de producción traía su propio .gitignore (sin wp-content/cache/*, por ejemplo), al copiarlo cambiaba las reglas y la caché que solo estaba en tu carpeta salía «en git» aunque tu .gitignore la deja fuera.
- Las listas de ficheros de Actualizar proyecto (y las de los borrados de un git pull) van en `~/nexum-listas`, a la vista, en lugar de en `~/.nexum/listas` (escondida). Las que había se pasan solas.
- **Registro de tareas:** botón «Abrir las listas de ficheros», que abre esa carpeta.

## 1.60.19 · 2 dic 2026

- **Proyectos:** cada versión de PHP con su color, de los del logotipo de Nexum (la misma versión, siempre el mismo), con el fondo suave y la letra en un tono que se lee bien en el tema claro y en el oscuro.

## 1.60.18 · 2 dic 2026

- **Proyectos:** las etiquetas de la versión de cada BBDD llevan la versión entera (8.2.36, no solo 8.2).

## 1.60.17 · 2 dic 2026

- **Registro de Actualizar proyecto:** debajo del recuadro ya no salen los iguales (no se tocan) ni «Nuevos y modificados» juntos. Tampoco se guarda la lista de nuevos y modificados juntos: cada uno tiene la suya.

## 1.60.16 · 2 dic 2026

- **Ventana de Linux:** ya no se cierra de golpe al pasar el ratón por el registro de Actualizar proyecto. La ruta de cada lista iba escondida detrás de su número, y GTK fallaba con ese texto invisible en las líneas largas del recuadro. Ahora la ruta va dentro del propio enlace: los números y nombres se ven y se pulsan igual que antes. En el Mac no pasaba.

## 1.60.15 · 2 dic 2026

- **Actualizar proyecto, más rápido:** lo que el .gitignore deja fuera se sabe preguntándole a git una sola vez, en lugar de ruta a ruta (belloterra: de 34 a 15 segundos en total). Mismos números y listas.
- Registro de Actualizar proyecto, en la ventana: debajo del recuadro, cada línea lleva el nombre de sus listas como enlace (nuevos-ignorados, modificados-ignorados, se_quedan-git, se_quedan-ignorados…), más fácil de pulsar que un número de una cifra.
- **Solo en tu carpeta:** hasta 7 líneas, con los que comparten carpeta juntos, tanto de los de git como de los ignorados.

## 1.60.14 · 2 dic 2026

- **Contraseña de administrador:** con «Mientras el programa esté abierto» (antes, «Mientras la ventana esté abierta») ya no se olvida al bloquear la pantalla ni con la ventana en la bandeja: hasta salir del programa. Con un plazo, sí se olvida al bloquear.
- **Ya no se pide otra vez sin motivo:** se daba por equivocada si la tarea decía algo como «Intentando…» entre dos peticiones de sudo. Ahora solo si lo dice el propio sudo.
- **Ajustes → General, nuevo:** la contraseña de administrador, dejar en la bandeja al cerrar y abrir al iniciar sesión. El General de Sistema pasa a llamarse Mantenimiento (registros de errores, parches nuevos, versión nueva del programa e icono del menú).
- **Actualizar proyecto, más rápido:** un .zip de código ya no se saca entero a una carpeta temporal. Lo que está igual en el proyecto se reconoce por su tamaño y su huella (la que trae el zip de cada fichero), y solo se sacan lo nuevo y lo modificado (belloterra, de 1:08 a 0:34).
- **Cargar una BBDD, más rápido:** las tablas de un volcado de mysqldump o mariadb-dump se cargan de 4 en 4, cada una por su conexión, con el mismo usuario y los mismos filtros (asvarta, 579 MB: de 2:38 a 1:25). Vale para Actualizar proyecto y para Bases de datos. Otros volcados (phpMyAdmin), como siempre.
- El git pull de Actualizar proyecto ya no escribe la lista de cada fichero cambiado (miles de líneas): queda el resumen.
- **Registro de Actualizar proyecto:** el recuadro, sin los totales de VIENEN EN EL CÓDIGO ni la fila de los iguales, y SOLO EN TU CARPETA con sus números solo en su fila. Listas, solo las que sirven: de lo que viene, la de fuera de git; de lo que no viene, en git y fuera de git; de los iguales, ninguna.
- **Fichero de hosts:** al falsear o dejar de falsear un dominio se respeta cómo comenta: con # o con ;, el que use la mayoría de las líneas comentadas (antes, siempre #). Las comentadas con ; se reconocen y no se tocan.

## 1.60.13 · 2 dic 2026

- **GitHub, conectar con un token:** si no vale, se dice lo que ha contestado GitHub (que no lo reconoce, que no deja usarlo o que no se ha podido llegar), en lugar de «no acepta ese token» para todo. Si es el límite de peticiones de tu usuario (5.000 por hora, con todos sus tokens), se dice eso y a qué hora se renueva: el token está bien.
- **Buscar en los repositorios:** antes de empezar mira cuántas peticiones quedan y, si no llegan, no empieza y dice a qué hora se renueva. Si llega al límite a medias, se para (no sigue pidiendo), da lo que ha encontrado y dice cuántos repositorios ha mirado. Gasta menos: como mucho 4 ficheros por plugin para leer su versión. Al acabar, dice las peticiones que quedan.

## 1.60.12 · 2 dic 2026

- **Buscar en los repositorios:** su ventana tiene «Seguir en segundo plano», como las demás tareas; al acabar, vuelve con la lista.

## 1.60.11 · 2 dic 2026

- **Visor:** tres botones más, para añadirlos en «Personalizar los botones» (de partida no se ven): Abrir carpeta, Exportar (el proyecto cargado) y Limpiar caché. «Limpiar proyecto…» del menú ⋮ pasa a llamarse «Limpiar caché…».
- **Repositorios:** «Buscar en los repositorios…» busca un plugin de WordPress o un módulo de PrestaShop (por su nombre, con * y ?) en todos los repositorios de la cuenta, en GitHub y sin clonarlos, con la versión de cada uno; o un fichero, por su nombre o su ruta. Mira la lista entera de ficheros de cada repositorio: no depende del buscador de GitHub, que deja fuera ramas, ficheros grandes y repositorios sin indexar. Al acabar, la lista (al pulsar, se abre en GitHub) y «Exportar CSV…» para Excel o LibreOffice. En la terminal, nexum github buscar <texto> [--ficheros] [--todos] [--csv <fichero>].
- **Actualizar proyecto, registro:** cada número (en el recuadro y debajo) es el enlace a su lista entera; ya no sale la ruta de cada una. En la terminal, las rutas siguen en su línea.
- Los ficheros de cada caso, en 7 líneas como mucho y analizados: los que comparten carpeta van juntos, con lo que tienen en común y cuántos son («wp-content/plugins/... (12)»), en lugar de los 5 primeros tal cual.
- **La ventana de una tarea, más ancha:** su registro se lee mejor.
- **Registro de tareas:** se ven 10 tareas (antes 4); las demás, bajando.
- Los buscadores de Proyectos y Bases de datos, más anchos y algo más claros, para que se vea dónde se escribe.
- **Visor de arriba:** el nombre del proyecto, en mayúsculas y separado de sus botones.
- BBDD nueva (Nuevo proyecto y Actualizar proyecto sin BBDD): se propone el último tramo del nombre de la carpeta (dob-wordpress-panaderia, panaderia), sin wp_ ni ps_.
- **Correo y Terminal, en el menú lateral:** al pasar el ratón, como los demás apartados, sin el borde azul.

## 1.60.10 · 1 dic 2026

- **Correo y Terminal, abajo del menú lateral:** son del programa, no de un proyecto, y ya no van en la barra de arriba (ni con el visor arriba ni con el clásico). Terminal se queda marcado mientras la terminal se ve; Correo lleva los correos sin leer y no sale con el correo de pruebas apagado.
- **Botones de cada visor:** el de arriba, el de Proyectos y el de Docker tienen cada uno los suyos (cuáles se ven y en qué orden). Se eligen en «Personalizar los botones…», en el ⋮ de cada visor (el de Docker estrena el suyo), que se abre con el de donde lo pides. El estilo y los tamaños valen para todos, y lo que tenías elegido es el punto de partida de los tres.
- Con el visor arriba, Proyectos vuelve a enseñar los botones del proyecto cargado: los que elijas para ese visor.
- **El ⋮ del visor de arriba, sin recuadro:** tres puntos blancos rellenos.
- **La terminal de abajo, sin recuadro ni margen:** va a lo ancho, sobre el fondo de la página, como en el Mac. Su texto, a 5 píxeles del borde.

## 1.60.9 · 1 dic 2026

- **Imágenes de producción al navegar:** ya no se guardan en la carpeta del proyecto. Cada una se pide una sola vez a la web real, reducida (como mucho 1200 píxeles de lado), y se queda en una caché de la sesión del navegador: mientras siga abierto, sale de ahí sin pedir nada. Al cerrarlo, esa caché se pierde (y se borra), y al parar la versión activa, todas.
- Se reducen con la librería de imágenes de Python (python3-pil) en Linux y con sips en el Mac; sin ella, se guardan tal cual.

## 1.60.8 · 1 dic 2026

- **Registro de Actualizar proyecto:** el recuadro del código tiene una columna nueva, «Fuera de git» (lo que su .gitignore deja fuera, que git no te enseña). Debajo, lo de cada línea con sus mismos títulos (VIENEN EN EL CÓDIGO: nuevos, modificados, iguales y nuevos y modificados; SOLO EN TU CARPETA): cuántos en git y fuera de git, los 5 primeros fuera de git (de lo que no viene, los de git) y la lista entera de cada número (todos, en git y fuera de git), que se puede pulsar.
- La lista de los «cambiados» pasa a llamarse «nuevos y modificados».
- **Actualizar proyecto, sin BBDD:** el nombre de la que se crea se escribe al lado de «Crear la BBDD para este proyecto» («nombre de la bbdd»), sin el texto de explicación.

## 1.60.7 · 1 dic 2026

- **Imágenes de producción:** interruptor «Traer de producción las imágenes que falten» en su diálogo. Apagado, no se pide nada a la web real (ni una imagen, ni las redirecciones de vídeos y PDF), y se nota al momento; el dominio se queda guardado. También con «nexum media-proyecto <carpeta> pausar» y «reanudar».
- El intermediario de imágenes carga menos la web real: como mucho 4 peticiones a la vez (antes 8); lo que no tiene, 30 minutos sin volver a pedirlo, aunque se reinicie; y si la web real falla o no contesta, 2 minutos sin pedirle nada.

## 1.60.6 · 30 nov 2026

- **Mac:** al instalar desde el .dmg, la barra ya no se queda casi un minuto parada en el 90 % mientras se compila la ventana. Avanza poco a poco hasta el 98 % y el texto cuenta los segundos que lleva. En Linux no cambia nada.
- PHP 8.6 ya se instala en Ubuntu 20.04 y otros sistemas con una FreeType anterior a la 2.10.3: la compilación se paraba en el GD de PHP con «ft2build.h hasn't been included yet!».

## 1.60.5 · 27 nov 2026

- **FileZilla en cada proyecto:** botón «FileZilla» en el visor (el del proyecto cargado y el de Docker) que lo abre conectado al sitio del proyecto, con su carpeta a la izquierda. Usa los sitios de tu Gestor de sitios de FileZilla (con su contraseña, que se queda en FileZilla).
- La primera vez pregunta cuál es el sitio del proyecto, con el que más se le parece ya marcado, y lo recuerda. Se cambia o se quita en ⋮ → «Sitio de FileZilla…». Sin FileZilla, dice cómo instalarlo.

## 1.60.4 · 27 nov 2026

- La contraseña de administrador ya no se pide en cada tarea: una vez escrita, la ventana la recuerda 15 minutos sin usarla (cada tarea que la usa renueva el plazo). Solo en su memoria, nunca en un fichero, y solo se manda si la pide el sudo de verdad de la tarea.
- Se olvida al pasar el plazo, al bloquear la pantalla, al salir del programa o si deja de valer (se vuelve a pedir). En Ajustes → General → Programa, «Contraseña de administrador»: 15 minutos, 1 hora, mientras la ventana esté abierta o no recordarla, y «Olvidarla».

## 1.60.3 · 27 nov 2026

- Personalizar los botones del visor, sin la lista de al lado: en «Así quedan» se ven todos, del tamaño que tendrán. Se ordenan arrastrándolos (una raya marca dónde caen) y, al pulsar uno, se oculta o se vuelve a ver (los ocultos, apagados).
- Los botones del visor de arriba se pueden agrandar: «Tamaño arriba», de 56 a 80 píxeles, con el icono y el nombre más grandes. El otro tamaño sigue siendo el de Proyectos y Docker.

## 1.60.2 · 27 nov 2026

- Mucha menos memoria con PHP dentro de Apache (los XAMPP oficiales): Apache abría hasta 10 procesos de reserva y no los renovaba nunca, y cada uno se quedaba con lo que había llegado a usar PHP (más de 2 GB entre todos). Ahora espera con 1 a 3 y los renueva. También los de las versiones propias, con menos procesos esperando.
- **MariaDB:** sus cachés de tablas antiguas (MyISAM y Aria), de 160 y 128 MB, pasan a 16 y 32 MB.
- Estos ajustes llegan a las versiones instaladas con el aviso «A algunas versiones les faltan protecciones» → «Protegerlas» (la versión activa se reinicia y los usa al momento). Se pueden cambiar a mano en su bloque del `httpd.conf`: Nexum no lo vuelve a escribir.
- El visor del correo (WebKit, más de 100 MB) solo existe mientras se ve Correo de pruebas: se crea al entrar y se suelta 5 minutos después de salir.
- **Replicar un proyecto en otra versión de PHP:** se puede dar una copia de producción más nueva de su BBDD (se carga esa en lugar de copiar la de la versión de origen) y el código de producción, que se pasa a su carpeta como en Actualizar proyecto (con la pregunta del git pull). En la terminal, copiar-bd --desde-fichero <volcado>.

## 1.60.1 · 27 nov 2026

- **Ventana más ágil:** ya no se queda parada casi un segundo cada vez que cambia algún dato (Proyectos se rehacía dos veces y buscaba las BBDD de cada fila recorriéndolas todas); el menú ⋮ de cada fila se prepara al abrirlo. Las lecturas de datos, casi la mitad de rápidas (muchas menos órdenes externas y llamadas a Docker), con el mismo resultado.
- Escondida junto al reloj, una lectura ligera cada minuto en lugar de la completa; sin el foco, las animaciones se paran.
- **Mac:** el consumo ya no redibuja toda la ventana cada 3 s; la consola de las tareas largas ya no se vuelve cada vez más lenta; el progreso se lee sin frenar la ventana.
- Los volcados se cargan otra vez con el usuario de su BBDD, que no puede tocar otras bases, crear usuarios ni cambiar el servidor. Si uno de confianza falla por permisos (vistas o rutinas de otros usuarios), se puede cargar como root con la casilla «Cargar como root» (o --como-root): las tareas programadas de MariaDB se paran mientras carga y se avisa de lo que haya cambiado (usuarios, plugins, tareas programadas que traiga, registros). Copiar una BBDD tuya a otra versión sigue siendo como root.
- **Seguridad:** la terminal del Mac ya no pasa a cada pestaña lo que tiene abierto el programa; la copia de la actualización del Mac no sigue enlaces; el túnel rechaza las peticiones con la dirección entera; el intermediario de imágenes no sigue redirecciones a la red local y sirve los .svg sin scripts; los .tar de producción, con límite de tamaño; las contraseñas copiadas se borran del portapapeles al minuto; solo se abren direcciones http(s) cuando vienen de datos.

## 1.60.0 · 27 nov 2026

- Cargar una BBDD (también al actualizar un proyecto) ya no vacía la base y se para con «Unknown command '\-'» cuando la copia viene de un MariaDB de mediados de 2024 (10.6.18, 10.11.8, 11.4.2…): su primera línea, la del modo sandbox, va sin la M y no se quitaba. Ahora se quitan las dos formas.
- **Terminal de abajo:** el botón «ping» hace un solo ping (ping -c 1), con una línea de respuesta en lugar de tres.
- Visor arriba, de serie (el clásico, en Sistema, Apariencia, Visor de los proyectos, «Dónde»): los botones del proyecto cargado, cuadrados y con su nombre (o solo el icono, según Personalizar los botones), van en la barra de arriba, con el proyecto y el logotipo de su tipo delante y Correo y Terminal al final: a mano desde cualquier pestaña. El menú ☰, a la derecha del todo. La versión de PHP, Apache, MariaDB, ▶ / ■ y el consumo pasan a la barra de abajo.
- **Proyectos, con el visor arriba:** arriba, el proyecto cargado como siempre (su entorno, su BBDD, Falsear Host y ⋮), sin los botones (ya están en la barra). El + del entorno dice «Nueva versión».
- **Visor arriba:** el nombre del proyecto, entero y sin el prefijo de su tipo (dob-wordpress-, dob-prestashop-). Unlink, Correo y Terminal se eligen y ordenan en Personalizar los botones, como los demás; ⋮, el último. «Icono y nombre en horizontal», solo en el visor clásico.
- **Ventana más ágil:** las pestañas y los apartados salen al momento (sin fundido) y los botones responden sin transición; los desplegables se abren más deprisa.
- Los avisos (el triángulo amarillo), justo a la izquierda del menú ☰ y sin recuadro, en los dos visores.
- Al pulsar la versión de PHP (en la barra de abajo o, con el visor clásico, en el recuadro de arriba), las versiones instaladas se despliegan en abanico para cambiar de una a otra.
- **Botones cuadrados:** si no cabe el nombre, «PMA» e «Imágenes».
- **Iconos en color (Apariencia):** los de los botones de acción, del color de lo que hacen (arrancar en verde, parar y borrar en rojo, actualizar en azul…), y los demás sin color propio, con los del logotipo de Nexum.
- **Repositorios:** «Clonar», tan ancho como «Traer cambios».
- Los diálogos y las ventanas de las tareas, siempre más pequeños que la ventana de Nexum y dentro de la pantalla.
- Mailpit ya no se mira en cada lectura de la ventana (cada 20 s): va con la versión de PHP y, si se ha parado, arranca al pulsar Correo. La ventana lee sus datos algo más deprisa.
- **Arranque al momento:** la ventana se pinta con lo último que leyó (guardado en `~/.nexum/cache/ventana`) y lo pone al día en cuanto llegan los datos de verdad, segundo y medio después.
- Iconos de Actualizar, Log y Unlink, de Reicon, a elegir entre dos en Apariencia. En el ⋮ del proyecto cargado ya no salen las imágenes de producción (tienen su botón).
- **Lista de proyectos, ⋮ de cada fila:** «Actualizar código…». El código de producción (.zip, .`tar.gz` o carpeta) en ese proyecto sin cargarlo ni tocar su BBDD, con la pregunta del git pull como en Actualizar proyecto.
- **Logotipo del tipo de proyecto:** WordPress, PrestaShop, Laravel, Symfony, Drupal, Joomla, Magento, Astro, Next.js, Nuxt, Angular, Svelte, Vue, React o Node (Simple Icons).
- Iconos de la ventana de Reicon (reicon.dev), iguales en Linux y Mac.
- **Docker:** los proyectos en marcha enseñan su visor de botones sin tener que desplegarlos.
- Configuración se divide en Ajustes (lo que hay que configurar para que funcionen otras partes del programa) y Sistema (General, Registro de tareas, Apariencia, Limpieza, XAMPP sin registrar e Información). El Registro de tareas, en su propio apartado.
- El botón Desmontar se llama Unlink, y ⋮ va sin el texto «Más».
- **Actualizar proyecto:** el recuadro del código tiene una segunda columna, «En git», con lo mismo pero solo lo que le importa a git (sin lo que deja fuera su .gitignore: cachés, node_modules, vendor…). Y debajo, la lista de todos los cambiados y la de solo los de git, que se pueden pulsar en el registro para abrirlas. De lo que está en tu carpeta y no viene (se deja o se quita), los 5 primeros que están en git (los que no verías venir), con sus listas enteras.

## 1.57.51 · 25 nov 2026

- **Mac:** la ventana vuelve a compilar (el botón Abrir de los espacios de trabajo de VS Code llamaba a algo que no existía en esa vista, y se quedaba solo el Terminal).
- **Aviso de versión nueva:** se busca cada vez que se abre el programa (antes, solo el primer arranque del día), también al volver a abrirlo cuando estaba escondido junto al reloj (si hace más de media hora) y cada cuatro horas con él abierto. Si se encuentra con la ventana escondida, se ofrece al mostrarla.
- `~/nexum-backups`, por carpetas: bbdd/<versión> y bbdd/docker, proyectos/<carpeta> y sistema/hosts, sistema/vhosts y sistema/<versión>. Lo que había suelto se ordena solo al abrir el programa, sin borrar nada.

## 1.57.50 · 25 nov 2026

- **Registro de Actualizar proyecto:** los 5 primeros ficheros nuevos (se copian) y, aparte, los 5 primeros modificados (se sustituyen); si hay más, la lista entera de cada uno en `~/.nexum/listas`. Lo que no viene (se deja o se quita) sigue listado como antes.

## 1.57.49 · 25 nov 2026

- Actualizar phpMyAdmin (el aviso de PHP antiguo) ya no falla en cada versión con «`/descargas.lista`: Permiso denegado»: se descargaba y se comprobaba bien, pero no se cambiaba.
- **Actualizar proyecto:** ya no sale «BrokenPipeError: Broken pipe» antes del git pull.
- **Registro de Actualizar proyecto:** del git pull, solo la lista de los ficheros que ya no trae (borrados en GitHub); del código, solo la de lo que hay en tu carpeta y no viene. Los nuevos y modificados, solo en las cuentas. Con más de 25, por carpetas, y la lista entera en `~/.nexum/listas` para mirarla con calma.
- El recuadro del código de producción, en dos partes que no se mezclan: «Vienen en el código» (nuevos, modificados e iguales, con lo que se hace con cada uno) y «Solo en tu carpeta» (no vienen: al fusionar se dejan, al sobrescribir se quitan).
- **Ver registro:** cada paso de la tarea con su título y una línea en blanco delante, y algo más de espacio entre líneas.

## 1.57.48 · 24 nov 2026

- **Bases de datos:** los volcados se cargan como root, con todos los permisos (antes, con un usuario que solo podía tocar esa base). Un volcado que toca otras bases, crea usuarios o trae SET GLOBAL ya no falla con «Access denied». Solo los SET GLOBAL no se ejecutan: se cambian por DO 0, para no tocar el MariaDB de todas tus webs.
- **Bases de datos:** se pueden cargar ficheros .gz con cualquier nombre, no solo los .sql comprimidos; los selectores de fichero ya los enseñan.
- **Actualizar proyecto:** si el proyecto no tiene base de datos (o la suya no existe en la versión activa), lo dice y deja crearla desde ahí: vacía o con el volcado que elijas, y queda como la suya (nexum actualizar-proyecto <carpeta> --crear-base --base <base>).
- **Registro de Actualizar proyecto:** lo que hace la extracción del código (ficheros y carpetas del paquete, su tamaño), la lista de ficheros nuevos, modificados y que ya no están, y un recuadro con las cuentas: ficheros en total, nuevos, modificados, sin tocar y quitados. El git pull dice también lo que ha traído, con su recuadro.
- **VS Code:** el espacio de trabajo de cada proyecto se busca también en las subcarpetas de la carpeta elegida (por si los tienes clasificados por tipo de proyecto); los nuevos se siguen creando en la elegida.
- Al cargar un volcado que falla a medias ya no sale un error de Python (BrokenPipeError) en el registro.
- **Bases de datos:** las de versiones que no están cargadas se pueden marcar para borrar; al cargar esa versión, la ventana dice cuántas tiene marcadas y pregunta si se borran (nexum marcar-bd y nexum borrar-bd-marcadas).
- **Desplegables:** se abren justo debajo del botón (o encima, si no hay sitio) y con el alto que cabe; ya no se cortan ni salen lejos.
- **Copiar una BBDD a otra versión:** con muchas versiones, la lista va con barra de desplazamiento y el diálogo cabe en la pantalla.

## 1.57.46 · 23 nov 2026

- **Tiendas en Docker, en vivo:** como con WordPress, al montarla en Docker puedes elegir «En vivo: la misma que web.local (sin copias)», que es la de partida, o «Una copia en Docker». En vivo, su BBDD no se toca: sigue en su dominio de verdad, y el Apache de Docker la enseña en el de Docker. Puedes entrar en su back office por https://<carpeta>.docker.test sin falsear el dominio, y lo que cambies se ve también en web.local. Se puede cambiar después con el botón de la BBDD de su fila (nexum docker-bd <nombre> lampp <versión> | docker).
- **Nuevo proyecto en Docker (pestaña Docker):** también tiene «Cómo», para WordPress y tiendas.

## 1.57.45 · 23 nov 2026

- **Docker, Nuevo proyecto en Docker:** «BBDD que se copia» trae de partida la de la carpeta en la versión activa (o, si no está en ella, la primera que tenga en otra). Antes empezaba en «Ninguna: vacía», y una tienda montada así daba error 500 por no tener sus tablas.

## 1.57.44 · 23 nov 2026

- **Barra de estado, con el dominio falseado:** si el dominio del proyecto cargado está falseado, lo dice (web.local >>>>> dominio falseado · tienda.com): sus visitas van a esta copia y no a la web real. Al dejar el ratón encima, la carpeta del proyecto.

## 1.57.43 · 23 nov 2026

- **Barra de estado, abajo en la ventana:** a dónde apunta web.local, con unos chevrones en verde que se iluminan como una onda (web.local >>>>> proyecto). Sin proyecto cargado, en gris: web.local >>>>> sin enlace.
- **Parches nuevos, también de Docker:** en Linux, sus paquetes de Ubuntu (docker.io, docker-compose-v2 y rootlesskit); en el Mac, Docker Desktop, frente a la versión que ofrece su actualizador. Antes de ponerlo al día se copian todas las BBDD de Docker en `~/nexum-backups`, y si la copia falla Docker no se toca. En Linux, además, el almacén de imágenes se fija para que no cambie al actualizar. En el Mac, Docker Desktop se instala a mano: «Actualizar todo» hace la copia y abre su descarga.
- **Node, al día:** los Node que ha descargado Nexum salen en Parches nuevos cuando hay un parche de su rama; al ponerlo, se quitan los anteriores de esa rama que no estén en marcha.
- **Mailpit, cloudflared y Nginx:** si se publica una versión más nueva que la que pone Nexum, Parches nuevos lo dice (solo para saberlo: no cuenta como parche y llega con una versión de Nexum).
- **Docker sin las BBDD de tus proyectos:** si Docker cambia de almacén de imágenes o Docker Desktop empieza con un disco nuevo, la pestaña Docker lo avisa y «Recuperar…» rehace los contenedores con la última copia de cada proyecto. En la terminal: nexum docker-copia y nexum docker-recuperar.

## 1.57.42 · 23 nov 2026

- **Dominio falseado, sin esperas en el navegador:** al falsear o dejar de falsear un dominio (también al cargar otro proyecto), Nexum corta las conexiones que Chrome, Firefox y los demás navegadores tenían abiertas con la web real o con este equipo. Antes, una pestaña abierta (el editor de Elementor, por ejemplo) podía seguir unos minutos en la otra web.
- Más, «Vaciar la caché de Chrome…» (en los proyectos con dominio): copia chrome://net-internals/#sockets y dice qué pulsar, por si aun así Chrome sigue en la otra web. Chrome no deja que otro programa abra esa página ni pulse sus botones.
- **Versiones de PHP:** la que instalas o rehaces (también al poner sus parches nuevos) queda protegida al acabar, con el correo de pruebas y el https de la seguridad. Antes se quedaba «sin proteger» hasta pulsar Protegerlas, y por eso, tras actualizar Nexum, casi siempre salía la pregunta de aplicar la seguridad aunque esa versión de Nexum no trajera nada nuevo para Apache.

## 1.57.41 · 20 nov 2026

- Barrera entre webs, con webs permitidas (Configuración > Seguridad entre webs, «Añadir…»): las de confianza, como el ERP de tu empresa, pueden llevarte a tu back office o a tu tienda con un formulario, abrirlos en un iframe o hacerles peticiones (fetch) sin apagar la barrera; la cabecera CORS que les dé tu proyecto ya no se quita. Se escribe el dominio o se pega la dirección; *.empresa.com vale también para sus subdominios. Las demás webs siguen frenadas, y phpMyAdmin no es para ninguna. En la terminal, nexum barrera-web permitir|quitar <dominio> y nexum barrera-web permitidas.
- VS Code con espacios de trabajo (Configuración > Carpetas, «Espacios de trabajo de VS Code»): elige la carpeta de tus .code-workspace y «VS Code» abre cada proyecto con el suyo (<carpeta>.code-workspace, o el que ya lleve su carpeta). Un proyecto que aún no tiene el suyo, al abrirlo, se le crea. Sin elegir, se abre la carpeta, como siempre.

## 1.57.40 · 20 nov 2026

- **Cola de tareas:** con una tarea en marcha, lo que lanzaría otra se puede pulsar y va a la cola; empieza sola cuando acaba la de ahora. La ventana de la tarea dice cuáles vienen después, con «Vaciar la cola», y la flecha verde de arriba, cuántas esperan. Si una falla, al cerrar su ventana pregunta si sigue; al cerrar el programa con tareas en la cola, también.
- Traer los cambios o clonar un repositorio va ya, al lado de la tarea en marcha, si no es de su misma carpeta.
- Avisos, en amarillo (avisan, no son errores).
- **Configuración > General, Registro de tareas:** el alto de la lista se mide con sus filas ya colocadas en la ventana, para que se vean las 4 últimas (nunca menos de 3).
- **Pestaña Nginx:** de título, el logotipo de NGINX con sus letras.

## 1.57.39 · 19 nov 2026

- **Nginx (pestaña Nginx), apagado de serie:** su pestaña no sale hasta que enciendes «Usar Nginx» en Configuración > Nginx. Apagarlo lo para y la oculta, sin borrar sus proyectos ni sus ajustes (nexum nginx-usar si|no).
- **Docker:** PostgreSQL común, como las MariaDB (Configuración > Docker, la 18, la 17 o la 16). Desde los PHP de Docker, nexum-postgres-18:5432; desde este equipo, 127.0.0.1:54318, con el usuario postgres y su contraseña al azar («Copiar contraseña»). Con alguna, las imágenes de PHP de Docker traen pgsql y pdo_pgsql. En la terminal, nexum docker-postgres arrancar|parar|borrar <versión>.
- **Docker:** Nginx común, al lado del Apache de Docker, para los proyectos de Docker que marques (Configuración > Docker): con sus mismos dominios, en los puertos 8081 y 8444, por FastCGI al PHP de cada versión. En la terminal, nexum docker-nginx arrancar|parar|anadir|quitar|puertos.

## 1.57.38 · 19 nov 2026

- **Pestaña Nginx, nueva:** otro servidor web, aparte de Apache, para los proyectos que le añadas (Laravel, Symfony, PHP...). Uno para todo el equipo, con tu usuario y solo en este equipo, en los puertos 8080 y 8443 (en Configuración > Nginx). Cada proyecto, por su nombre: http://<carpeta>.localhost:8080 y https://<carpeta>.localhost:8443, con el PHP de la versión activa y sus BBDD. Se compila de su código (Nginx 1.30.7, comprobado por su huella) al pulsar «Instalar», en menos de un minuto. Apache sigue igual. En la terminal, nexum nginx-instalar, nginx-anadir <carpeta>, nginx-arrancar...
- **Avisos:** el de los parches nuevos, con muchos, ya no se aprieta en una columna estrecha. Los avisos de más de dos líneas llevan sus botones debajo, a la derecha, y el texto usa todo el ancho.

## 1.57.37 · 19 nov 2026

- **Docker:** «WP-CLI en los contenedores de PHP», en Configuración > Docker, apagado de serie. Puesto, las imágenes de PHP traen wp (2.12.0, comprobado por su huella) para trabajar con la base de datos de Docker de cada proyecto: docker exec <contenedor> wp ... Como la imagen es la de todos los proyectos de esa versión, vale para todos. Al cambiarlo pregunta si rehacer ya las imágenes; en la terminal, nexum docker-wp-cli si|no [--rehacer].

## 1.57.36 · 19 nov 2026

- **Cristal:** la cabecera del visor ya no es translúcida. Queda sólida, azul oscuro con el tema oscuro y blanca con el claro; el fondo difuminado sigue en el resto de la ventana.

## 1.57.35 · 19 nov 2026

- **Apariencia:** «Tamaño de la ventana», al 80, 90, 100 o 110 %, para ver todo más pequeño (o más grande): letras, márgenes y botones, al momento. Y «Cristal»: en Linux, paneles translúcidos sobre un fondo de color difuminado; en el Mac, la ventana translúcida con el escritorio desenfocado detrás. Apagado de serie. En Linux, el fondo se pinta una sola vez, así que pintar la ventana con cristal cuesta unos 2,6 ms frente a 0,9 ms sin él, y nada mientras no cambia.

## 1.57.34 · 19 nov 2026

- Con una tarea en marcha, los botones que lanzarían otra ya no se apagan: se ven atenuados y se pueden pulsar, y en vez de hacer lo suyo dicen qué tarea sigue en marcha. Vale para botones, interruptores y desplegables de todas las páginas.

## 1.57.33 · 19 nov 2026

- Con una tarea en marcha (como actualizar los componentes), lo que lanza otra avisa antes de preguntar nada: «Hay una tarea en marcha», con el nombre de la que sigue, y te la enseña para que esperes a que acabe. En Linux, el aviso sale en la ventana que estás mirando (como «Instalar versión», que tapaba el de abajo).

## 1.57.32 · 19 nov 2026

- **Versiones de PHP:** una versión con alguna pieza dañada ya no sale como «Actualizado»: lo dice en rojo («MariaDB dañado»), y su menú ⋮ trae «Reparar», que la rehace con sus bases de datos. En «Componentes…» la pieza dañada sale en rojo. Hasta ahora solo se veía en Configuración, Parches nuevos.

## 1.57.31 · 19 nov 2026

- Componentes mira también que cada pieza de una versión esté entera (PHP, Apache, MariaDB, ProFTPD, Perl y phpMyAdmin): que estén sus programas y que respondan. Una dañada sale como «MariaDB dañado → 11.8.10» aunque ya esté en lo último de su rama, y al actualizar se rehace la versión con sus bases de datos. La versión que se quedó sin servidor de MariaDB salía en la lista, pero al actualizarla decía que ya estaba al día y no la rehacía.
- Si una versión no tiene servidor de MariaDB, al arrancarla lo dice al momento: esperaba 60 segundos antes de rendirse.
- **Protegerlas:** la ventana enseña sus pasos (proteger cada versión, revisar los permisos de `/opt/htdocs`, dominios y vhosts, reiniciar la activa) y avisa antes de revisar htdocs, que con muchos proyectos tarda un minuto. Parecía congelada.

## 1.57.30 · 19 nov 2026

- Al instalar o actualizar una versión de PHP, el registro de la tarea escribe cada 30 segundos por dónde va la compilación («[ 41%] Compilando... sigue (2 min 30 s)»). Se quedaba minutos en la misma línea y parecía congelado.

## 1.57.29 · 19 nov 2026

- Instalar o actualizar una versión de PHP con MariaDB 11.8.10 (o 12.3.4) ponía uno de sus plugins (TidesDB, de 1 MB) en lugar de MariaDB: la versión se quedaba sin servidor de bases de datos («MariaDB no ha arrancado») y sin su cliente (bin/mysql). Ahora se descarga MariaDB, y si lo descargado no trae su servidor, se cancela y se quita de la caché de descargas.
- Una versión que se quedó así sale en Componentes con su MariaDB pendiente: al actualizarla se rehace con la buena y conserva sus bases de datos.

## 1.57.28 · 18 nov 2026

- **Docker:** las webs de Docker volvían a avisar de que la conexión no es privada (y salían sin estilos) después de cargar cualquier proyecto. Al cargarlo se quitaba del navegador el certificado de *.docker.test y *.docker.local, como si sobrara. Ya no se toca.
- **Barrera entre webs:** un proyecto y su copia en Docker se pueden pedir entre sí tipografías, imágenes y CSS (las tipografías, con su cabecera CORS). Elementor guarda en sus CSS la dirección de la web que los generó: la copia de Docker salía sin sus tipografías ni sus imágenes de fondo. Lo demás que llega de otra web sigue frenado. Tras actualizar, la ventana pregunta si se aplica a las versiones.

## 1.57.27 · 18 nov 2026

- **Repositorios:** lo que escribías en el buscador se borraba a los pocos segundos de entrar. La lista se enseña al momento con la de la última vez y, al llegar la de GitHub, se rehacía la página entera. Ahora se quedan lo escrito, el cursor y por dónde ibas en la lista.

## 1.57.26 · 18 nov 2026

- «Abrir web» abre el proyecto cargado por la misma dirección que su WP_HOME: https://web.local o, con el dominio falseado, el dominio. Por http://web.local, un .htaccess de producción («lo que llegue por http, a https://midominio.es») se llevaba la visita a la web real. También la bandeja, el panel de administración y Compartir.

## 1.57.25 · 18 nov 2026

- Con los botones del proyecto a su tamaño máximo, la ventana crecía a lo ancho sin parar. Ahora los botones que no caben en una línea pasan a la siguiente, y la ventana se queda en su ancho (también en el visor de Docker).
- phpMyAdmin, con su logotipo de siempre en color: las velas naranjas y el casco azul (en morado no se distinguía).
- **Todos los logotipos con el mismo tamaño:** cada uno ocupa lo mismo que uno cuadrado que llena su recuadro (los apaisados, como el velero de phpMyAdmin o la nube de Compartir, un poco más anchos). La bola del mundo de «Abrir web» salía más pequeña que el círculo de WordPress.

## 1.57.24 · 18 nov 2026

- **Terminal de abajo:** botón «ping». Escribe ping -c 3 con el dominio del proyecto cargado (uno detrás de otro, si tiene varios): con 127.0.0.1 está falseado y lleva a tu copia; con otra dirección, a la web real. Sin dominio propio, lo dice y no escribe nada.
- **Lista de proyectos:** al lado de «Cargar», al pasar el ratón (también en la fila cargada), los accesos directos de cada proyecto con solo el icono: Visual Studio Code (si está instalado), su repositorio (si tiene remote origin) y phpMyAdmin con su base, si tiene una en la versión de PHP activa.
- **Terminal de abajo:** el botón «+» abre otra terminal en una pestaña nueva, en la carpeta del proyecto cargado, sin cerrar las que ya tenías (antes, «Terminal nueva» cerraba la de ahora). Con más de una salen sus pestañas: se pasa de una a otra pulsándolas, y cada una se cierra con su × o con exit.

## 1.57.23 · 18 nov 2026

- **WordPress con su dominio:** al dejar de falsear el dominio, la copia local ya no lleva a la web de producción. Su `wp-config.php` lleva WP_SITEURL y WP_HOME dos veces, con https://web.local y con el dominio, y solo una pareja sin comentar: la del dominio mientras está falseado y la de web.local cuando no. Las cambia el interruptor del dominio, y también cargar un proyecto o crearlo con su dominio. Antes se quedaba la del dominio aunque ya no estuviera falseado: al abrir web.local se acababa en producción sin darse cuenta.
- Dominio real que, sin falsear, seguía abriendo web.local en vez de la web de producción: era una redirección (301) de la copia local guardada en el navegador mientras estaba falseado. Ahora tu Apache le dice al navegador que no guarde nada de lo que recibe con un dominio real (Cache-Control: no-store; los .local, .test y localhost siguen como antes). Al actualizar, la ventana pide aplicar la seguridad nueva a las versiones de PHP: hazlo. Si el navegador ya tenía guardada una de esas redirecciones, bórrala una vez: en Chrome, Configuración, Privacidad, Borrar datos de navegación, «Archivos e imágenes almacenados en caché».

## 1.57.22 · 17 nov 2026

- En Ubuntu 20.04, Chrome no abría web.local ni los proyectos con https: «La conexión no es privada», net::ERR_CERT_INVALID, sin dejar continuar. Su OpenSSL hacía los certificados con una extensión repetida, y Chrome los rechaza. Ahora salen bien en todas las versiones de Ubuntu. Los que ya estaban mal hechos los avisa Versiones, «Certificados que Chrome rechaza»: «Arreglarlos» les hace uno nuevo y el navegador lo acepta. También el de *.docker.local, que se rehace solo al montar un proyecto en Docker, y el de localhost de las versiones que se instalan desde ahora.

## 1.57.21 · 17 nov 2026

- **Conectar GitHub con un token:** si en el equipo falta secret-tool (el paquete libsecret-tools, con el que se guarda el token en el llavero), sale una ventana que lo explica, con «Instalarlo» (pide la contraseña de administrador y luego pide el token) y «Copiar la orden». Antes solo lo decía un aviso abajo que se iba enseguida.
- Si GitHub no acepta el token o no se puede conectar, el motivo sale en una ventana que se queda hasta que la cierras.
- Descargar las imágenes que faltan (PrestaShop): de cada categoría trae también su miniatura (img/c/<id>_thumb.jpg, la «imagen en miniatura» del back office). Muchos temas y módulos miran si está en la carpeta antes de pedirla y, sin ella, enseñaban la portada de la categoría: en la home salía otra imagen que en producción.

## 1.57.20 · 17 nov 2026

- La ventana avisa si Apache sigue con la configuración de antes: si se ha escrito su seguridad (por ejemplo, la barrera entre webs nueva) y Apache no se ha recargado, seguía con la vieja en memoria sin que nada lo dijera. Ahora lo mira en su registro y ofrece reiniciarlo (también en Versiones; en el Mac, en los avisos).

## 1.57.19 · 17 nov 2026

- Al actualizar Nexum, la ventana pregunta una vez si se aplica ya la seguridad nueva a las versiones de PHP (pide la contraseña). Antes seguían con la configuración de Apache de la versión anterior hasta pulsar «Protegerlas»: por eso, con la 1.57.18 instalada, la barrera entre webs seguía cortando la entrada al panel.
- La página de acceso del botón «Panel» lleva el logo de Nexum encima del cuadro y el de WordPress o PrestaShop junto al título.

## 1.57.18 · 17 nov 2026

- **Barrera entre webs:** el botón «Panel» ya entra en el panel de WordPress o de PrestaShop con la barrera encendida. Antes salía «Otra web ha intentado mandar algo a esta» y había que apagarla. La página de acceso del botón no es del proyecto, y la barrera la cortaba. Ahora deja pasar ese envío del formulario de acceso y nada más; sin la contraseña no entra nadie.
- «Panel»: al pulsar Entrar ya no vuelve a pedir los datos en el WordPress o en la tienda. La tienda con su dominio falseado salta a ese dominio al entrar y la sesión se quedaba en web.local; y con SSL activado (o un WordPress en https) la sesión solo se guarda por https. Ahora el acceso va directamente a esa dirección.

## 1.57.17 · 17 nov 2026

- Imágenes de producción, también en las tiendas PrestaShop: las que falten ya no hay que descargarlas antes. Cuando la página pide una imagen que no está en tu carpeta (img en una tienda, wp-content/ uploads en WordPress), Nexum la trae en ese momento de su web real, la enseña y la deja guardada en la carpeta: solo se trae lo que ves, y la siguiente vez ya sale de tu equipo. Funciona aunque el dominio real esté falseado (la dirección sale del DNS cifrado y se comprueba su certificado). Se activa con el botón «Imágenes de producción» o en el menú ⋮, y va con la versión activa. Los vídeos y los PDF de WordPress siguen con la redirección, y en el Apache de Docker todo sigue como antes. «Descargar de producción las imágenes que faltan…» sigue estando para tener todas de una vez.

## 1.57.16 · 17 nov 2026

- Descargar de producción las imágenes que faltan (PrestaShop): ya no se queda en «Descargadas 0 de …» sin avanzar. El dominio se resuelve una sola vez con DNS cifrado y la descarga va a esa dirección, aunque el dominio siga falseado en tu equipo (nunca a este mismo equipo), y más rápido. Si el DNS cifrado no contesta, o solo da direcciones de tu equipo o de una red privada, no descarga nada y lo dice. Si una tanda no avanza, se para y lo dice en lugar de seguir. Además dice cuántas lleva revisadas.

## 1.57.15 · 12 nov 2026

- **Centro de aplicaciones de Ubuntu:** Nexum Dev Stack sale con su logotipo, su nombre, su descripción y su versión (el paquete lleva su ficha AppStream). Esta versión se instala una vez a mano, en la terminal: sudo apt install `./nexum_1.57.15_all.deb`. Las siguientes se vuelven a actualizar desde la ventana.
- **Registro de tareas:** una tarea en marcha (actualizar componentes, instalar una versión...) guarda lo que va diciendo su consola cada 3 segundos, y al abrirla con «Ver» se actualiza sola hasta que acaba.
- Actualizar o rehacer una versión que estaba en marcha ya no se queda esperando al final: PHP-FPM, al volver a arrancar, se quedaba con la salida de la instalación. Tampoco salen los «E: No se ha podido localizar el paquete desviado» (ahora sí se marcan las librerías que usa cada versión para que apt autoremove no las quite) ni los avisos de «getcwd».
- **Configuración, General, Programa:** «Abrir al iniciar sesión». Nexum Dev Stack se abre solo al entrar en tu sesión (con el icono junto al reloj, se queda en él sin abrir la ventana). Va en `~/.config/autostart/nexum.desktop`, como «Aplicaciones al inicio».
- **Exportar proyecto:** al pulsar «Exportar» se abre la ventana de guardar del sistema, en Descargas y con el nombre de siempre, para elegir dónde va el zip y cómo se llama. Si ya existe, pregunta si reemplazarlo; con «Cancelar» no se crea nada. En la terminal: exportar-proyecto --zip <fichero> [--sobrescribir].
- Visor del proyecto (el cargado y los de Docker): botón «GitHub», que abre su repositorio en el navegador (o «Repositorio», si es de otro servidor). Solo sale si la carpeta tiene un remote origin. Se ordena o se esconde como los demás, en Apariencia; si ya tenías tu orden, sale detrás de VS Code.
- **Nuevo proyecto:** en el paso de la BBDD, la casilla «Sin base de datos». Marcada, el proyecto se clona y se carga sin ninguna BBDD vinculada (sin nombre ni volcado). Si es un WordPress o una tienda PrestaShop, el asistente avisa de que la web no funcionará hasta que tenga su BBDD, sin impedirlo. En la terminal: montar-proyecto <url> <carpeta> <version> --sin-bd.
- **Nuevo proyecto:** al acabar de montarlo, «¿En qué rama empiezas a trabajar?». Sale la rama en la que ha quedado el clon y las demás del repositorio (locales y de origin): elige una o crea una nueva a partir de la actual, y con «Abrir en Visual Studio Code» marcado (si está instalado) se abre ya para trabajar. «Más tarde» lo deja en la rama predeterminada. Con cambios sin commit no cambia de rama. En la terminal: rama-proyecto <carpeta> <rama> [--nueva], sin contraseña de administrador.
- Configuración, apartado «Administrador de pruebas»: el correo (que es también el usuario) y la contraseña de la cuenta con la que «Panel» entra en WordPress y PrestaShop. Sin ponerlo, sigue siendo local@local.test con la contraseña local. La contraseña se ve con el ojo y no va a ningún registro. Si una BBDD ya tiene un usuario de verdad con ese correo, no se toca (ni su contraseña ni su rol) y se avisa. Las BBDD ya cargadas no cambian solas: el nuevo se crea al cargar una BBDD o al pulsar «Panel». Las copias que se descargan o se exportan no llevan ni el de ahora, ni local@local.test, ni los que pusiste antes (solo los que tienen la marca de Nexum). En la terminal: admin-pruebas [<correo> [-] | --clave | --quitar], sin contraseña de administrador.
- **Compartir con el túnel:** quien lo abre ve lo mismo que tú, también con el dominio real falseado. Sus enlaces, imágenes y redirecciones (el de la base de un WordPress o de una tienda y los de sus vhosts) ya no llevan a la web real, sino al túnel.
- **Arrancar o reiniciar la versión activa:** el aviso dice cuál es, con su PHP.

## 1.57.14 · 11 nov 2026

- **Compartir (túnel de Cloudflare):** también 15 y 30 minutos. Se elige en un desplegable (15 y 30 minutos, 1, 2, 3, 4, 6, 8 o 12 horas); en la terminal, tunel-abrir --minutos 15-720 (--horas sigue valiendo).
- Terminal, «Vaciar DNS»: en Ubuntu 20.04 (y Linux Mint 20) escribe sudo systemd-resolve --flush-cache, y desde la 22.04, sudo resolvectl flush-caches. Mira qué sistema es y qué orden está instalada.
- Proyectos, menú ⋮ del proyecto cargado, «Exportar proyecto…»: un zip en Descargas con su código (sin .git), su BBDD (sin el administrador de pruebas, como «Descargar») y un LEEME-nexum.txt, con el nombre `<carpeta>_php<rama>_<fecha>_nexum.zip`. Si tiene cambios sin commit en git, no deja exportar y dice cuáles. Si falla o se cancela, no queda nada a medias. En la terminal: nexum exportar-proyecto.
- Los ajustes, registros y datos del programa pasan a `~/.nexum`: la primera vez que se abre se renombra la carpeta de antes (sin copiar nada) y en su sitio se deja un enlace a `~/.nexum`, para que lo que aún la use (Docker sin root, sus contenedores, el temporizador, una ventana abierta) siga funcionando. Si ya hay una `~/.nexum`, no se toca ninguna de las dos. Con --simular no se cambia nada.

## 1.57.13 · 11 nov 2026

- **Dominios y hosts:** arriba, a la izquierda, el recuadro con los dominios falseados (también los .local) y, a su derecha, el nuevo proyecto con dominio falseado; debajo, los dominios de los vhosts en dos columnas.
- Los avisos de abajo, más grandes y en forma de píldora, con el logotipo de Nexum y un borde con los colores de su icono.
- **Configuración, General, Registro de tareas:** se ven 4 (con más, la lista se desplaza en su recuadro) y «Vaciar el registro…» borra los de las tareas que ya han acabado, sin ir a Limpieza.
- **Mac:** el diálogo del túnel abierto se veía con la dirección y la contraseña unas encima de otras. En Linux no cambia nada.

## 1.57.12 · 10 nov 2026

- Aviso «Hay vhosts de carpetas que ya no existen»: los proyectos con su vhost pero sin su carpeta en htdocs (Apache avisaba de cada uno al arrancar: «AH00112: Warning: DocumentRoot [...] does not exist»), con «Quitarlos». Solo cambia el fichero de vhosts: las carpetas, las BBDD y `/etc/hosts` no se tocan. En la terminal: nexum vhosts-sin-carpeta [quitar].
- **Compartir (túnel):** la dirección y la contraseña, cada una en su recuadro con su «Copiar», para mandarlas por separado (sin «Copiar para enviar», que las juntaba).
- Ya no piden la contraseña de administrador lo que no la necesita: compartir (el túnel), Clonar y Traer cambios, borrar una BBDD y «Confiar» en el certificado de Docker. Cargar un .sql la pide solo si va a vaciar una caché de tienda que es del administrador.
- Cancelar «¿Instalar Mailpit?» deja el correo de pruebas apagado.
- «Vaciar la caché de la tienda» (⋮) va por la carpeta del proyecto: ya no falla si varias carpetas usan la misma BBDD.
- **Nuevo proyecto con dominio falseado:** si el dominio ya tiene vhost con esa carpeta, se usa; si lleva a otra, se dice antes de empezar.
- «Imágenes de producción» (antes «Importar») en el visor.
- Borrar de Docker, con la casilla «Guardar antes una copia» (nexum docker-borrar <nombre> --copia). Parar el Apache de Docker pregunta antes qué proyectos dejan de verse.
- **Textos que no cuadraban:** «Actualizar las imágenes» (rehace las de todas sus versiones), «Eliminar de Docker (PHP 8.4)…», la barrera recarga Apache (no lo reinicia), «Registros de <carpeta>» al limpiar un proyecto, erratas y la ayuda de la terminal con todas las órdenes.
- **Seguridad:** al encender o apagar la barrera entre webs, el Apache de Docker se pone al día al momento (antes de esto, solo al arrancar).
- El + de «Entorno» propone el proyecto del visor, y «En Docker…» abre el diálogo para montarlo.

## 1.57.11 · 10 nov 2026

- **La orden de la terminal es nexum:** nexum ventana, nexum use 8.4, nexum --ayuda... lvm-instalador ya no existe (ni como otro nombre). La orden lvm no se toca: si es de otro programa, sigue igual.
- El paquete se llama nexum (`nexum_1.57.11_all.deb`) y se instala en `/opt/nexum`. Al instalarlo se quita el de antes, y con él lvm-instalador. Esta versión se instala una vez a mano, en la terminal: sudo apt install `./nexum_1.57.11_all.deb`. Las siguientes se vuelven a actualizar desde la ventana.
- Al instalarlo, los iconos del menú de antes y el temporizador de los proyectos de Docker sin visitas pasan a usar nexum.
- **Configuración, General (el primero):** el registro de errores, el registro de tareas, los parches nuevos y lo del programa, juntos.
- **Registro de tareas:** cada tarea de la ventana (instalar, cargar, un interruptor, un botón...) guarda en `~/.lvm-instalador/tareas` la orden que ha ejecutado (nexum ...) y todo lo que ha escrito, sin contraseñas ni tokens. En General se ven las últimas y cada una entera, para copiarla o repetirla en la terminal. Se guardan 200.
- **Limpieza:** cada cosa explica qué es, dónde está y qué pasa al limpiarla. Nada de lo que se limpia hace falta a ningún proyecto.
- Los desplegables con buscador se abren como poco tan anchos como el desplegable y crecen hasta ver los nombres enteros.
- **Dominios y hosts:** todos los falseados (también los .local) arriba, en un recuadro como el visor de Proyectos y en dos columnas, cada uno con su interruptor.
- «Opciones de la BBDD…» (antes, vincular): en cada versión de PHP, la BBDD del proyecto o cambiarla por otra copia.
- **Menú lateral:** Docker y Node con su icono y su logotipo de letras. Apariencia: los apartados del menú lateral, en dos columnas.
- El ⋮ «Más» del visor no saca mensaje al dejar el ratón encima.
- El visor de arriba y los recuadros hundidos, más claros con el tema claro (como en el Mac).

## 1.57.10 · 10 nov 2026

- **El manual, dentro del programa:** «Ayuda», en el menú ☰, lo abre en el navegador en el capítulo de la página en la que estás (en la terminal: lvm-instalador manual). No necesita conexión y se actualiza con el programa.
- El manual enseña un capítulo cada vez, con «← Anterior» y «Siguiente →» al final; el buscador sigue buscando en todo.

## 1.57.9 · 10 nov 2026

- **Desplegables con buscador:** los de 8 opciones o más (proyectos, BBDD, carpetas, versiones...) se abren con «Buscar…». Se escribe y la lista se queda con lo que lleva ese texto; las flechas eligen, Intro la escoge y Esc cierra.
- ▶ / ■ en el visor de arriba, a la derecha de Apache y MariaDB: ■ para y desactiva la versión, ▶ la arranca. Sin ninguna activa, ▶ despliega las versiones instaladas (la última que se usó, la primera) para arrancar una.
- **Limpieza, en Configuración:** la caché de descargas, las copias de seguridad, el correo de Mailpit, los registros del programa y de cada versión (se vacían), la caché de todos los proyectos, los temporales que deja el programa y las sesiones de PHP, cada cosa con lo que ocupa. Se marca lo que se quiere limpiar (en la terminal: limpieza y limpiar).
- **Limpiar proyecto, en el ⋮ de cada proyecto:** su caché, sus registros y, en WordPress, los restos de las actualizaciones. Nunca las imágenes (uploads ni img). En la terminal: limpiar-proyecto.

## 1.57.8 · 10 nov 2026

- Copiar una BBDD a una versión parada (recrear un proyecto en otra versión de PHP, copiar o descargar una BBDD): su MariaDB temporal se daba por caído nada más arrancarlo y la copia fallaba con «No ha arrancado», aunque estuviera arrancando bien. Ahora se espera a que esté listo.

## 1.57.7 · 10 nov 2026

- **Copias de seguridad, solo si se piden:** al cargar un .sql sobre una BBDD con tablas, sustituir una BBDD al copiarla o replicarla, reparar las tablas del sistema, pasar un proyecto al Apache de Docker, actualizar un proyecto o actualizar una versión que empieza con BBDD vacías, la copia de lo de antes se guarda solo si se marca «Guardar antes una copia» (en la terminal, --copia). Sin ella, se avisa de que no se podrá recuperar. Borrar una BBDD, una versión o un proyecto, igual que antes, pero con la casilla desmarcada de partida.
- La carpeta de las copias se llama ahora `~/nexum-backups`: la de antes (`~/lvm-copias`) se renombra sola la primera vez, si no hay ya otra.
- Las copias de los ficheros que el programa cambia por su cuenta (el de hosts, los vhosts, la configuración de los proyectos al cargarlos, lo que cambia asegurar) ya no se guardan siempre: se encienden en Configuración, Carpetas (o lvm-instalador copias-ficheros si). La caché vieja de una tienda, sin ellas, se borra (se rehace sola).
- **Configuración, Carpetas:** «Borrar…» las copias de seguridad, con cuántos ficheros hay y cuánto ocupan (o lvm-instalador copias vaciar).

## 1.57.6 · 10 nov 2026

- **Caché de descargas:** el código de cada componente que se instala (PHP, Apache, MariaDB, phpMyAdmin...) se guarda ya comprobado en `/var/cache/nexum-stack`. Al reintentar una instalación que falló no se descarga otra vez, y si la web de un componente no responde se usa el de la caché en vez de cancelar. Se ve y se vacía en Configuración, Carpetas (o lvm-instalador descargas).
- **Mantenimiento:** el código va ahora en ficheros por partes, también las dos ventanas (un fichero por apartado), y se revisa solo (ShellCheck, ruff y la compilación de la ventana del Mac) en cada cambio. Se quita lo que no se usaba; nada cambia por fuera.
- **Arreglar los certificados:** usado dos veces seguidas, ya no vuelve a rehacer la lista de certificados del sistema sin hacer falta.

## 1.57.5 · 9 nov 2026

- **Configuración:** arriba, en grande, el nombre del apartado abierto (con su icono y lo que hace), no «Configuración»; el correo de pruebas se enciende con el interruptor de al lado.
- **Apariencia:** en tres bloques, cada uno con su título (iconos del menú lateral, apartados del menú lateral y visor de los proyectos). Los botones del visor están aquí: ya no hay un apartado aparte (salían dos veces).
- **Seguridad entre webs:** explicada en cuatro puntos (el problema, lo que hace la barrera, cuándo apagarla y dónde se aplica).

## 1.57.4 · 9 nov 2026

- Diálogos que piden confirmar varios cambios (crear un dominio, copiar o replicar una BBDD, cargar o actualizar un proyecto, instalar versiones, Actualizar todo): empiezan por «Qué se va a realizar» y los cambios van numerados, a la izquierda y separados entre sí.

## 1.57.3 · 8 nov 2026

- **Actualizar versiones de PHP:** si GitHub no da la suma sha256 de ProFTPD (su descarga respondía 504 y la actualización fallaba al momento), se pide por la API de GitHub, del mismo repositorio. Si una descarga falla, el informe del error dice por qué.

## 1.57.2 · 7 nov 2026

- **Configuración:** sus apartados, en una columna pegada al menú lateral, y en filas (Docker y el correo de pruebas siguen en tarjetas). El correo de pruebas se enciende con el interruptor de su título; en la dirección del Apache de Docker, Guardar va debajo de sus campos.
- **Parches nuevos:** en lugar de preguntar al abrir, sale un aviso arriba (al lado del visor) con lo que tiene un parche y si conviene ponerlo. «Ahora no» lo deja hasta que salga otro.

## 1.57.1 · 7 nov 2026

- **Instalaciones en segundo plano:** la ventana de una instalación o actualización tiene «Seguir en segundo plano» (también con Esc) y el programa se puede usar mientras tanto. Al lado del visor sale una flecha verde que late, con lo que hace («Actualizando…», «Instalando…») y el porcentaje; al pulsarla vuelve la ventana. Si acaba bien, avisa; si falla, la ventana vuelve sola. No se puede lanzar otra tarea hasta que acabe.
- **Apariencia, en Configuración:** los iconos del menú lateral en color o de un color, como el texto; Docker, Node y PHP con su logotipo y su tipografía; qué apartados salen en el menú (Proyectos y Configuración, siempre), y los botones del proyecto. Bases de datos, con su icono de discos apilados.

## 1.57.0 · 6 nov 2026

- **Proyectos de Node:** nueva pestaña Node para los proyectos de htdocs hechos con Astro, Next, Nuxt, SvelteKit o Vite. Cada uno se arranca en desarrollo o compilado, con la versión de Node que pide y sus dependencias, y el compilado se puede compartir con un túnel de Cloudflare. En la terminal: node-arrancar, node-parar y node-registro.

## 1.56.33 · 6 nov 2026

- **Correo de pruebas:** la bandeja de Mailpit se ve dentro de la ventana, debajo de sus tarjetas, y el botón Correo lleva a ella en lugar de abrir el navegador. Los enlaces de los correos sí se abren en el navegador al pulsarlos.

## 1.56.32 · 6 nov 2026

- **Instalaciones y actualizaciones:** encima de «Ver registro» sale la lista de lo que se está haciendo y cada paso se marca con un check al acabar. También al actualizar un proyecto o los componentes, al montar un proyecto nuevo, en Docker, Mailpit, cloudflared y phpMyAdmin.

## 1.56.31 · 6 nov 2026

- **Proyecto cargado:** los botones se llaman «Actualizar» e «Importar». Al pasar por encima dicen «Actualizar proyecto» e «Importar imágenes de producción».

## 1.56.30 · 5 nov 2026

- **Proyecto cargado y Docker:** botón «Importar imágenes» en WordPress y PrestaShop. Se muestra u oculta en Personalizar los botones.
- Iconos nuevos en «Actualizar proyecto» e «Importar imágenes».

## 1.56.29 · 5 nov 2026

- **Proyecto cargado:** el botón Log abre el error_log de Apache. El de web.local sigue en Herramientas, Registro de errores.

## 1.56.28 · 5 nov 2026

- **Actualizar proyecto:** se puede actualizar la BBDD, el código o los dos. Sin fichero de BBDD, dice que se sigue usando la misma y no la toca.
- **Actualizar proyecto:** al acabar se comprueba que `wp-config.php` o `parameters.php` han quedado con la BBDD y la dirección locales, sin desmontar ni volver a cargar a mano. Si no, lo dice.
- **Actualizar proyecto:** el recuadro azul sale solo con el fichero incorporado o al arrastrarlo encima, y el nombre de la BBDD se ve en azul, como texto.

## 1.56.27 · 5 nov 2026

- **Proyecto cargado:** botón «Actualizar proyecto». En su ventana se arrastra o se elige la BBDD descargada de producción y su código (un .zip, un .`tar.gz` o una carpeta), y se elige entre fusionar o sobrescribir la carpeta. Si es un repositorio, antes de copiar pregunta si hacer git pull y avisa de lo que no tiene commit o no se ha subido.
- Lo sustituido o quitado del proyecto queda en `~/lvm-copias`, su .git no se toca y, al acabar, el proyecto se vuelve a cargar para que su configuración apunte a la base y al dominio locales.
- **En la terminal:** lvm-instalador actualizar-proyecto.

## 1.56.26 · 5 nov 2026

- **Nuevo proyecto, buscador de repositorios:** los resultados salen en la propia ventana, debajo del buscador, en vez de en un desplegable que podía no verse. Se eligen con el ratón, con las flechas o con Intro.
- **Repositorios:** botón para copiar el repositorio. Al pegarlo en el buscador de Nuevo proyecto, queda elegido.

## 1.56.25 · 5 nov 2026

- **Nuevo proyecto, buscador de repositorios:** encuentra el repositorio al momento. La lista se carga en segundo plano al abrir el programa y se pone al día con GitHub. También salen los que no llevan uno de los prefijos de Configuración.
- **Repositorios:** la lista tardaba unos minutos y a veces no llegaba a cargar. Cada lectura del token de gh esperaba 15 segundos sin motivo.

## 1.56.24 · 5 nov 2026

- Los mensajes al dejar el ratón encima de botones, interruptores e indicadores son ahora cortos y dicen solo lo que hacen. Las explicaciones largas siguen en los símbolos ⓘ.
- **Proyecto cargado:** el interruptor del dominio lleva el título «Falsear Host» y, cuando está falseado, «Host falseado».
- **Botón Log:** icono nuevo, un folio verde con «LOG» escrito.

## 1.56.23 · 5 nov 2026

- **Proyecto cargado:** si su carpeta tiene un dominio en los vhosts, junto a sus botones sale ese dominio con un interruptor para falsearlo o dejar de falsearlo sin ir a Dominios y hosts.
- **Dominios y hosts:** «Host falseado» ocupa 1/3 de la pestaña y, a su lado, «Nuevo proyecto con dominio falseado» ocupa los otros 2/3.
- Dominios y hosts, botón «Ver fichero de hosts»: enseña `/etc/hosts`, solo para leerlo, con los dominios que se pueden falsear delante (los que tienen vhost, estén o no en el fichero).

## 1.56.22 · 3 nov 2026

- Dominios y hosts, «Crear y falsear»: el botón se veía azul aunque no se pudiera pulsar (le faltaba un dominio válido o la carpeta) y no hacía nada. Ahora se ve apagado y debajo dice lo que falta; con todo puesto, lo que va a crear (https://dominio → carpeta).
- El dominio se puede pegar como dirección (https://www.mitienda.com/): se queda solo con el nombre.

## 1.56.21 · 3 nov 2026

- **WordPress:** el `wp-config.php` lleva siempre WP_SITEURL y WP_HOME con la dirección local (https://web.local o su dominio propio). Si entraba en la base pero le faltaban, se daba por bueno y la web redirigía a producción: ahora, al cargar el proyecto (o en Nuevo proyecto), se le añaden sin tocar el resto del fichero.

## 1.56.20 · 3 nov 2026

- **Nuevo proyecto con un WordPress:** al acabar de importar su BBDD se prepara su `wp-config.php` para local (la base, root y localhost, y WP_HOME). Se hacía al cargarlo, antes de importarla, y como la base aún no existía se quedaba sin hacer (solo se repetía con PrestaShop). Si después pegas encima el código de producción, vuelve a cargar el proyecto: su `wp-config.php` vuelve a la base local.

## 1.56.19 · 3 nov 2026

- **Nuevo proyecto:** al escribir en el buscador de repositorios, la lista sale con sus nombres (salían las filas vacías: había que adivinar cuál era cada una).

## 1.56.18 · 3 nov 2026

- **Icono junto al reloj:** al cerrar la ventana, Nexum sigue en él. Su menú abre la ventana, arranca o para la versión activa (con su estado), abre web.local y sale. Se quita en Configuración → Programa («Dejar en la bandeja al cerrar»); sin él, cerrar la ventana cierra el programa como antes. Hace falta gir1.2-ayatanaappindicator3-0.1 (el paquete .deb lo instala).

## 1.56.17 · 3 nov 2026

- **Terminal:** copia y pega con Ctrl+Mayús+C y Ctrl+Mayús+V (también Ctrl+Insert y Mayús+Insert), como en la Terminal de GNOME, y con el botón derecho (Copiar, Pegar y Seleccionar todo).
- **Terminal:** «Proyecto cargado» ya lleva a su carpeta (se quedaba en la de los proyectos), y lo mismo al abrirla. Nuevo botón «Vaciar DNS»: escribe sudo resolvectl flush-caches (la contraseña, en la terminal).

## 1.56.16 · 30 oct 2026

- **Ventana:** al cerrarla, el programa se cierra del todo (si algo lo retuviera, a los 5 s se corta). Al abrirla se cierran las ventanas de versiones anteriores que se hubieran quedado en marcha sin ventana.
- **Ventana más ligera:** lo que pregunta cada 20 s va en una sola orden y gasta casi la mitad de CPU (la revisión de seguridad de las versiones solo se repite si cambian sus ficheros y las fechas de las BBDD de todas las versiones se leen de una vez); la pestaña Proyectos ya no se rehace si no ha cambiado nada.

## 1.56.15 · 30 oct 2026

- **Instalar una versión de PHP:** un repositorio roto de otro programa (un PPA sin versión para tu Ubuntu, una clave caducada como la de Warp) ya no impide instalarla. Solo se instalan las librerías que faltan (si están todas, ni se llama a apt); si apt-get update no puede leer algún repositorio, se dice cuál y se sigue con las listas que ya había. Solo se para si de verdad falta un paquete, y entonces dice qué repositorio arreglar.
- **Ventana:** al buscar los parches nuevos se quedaba dando vueltas a toda CPU (un núcleo entero) y, al cerrarla, su proceso seguía en marcha; con cada vez que se abría se sumaba otro. Ya no: al actualizar, cierra las que tengas abiertas y vuelve a abrirla.

## 1.56.14 · 30 oct 2026

- **Descargar una BBDD:** ya no falla («Unable to lock ibdata1») si la MariaDB de esa versión la tiene en marcha Docker (sin red). Se usa esa MariaDB en lugar de arrancar otra sobre los mismos datos, y al terminar sigue en marcha para Docker. Lo mismo al copiar una BBDD a otra versión.
- **Visor de arriba:** sin el botón Encendidos. Al pulsar Apache o MariaDB se abren sus servicios (lo que antes salía en la flecha), con «Parar y desactivar» o «Arrancar» la versión entera arriba.
- **Bases de datos:** «Subir o actualizar una BBDD» va antes de la tabla, más compacto (el fichero, la BBDD de destino, el proyecto y Cargar en columnas) y en un visor un poco hundido.
- **Configuración:** a la izquierda, una columna con sus apartados (Parches nuevos, Vhosts y hosts, Correo de pruebas, Docker, GitHub, Carpetas…); a la derecha, solo lo que se puede cambiar del elegido.

## 1.56.13 · 30 oct 2026

- **Nuevo proyecto:** en el paso 1, el repositorio se elige de los de GitHub (los de la pestaña Repositorios, escribiendo parte de su nombre): se rellenan solos su dirección SSH y su carpeta. Se puede seguir escribiendo la dirección de otro. Un paso 4 pregunta si falsear su dominio de producción (ya puesto si el repositorio tiene su web en GitHub): al terminar de montarlo, se falsea como en Dominios y hosts.
- **Terminal:** el mismo hueco arriba que abajo de su caja.

## 1.56.12 · 30 oct 2026

- **Terminal abajo de la ventana:** el botón Terminal de arriba (en lugar de Localhost) la enseña y la esconde. Con el aspecto del visor, un poco hundida; es la de la Terminal de GNOME (VTE), con tu shell, en la carpeta del proyecto cargado («Proyecto cargado» vuelve a ella; el borde se arrastra para cambiar su alto). Al esconderla sigue abierta. Si falta VTE, dice cómo ponerla: sudo apt install gir1.2-vte-2.91.

## 1.56.11 · 30 oct 2026

- **Pestaña Docker:** el puente hasta la BBDD de LAMPP en vivo sale con su nombre («Puente a la BBDD de lampp-8.4 (en vivo)»), dice qué proyectos lo usan y se puede parar o arrancar (antes salía como «(sin proyecto)» y sin botones). La MariaDB común de Docker ya no cuenta como usada por los proyectos que van en vivo con LAMPP.
- **Repositorios:** detrás de «Clonar» o «Traer cambios», el logotipo de GitHub abre el repositorio en GitHub (sus cambios, ramas y pull requests). La carpeta de los ya clonados va debajo del nombre, y así todos los botones quedan a la misma altura.

## 1.56.10 · 30 oct 2026

- Docker con la BBDD de LAMPP en vivo (WordPress): un proyecto de Docker puede usar la BBDD de cualquier versión de PHP de LAMPP, la misma que web.local, sin copias: lo que cambias en un lado se ve en el otro. Si la MariaDB de esa versión no está en marcha, se arranca solo ella, sin red (no choca con la de la versión activa); se para sola cuando ningún proyecto de Docker la usa, y al activar esa versión en LAMPP pasa a la de siempre. Se elige al montar el proyecto en Docker («Cómo: en vivo») o después, en su fila de la pestaña Docker. Las tiendas PrestaShop siguen con su copia: guardan su dominio en la BBDD y una misma BBDD no puede servir a web.local y a Docker a la vez. En la terminal: docker-bd <proyecto> lampp <versión> | docker.

## 1.56.9 · 30 oct 2026

- **Docker:** las imágenes y enlaces que un WordPress guardó trabajando con LAMPP (https://web.local/wp-content/…, o su dominio propio) salen del contenedor: antes se pedían a LAMPP y, sin él en marcha o con otro proyecto en web.local, no se veían. La BBDD no se toca: se cambian en lo que devuelve la web (también escapadas, como las de Elementor). Los proyectos de antes se arreglan al arrancarlos.
- **Configuración, GitHub:** la organización o cuenta se puede escribir también como su dirección (https://github.com/mi-empresa) o con @, se comprueba que existe, y si no vale se dice en una ventana y lo escrito se queda (antes volvía la de antes sin decir nada).

## 1.56.8 · 29 oct 2026

- Los proyectos de Docker sin visitas se paran solos (Configuración, Docker): uno que lleva las horas elegidas (3 de partida; de 1 a 24, o nunca) sin ninguna visita, tampoco por el túnel, se para, y con él lo común que ya no use nadie (su MariaDB, el Apache de Docker). Se mira cada 15 minutos, también con la ventana cerrada (un temporizador de systemctl --user). Al entrar en un proyecto parado, su web lo dice en vez de dar un error. En la terminal: docker-reposo.
- **Pestaña Repositorios (como DevHub):** los repositorios de la organización o cuenta de GitHub que se elija en Configuración, solo los de sus prefijos (de partida dob-wordpress- y dob-prestashop-; se pueden añadir otros, como los de Shopify) o todos, con un buscador. «Clonar» lo clona por SSH, con tu clave, en la carpeta de proyectos. Si ya está clonado en un proyecto, se pregunta si aplastarlo: se traen sus cambios con git pull y, si chocan con los tuyos, no se toca nada y se dice. La lista se lee con un token de GitHub (se guarda en el llavero de la sesión, no en un fichero) o con la sesión de gh, y la de la última vez sale al momento. En la terminal: github, github-conectar, repos y repo-traer.
- **Parches nuevos (Configuración):** lo que tiene un parche publicado en cada versión de PHP (PHP, Apache, MariaDB, ProFTPD, Perl y phpMyAdmin), en las imágenes de Docker (las MariaDB comunes, phpMyAdmin y PHP, frente a Docker Hub, sin descargar nada), Mailpit y cloudflared, con «Actualizar todo». Se busca al abrir la ventana cuando toca buscar una versión nueva del programa y, si hay algo, se ofrece actualizarlo. Las MariaDB comunes de Docker se ponen al día solas al cambiar de parche. En la terminal: componentes y componentes-actualizar.
- **Correo de pruebas (Configuración):** sus tres tarjetas en una fila.
- **Configuración, Túnel de Cloudflare:** cloudflared y el registro, juntos en una fila, y el túnel abierto debajo, a lo ancho (antes cada uno quedaba suelto).

## 1.56.7 · 29 oct 2026

- **Túnel de Cloudflare:** cuánto dura y si se bloquea el admin se eligen al pulsar «Compartir», para ese proyecto y ese túnel. Cada túnel lleva una contraseña nueva al azar (se ve al abrirlo, para copiarla); la de un túnel no vale para el siguiente. Configuración, Túnel de Cloudflare deja solo cloudflared, el túnel abierto y su registro. En la terminal: tunel-abrir <dirección> [carpeta] [--horas 1-12] [--admin bloquear|permitir]; ya no hay tunel-config.
- Menos memoria con varios proyectos de Docker a la vez: el PHP de cada contenedor abre sus procesos al llegar peticiones y los cierra a los 20 s sin trabajo (un proyecto en marcha sin usar pasa de unos 190 MB a unos 11 MB). Los de antes se ponen al día solos al arrancarlos. El Apache de Docker espera con un proceso, no con tres.
- El consumo de arriba no lee nada con la ventana minimizada, y lee menos cada vez (lo que no cambia de cada proceso, una sola vez).

## 1.56.6 · 28 oct 2026

- **Imágenes de producción:** «Guardar» funciona también con el dominio que ya estaba guardado (antes solo se podía quitar o cancelar). Así se vuelve a aplicar, también en el Apache de Docker.

## 1.56.5 · 28 oct 2026

- **Imágenes de producción también en Docker:** en un WordPress del Apache de Docker, lo que falte de wp-content/uploads se pide a su web real (con el mismo dominio que con LAMPP: «Imágenes de producción…» vale para los dos). En una tienda, «Descargar las imágenes que faltan» usa la BBDD de Docker si no está en la versión activa (su dominio de producción se guarda al pasarla a Docker; si no se sabe, se pide). Botón «Imágenes de producción…» en el visor de Docker.

## 1.56.4 · 28 oct 2026

- **Configuración más clara:** cada ajuste en su tarjeta, de dos en dos (como los visores de las otras pestañas), con su explicación entera y sus botones en la tarjeta. Docker junta la dirección y los dos puertos en una sola; lo que va solo (la barrera entre webs, los botones del visor, el túnel abierto) va a lo ancho.
- **Botones del proyecto:** el configurador va en horizontal (la lista a la izquierda; el estilo, el tamaño y la vista previa a la derecha), y cabe en la pantalla de un portátil: el botón Guardar ya no se queda fuera.

## 1.56.3 · 28 oct 2026

- **Proyecto nuevo desde un repositorio privado:** si su dirección https de GitHub, GitLab o Bitbucket no se puede clonar (pide usuario y contraseña), se prueba sola la misma por SSH (git@github.com:usuario/repositorio.git), con tu clave. Con otros servidores, como siempre: su dirección SSH a mano.
- DNS de *.docker.test (Configuración, Docker, «Activar»): un DNS mínimo, solo en este equipo, que contesta a cualquier <algo>.docker.test. Los proyectos del Apache de Docker pasan a .docker.test (su configuración, el dominio de las tiendas en su BBDD y el certificado) y dejan de ir en `/etc/hosts`: añadir proyectos o versiones de Docker ya no pide la contraseña por los dominios. web.local, los proyectos de siempre y los dominios falseados de las tiendas no cambian (siguen en `/etc/hosts`, que se mira antes). Si el DNS no contesta al activarlo, se quita y todo sigue como estaba. .local es de mDNS (Bonjour, Avahi): un DNS para *.docker.local no se consultaría nunca. En la terminal: docker-web dns activar|quitar.
- El certificado del Apache de Docker vale para *.docker.local y *.docker.test.

## 1.56.2 · 27 oct 2026

- **Botones del proyecto:** «Solo el icono» y «Icono y nombre» son cuadrados, del tamaño que elijas con un deslizador (sin nombre, igual de alto que de ancho: desde pequeños hasta grandes), con una vista previa en el diálogo. Desmontar, ⋮, «Versiones de PHP…» y Arrancar o Parar van con el mismo estilo y el mismo tamaño que los demás.
- Al cargar un proyecto, la página sube sola hasta su visor.
- **Arriba, en el recuadro de la versión:** lo que gastan Nexum y sus servicios juntos (la ventana, LAMPP, Docker sin root con sus contenedores, Mailpit y el túnel), en % de la CPU de todo el equipo y de su RAM. Al pasar el ratón, cada parte con sus MB.
- **Docker:** se pueden parar todos los contenedores de Nexum a mano, también la MariaDB común, el Apache de Docker, su phpMyAdmin y los PHP de cada versión (antes sus botones no se podían pulsar). La fila de una MariaDB común y la del Apache de Docker tienen su Parar o Arrancar, y arriba hay un «Parar todos» (los de otros programas no se tocan). Si lo que paras es común y lo usa un proyecto en marcha, avisa de cuáles se quedan sin él antes de pararlo.
- **Docker:** al parar un proyecto del Apache de Docker, lo común que ya no usa nadie se para también (su MariaDB y, si no queda ninguno en marcha, el Apache de Docker). En la terminal: docker-parar-todo.

## 1.56.1 · 27 oct 2026

- **Botones del proyecto a tu gusto:** cuáles se ven, en qué orden y cómo (con su nombre, solo el icono o grandes, cuadrados con el icono y el nombre). En el menú ⋮ del proyecto, «Personalizar los botones…», y en Configuración, Visor de los proyectos. Vale para el visor del proyecto cargado y para el de Docker. Por defecto, «Compartir» va detrás de «Docker» y antes de «Log».
- **Actualizaciones:** se buscan al abrir la ventana la primera vez de cada día y, después, cada 4 veces que la abres. Si dices que no a una versión, se vuelve a ofrecer la próxima vez que toque buscar.
- **Novedades:** las direcciones como https://pma.docker.local ya no salen partidas.

## 1.56.0 · 27 oct 2026

- **Docker con su propio Apache:** los proyectos de Docker ya no necesitan LAMPP (funcionan con LAMPP parado o con cualquier versión activa). Un Apache en un contenedor, en otra dirección de este equipo (127.0.0.2, nunca abierta a la red), con las mismas reglas de seguridad que LAMPP (los ficheros que no se sirven y la barrera entre webs) y los .htaccess de cada proyecto. Las imágenes de PHP son las de siempre: ninguna más.
- **Docker, varias versiones de PHP a la vez:** con la misma BBDD. En un WordPress, cada una con su dominio (proyecto-php83.docker.local); una tienda PrestaShop guarda su dominio en la BBDD, así que va con uno (proyecto.docker.local) y la versión que elijas, con un clic. Botón «Versiones de PHP…» del proyecto: añadir, quitar y elegir.
- **Docker, BBDD:** una MariaDB común por versión de MariaDB, cada proyecto con su BBDD y su usuario, y un solo phpMyAdmin en https://pma.docker.local (con su pantalla de acceso). Un certificado propio para *.docker.local (solo vale para esos dominios) que Chrome y Firefox aceptan sin aviso.
- **Configuración, Docker:** la dirección y los puertos del Apache de Docker (80 y 443; con otros, las direcciones llevan el puerto), «Permitir» para que Docker sin root use los de menos de 1024 (pide la contraseña una vez) y «Confiar» en el certificado.
- Los proyectos que ya estaban en Docker siguen igual (con LAMPP delante) hasta que pulses «Pasar al Apache de Docker»: se guarda antes una copia de su BBDD en `~/lvm-copias` y se carga en la MariaDB común.
- **En la terminal:** docker-nuevo, docker-php-añadir, docker-php-quitar, docker-php-elegir, docker-pasar y docker-web.
- **Túnel de Cloudflare:** «Compartir» en el visor del proyecto (y en el de Docker) enseña la web a un cliente o a un compañero con una dirección https://….trycloudflare.com, sin cuenta de Cloudflare y sin abrir puertos. Con contraseña (al azar, para copiar y mandar), el panel de administración bloqueado (tus BBDD llevan el administrador de pruebas) y phpMyAdmin y lo de LAMPP siempre bloqueados, y se cierra solo (2 h; de 1 a 12 en Configuración). La web no se toca: su dominio local se cambia por el del túnel al pasar. cloudflared se descarga de GitHub la primera vez (comprobado con su sha256). En la terminal: tunel-abrir, tunel-cerrar y tunel-config.
- **web.local sin proyecto cargado:** la página lleva el logotipo y el nombre de Nexum Dev Stack, y dice dónde cargar uno (Proyectos, Cargar). Todo va dentro de la página, sin pedir nada a otra web.

## 1.55.14 · 27 oct 2026

- **Proyectos, menú ⋮:** «Borrar el proyecto…» borra el proyecto entero: su carpeta, sus vhosts, las líneas de sus dominios en `/etc/hosts` (un dominio real no se queda falseado) y lo que tenga en Docker. Pregunta si se borra también su BBDD de la versión activa (la de phpMyAdmin), con copia antes por defecto. Hay que escribir el nombre de la carpeta para confirmar. Si un paso falla no sigue: la carpeta, lo último. En la terminal: borrar-proyecto <carpeta> [--bd <base> --copia].
- **Imágenes de producción:** uploads e img no van en git, así que lo que falte en local se trae de la web real. En WordPress, menú ⋮ «Imágenes de producción…» (propone el dominio de su BBDD): mientras esté cargado, lo que falte de wp-content/uploads se pide a la web real, sin descargar nada. En PrestaShop, que se ve con su dominio real falseado, «Descargar de producción las imágenes que faltan…»: las de productos, categorías y marcas que dice su BBDD, por https con DNS cifrado y comprobando el certificado real. Solo imágenes, vídeos y PDF; nunca un .php ni fuera de img. En Dominios y hosts, cada .local tiene también su botón de imagen. En la terminal: media-produccion, media-proyecto y ps-imagenes.
- **Docker:** al crear un proyecto o montarlo desde Proyectos, los desplegables y el dominio enseñan el nombre entero.

## 1.55.13 · 27 oct 2026

- **Cancelar ya no deja nada a medias:** desde la ventana, lo que cambia algo pide la contraseña de administrador al empezar, no a mitad. Si se cancela, no se ha hecho nada. Antes, al desmontar el proyecto y cancelar la contraseña, se desmontaba igual. Desmontar es ahora todo o nada, como cargar: si un paso falla, el proyecto sigue cargado.
- **Cabecera:** «Dev Stack» vuelve a la letra de antes.
- **Acerca de:** más corto («Herramientas de desarrollo web en local») y una firma más corta.

## 1.55.12 · 27 oct 2026

- **Proyectos:** columna «Tamaño», con lo que ocupa cada proyecto en el disco (se mide en segundo plano, de 10 en 10, y cada uno se vuelve a medir cada 6 horas). La columna Proyecto, con el nombre entero de la carpeta. La etiqueta de Docker de Versiones, con su logotipo.
- **Cabecera:** «NEXUM» en mayúsculas y en Goldman (Google Fonts, licencia SIL Open Font License; va dentro del programa).

## 1.55.11 · 26 oct 2026

- **Bases de datos:** tarjeta nueva «Ocupan las BBDD», con lo que ocupan las de todas las versiones y una barra del disco con lo que queda libre.
- **Proyecto cargado:** «Añadir entorno» pasa a un botón + a la izquierda del entorno, en su misma fila. Sin el botón «Importar SQL»: para importar, la pestaña Bases de datos (o el menú ⋮ de la fila del proyecto).

## 1.55.10 · 26 oct 2026

- **PrestaShop 1.7+ en Docker y en LAMPP a la vez:** la tienda ya no deja de funcionar en LAMPP (error 500, «Link to database cannot be established») después de abrirla en Docker. Su caché (var/cache), que guarda la BBDD, va en Docker en un volumen del contenedor; y al cargarla, una caché con otra BBDD (la de Docker o la de producción) se aparta a `~/lvm-copias` y se rehace sola.

## 1.55.9 · 26 oct 2026

- **Docker:** cada proyecto, al desplegar su fila, tiene su visor, como el del proyecto cargado: su nombre, versiones, dominio y si está en marcha, con «Abrir web», «Panel», «phpMyAdmin», «VS Code», «Log» (los errores de su PHP) y Arrancar o Parar. Parado, la web, el panel y phpMyAdmin se apagan.
- **Docker, Panel:** entra en el WordPress o la tienda PrestaShop del contenedor con el administrador de pruebas ya escrito (local@local.test, contraseña local). Se pone en su BBDD al crearlo con una copia y, si falta, al pulsar Panel (lvm-instalador docker-usuario-pruebas <nombre>). Las copias que salen de LAMPP siguen sin él.
- **Docker, phpMyAdmin:** al pulsarlo se copia la contraseña de root.
- En la lista de proyectos, «Montar en Docker» en la fila de los que tienen contenedores.
- **Tema claro:** texto blanco sobre el azul al pasar el ratón.

## 1.55.8 · 26 oct 2026

- **Proyecto cargado:** «Añadir entorno…» e «Importar SQL» pasan al recuadro del entorno y la BBDD; la fila de abajo queda para los accesos directos del proyecto, con ⋮ a la derecha. El logotipo de WordPress o PrestaShop, sin recuadro. Sin la explicación debajo de «Proyectos».

## 1.55.7 · 26 oct 2026

- **Proyecto cargado:** botón «Log» junto a sus botones, con el final del registro de errores de su web (el de su vhost), para ver al momento por qué da un error 500.

## 1.55.6 · 26 oct 2026

- Al abrir el programa busca solo si hay una versión nueva y la ofrece. Si se dice que no, no vuelve a preguntar por esa versión al abrirlo (solo avisa); sigue en el menú, Buscar actualizaciones.
- **Proyectos:** arriba se queda siempre el proyecto cargado, con sus botones; pulsar otro en la lista solo lo marca. Cada fila, al pasar el ratón, tiene «Cargar» y un menú ⋮ (añadir entorno en otra versión o en Docker, importar SQL, vincular sus BBDD, abrir la carpeta…).
- **Tema claro:** «Encendidos» en azul (el verde no se veía sobre el gris).
- **Docker:** el aviso del Docker de Ubuntu (el que va como administrador) explica qué es y por qué conviene apagarlo.

## 1.55.5 · 26 oct 2026

- Copiar una BBDD a una versión con un MariaDB antiguo (como de la 8.2 a la 7.4) ya no falla con «Unknown command '\-'»: la descarga lleva una sola línea del modo sandbox y la carga las quita todas.

## 1.55.4 · 26 oct 2026

- Interruptores que piden la contraseña de administrador (barrera entre webs, correo de pruebas y su modo de WordPress, los .local de Dominios y hosts): si se cancela, no cambia nada y el interruptor vuelve a su sitio. Si no se puede aplicar, se deja como estaba.
- **Proyectos:** el asistente de proyecto nuevo (clonar de git, con su versión y su BBDD) se abre con el botón azul «Nuevo proyecto…» de la lista.

## 1.55.3 · 25 oct 2026

- **Cargar un proyecto es todo o nada:** la contraseña se pide antes de cambiar nada y, si se cancela o falla un paso, se queda el proyecto que había (el enlace del vhost, la versión activa y Apache, como estaban). Antes podía quedar a medias: cargado en la ventana y la web sin estilos.

## 1.55.2 · 25 oct 2026

- Al cargar un proyecto, el visor pasa a él en cuanto termina la carga, con sus botones, sin esperar a volver a leer todo. Elegir un proyecto de la lista es instantáneo (antes se rehacía la lista entera).

## 1.55.1 · 25 oct 2026

- **Mailpit:** se instala aunque el paquete cambie de forma; si no se puede, dice por qué y desde dónde descargarlo a mano.

## 1.55.0 · 25 oct 2026

- **Correo de pruebas con Mailpit:** lo que mandan las webs de este equipo (formularios, pedidos, contraseñas) no llega a nadie, se ve en su bandeja (botón Correo, arriba, con los correos sin leer). Encendido por defecto; se apaga en Configuración. Mailpit arranca y para con la versión activa, con tu usuario y solo en 127.0.0.1.
- **Mailpit se instala desde Configuración:** la versión oficial de GitHub, comprobada con su sha256 y de root en `/opt/config/mailpit`.
- **PHP de todas las versiones:** mail() va a Mailpit. PrestaShop: al cargar la tienda, su correo va por SMTP a Mailpit (en todas sus tiendas).
- WordPress con plugins de SMTP o Brevo, en Configuración: llevarlos a Mailpit (por defecto: WP Mail SMTP, Easy WP SMTP y los de SMTP siguen, con su correo a Mailpit; Brevo, FluentSMTP, Post SMTP y los que mandan por una API se desactivan en la copia local), desactivarlos todos o no tocarlos (avisa: su correo puede llegar de verdad).
- Lo que se cambia en las BBDD para el correo no va en las copias (exportar-bd, copiar-bd, Docker): llevan el correo de producción. Al apagarlo o elegir «No tocarlos», se deshace al cargar el proyecto.
- **En la terminal:** lvm-instalador correo (estado, si, no, wordpress mailpit|desactivar|nada, instalar, vaciar y bd <base>).
- **Docker:** sus proyectos aún no mandan a Mailpit.
- La versión del programa va arriba, detrás de «Entornos LAMPP y Docker» (abajo de la barra lateral ya no va la firma: está en Acerca de).
- **Versiones de PHP:** una versión vulnerable ya no sale también como «Actualizada», y los tres puntos ya no enseñan «Más» al pasar el ratón.

## 1.54.3 · 25 oct 2026

- Al instalar o actualizar vuelve a salir la lista de pasos (se quedaba vacía), cada uno con su logotipo: Apache, PHP, Perl, ProFTPD, MariaDB y phpMyAdmin.
- **Arriba ya no está el botón de phpMyAdmin:** sigue en la pestaña Bases de datos.
- En el título, «Dev Stack» va sin negrita y en azul.
- **Bases de datos y Docker:** al entrar en la pestaña, todas las versiones y los proyectos aparecen plegados; se despliega uno a la vez.

## 1.54.2 · 24 oct 2026

- **Proyecto cargado:** botón Docker, junto a Panel. Si no hay Docker, ofrece instalarlo; si el proyecto no está en Docker, lo monta con la versión de PHP que elijas (descarga las imágenes que falten); si ya lo está, lo arranca y, con varias versiones, pregunta cuál. Un proyecto puede estar en Docker con varias versiones de PHP (docker-crear … --nombre).
- Diálogos con el texto centrado y más corto, y el botón principal dice lo que hace («Borrar la BBDD», «Actualizar a PHP 8.4.27»…).
- Arriba, los avisos a la izquierda del visor y el menú a su derecha.
- **Versiones de PHP:** «Actualizado» en verde. Bases de datos: una sola versión desplegada a la vez y botones de acciones con separación.
- **Docker:** columna ID de cada contenedor (en lugar de Estado) y, primero en la fila del proyecto, arrancar o parar todos sus servicios a la vez.
- **Docker, Imágenes:** imagen, etiqueta e ID por separado, y botones para volver a descargarla de Docker Hub o borrarla (si no la usa ningún contenedor). Volúmenes: botón para borrar los que no use ninguno. En la terminal: docker-imagenes borrar|descargar <imagen> y docker-volumen-borrar <volumen>.

## 1.54.1 · 24 oct 2026

- **PHP2Shell (CVE-2026-109618 y CVE-2026-109619):** en Versiones de PHP, las que no tienen el arreglo salen en rojo («Vulnerable (PHP2Shell)») y activarlas lo pregunta. Lo tienen 8.2.35, 8.3.36, 8.4.27 y 8.5.12 o posteriores; los XAMPP no se pueden arreglar.
- PHP 7.4.33, 8.0.30 y 8.1.34 se compilan con el parche de seguridad que publicó el equipo de PHP (no es una versión nueva: se ven como «7.4.33 + parche de seguridad»).
- «Actualizar a PHP X.Y.Z» en el menú ⋮ de las versiones con un parche concreto (lampp-8.3.10) y de los XAMPP: instala la nueva al lado, le copia las BBDD con sus vínculos y, si era la activa, la activa. La de antes se queda hasta que la desinstales. En la terminal: lvm-instalador actualizar-a <versión> <php>.
- Ya no se ofrece el XAMPP 8.2.4.
- En todas las versiones y en Docker, el php.ini con las mitigaciones de PHP2Shell: sin el progreso de las subidas en la sesión, poco anidamiento en los formularios y 64 MB como mucho por petición. PHP-FPM renueva sus procesos cada 50 peticiones.
- **Barrera entre webs para todos los proyectos:** otra web abierta en el navegador no puede mandarles formularios ni peticiones. Se apaga en Configuración (o lvm-instalador barrera-web no) para probar una pasarela de pago que vuelve con un POST.
- Sin CGI ni SSI en las carpetas de los proyectos.
- Las descargas de PHP, Apache, APR, MariaDB y phpMyAdmin se comprueban también con la firma de quien las publica.
- Las pilas propias se compilan con un usuario del sistema (nexum-build): nada de tu usuario puede cambiar lo que root copia.
- La BBDD descargada ya no lleva el administrador de pruebas (local@local.test); la de trabajo no cambia.
- **Docker:** el phpMyAdmin de cada proyecto pide usuario y contraseña (la copia el botón de la llave); «Actualizar imagen» rehace su PHP con lo último de Docker Hub. Docker va sin la terminal y con su propia configuración, y la contraseña de la BBDD no sale en las órdenes.

## 1.54.0 · 24 oct 2026

- **Nuevo nombre:** Nexum Dev Stack, con logotipo nuevo (en el menú de aplicaciones, en la ventana y en el paquete). Los comandos (lvm-instalador, lvm) y las carpetas no cambian.
- **Ventana nueva:** cambian la organización y el aspecto, con las mismas órdenes de siempre. Arriba, siempre a la vista, el visor de la versión montada (PHP, Apache y MariaDB con su punto, encender o apagar y sus servicios), el menú, Localhost, phpMyAdmin y los avisos en un solo botón. En Proyectos, el cargado en grande con su entorno (versión de PHP), su BBDD y sus botones, y la lista de todos, que busca por el nombre de la carpeta o de su BBDD. Versiones de PHP con su soporte y su último parche (los componentes, en un diálogo), Bases de datos y Docker en tablas por versión y por proyecto, con sus tarjetas arriba, y tema claro u oscuro en el menú. Los diálogos, con el mismo aspecto y en azul.
- **Bases de datos:** el tamaño de cada BBDD (datos e índices) y el total de cada versión. Se mide con su versión activa y en marcha, y se recuerda.
- **Tareas:** barra más gruesa con el porcentaje y lo que queda siempre a la vista, y el registro como una terminal: una descarga es una línea con su porcentaje que avanza, no una línea por cada paso.
- **Versiones de PHP:** Actualizar solo sale cuando hay un parche más nuevo, y si ya está al día lo dice.
- **Docker:** los contenedores ya no arrancan solos al encender el equipo (se arrancan desde la pestaña Docker); los que ya había se cambian solos. CPU y memoria de los contenedores, sus imágenes y volúmenes, y acciones para cada contenedor, también borrarlo. En la terminal: lvm-instalador docker-contenedor arrancar|parar|reiniciar|registros| borrar <contenedor>.

## 1.53.0 · 23 oct 2026

- **Nueva pestaña Docker:** proyectos con cualquier versión de PHP (de la 5.6 a la 8.5, también 7.1 o 7.4) en contenedores, a la vez que LAMPP. Cada uno lleva su PHP, su MariaDB con una copia de su BBDD de LAMPP y su phpMyAdmin, y se abre por su dominio (carpeta.docker.local, con https) desde el Apache de la versión activa, con sus .htaccess de siempre. Su `wp-config.php` (o la configuración de PrestaShop) se sustituye solo dentro del contenedor, así que la carpeta se puede seguir usando con LAMPP. Arrancar, parar, ver registros y borrar desde la pestaña.
- **Docker, cambiar de PHP:** el botón con la versión de cada proyecto la cambia sin borrarlo (solo cambia su contenedor de PHP; su BBDD y su configuración se quedan). Si con la nueva no arranca, vuelve a la de antes. Así se prueba un proyecto con 7.4, 8.1, 8.2... uno tras otro. En la terminal: lvm-instalador docker-php <nombre> <versión>.
- **Docker, consola:** arriba de la pestaña, como en Docker Desktop, todos los contenedores con su imagen, si están en marcha (y desde cuándo) y sus puertos.
- Docker se instala desde la pestaña en modo sin root: los contenedores corren con tu usuario y el Docker del sistema (con root) se deja apagado, así que ni un proyecto ni Docker pueden hacerse administradores del equipo. En la terminal: lvm-instalador docker-instalar, docker-crear <carpeta> <php> <mariadb> [--bd <base> --desde <versión>], docker-arrancar|docker-parar|docker-registros| docker-borrar <nombre>.

## 1.52.0 · 23 oct 2026

- **Cargar proyecto:** botón Replicar, junto a «Montar nuevo proyecto», para llevar un proyecto a otra versión de PHP. Se elige el proyecto, de qué versión se copia su BBDD, a cuál, el nombre que tendrá allí (se propone el de esa versión: wp_tienda_8_4 → wp_tienda_8_5; si ya hay una con ese nombre, se avisa de que se sustituye) y la carpeta con la que se cargará en ella. En la terminal: copiar-bd <base> <origen> <destino> --como <nombre> --carpeta <carpeta|->.
- **Cargar proyecto:** cada versión de PHP puede ir con su propia carpeta. Las BBDD quedan vinculadas a la carpeta del proyecto en cada versión, no en todas a la vez, así que la copia de una BBDD en la 8.5 puede ir con una carpeta distinta de la de la 8.4. Con el botón de vincular de cada proyecto se elige su BBDD en cada versión, o «Ninguna» para desvincularla; los botones del proyecto cargado (phpMyAdmin, panel) usan la de la versión activa. En la terminal: lvm-instalador vincular-bd <base> <versión> <carpeta|->.
- **BBDD, copiar:** el botón de cada BBDD la copia, con el mismo nombre, de esa versión a la que elijas, y siempre avisa antes de hacerlo (y de si la sustituye). Para copiarla con otro nombre o con otra carpeta está Replicar.
- **BBDD por versión:** en la versión activa, la BBDD que usa el proyecto cargado lleva un punto verde.
- **Versiones:** junto a cada versión de PHP instalada sale la fecha en que se publicó.
- **Versiones:** «Instaladas» e «Instalar nuevas versiones de PHP» se pliegan y se despliegan al pulsar su título (plegadas, dicen cuántas hay), y siguen así al volver a abrir la ventana.
- **Versión activa:** los botones de arrancar, reiniciar y parar son más grandes.
- **Instalar:** cada versión nueva de PHP va en una carpeta con su versión completa (`/opt/lampp-8.4.27`), también la última de cada rama, que antes iba en `/opt/lampp-8.4`. Las que ya estaban no cambian de nombre.

## 1.50.1 · 22 oct 2026

- **Pestaña Hosts:** los dominios .local de los vhosts se pueden apagar. Su interruptor estaba bloqueado: el gestor los mantiene siempre en `/etc/hosts` (sin su línea, el equipo los pregunta a la red y cualquiera de la misma wifi podría contestar) y volvía a añadirlos aunque se quitaran a mano. Ahora, al apagar uno (se avisa antes), su línea queda comentada y se recuerda que está apagado, así que no se vuelve a añadir; al encenderlo, vuelve a mantenerse. En la terminal: lvm-instalador hosts-falsear <dominio>.local si|no.
- **Pestaña Hosts:** los .local ya no salen como «Host falseado» (no hay ninguna web real a la que lleven): van en «Dominios de los vhosts».

## 1.50.0 · 22 oct 2026

- **Buscar actualizaciones:** busca la versión nueva en GitHub, en las publicaciones del repositorio de Nexum Stack, y ya no hace falta dejar el .deb en Descargas. Si hay una más nueva, la descarga a `~/.lvm-instalador/actualizaciones`, enseña su fecha y su huella y la instala al poner la contraseña. Sin conexión se sigue buscando en Descargas.
- **Seguridad:** cada versión va firmada por quien publica el programa. Se comprueba la firma antes de ofrecerla y otra vez como administrador antes de instalarla, con la clave que trae el paquete (`/opt/lvm-instalador/nexum-stack-firma.gpg`); sin firma válida no se instala nada desde la ventana. Tampoco se instala una versión más vieja que la que tienes, aunque esté firmada.
  - Esta versión se instala una vez en la terminal (sudo apt install): cambian su ayudante y sus dependencias (gpgv).
- **Herramientas:** «Icono en el menú de aplicaciones» decía todavía «LAMPP Version Manager».

## 1.49.0 · 22 oct 2026

- **Nuevo nombre:** Nexum Stack (antes LAMPP Version Manager). Cambian el título de la ventana, el nombre del icono del menú y los textos; los comandos (lvm-instalador, lvm), las carpetas y el funcionamiento siguen igual.
  - Esta versión se instala una vez en la terminal (sudo apt install): cambian los textos de su ayudante y de la ventana de la contraseña.

## 1.48.0 · 22 oct 2026

- **Subir o actualizar una BBDD:** si la base ya existe, ahora siempre se borran todas sus tablas antes de cargar la copia (antes era una opción, «Vaciar la BBDD antes de cargar», que venía apagada). Sin vaciarla, las tablas que la copia ya no trae se quedaban, y una copia de phpMyAdmin (no lleva DROP TABLE) cargada otra vez tras un error sumaba sus filas a las de antes: así se repitieron filas y faltaron claves primarias en una base de WordPress. Si la base tiene tablas, antes se guarda una copia suya en `~/lvm-copias` (…`-antes-de-cargar-fecha.sql.gz`); si no se puede guardar, no se toca nada, y si la carga falla, se dice dónde está. Copiar una BBDD a otra versión que ya la tiene sigue igual (ya guardaba su copia). En la terminal: importar-bd <fichero> <base> [--crear] [--sin-copia]; --vaciar se sigue admitiendo, pero ya no hace falta.

## 1.47.0 · 22 oct 2026

- Tiendas con dominio real (las falseadas en `/etc/hosts`): el navegador ya no avisa con «La conexión no es privada» mientras están falseadas, así que Claude in Chrome también puede abrirlas. Al falsear una, Chrome, Chromium y Firefox aceptan su certificado propio; al dejar de falsearla (o al cargar otro proyecto), dejan de aceptarlo. Así, con su clave (Apache la tiene en memoria) no se puede suplantar la web de verdad: mientras está falseada, el navegador no va a ella. Si cambias `/etc/hosts` a mano, sale el aviso «El navegador acepta webs reales que ya no están falseadas» con el botón Quitar. En la terminal: lvm-instalador confiar-certificados --quitar.
- Prefijo de las tablas al rehacer `wp-config.php`: siempre uno que traen las tablas de la base (las tablas nunca se cambian ni se renombran). Si la base tiene tablas de varios WordPress, se usa el del `wp-config.php` del proyecto (antes ganaba el de la copia de este equipo) y, si ninguno está en la base, ya no se escribe un prefijo sin tablas: no se toca y se avisa. En las tiendas con varios prefijos, el que ya usaba su configuración si la base lo tiene.

## 1.46.0 · 22 oct 2026

- **Certificados de los proyectos:** el navegador ya no avisa con «La conexión no es privada». Desde que Arreglarlos quitó la CA común, cada proyecto https lleva su propio certificado y Chrome avisaba en todos; con el aviso, las herramientas que manejan el navegador (como Claude in Chrome) no podían abrirlos. Ahora Chrome, Chromium y Firefox aceptan el certificado de cada proyecto con un dominio de pruebas (web.local, .local, .test), solo ese y solo para su dominio (no una CA: no vale para ninguna otra web). Los de un dominio real (las tiendas falseadas en `/etc/hosts`) siguen avisando: Apache tiene su clave en memoria, donde la puede leer el PHP de cualquier web, y con ella se podría suplantar la web de verdad. Se hace solo al arreglar los certificados y al crear el vhost de un proyecto o una tienda; para los que ya estaban, sale el aviso «El navegador avisa al abrir estos proyectos» con el botón Confiar. Después cierra el navegador y vuelve a abrirlo. En la terminal: lvm-instalador confiar-certificados [dominio].

## 1.45.1 · 22 oct 2026

- **BBDD, copiar a otra versión:** ahora salen también las versiones que ya tienen esa BBDD, marcadas «ya la tiene: se sustituye». Al elegir una, se pide confirmación, se guarda antes una copia de la suya en `~/lvm-copias` y se pone en su lugar la de origen (por ejemplo, para volver a copiar a la 8.4 una BBDD que ya se había copiado antes desde la 8.2.4). En la terminal: copiar-bd <base> <origen> <destino> --sustituir.

## 1.45.0 · 22 oct 2026

- **Administrador de pruebas en los paneles:** al cargar una BBDD de WordPress o PrestaShop se le añade un administrador local@local.test con contraseña local (el mismo en todos los equipos; las BBDD de este equipo nunca van a producción). En Cargar proyecto, el botón del panel abre una página con los dos ya escritos: solo hay que pulsar Entrar. Con las BBDD que ya estaban cargadas, se crea al pulsar el botón. En la terminal: lvm-instalador usuario-pruebas <base> [carpeta].
- **Seguridad (noveno repaso):**
  - El cliente de MariaDB y mysqldump de XAMPP ya no leen `~/.my.cnf`: cualquier programa tuyo podía prepararlo para que cargaran una biblioteca suya con el permiso de administrador que la tarea ya tenía. Por lo mismo, git, ssh, certutil y curl van sin tu configuración o fuera de la terminal de la tarea.
  - La contraseña de administrador solo se manda a un sudo de verdad de la tarea: un programa que escribiera la marca de sudo ya no hace salir el cuadro de la contraseña.
  - Editar `/etc/hosts`: una línea con un retorno de carro (CR) en medio se saltaba la comprobación y podía llevar cualquier dominio a otra IP.
  - **Montar nuevo proyecto:** el dominio de una tienda (el de su base) ya no se falsea solo, porque la base y el nombre de la carpeta vienen con el repositorio. Si es el suyo, se crea en la pestaña Hosts (Nuevo proyecto con dominio falseado). Por SSH solo se clona de servidores cuya clave ya conoces (y de GitHub, GitLab y Bitbucket), y sin git-lfs.
  - Un Listen abierto a la red en los vhosts compartidos ya no pasa sin aviso: la versión no se arranca hasta quitarlo (Editar vhosts).
  - Tampoco se sirven por la web las exportaciones de clientes de WP All Import (carpeta wpallimport), las de PrestaShop en .zip o .xml, ni .`my.cnf`, .netrc, .pgpass, credentials*.json, .aws o .docker.
  - **Otros:** PHP_TIMEZONE, el correo de git en ServerAdmin y importar-bd --proyecto se comprueban antes de usarlos; los nombres solo admiten letras sin tilde (como en la ventana) aunque el equipo esté en español; las versiones de php.net se validan antes de enseñarlas.
  - El script lampp de las versiones propias solo cierra el MariaDB de su .pid (lo escribe mysql) y los vhosts de versiones antiguas pasan al administrador sin seguir enlaces.
- **Actualizar desde la ventana:** si la versión nueva hay que instalarla una vez en la terminal (cambia el programa que instala las actualizaciones), ya no sale el error de dpkg («Tubería rota»): se explica y hay un botón para copiar la orden (sudo apt install …).

## 1.44.2 · 22 oct 2026

- **Seguridad:**
  - `~/lvm-copias` (copias de BBDD de clientes, vhosts y `/etc/hosts` anteriores) es siempre solo tuya, aunque ya existiera con otros permisos. Las copias que se descargan con exportar-bd, también.
  - **Vaciar la base antes de cargar:** si el volcado no se puede cargar (motores FEDERATED, CONNECT o SPIDER activos), ya no se borra antes.
  - **Pestaña Hosts:** los .local ya no se apagan (no existen fuera y, sin su línea, el equipo los preguntaba a la red, donde cualquiera de la misma wifi podía contestar). Los que estaban apagados vuelven a encenderse.
  - La contraseña temporal del usuario de la BBDD ya no se ve con ps mientras se carga un volcado.

## 1.44.1 · 21 oct 2026

- **Versiones, Instalar:** la fecha de publicación va junto a la versión de PHP, y «Parche de seguridad» es solo texto azul (sin fondo).
- **Cargar proyecto:** el título va fuera del recuadro, como en los demás apartados; el recuadro tiene más aire arriba y abajo, y el buscador y «Montar nuevo proyecto» van más separados de los botones del proyecto.
- **Otro parche:** la ventana es más ancha (la versión ya no sale cortada).

## 1.44.0 · 21 oct 2026

- **Seguridad (octavo repaso):**
  - **Cerrar procesos:** un programa que se pusiera un nombre trucado podía hacer que el gestor cerrara como administrador otros procesos, o todos los del equipo. Ahora los nombres se limpian y solo se cierran números de proceso de verdad.
  - **Copiar una BBDD a otra versión:** el programa auxiliar del cliente de MariaDB estaba en tu carpeta, y otro programa tuyo podía cambiarlo y conseguir permisos de administrador. Ahora va en una carpeta del administrador. Si se cancela la copia, no queda el volcado temporal.
  - **Subir un volcado:** sus vistas y funciones «SQL SECURITY INVOKER» se cargan ya como «DEFINER», así que, aunque la web o phpMyAdmin las lean a mitad de la carga, no se ejecutan como root. Al acabar, el usuario de la BBDD se vuelve a crear con permisos solo sobre su BBDD.
  - El MariaDB temporal (copiar o descargar una BBDD de otra versión) nunca se arranca como administrador.
  - Si no se puede dejar una versión solo para este equipo, ya no se arranca (al cargar un proyecto, Servicios, Arrancar o Reiniciar).
  - **Actualizar desde la ventana:** el ayudante ya no deja que apt instale otros paquetes «recomendados» o «sugeridos». Por eso esta versión se instala una vez en la terminal: sudo apt install `~/Descargas/lvm-instalador_1.44.0_all.deb` (las siguientes, otra vez desde la ventana).
- **Versiones, Instalar:** cada versión de PHP lleva la fecha en que se publicó y si es un parche de seguridad (según php.net) o solo de errores.
- **Cargar proyecto:** solo dice a dónde apunta web.local (sin «Cargado ahora:», para que quepa el nombre entero) y, junto al nombre, un botón para desmontar el proyecto (web.local enseña una página vacía). Los botones van, de derecha a izquierda, en este orden: VS Code, phpMyAdmin, wp-admin y web.local, y son algo más grandes. Si la versión montada no tiene la BBDD del proyecto cargado, sale un aviso en rojo.
- **Montar nuevo proyecto:** botón junto al buscador de proyectos. Se despliega un asistente de tres pasos: la dirección del repositorio de GitHub (se clona en htdocs), la versión de PHP y la BBDD nueva, con su volcado si lo hay. Al terminar, el proyecto queda cargado. En la terminal: lvm-instalador montar-proyecto <url> <carpeta> <version> <base> [volcado] y lvm-instalador desmontar-proyecto.
- Los mensajes que salen al dejar el ratón encima tienen el aspecto de la ventana: gris oscuro y con las esquinas redondeadas.
- **Herramientas, Registro de errores:** ya no enseña el último error.
- **Comandos:** cada uno en su línea, con lo que hace debajo, separados por secciones resaltadas.
- **Novedades:** más espacio entre versiones, puntos y líneas.

## 1.43.1 · 21 oct 2026

- **Herramientas, Registro de errores:** primero el registro del vhost del proyecto cargado (web.local-error_log), que es donde van los errores de PHP de la web (el «error crítico» de WordPress) con PHP-FPM. Se ve el último error de PHP resumido: el mensaje, el fichero y la línea. Debajo, el general de Apache. «Ver el final» separa en líneas los mensajes de PHP-FPM, que llegan todos en una.

## 1.43.0 · 21 oct 2026

- **BBDD:** botón para copiar una BBDD a otra versión de PHP que no la tenga, para probar si el proyecto funciona con ese PHP. Se elige la versión en una ventana; la de origen no se toca. Si la de destino no es la activa, se arranca su MariaDB solo para la copia (pide la contraseña). La copia se carga igual de protegida que al subir un volcado. Después, al cargar el proyecto, se pregunta en qué versión. En la terminal: lvm-instalador copiar-bd <base> <origen> <destino>

## 1.42.3 · 21 oct 2026

- Cargar proyecto con la BBDD en varias versiones: la pregunta es más corta y cabe en una línea («¿Qué versión del proyecto y de PHP quieres?»).
- La versión elegida va solo con el borde verde de su tarjeta (ya no sale también el recuadro del botón de radio).

## 1.42.2 · 21 oct 2026

- **Pestaña Hosts:** aviso «web.local no lleva a este equipo» con el botón Arreglarlo, si en `/etc/hosts` web.local apunta a otra dirección (como 127.0.1.1, la del nombre del equipo en Ubuntu) o no está. Apache solo escucha en 127.0.0.1 y el navegador daba «No se puede acceder a este sitio web» (ERR_CONNECTION_REFUSED). Se arregla una sola vez.
- phpMyAdmin abierto por localhost (un marcador antiguo o la costumbre de XAMPP) ya no da el aviso de error: lleva directamente a su dirección buena, 127.0.0.1/phpmyadmin. Por web.local u otro dominio sigue dando el aviso. Pulsa Protegerlas para aplicarlo a las versiones instaladas.

## 1.42.1 · 21 oct 2026

- **Cargar proyecto:** el proyecto cargado tiene ahora cuatro botones de icono, todos del mismo tamaño (al dejar el ratón encima se ve qué abre cada uno):
  - **Bola del mundo:** el proyecto en el navegador (web.local). Sustituye al botón verde «Abrir web.local».
  - **phpMyAdmin:** su BBDD directamente.
  - **WordPress o PrestaShop:** su panel de administración (wp-admin, o el back office de la tienda, se llame como se llame su carpeta).
  - Visual Studio Code, como antes.

## 1.42.0 · 21 oct 2026

- **Nuevo aviso en Versiones:** «Tablas del sistema de MariaDB antiguas». Las de algunas versiones vienen de una MariaDB anterior y el servidor llena su registro de errores (en una 8.2.4 llegó a 28 GB). Repararlas las pone al día sin tocar las BBDD de los proyectos (copia antes en `~/lvm-copias`) y vacía el registro si es grande.
- Registrar un XAMPP de `/opt/lampp` ya no borra su htdocs si tiene proyectos (se aparta en `/opt/htdocs-de-lampp-`...) y guarda sus vhosts en `~/lvm-copias`.
- Seguridad (séptimo repaso). Pulsa Protegerlas otra vez para aplicarlo:
  - **Volcados:** aunque se cierre la ventana a mitad de la carga, no queda nada INVOKER ni ningún evento; un evento que ya estuviera en marcha se corta, y al terminar el usuario de la BBDD ya no puede crear vistas, rutinas ni eventos. Root repasa la base al final. No se carga si MariaDB tiene activos FEDERATED, CONNECT o SPIDER.
  - **Vhosts:** un registro o un certificado entre comillas con espacios ya no puede llevar a otra carpeta (Apache lo abre como root). Los certificados nuevos, solo de las carpetas del gestor (los que ya tenías siguen valiendo), y los registros no pueden llamarse como sus ficheros de control.
  - Los dominios .local de los vhosts van siempre en hosts (si no, el equipo los pregunta a la red y otro de la misma wifi podría contestar).
  - Protegerlas y Cargar proyecto quitan la escritura para cualquier usuario en htdocs (plugins que dejan carpetas en 777).
  - **Más ficheros que no se sirven:** claves (.pem, .key, .p12, id_rsa, la carpeta .ssh), bases SQLite, .ini, .conf y las exportaciones de clientes de PrestaShop (customers_export).
  - Un dominio guardado para un proyecto solo se falsea si tiene su vhost o se parece a la carpeta.
  - Una carpeta de proyecto manipulada (un FIFO) ya no cuelga la ventana.
  - El acceso del menú y el comando lvm-instalador del paquete siguen apuntando al script de `/opt` aunque se ejecute una copia de Descargas.
  - Instalar versiones rechaza enlaces duros a ficheros de otros.

## 1.41.0 · 21 oct 2026

- **Cargar proyecto:** botón con el icono de Visual Studio Code a la derecha de «Abrir web.local». Abre la carpeta del proyecto cargado; si ya está abierta en VS Code, trae su ventana delante (no abre otra).
- Seguridad (sexto repaso, tras otra auditoría). Pulsa Protegerlas en el aviso de Versiones para aplicarlo a las versiones ya instaladas:
  - **phpMyAdmin:** una web abierta en el navegador ya no puede enviarle una consulta (un formulario o un fetch a 127.0.0.1). Desde otra web solo se abre su portada; escribiendo la dirección o desde el gestor, igual que siempre.
  - MariaDB ya no lee ni escribe ficheros del equipo desde SQL (LOAD_FILE, INTO OUTFILE, LOAD DATA LOCAL): secure_file_priv en una carpeta vacía de cada versión (etc/lvm-sin-ficheros).
  - **Más ficheros que no se sirven:** registros .log, .yml (docker-compose lleva las claves), copias de `wp-config.php` y copias de seguridad de las webs (.wpress, Duplicator, UpdraftPlus...).
  - **Instalar versiones y actualizar phpMyAdmin:** lo compilado no puede llevar enlaces fuera de la versión, y las carpetas tmp las crea root.
  - Protegerlas prepara los ficheros como root en una carpeta de root, y los certificados de los proyectos los crea root.
  - **Volcados:** se borran los eventos programados y las tablas que guardan sus ficheros fuera de MariaDB (DATA DIRECTORY), y se avisa.
  - El MariaDB temporal de las copias solo se para por su propio .pid, y los nombres raros de un proyecto o un .zip ya no cambian lo que se ve en la terminal.

## 1.40.1 · 21 oct 2026

- **Ventana:** los títulos de los apartados ya no llevan icono; lo lleva cada fila (Virtual hosts, Hosts del sistema, error_log, Comandos, Novedades...).

## 1.40.0 · 21 oct 2026

- Seguridad (quinto repaso, tras otra auditoría):
  - **Actualizar desde la ventana:** el ayudante exige que cada fichero del paquete sea de root y con sus permisos (sin setuid ni escritura para otros) y lee los scripts de instalación sin seguir enlaces.
  - **Volcados:** una vista rota en el volcado ya no deja a medias el paso de SQL SECURITY INVOKER a DEFINER; lo que no se pueda pasar se borra y se avisa.
  - **Certificados:** los de los proyectos se guardan en `/opt/config/ssl`, no en `/etc/ssl/certs` (allí el sistema los daba por buenos para cualquier web). Nuevo aviso «Certificados en los que confía todo el equipo» con el botón Arreglarlos (arreglar-certificados): pone un certificado propio a cada proyecto https y quita la confianza a las CAs locales sin límite de dominios que los firmaban.
  - Los certificados se crean con tu usuario y solo en la carpeta del gestor (nunca donde diga un vhost). Dominios guardados validados.
  - Protegerlas corrige también lo que ya estaba abierto (Listen con la IP de la red, bind-address 0.0.0.0, DefaultAddress, puertos de más) y cambia la clave SSL de fábrica de XAMPP, igual en todos.
  - **Más ficheros que no se sirven:** .dump, .old, .orig, copias~, error_log, auth.json, .npmrc, .sql.xz y .sql.bz2.
  - Lo compilado se copia a `/opt` sin conservar el dueño ni el setuid. Root ya no sigue enlaces al escribir la configuración de un proyecto ni al vaciar la caché de una tienda.
  - La ventana usa los programas del sistema (no los de `~/.local/bin`).
  - Al instalar no se usa la caché de descargas, y phpMyAdmin lleva siempre sus huellas fijadas.
  - Lo que se compila corre sin la terminal de la tarea: aunque un programa tuyo lo cambie, no puede usar el permiso de sudo ya dado.
  - **Cerrar procesos de otras versiones:** un .pid manipulado ya no hace que se cierre otro programa del sistema ni la versión montada.
  - Las tareas de la ventana reciben solo las variables necesarias (ni funciones exportadas de bash ni las de prueba del gestor).
  - Protegerlas no deja dos Listen iguales (Apache no arrancaría).
  - Una CA local solo se avisa y se quita si su clave está en tu carpeta; también se apartan los certificados viejos sin usar de `/etc/ssl/certs` y se crean los que falten.
  - Esta versión se instala una vez en la terminal (sudo apt install): su ayudante cambia.

## 1.39.1 · 20 oct 2026

- **Ventana:** «BBDD» en lugar de «base de datos» en todos los textos.

## 1.39.0 · 20 oct 2026

- Seguridad (cuarto repaso, tras otra auditoría):
  - La contraseña de administrador va por una terminal exclusiva: ningún otro programa de tu usuario puede abrirla para leerla. La ventana no se puede inspeccionar desde fuera.
  - **Actualizar:** el ayudante revisa el paquete con tarfile (sin enlaces ni ficheros especiales), exige la huella, que el propio ayudante y la acción de polkit sean los instalados y las mismas dependencias. `/opt` pasa a ser del administrador al instalar el paquete.
  - Vhosts y `/etc/hosts`: se leen como los lee el sistema (por bytes); un carácter de control como el nulo hacía que Apache viera una línea que la comprobación no veía.
  - **Volcados:** cada base tiene su usuario (lvm_bd_<base>), con el permiso solo para ella (el _ ya no vale por cualquier carácter), que se bloquea al terminar: sus disparadores y vistas siguen funcionando (en la 1.37 dejaban de hacerlo). Sus vistas y funciones SQL SECURITY INVOKER pasan a DEFINER, y el gestor solo lee como root tablas de verdad.
  - Reglas web sin distinguir mayúsculas (.ENV, .GIT) y más ficheros que no se sirven: copias .sql, `debug.log`, .vscode, `config.inc.php`. Una web de fuera ya no puede leer la API de tus WordPress (CORS).
  - Los `wp-config.php` que prepara el gestor desactivan el editor de plugins y temas (DISALLOW_FILE_EDIT).
  - phpMyAdmin se actualiza con huellas fijadas y solo si la versión es de root. El dominio de una tienda solo se falsea si su nombre va en la carpeta (prestashop.com ya no vale).
  - Los ficheros raros en un proyecto (FIFO, `/dev/zero`) ya no cuelgan la lista, y todos los python3 van con -I.
  - **FTP de XAMPP:** solo entra tu usuario. TRACE desactivado.
  - Esta versión se instala una vez en la terminal (sudo apt install): su ayudante y su postinst cambian.

## 1.38.1 · 20 oct 2026

- **Barra lateral:** filas más altas, como las de Configuración de Ubuntu.

## 1.38.0 · 20 oct 2026

- **phpMyAdmin tiene su propia dirección:** http://127.0.0.1/phpmyadmin/ (los botones ya la abren). En 127.0.0.1 no hay nada más, y en localhost, web.local o los dominios falseados da 403. Así, un fallo XSS en un proyecto (que va en localhost/carpeta o en su dominio) no puede leer phpMyAdmin: para el navegador es otra web.
- **Actualizar phpMyAdmin:** botón Actualizar en su fila de cada versión y aviso en Versiones (Actualizarlos) cuando trae uno con fallos ya corregidos. Pone el más nuevo que admite su PHP (5.2.x desde PHP 7.2.5, 5.1.4 para PHP 7.1), comprobado con su sha256, con la misma configuración y una clave de cookies nueva si era la de fábrica. El anterior queda en phpmyadmin.anterior.
  - **En la terminal:** lvm-instalador actualizar-phpmyadmin <versión> o --todas.

## 1.37.0 · 20 oct 2026

- Seguridad (tercer repaso, tras una auditoría completa):
  - `/opt` vuelve a ser del administrador: el PHP de una web ya no puede cambiar `/opt/lampp` ni `/opt/lvm-instalador` para que lo siguiente que se arranque con sudo sea suyo. Tus carpetas de dentro no cambian.
  - Aplicar vhosts y `/etc/hosts`: la copia se lee una sola vez a una carpeta de root y se comprueba y escribe esa misma. En los vhosts ya no se admiten Define ni variables, y los registros solo pueden ir a un fichero de logs.
  - **Actualizar:** el ayudante copia el paquete a una carpeta de root y comprueba allí su huella SHA-256 (la que se te ha mostrado), sus ficheros y sus scripts de instalación.
  - Todas las versiones quedan solo para este equipo (también las que no están montadas). Si una no se puede proteger, no se arranca. Versiones avisa de las que faltan, con el botón Protegerlas.
  - phpMyAdmin solo desde localhost, sin su asistente setup. Los .env y los .git de los proyectos ya no se ven por el navegador. Dominios desconocidos rechazados también por https.
  - Los volcados se cargan con un usuario temporal que solo puede tocar su base (sin DEFINER). Un volcado de una web comprometida no puede cambiar otras bases, crear usuarios ni leer o escribir ficheros.
  - MariaDB de XAMPP sin el usuario anónimo ni los permisos de las bases test. FTP de XAMPP sin el usuario daemon con la contraseña xampp.
  - El dominio de una tienda que viene de su base solo se falsea si se parece al nombre de la carpeta (o ya tiene su vhost).
  - Escrituras como root en los proyectos sin seguir enlaces, descargas solo por https, versiones de internet comprobadas, registros solo para tu usuario y la ventana sin fichero `ventana.py` en tu carpeta.
  - **Corregido:** con dos cambios en `httpd.conf` (Listen y el vhost de los dominios desconocidos) se perdía el primero.

## 1.36.0 · 20 oct 2026

- **Diálogos con más aire:** más separación entre textos, campos y opciones, y campos algo más altos. En todos los que abre la ventana.
  - **Elegir la versión de un proyecto:** cada versión es una opción separada, con la fecha de su base de datos debajo.

## 1.35.1 · 20 oct 2026

- **Contraseña de administrador:** ventana nueva con más aire, como la de autorización del sistema: el icono de la aplicación con un candado, el texto centrado, un campo más estrecho y más alto y botones grandes.

## 1.35.0 · 20 oct 2026

- Ventana con los apartados en una barra a la izquierda, como Configuración de Ubuntu.
- **Cada apartado lleva su icono:** los logotipos de PHP, Apache, MariaDB, phpMyAdmin, Perl, XAMPP, WordPress y PrestaShop (de Simple Icons, en el color de cada marca) o un símbolo del tema.
  - También los componentes de cada versión y los proyectos de Cargar proyecto y de Hosts (WordPress o PrestaShop).
- **Servicios:** una tarjeta por servicio con su logotipo, su estado, sus puertos y botones con texto (Reiniciar, Parar, Arrancar). Arriba, cuántos están en marcha y «Solo desde este equipo».

## 1.34.0 · 20 oct 2026

- **Cargar proyecto:** va en un contenedor hundido, con su título dentro, el buscador más grande y más separación con la versión activa.
  - En «Cargado ahora:» solo el proyecto va en verde (el vhost y la flecha, en el color normal).
  - El botón «Abrir web.local» es verde con letras blancas.
- **Botones:** al pasar el ratón sale la mano y cambian un poco de color, con una transición corta.

## 1.33.1 · 20 oct 2026

- **Cargar proyecto:** botón «Abrir Web.local» (borde y letras verdes) a la derecha del proyecto cargado. Abre el vhost en el navegador.

## 1.33.0 · 20 oct 2026

- **Seguridad:** una web que visites ya no puede leer phpMyAdmin ni tus proyectos desde el navegador haciendo que su dominio apunte a 127.0.0.1 (DNS rebinding).
  - Nuevo primer vhost del puerto 80 (`lvm-dominio-desconocido.conf`): los dominios que no tienen vhost reciben un 403. Solo pasan localhost, 127.0.0.1 y [::1].
  - web.local y los dominios falseados funcionan igual que antes.
  - La dirección localhost muestra ahora la carpeta htdocs (antes salía el proyecto de web.local). phpMyAdmin sigue en localhost/phpmyadmin.
  - Se añade al montar cada versión (o con lvm-instalador asegurar) y ya viene en las versiones nuevas.

## 1.32.0 · 20 oct 2026

- **Novedades:** la lista de cambios se ve con formato (Markdown): cada versión con su título y su fecha, viñetas con sangría, el tema de cada cambio en negrita y las rutas y los ficheros en letra de código. lvm-instalador novedades la saca en Markdown.
- Se han puesto las tildes que faltaban en la lista de cambios.

## 1.31.0 · 20 oct 2026

- **Seguridad (segundo repaso):**
  - **Instaladores de XAMPP:** se comprueba su sha256, fijada en el script, además del md5 (con el md5 solo se puede fabricar otro fichero que de lo mismo).
  - **ProFTPD:** solo se instalan parches que publican su .sha256 (si el último no lo tiene, se usa el anterior en vez de fallar).
  - Una rama de PHP más vieja o desconocida ya no recibe sin avisar la pila de la última; una más nueva avisa de que no esta probada.
  - **XAMPP:** los ficheros de lib/php y licenses que podía cambiar cualquier usuario pasan a ser solo de root, y temp (sesiones de PHP) lleva el bit pegajoso. Al activar la versión o al cerrarla a la red; no hace falta reiniciar.
  - **Paquete:** depende también de sudo, openssl y binutils.

## 1.30.6 · 20 oct 2026

- **Buscar actualizaciones:** no encontraba los paquetes 1.30.3 y más nuevos (traen el fichero de polkit del mensaje en español, que no estaba entre los ficheros admitidos) y decía que no había ninguno.

## 1.30.5 · 20 oct 2026

- **Cargar proyecto:** en «Cargado ahora:» el nombre del proyecto va en negrita.

## 1.30.4 · 20 oct 2026

- **Cargar proyecto:** si la base del proyecto esta en varias versiones, la pregunta es «¿Qué versión del proyecto y de PHP quieres cargar?» y cada opción muestra la fecha de su copia de la base.
- «Cargado ahora:» va en gris y sin negrita; el proyecto, en verde.

## 1.30.3 · 20 oct 2026

- **Actualizar:** la contraseña se pide con un mensaje en español («Para instalar la versión nueva de LAMPP Version Manager hace falta tu contraseña») en vez del aviso en inglés de pkexec. Se ve a partir de la siguiente actualización.

## 1.30.2 · 20 oct 2026

- **Versiones, Cargar proyecto:** «Cargado ahora: …» sale en verde y en negrita, para ver de un vistazo que proyecto esta activo.

## 1.30.1 · 20 oct 2026

- **Menú (☰):** Buscar actualizaciones. Busca en Descargas un `lvm-instalador_*.deb` más nuevo y, si lo hay, muestra su fecha y su huella y lo instala (pide la contraseña). Al abrir la ventana ya no se busca solo.

## 1.30.0 · 20 oct 2026

- **Versiones:** bloque nuevo, Cargar proyecto, el primero de la pestaña. Se busca la carpeta del proyecto en `/opt/htdocs` (se ve también el que esta cargado ahora) y se pulsa Cargar: el vhost (web.local) apunta a su carpeta y se monta la versión de PHP donde esta su base de datos. Si la base esta en varias versiones, o en ninguna, se pregunta cual montar (se propone la activa o la de su .php-version).
- El aviso «Se puede entrar desde otros equipos de la red» ya solo sale en la pestaña Servicios.

## 1.29.0 · 20 oct 2026

- **Seguridad:** Apache, MariaDB y el FTP solo aceptan conexiones de este equipo (127.0.0.1 y ::1). XAMPP los deja abiertos a toda la red: cualquier equipo de la oficina podía ver los proyectos y entrar por FTP con el usuario daemon y la contraseña xampp. Se cambia solo lo que falta al montar, arrancar o registrar una versión (copia en `~/lvm-copias`); las pilas nuevas ya se instalan así. Si algo sigue abierto, la pestaña Versiones avisa con un botón «Cerrar a la red». En la terminal: lvm-instalador asegurar.
- Pestaña nueva, Servicios (como el panel de XAMPP): Apache, MariaDB y el FTP de la versión montada, si están en marcha y si se puede entrar desde la red, con botones para arrancar, parar o reiniciar cada uno. El FTP ya no arranca con la versión: se arranca aquí cuando haga falta. En la terminal: lvm-instalador servicio apache|mariadb|ftp arrancar|parar|reiniciar.
- **Subir una base:** el volcado solo puede llevar SQL. Un .sql manipulado ya no puede ejecutar programas en el equipo (\! orden, system) ni leer sus ficheros. La línea del modo sandbox se sigue quitando.
- Los vhosts vuelven a ser del administrador (Apache los lee como root al arrancar). Editar vhosts abre una copia; al pulsar Aplicar se comprueba, se guarda la anterior en `~/lvm-copias`, se escribe con la contraseña y se recarga Apache. Si Apache no la acepta, se deja como estaba. No se admiten ordenes que cambien todo Apache (LoadModule, Include, registros con |orden...).
- `wp-config.php`, `parameters.php` y var/cache: si en un proyecto son enlaces a otra carpeta, no se tocan (con la contraseña se podria escribir o borrar un fichero del sistema). Los nombres de bases, prefijos y carpetas que traen los proyectos se comprueban antes de usarlos en consultas o en los vhosts.
- La contraseña de administrador solo se envia si la pide sudo.
- **Actualizar con un .deb de Descargas:** ya no se ofrece solo al abrir; se busca desde Herramientas y se muestra su fecha y su huella.
- `~/lvm-copias` y `~/.lvm-instalador` (copias de bases y configuraciones de los proyectos) solo son accesibles para tu usuario.

## 1.28.1 · 19 oct 2026

- **Subir una base de datos:** el desplegable Proyecto es tan ancho como el nombre de carpeta más largo, para verlo entero al elegirlo.
- Al elegir la base se propone el proyecto que se llama como ella (wp_mitienda -> wordpress-mitienda, ps_mitienda -> prestashop-mitienda), si no hay uno recordado o que ya la use. Si se cambia a mano, se respeta.

## 1.28.0 · 19 oct 2026

- **Bases de datos:** cada base lleva debajo la fecha y la hora en que se importo y su antiguedad (hace 3 días, hace 4 meses...), en la lista de cada versión y en el buscador. Las que se suben con la aplicación guardan la fecha exacta en `~/.lvm-instalador/importaciones`; para las demas se muestra cuando cambiaron por última vez sus tablas (al importarlas desde phpMyAdmin, por ejemplo), que se ve aunque su MariaDB este parado.

## 1.27.1 · 19 oct 2026

- Tiendas PrestaShop, lo mismo que WordPress en la 1.27.0: al subirle una base con Proyecto elegido, y al cargarla si se ha volcado encima el código de produccion, su app/config/parameters.php (o config/settings.`inc.php` en las 1.6) pasa a usar la base de la carpeta y su prefijo; si sus datos no entran en el MariaDB local, root y localhost. El anterior queda en `~/lvm-copias` y se vacia la cache.
- El `wp-config.php` que se crea o se rehace lleva WP_SITEURL y WP_HOME con la dirección local del proyecto: la del vhost de los proyectos tal y como este configurado (https://web.local, http://localhost...) o, si el proyecto tiene dominio propio (pestaña Hosts), su dominio. Si ya las tiene, se cambia su valor; si no, se añaden delante de los datos de la base.

## 1.27.0 · 19 oct 2026

- Al subir una base de datos, la ventana de la carga termina con un check verde grande y el título en verde (antes solo ponia Terminado en gris). Igual en el resto de tareas que terminan bien.
- **Subir una base de datos:** nuevo campo Proyecto. Si es la base nueva de un proyecto, se elige su carpeta (se propone sola si se sabe) y la base pasa a ser la suya. Si es un WordPress, su `wp-config.php` se rehace con la plantilla de este equipo (la copia del último `wp-config.php` que funciono en local) cambiando solo la base y, si hace falta, el prefijo de las tablas. Comando: importar-bd ... --proyecto <carpeta>.
- Cargar proyecto en un WordPress con el código de produccion pegado encima: comprueba que `wp-config.php` usa la base asociada a la carpeta y que entra en el MariaDB local. Si no, lo rehace con la plantilla (sin plantilla: el mismo fichero con root y localhost; sin `wp-config.php`: `wp-config-sample.php` con claves nuevas). El anterior queda en `~/lvm-copias`. Comando: wp-config <carpeta> [base].
- La base con la que se carga un proyecto queda asociada a su carpeta.
- La base de cada proyecto ya no se lee de las líneas comentadas de `wp-config.php` (// define( 'DB_NAME', ... )).

## 1.26.0 · 19 oct 2026

- **Tiendas PrestaShop recien clonadas:** su app/config/parameters.php no va en el repositorio y quedaba vacio ("install" directory is missing). Cargar proyecto lo crea con la base cargada en local (la del buscador, la recordada o ps_<final de la carpeta>), el prefijo de sus tablas y claves nuevas, y guarda una copia en `~/.lvm-instalador/prestashop` para reponerla igual si se pierde. Si ya tiene base, no se toca. Ahora se reconoce como tienda aunque no tenga configuración, por sus carpetas o por "prestashop" en el nombre.
- La primera vez que se carga una tienda (y al crear su `parameters.php`) se vacia su var/cache, que en las 1.7 da error 500 con la cache de otro equipo. Si no tiene var/cache no pasa nada.
- **Bases de datos:** botón para vaciar la cache de la tienda en las bases ps_ (lista y buscador). Comando: vaciar-cache <carpeta> | --bd <base>.
- Los vhosts que se crean llevan ServerAdmin con tu correo (el de git, user.email; si no hay, usuario@localhost).

## 1.25.1 · 13 oct 2026

- **Hosts, Nuevo proyecto:** los campos de carpeta y base de datos tienen un ancho fijo, como los de Bases de datos (los nombres largos se cortan con ...). La lista de carpetas ya no lleva el dominio al lado: si la carpeta elegida ya tiene uno, se indica debajo de Carpeta. La pestaña ya no se ensancha.

## 1.25.0 · 13 oct 2026

- La pestaña Instalar pasa a Versiones, debajo de Instaladas, con el título Instalar nuevas versiones de PHP. La ventana queda con cuatro pestañas: Versiones, Bases de datos, Hosts y Herramientas.
- Los textos explicativos bajo los títulos de cada bloque se cambian por un símbolo de información junto al título: al pasar el raton por encima se muestra la explicacion.

## 1.24.0 · 13 oct 2026

- **Hosts, Nuevo proyecto con dominio falseado:** la carpeta se elige de una lista con las de `/opt/htdocs` (por ejemplo, la de un git clone; las que ya tienen dominio lo indican) o se crea una nueva con +. La base de datos, igual: las de la versión activa, una nueva con + o ninguna. Si la carpeta trae su configuración (`wp-config.php`, PrestaShop, .env), se propone su base de datos.
- **Herramientas:** Registro de errores muestra solo `/opt/lampp/logs/error_log`. Nuevo Comandos de lvm-instalador: todos los comandos y que hace cada uno (lo mismo que lvm-instalador --ayuda, ahora completo y por temas).

## 1.23.0 · 13 oct 2026

- Solo la versión montada queda en memoria. Al montar otra, al pulsar Parar o al parar desde la terminal, se comprueba que no quede ningún proceso de LAMPP (Apache, MariaDB, ProFTPD, PHP-FPM) y se cierran los que sigan vivos: primero de forma normal (MariaDB guarda todo antes de salir) y, si no hacen caso, a la fuerza. Antes de arrancar se cierran los de otras versiones, que ocuparian los puertos. Venia del lvm original: el lampp de XAMPP solo cierra lo que esta en sus .pid, y todos los procesos se llaman `/opt/lampp/bin/`... sea cual sea la versión, así que los que se quedaban no se distinguian.
- Versiones avisa si hay procesos de otras versiones en memoria, con un botón para cerrarlos. Comandos: lvm-instalador procesos (de que versión es cada uno) y lvm-instalador cerrar-procesos [--todos].

## 1.22.0 · 13 oct 2026

- **Hosts:** Nuevo proyecto con dominio falseado. Con el dominio y la base de datos de produccion: crea la carpeta en `/opt/htdocs`, su vhost http y https con certificado, la base vacia en la versión activa y falsea el dominio, para construirlo en local y subirlo después tal cual. Cargar proyecto vuelve a falsear su dominio. Comando: lvm-instalador nuevo-dominio <dominio> <carpeta> [base].
- **Herramientas:** Registros de errores de la versión montada (error_log y los de los vhosts), con Ver el final (las últimas líneas, sin abrir ficheros enormes) y Abrir. Registros pasa a llamarse Registros de instalaciones. Se quita el panel en la terminal (sigue en el menú).
- Los certificados nuevos son CA:FALSE (Apache ya no avisa con AH01906).

## 1.21.0 · 13 oct 2026

- **Tiendas PrestaShop:** al cargar el proyecto se lee su dominio de la base (tabla shop_url) y se crea lo que falte, como en el manual de XAMPP: su certificado autofirmado en `/etc/ssl` y su vhost http y https en `/opt/config/httpd-vhosts.conf` (con copia en `~/lvm-copias`). Lo que ya existe no se toca. Su dominio se falsea en `/etc/hosts` (127.0.0.1).
- Al cargar cualquier otro proyecto, los dominios de los vhosts dejan de estar falseados y vuelven a llevar a la web real. localhost, web.local y el nombre del equipo no se tocan nunca.
- **Pestaña nueva, Hosts:** el dominio falseado arriba, con un interruptor encendido y el botón Abrir; debajo, los demas dominios de los vhosts con su interruptor para falsearlos o no a mano. Comando: lvm-instalador hosts-falsear <dominio> si|no.
- Apache con tu usuario (User/Group, como en el manual): al cargar un proyecto y al registrar un XAMPP se añade si la versión no lo tiene. Al registrar un XAMPP también se activan los vhosts y `/opt/htdocs` pasa a ser tuyo si no lo era.

## 1.20.0 · 8 oct 2026

- Pestaña nueva, Herramientas (la última), con lo que se usa de vez en cuando: editar vhosts y hosts, registrar un XAMPP de `/opt/lampp`, abrir las carpetas de proyectos, copias y registros, buscar un .deb más nuevo en Descargas, volver a crear el icono del menú, el panel en la terminal, Novedades y Acerca de. El menú sigue teniendo lo de siempre.

## 1.19.0 · 8 oct 2026

- Editar vhosts pasa al menú (debajo de Abrir phpMyAdmin), junto a uno nuevo, Editar hosts: abre una copia de `/etc/hosts` en el editor y, al pulsar Aplicar, la escribe con sudo (el anterior se guarda en `~/lvm-copias`; no deja guardar uno sin la línea de localhost). Comando: lvm-instalador hosts.
- **Versión activa:** arrancar en verde, reiniciar en azul y parar en rojo.
- XAMPP y Pila propia, en gris como el resto del texto de la versión.
- Las bases de datos se descargan en .zip (un .sql dentro); se pueden volver a cargar tal cual. exportar-bd acepta .zip, .sql y .`sql.gz`.
- **Buscador de bases:** un punto verde marca las de la versión activa (ya no pone Activa) y no hay botón Activar. Cargar proyecto lo carga directamente en la versión de esa base; si hay que cambiar de PHP, avisa antes de parar la actual y activar la del proyecto.
- **Instalar:** Estable, Solo seguridad y Sin soporte son texto de color, sin fondo.

## 1.18.0 · 8 oct 2026

- Botón Editar vhosts en la versión activa (pestaña Versiones): abre `/opt/lampp/etc/extra/httpd-vhosts.conf` con el editor de textos. Si el fichero es de root, pide la contraseña una vez y lo hace tuyo para poder guardarlo. Después, Reiniciar aplica los cambios.
- **Comando nuevo:** lvm-instalador vhosts (lo abre en la terminal).

## 1.17.1 · 8 oct 2026

- Acerca de y Novedades vuelven a mostrar su texto: en la 1.17.0 unas comillas sin escapar cortaban el texto y salia un error de la línea 3732 en cada comando.
- El empaquetador del .deb comprueba que el script no da errores al cargarse y que Novedades empieza por la versión del paquete.

## 1.17.0 · 8 oct 2026

- **Actualizar con un .deb:** al abrir la ventana, si en Descargas hay un `lvm-instalador_<version>_all.deb` más nuevo que la versión instalada, ofrece "Actualizar a la <version>". Pide la contraseña en una ventana (pkexec), lo instala y vuelve a abrir la ventana con la versión nueva. El Centro de aplicaciones no ofrece actualizar un .deb suelto.

## 1.16.0 · 8 oct 2026

- Cargar proyecto sin vhost para proyectos (equipos sin web.local): ya no se queda en un aviso. Crea el vhost web.local (http y https, sin cache en el navegador) en `/opt/config/httpd-vhosts.conf`, su certificado autofirmado en `/opt/config/ssl` y su línea en `/etc/hosts`, y lo apunta al proyecto. La ventana lo explica antes de cargar.
- **Dialogos más anchos:** el texto ya no se parte en una columna estrecha.
- **Acerca de:** solo el nombre, la versión, que es (gestor de paquetes Apache, MariaDB, PHP, Perl, phpMyAdmin y ProFTPD al estilo XAMPP de forma independiente), la firma y el año.
- **Novedades:** ventana más grande y solo con la lista de cambios (comando lvm-instalador novedades).

## 1.15.2 · 8 oct 2026

- La ventana se abre con el alto necesario para ver entera la pestaña Bases de datos (sin pasar del alto de la pantalla): lee los datos antes de mostrarse y mide esa pestaña.

## 1.15.1 · 8 oct 2026

- Cargar proyecto recarga Apache (recarga suave, menos de un segundo) si no cambia de versión: cada proceso de PHP recordaba durante 120 s a donde apuntaba web.local y seguia sirviendo el proyecto anterior.

## 1.15.0 · 8 oct 2026

- **Buscador de bases de datos:** botón "Cargar proyecto". Busca la carpeta de `/opt/htdocs` cuya configuración (`wp-config.php`, PrestaShop o .env) usa esa base, activa su versión de PHP y apunta el enlace del vhost (web.local) a esa carpeta. Si hay varias carpetas o ninguna, la eliges tu y se recuerda (`~/.lvm-instalador/proyectos`). Si la base esta en varias versiones o el .php-version del proyecto pide otra, pregunta cual montar. Comando: cargar-proyecto <carpeta> [version].
- **"Activa" ya no parece un botón:** es texto verde junto al nombre de la base de datos y de la versión activa.

## 1.14.0 · 8 oct 2026

- **Bases de datos:** buscador que filtra mientras escribes y dice en que versión (y con que PHP) esta cada base, con un botón para activarla o para elegirla como destino si ya es la activa.
- Al cargar una copia en una base que también existe en otra versión, avisa de donde esta y pregunta si cargarla también en la activa. Al crear una base con un nombre que ya existe en otra versión, lo indica.
- Descargar una copia (.`sql.gz` o .sql) de cualquier base de cualquier versión, desde su lista o desde el buscador. Si esa versión no esta en marcha, se arranca un MariaDB temporal sin red (pide sudo). Comando: exportar-bd <base> <fichero> [version].
- El botón de phpMyAdmin dice "Abrir phpMyAdmin".
- La copia previa al borrar una base ya funciona con el MariaDB 10.4 de XAMPP (no se piden eventos y, si mysql.proc es de un MariaDB antiguo, se copia sin rutinas).

## 1.13.2 · 8 oct 2026

- **Bases de datos:** el selector de la base de destino dice "Elige una base de datos" (como en el Mac) mientras no se ha elegido ninguna.

## 1.13.1 · 8 oct 2026

- **Ventana, "Otro parche concreto...":** los parches ya se pueden elegir (antes la lista no dejaba seleccionar ninguno y "Añadir" seguia desactivado). La fila elegida se marca en verde; con doble clic se añade directamente.

## 1.13.0 · 7 oct 2026

- Si falla una instalación, la ventana muestra el botón "Ver el log del error": un informe con el sistema, el compilador, lo que se instalaba, el paso que ha fallado, sus primeros errores, el final de su log y, si fallo la configuración, lo último de su `config.log`. Se copia entero con "Copiar todo" para buscar la solucion. También se guarda como informe-error.txt junto a los logs de la compilación.

## 1.12.0 · 7 oct 2026

- **Instalar:** cada rama de PHP indica su estado según php.net: Estable (correcciones de errores y de seguridad), Solo seguridad (con la fecha hasta la que tendrá parches) o Sin soporte. En "Otro parche concreto" se ve el estado de la rama y cual es el último parche.
- **Panel:** la misma información en la lista de ramas.

## 1.11.1 · 7 oct 2026

- **Ventana:** la pestaña Bases de datos pasa a ser la segunda e Instalar la tercera (lo que más se usa va primero).

## 1.11.0 · 7 oct 2026

- **Cargar bases de datos:** también desde un .zip (como los que se descargan del servidor), que se descomprime al vuelo, sin ocupar espacio en disco.
- Las copias que empiezan por `/*M`!999999\- enable the sandbox mode */ (mariadb-dump moderno) ya se cargan: esa línea se quita al vuelo, porque el MariaDB de XAMPP no la entiende ("Unknown command").

## 1.10.1 · 7 oct 2026

- **Ventana:** el botón Parar hace lo mismo que "lvm disable": para la versión y quita el enlace `/opt/lampp`, así que php deja de responder en la terminal hasta que actives una versión. Sale también con la versión activa ya parada.

## 1.10.0 · 7 oct 2026

- **Ventana, pestaña Bases de datos:** nuevo apartado "Subir o actualizar una base de datos". Eliges el fichero .sql o .`sql.gz` y la base de la versión activa, y una barra muestra lo cargado, el tiempo y lo que queda, como pv. Opción para vaciar la base antes.
- Crear y borrar bases de datos de la versión activa, con confirmacion. Al borrar una base con tablas avisa de que se elimina todo y es irreversible, y ofrece guardar antes una copia en `~/lvm-copias` (sin copia hay que escribir el nombre de la base).
- Comandos importar-bd <fichero> <base> [--crear] [--vaciar], crear-bd <base> y borrar-bd <base> [--copia].
- Las bases con guion u otros simbolos en el nombre ya se ven bien (antes salian como wp_mi@002dweb).

## 1.9.1 · 7 oct 2026

- El icono creado por la 1.8 o anteriores abria el panel de la terminal en vez de la ventana: ahora abre la ventana.
- Los errores de la ventana abierta desde el menú se guardan en `~/.lvm-instalador/ventana.log`.
- El acceso del menú funciona aunque la carpeta tenga espacios.

## 1.9.0 · 7 oct 2026

- **Ventana gráfica (GTK 3, desde Ubuntu 20.04):** pestañas Versiones, Instalar y Bases de datos, barra de progreso y la contraseña de sudo en una ventana. El acceso del menú abre la ventana; el panel de la terminal sigue con lvm-instalador.
- **Comandos nuevos:** ventana, arrancar, parar, reiniciar y desinstalar <version> --copia.

## 1.8.1 · 7 oct 2026

- Si el icono estaba anclado en el dock con su nombre antiguo, se cambia por el nuevo (el dock seguia abriendo la ruta vieja).

## 1.8.0 · 7 oct 2026

- El comando vuelve a ser lvm-instalador y el archivo `lvm-instalador.sh` (LAMPP Version Manager). El comando antiguo pvm-instalador se quita.

## 1.7.0 · 7 oct 2026

- **Nuevo nombre:** LAMPP Version Manager. El comando sigue siendo pvm-instalador.
- **"Acerca de" explica por que existe:** un XAMPP virtual por cada versión de PHP, ya que XAMPP no saca versiones nuevas.

## 1.6.0 · 6 oct 2026

- "Cambiar la versión activa" es la primera opción del menú.
- **Actualizar:** una versión al día no se puede actualizar; avisa en verde.
- Número de versión debajo de la firma y opción "Acerca de".

## 1.5.0 · 6 oct 2026

- **Nuevo nombre:** PHP Version Manager. Comando pvm-instalador.
- La versión activa aparece en verde en el panel.

## 1.4.0 · 6 oct 2026

- PHP 7.4 a 8.5 y cualquier parche publicado, en su propia carpeta.
- PHP 7.4 y 8.0 con OpenSSL 1.1.1w; 7.4 a 8.1 con ICU 72.1.

## 1.3.0 · 6 oct 2026

- Icono de PHP en el menú de aplicaciones y texto de bienvenida.

## 1.2.0 · 5 oct 2026

- **Equipos ARM:** MariaDB se compila desde el código fuente.
- Aviso si se acepta la lista sin marcar ninguna versión.

## 1.1.0 · 5 oct 2026

- Logo y firma; el acceso abre la terminal a 100x32.
- Barra de progreso en verde durante las instalaciones.

## 1.0.0 · 5 oct 2026

- Pila propia por versión de PHP, sin depender de un XAMPP.
- Actualizar versiones con los últimos parches de su rama.

## 0.5.0 · 5 oct 2026

- Cada versión de PHP nueva tiene sus propias bases de datos.

## 0.4.0 · 5 oct 2026

- Tablas con las versiones de todos los componentes.
- Pantalla de bases de datos y desinstalador con copia de seguridad.

## 0.3.0 · 4 oct 2026

- **Instalador independiente con panel:** catalogo de XAMPP, PHP nuevos, cambio de versión activa, modo simulación y accesos.

## 0.2.0 · 4 oct 2026

- Asistente por pasos para instalar versiones de PHP.

## 0.1.0 · 4 oct 2026

- **Primera versión:** PHP 8.4 con PHP-FPM sobre una copia de XAMPP 8.2.4.
