# Memoria para desarrollo (1.60.2): lo que SECURE_PY pone en cada version (le llega en LVM_MEMORIA_APACHE y
# LVM_MEMORIA_MARIADB) y con lo que ya salen las pilas propias. Es para una sola persona con unas cuantas
# pestañas, no para un servidor: con lo de fabrica de XAMPP (prefork con 5-10 procesos esperando que no se
# renuevan nunca y PHP dentro de Apache, que no devuelve la memoria de un proceso hasta que se cierra) se
# quedaban 10 procesos de Apache de 225-287 MB cada uno tras abrir el escritorio de WordPress o Elementor.
#   - prefork (XAMPP, PHP dentro de Apache): 2 al arrancar, 1-3 esperando y cada uno se renueva cada 100
#     conexiones (devuelve la memoria). Como mucho 30 a la vez: el navegador abre hasta 6 conexiones por
#     dominio y las deja abiertas 5 s (KeepAlive), asi que caben 4-5 pestañas o dominios cargando a la
#     vez sin esperar; mas de 30 procesos con PHP serian varios GB y el equipo iria peor que esperando
#   - event y worker (pilas propias, PHP aparte en PHP-FPM): sus procesos no llevan PHP y son pequeños;
#     solo menos hilos esperando (1-3 procesos en vez de 3-10)
# Va al final de etc/httpd.conf: manda sobre lo de antes (tambien sobre un Include de httpd-mpm.conf).
# Mientras este su primera linea (>>>) no se vuelve a escribir: lo que se cambie dentro a mano se respeta
APACHE_MEMORY_CONF='# >>> lvm-instalador: memoria para desarrollo
# Pocos procesos esperando y cada uno se renueva cada 100 conexiones (PHP dentro de Apache no
# devuelve la memoria hasta que el proceso se cierra). Se puede cambiar aqui: mientras este la
# linea de arriba (>>>), Nexum no lo vuelve a escribir
<IfModule mpm_prefork_module>
    StartServers             2
    MinSpareServers          1
    MaxSpareServers          3
    MaxRequestWorkers       30
    MaxConnectionsPerChild 100
</IfModule>
<IfModule mpm_event_module>
    StartServers             1
    MinSpareThreads         25
    MaxSpareThreads         75
</IfModule>
<IfModule mpm_worker_module>
    StartServers             1
    MinSpareThreads         25
    MaxSpareThreads         75
</IfModule>
# <<< lvm-instalador: memoria para desarrollo
'
# MariaDB: las caches de indices de MyISAM (XAMPP trae key_buffer=160M) y de Aria (128 MB por defecto)
# se reservan enteras al arrancar aunque casi no se usen (las tablas de WordPress y PrestaShop son
# InnoDB; MyISAM y Aria quedan para las tablas temporales y las de sistema). Un valor mas bajo puesto
# a mano se respeta; uno mas alto se comenta. Aria solo si la version es de MariaDB (un MySQL no
# arrancaria con una opcion que no conoce)
MARIADB_MEMORY_CNF='# Memoria para desarrollo (lvm-instalador): caches de MyISAM y Aria pequeñas
key_buffer_size = 16M
aria_pagecache_buffer_size = 32M
'
