// Títulos y primera frase de CLEAN_ITEMS (src/linux/ventana/23-nv-configuracion.py).
export const cleanItems: { key: string; title: string; text: string }[] = [
 {
  "key": "descargas",
  "title": "Caché de descargas",
  "text": "Los paquetes de código de PHP, Apache, MariaDB, phpMyAdmin… que el programa descargó para instalar o actualizar tus versiones de PHP."
 },
 {
  "key": "copias",
  "title": "Copias de seguridad",
  "text": "Las copias que guardó el programa cuando se lo pediste («Guardar antes una copia» al borrar, sustituir o actualizar una BBDD o una versión) y, si lo tienes encendido, las de los ficheros que cambia por su cuenta (hosts, vhosts…)."
 },
 {
  "key": "correo",
  "title": "Correo de pruebas",
  "text": "Los correos que han mandado tus webs locales (formularios, pedidos, contraseñas olvidadas…) y que Mailpit ha recogido para que no lleguen a nadie: los de su bandeja, en Configuración, Correo de pruebas."
 },
 {
  "key": "registros",
  "title": "Registros del programa",
  "text": "Lo que el programa ha ido apuntando de sus tareas: las instalaciones y actualizaciones de las versiones (y lo que dejan las que fallan), el registro de tareas de la ventana, las listas de ficheros de Actualizar proyecto, los de los servidores de Node parados y el de la ventana."
 },
 {
  "key": "registros-versiones",
  "title": "Registros de las versiones",
  "text": "Lo que apunta cada versión de PHP: Apache (las visitas y los errores, también los de cada web), PHP-FPM, los errores de PHP y MariaDB."
 },
 {
  "key": "caches-proyectos",
  "title": "Cachés de los proyectos",
  "text": "Las páginas y plantillas que WordPress (wp-content/cache, la de sus plugins de caché) y PrestaShop (var/cache y las de Smarty) guardan ya preparadas para ir más deprisa, en cada proyecto de /opt/htdocs."
 },
 {
  "key": "temporales",
  "title": "Temporales",
  "text": "Ficheros y carpetas de trabajo que dejan las tareas del programa cuando se cortan a medias (una descarga, el volcado de una BBDD que se iba a cargar, la lista de imágenes de una tienda…), en /tmp y en ~/.nexum."
 },
 {
  "key": "sesiones",
  "title": "Sesiones de PHP",
  "text": "Los ficheros con los que PHP recuerda quién ha entrado en una web local: tu sesión en phpMyAdmin y la de las webs o plugins que usan las sesiones de PHP (WordPress y PrestaShop guardan la suya en una cookie: esa no se cierra)."
 }
];
