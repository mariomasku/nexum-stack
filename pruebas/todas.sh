#!/bin/bash
# Batería de pruebas de seguridad de Nexum Dev Stack (lvm-instalador.sh y macos/lvm-instalador.sh). Se pasa entera en cada versión (sus grupos, en paralelo).
# Uso: todas.sh [linux.sh] [mac.sh] [empaquetar-deb.sh] [mac-1.27.1.sh de referencia]
# Sin argumentos: LVM_SCRIPT (por defecto ../lvm-instalador.sh), LVM_SCRIPT_MAC (por defecto
# ../macos/lvm-instalador.sh o, si no esta, el lvm-instalador.sh del zip mas reciente de
# ../macos/nexum-mac-*.zip o ../macos/lvm-instalador-mac-*.zip, sacado a la carpeta temporal), LVM_EMPAQUETAR (../empaquetar-deb.sh) y LVM_MAC_ANTIGUO (datos/mac-1.27.1-xampp.sh).
# Sin sudo. Todo lo temporal va en una carpeta nueva de ${TMPDIR:-/tmp} que se borra al acabar.
HERE=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$HERE/.." && pwd)
LVM_TMP=$(mktemp -d "${TMPDIR:-/tmp}/lvm-pruebas.XXXXXX") || exit 1
export LVM_TMP
trap 'rm -rf "$LVM_TMP"' EXIT
L=${1:-${LVM_SCRIPT:-$RAIZ/lvm-instalador.sh}}
M=${2:-$LVM_SCRIPT_MAC}
[ -z "$M" ] && [ -f "$RAIZ/macos/lvm-instalador.sh" ] && M=$RAIZ/macos/lvm-instalador.sh
if [ -z "$M" ]; then
    zip=$(ls "$RAIZ"/macos/nexum-mac-*.zip "$RAIZ"/macos/lvm-instalador-mac-*.zip 2> /dev/null \
        | awk -F/ '{ v = $NF; sub(/^(nexum|lvm-instalador)-mac-/, "", v); print v "\t" $0 }' | sort -V | tail -1 | cut -f2)
    [ -n "$zip" ] || { echo "No hay ningun $RAIZ/macos/nexum-mac-*.zip: pon LVM_SCRIPT_MAC"; exit 1; }
    mkdir "$LVM_TMP/mac" && unzip -q -o "$zip" lvm-instalador.sh -d "$LVM_TMP/mac" \
        || { echo "No se ha podido sacar lvm-instalador.sh de $zip"; exit 1; }
    M=$LVM_TMP/mac/lvm-instalador.sh
fi
E=${3:-${LVM_EMPAQUETAR:-$RAIZ/empaquetar-deb.sh}}
OLD=${4:-${LVM_MAC_ANTIGUO:-$HERE/datos/mac-1.27.1-xampp.sh}}
total=0 bad=0
# Los grupos van en paralelo (cada uno en su carpeta temporal y con sus puertos): tantos a la vez como
# nucleos (LVM_PRUEBAS_A_LA_VEZ para cambiarlo; 1, uno detras de otro). El resultado sale en su orden; con
# LVM_TIEMPOS=1, con lo que tarda cada grupo
N=${LVM_PRUEBAS_A_LA_VEZ:-$(nproc 2> /dev/null || echo 4)}
items=() n=0
suite() {
    local name=$1 f
    shift
    n=$((n + 1)) f=$LVM_TMP/grupo.$n
    items+=("s|$n|$name")
    while [ "$(jobs -rp | wc -l)" -ge "$N" ]; do wait -n; done
    # (los que arrancan una MariaDB de verdad, pocos a la vez: todos juntos se quedan sin recursos al crearla,
    # y de uno en uno hacian cola casi dos minutos. Por turnos: LVM_PRUEBAS_MARIADB, por defecto 3)
    local a lock=()
    for a in "$@"; do
        [[ "$a" == *.sh ]] && [ -f "$a" ] && grep -q "mysql_install_db" "$a" \
            && lock=(flock "$LVM_TMP/mariadb.$((mdb_turn++ % ${LVM_PRUEBAS_MARIADB:-3})).lock")
    done
    # (sin entrada: una prueba que se pusiera a leer del teclado se quedaria esperando para siempre)
    ( t0=$(date +%s%N); "${lock[@]}" "$@" > "$f.out" 2>&1 < /dev/null; echo $? > "$f.rc"; echo $(( ($(date +%s%N) - t0) / 1000000 )) > "$f.ms" ) &
}
note() { items+=("e|$*"); }
report() {
    local it kind idx name out rc ok ko ms
    wait
    for it in "${items[@]}"; do
        kind=${it%%|*}
        if [ "$kind" == e ]; then echo "${it#e|}"; continue; fi
        idx=$(cut -d'|' -f2 <<< "$it") name=$(cut -d'|' -f3- <<< "$it")
        out=$(cat "$LVM_TMP/grupo.$idx.out" 2> /dev/null) rc=$(cat "$LVM_TMP/grupo.$idx.rc" 2> /dev/null || echo 1)
        ms=$(cat "$LVM_TMP/grupo.$idx.ms" 2> /dev/null || echo 0)
        ok=$(grep -c '^  ok' <<< "$out") ko=$(grep -c 'FALLA' <<< "$out")
        total=$((total + ok + ko)); bad=$((bad + ko))
        [ "${LVM_TIEMPOS:-0}" == 1 ] && name+=" ($((ms / 1000)),$((ms % 1000 / 100)) s)"
        if [ "$rc" -eq 0 ] && [ "$ko" -eq 0 ]; then
            printf '  %-34s %3d ok\n' "$name" "$ok"
        else
            printf '  %-34s %3d ok, %d FALLAN (rc %d)\n' "$name" "$ok" "$ko" "$rc"; grep -E 'FALLA|rror' <<< "$out" | head -8 | sed 's/^/      /'
            [ "$ko" -eq 0 ] && bad=$((bad + 1))
        fi
    done
}
for s in "$L" "$M" "$E" "$OLD"; do [ -f "$s" ] || { echo "No esta $s"; exit 1; }; done
for s in "$L" "$M"; do bash -n "$s" || { echo "sintaxis: $s"; exit 1; }; done
note "Linux ($L, $(grep -m1 '^APP_VERSION=' "$L" | cut -d'"' -f2))"
suite "ayudante de actualizacion" "$HERE/ayudante.sh" "$E" "$L"
suite "paquete nexum: postinst y postrm (1.57.11)" "$HERE/paquete.sh" "$E" "$L"
suite "volcados (MariaDB temporal)" "$HERE/volcados.sh" "$L"
suite "certificados y dominios" "$HERE/certs.sh" "$L"
suite "WordPress con el dominio falseado o no (1.57.23)" "$HERE/wp-falseo.sh" "$L"
suite "avance mientras se compila (1.57.30)" "$HERE/paso-avance.sh" "$L"
suite "arreglar-certificados" "$HERE/arreglar-certs.sh" "$L"
suite "SECURE_PY" "$HERE/secure.sh" "$L"
suite "escritura en proyectos" "$HERE/escritura.sh" "$L"
suite "vaciar cache" "$HERE/cache.sh" "$L"
suite "reglas web (Apache temporal)" "$HERE/web.sh" "$L"
suite "compilacion sin terminal" "$HERE/notty.sh" "$L"
suite "procesos (.pid manipulados)" "$HERE/procesos.sh" "$L"
suite "entorno de las tareas" "$HERE/entorno.sh" "$L"
suite "Python incrustado compila" "$HERE/compila.sh" "$L"
suite "root sobre carpetas tuyas" "$HERE/raiz.sh" "$L"
suite "hosts, vhosts, htdocs y MariaDB (1.42)" "$HERE/extras.sh" "$L"
suite "octavo repaso y proyectos (1.44)" "$HERE/repaso8.sh" "$L"
suite "noveno repaso (1.45)" "$HERE/repaso9.sh" "$L"
suite "administrador de pruebas (1.45)" "$HERE/admin-pruebas.sh" "$L"
suite "confiar en los certificados (1.47)" "$HERE/confianza.sh" "$L"
suite "prefijo de las tablas (1.47)" "$HERE/prefijos.sh" "$L"
suite "cargar vaciando antes (1.48)" "$HERE/cargas.sh" "$L"
suite "vincular BBDD y carpetas (1.51)" "$HERE/vinculos.sh" "$L"
suite "Docker (1.53)" "$HERE/docker.sh" "$L"
suite "barrera entre webs (1.54.1)" "$HERE/barrera.sh" "$L"
suite "PHP2Shell y repaso (1.54.1)" "$HERE/php2shell.sh" "$L"
suite "BBDD sin el admin de pruebas (1.54.1)" "$HERE/admin-fuera.sh" "$L"
suite "correo de pruebas: Mailpit (1.55)" "$HERE/correo.sh" "$L"
suite "cargar un proyecto, todo o nada (1.55.2)" "$HERE/carga-cancelar.sh" "$L"
suite "interruptores: cancelar la contraseña no cambia nada (1.55.4)" "$HERE/interruptores.sh" "$L"
suite "Docker: visor y Panel con el admin de pruebas (1.55.9)" "$HERE/docker-panel.sh" "$L"
suite "PrestaShop: cache con otra BBDD (1.55.10)" "$HERE/ps-cache.sh" "$L"
suite "Proyectos: lo que ocupa cada uno (1.55.12)" "$HERE/proyectos-tamanos.sh" "$L"
suite "imágenes de producción y borrar un proyecto (1.55.14)" "$HERE/media-borrar.sh" "$L"
suite "Docker con su propio Apache (1.56.0)" "$HERE/docker-web.sh" "$L"
suite "túnel de Cloudflare (1.56.0)" "$HERE/tunel.sh" "$L"
suite "botones a tu gusto y cuándo se actualiza (1.56.1-1.56.2)" "$HERE/botones-actualizar.sh" "$L"
suite "parar los contenedores de Nexum (1.56.2)" "$HERE/docker-parar.sh" "$L"
suite "consumo de Nexum en el visor (1.56.2)" "$HERE/consumo.sh" "$L"
suite "repositorio privado: se prueba por SSH (1.56.3)" "$HERE/clonar-ssh.sh" "$L"
suite "parches nuevos de los componentes (1.56.8)" "$HERE/componentes.sh" "$L"
suite "pestaña Repositorios (1.56.8)" "$HERE/repos.sh" "$L"
suite "buscar plugins, módulos y ficheros en los repositorios (1.60.11)" "$HERE/buscar-repositorios.sh" "$L"
suite "cargar un volcado con varias conexiones (1.60.14)" "$HERE/carga-paralelo.sh" "$L"
suite "parar los proyectos sin visitas (1.56.8)" "$HERE/reposo.sh" "$L"
suite "terminal en la ventana (1.56.12)" "$HERE/terminal.sh" "$L"
suite "asistente de nuevo proyecto (1.56.13)" "$HERE/nuevo-proyecto.sh" "$L"
suite "actualizar proyecto (1.56.27)" "$HERE/actualizar-proyecto.sh" "$L"
suite "pasos de las tareas (1.56.32)" "$HERE/pasos-tareas.sh" "$L"
suite "bandeja de correo en la ventana (1.56.33)" "$HERE/correo-visor.sh" "$L"
suite "proyectos de Node (1.57.0)" "$HERE/node.sh" "$L"
suite "Nginx, aparte de Apache (1.57.38)" "$HERE/nginx.sh" "$L"
suite "tareas en segundo plano (1.57.1)" "$HERE/segundo-plano.sh" "$L"
suite "apariencia (1.57.1)" "$HERE/apariencia.sh" "$L"
suite "apariencia: tamaño y cristal (1.57.35)" "$HERE/apariencia-tamano.sh" "$L"
suite "configuración y avisos de parches (1.57.2)" "$HERE/configuracion.sh" "$L"
suite "descargas: suma de ProFTPD y motivo del error (1.57.3)" "$HERE/descargas.sh" "$L"
suite "cache de descargas (1.57.6)" "$HERE/cache-descargas.sh" "$L"
suite "copias de seguridad opcionales y ~/nexum-backups (1.57.7)" "$HERE/copias.sh" "$L"
suite "MariaDB temporal: esperar a que arranque (1.57.8)" "$HERE/mariadb-temporal.sh" "$L"
suite "BBDD marcadas para borrar (1.57.48)" "$HERE/marcas-bd.sh" "$L"
suite "desplegables con buscador y ▶ / ■ en el visor (1.57.9)" "$HERE/buscador-visor.sh" "$L"
suite "limpieza (1.57.9)" "$HERE/limpieza.sh" "$L"
suite "el manual dentro del programa (1.57.10)" "$HERE/manual.sh" "$L"
suite "vhosts de carpetas que ya no existen (1.57.12)" "$HERE/vhosts-sin-carpeta.sh" "$L"
suite "exportar proyecto (1.57.14)" "$HERE/exportar-proyecto.sh" "$L"
suite "rama de trabajo y proyecto sin BBDD (1.57.15)" "$HERE/rama-proyecto.sh" "$L"
suite "la carpeta de los ajustes: ~/.nexum (1.57.14)" "$HERE/carpeta-nexum.sh" "$L"
suite "barrera en Docker, imagen fijada y copias del Mac (1.57.12)" "$HERE/seguridad-docker.sh" "$L"
suite "volcados con el usuario de la base, --como-root y arreglos de seguridad (1.60.1)" "$HERE/seguridad-1601.sh" "$L"
suite "memoria para desarrollo: Apache, MariaDB y PHP-FPM (1.60.2)" "$HERE/memoria-1602.sh" "$L"
suite "WP-CLI en las imagenes de PHP de Docker (1.57.37)" "$HERE/docker-wp-cli.sh" "$L"
suite "PostgreSQL y Nginx comunes de Docker (1.57.39)" "$HERE/docker-postgres-nginx.sh" "$L"
suite "avisos largos con sus botones debajo (1.57.38)" "$HERE/avisos-largos.sh" "$L"
suite "cola de tareas, Avisos en amarillo, registro y logotipo de NGINX (1.57.40)" "$HERE/cola-tareas.sh" "$L"
suite "webs permitidas de la barrera y espacios de trabajo de VS Code (1.57.41)" "$HERE/webs-permitidas.sh" "$L"
suite "una versión nueva o rehecha, ya protegida (1.57.42)" "$HERE/proteger-al-instalar.sh" "$L"
suite "Apache con la configuracion de antes (1.57.20)" "$HERE/apache-recargado.sh" "$L"
suite "diálogos con los cambios numerados (1.57.4)" "$HERE/dialogos.sh" "$L"
suite "contraseña de administrador recordada" "$HERE/clave-sudo.sh" "$L"
suite "FileZilla en el visor del proyecto" "$HERE/filezilla.sh" "$L"
suite "con una tarea en marcha, se puede pulsar y avisa (1.57.34)" "$HERE/tarea-ocupada.sh" "$L"
suite "Configuración: título del apartado, Apariencia y seguridad entre webs (1.57.5)" "$HERE/apartados.sh" "$L"
suite "Configuración, General y el registro de tareas" "$HERE/registro-tareas.sh" "$L"
suite "dependencias con apt, con repositorios rotos (1.56.15)" "$HERE/apt.sh" "$L"
suite "rendimiento de la ventana (1.56.16)" "$HERE/rendimiento.sh" "$L"
suite "icono junto al reloj (1.56.18)" "$HERE/bandeja.sh" "$L" "$E"
suite "rendimiento y defensa de la ventana (1.60.1)" "$HERE/rendimiento-1601.sh" "$L"
suite "abrir al iniciar sesión (1.57.15)" "$HERE/inicio-sesion.sh" "$L"
suite "visor: botón del repositorio (1.57.15)" "$HERE/visor-repositorio.sh" "$L"
suite "aviso de la versión activa arrancada (1.57.15)" "$HERE/aviso-version.sh" "$L"
suite "imágenes de PrestaShop: DNS cifrado una vez y --resolve (1.57.16)" "$HERE/ps-imagenes.sh" "$L"
suite "intermediario de imágenes de producción (1.57.17)" "$HERE/imagenes-intermediario.sh" "$L"
suite "BBDD de LAMPP en Docker, en vivo (1.56.10)" "$HERE/bd-vivo.sh" "$L"
note "Mac ($M, $(grep -m1 '^APP_VERSION=' "$M" | cut -d'"' -f2))"
suite "volcados (MariaDB temporal)" "$HERE/volcados.sh" "$M"
suite "certificados y dominios" "$HERE/certs.sh" "$M"
suite "WordPress con el dominio falseado o no (1.57.23)" "$HERE/wp-falseo.sh" "$M"
suite "avance mientras se compila (1.57.30)" "$HERE/paso-avance.sh" "$M"
suite "SECURE_PY" "$HERE/secure.sh" "$M"
suite "escritura en proyectos" "$HERE/escritura.sh" "$M"
suite "vaciar cache" "$HERE/cache.sh" "$M"
suite "reglas web (Apache temporal)" "$HERE/web.sh" "$M"
suite "script xampp (MariaDB)" "$HERE/mac-xampp.sh" "$M" "$OLD"
suite "compilacion sin terminal" "$HERE/notty.sh" "$M"
suite "Python incrustado compila" "$HERE/compila.sh" "$M"
suite "procesos (.pid manipulados)" "$HERE/mac-procesos.sh" "$M"
suite "hosts, vhosts, htdocs y MariaDB (1.30)" "$HERE/extras.sh" "$M"
suite "octavo repaso y proyectos (1.32)" "$HERE/repaso8.sh" "$M"
suite "confiar en los certificados (1.35)" "$HERE/confianza.sh" "$M"
suite "prefijo de las tablas (1.35)" "$HERE/prefijos.sh" "$M"
suite "cargar vaciando antes (1.36)" "$HERE/cargas.sh" "$M"
suite "noveno repaso (1.33)" "$HERE/repaso9.sh" "$M"
suite "administrador de pruebas (1.33)" "$HERE/admin-pruebas.sh" "$M"
suite "actualizar desde GitHub, firmadas (1.38)" "$HERE/mac-actualizar.sh" "$M"
suite "vincular BBDD y carpetas (1.38)" "$HERE/vinculos.sh" "$M"
suite "Docker en el Mac (1.39)" "$HERE/mac-docker.sh" "$M"
suite "tamaños de BBDD en el Mac (1.39)" "$HERE/mac-bbdd-tamanos.sh" "$M"
suite "seguridad del Mac: PHP2Shell, barrera y firmas (1.39.2)" "$HERE/mac-seguridad.sh" "$M"
suite "gestor de root y /Library/Nexum (1.39.3)" "$HERE/mac-raiz.sh" "$M"
suite "instalador del .dmg con barra (1.57.15)" "$HERE/mac-instalador.sh" "$M" "$RAIZ/macos/empaquetar-dmg.sh" "$RAIZ/macos/instalador.swift"
suite "correo de pruebas: Mailpit (1.39.9)" "$HERE/mac-correo.sh" "$M"
suite "cargar un proyecto, todo o nada (1.39.12)" "$HERE/carga-cancelar.sh" "$M"
suite "interruptores: cancelar la contraseña no cambia nada (1.39.14)" "$HERE/interruptores.sh" "$M"
suite "Docker: visor y Panel con el admin de pruebas (1.39.19)" "$HERE/docker-panel.sh" "$M"
suite "BBDD sin el admin de pruebas (1.39.20)" "$HERE/admin-fuera.sh" "$M"
suite "PrestaShop: cache con otra BBDD (1.39.21)" "$HERE/ps-cache.sh" "$M"
suite "Proyectos: lo que ocupa cada uno (1.39.23)" "$HERE/proyectos-tamanos.sh" "$M"
suite "imágenes de producción y borrar un proyecto (1.39.25)" "$HERE/media-borrar.sh" "$M"
suite "túnel de Cloudflare (1.40.0)" "$HERE/tunel.sh" "$M"
suite "Docker con su propio Apache (1.40.0)" "$HERE/docker-web-mac.sh" "$M"
suite "parar los contenedores de Nexum (1.40.0)" "$HERE/docker-parar.sh" "$M"
suite "ventana 1.40.0 (Swift)" "$HERE/mac-ventana-140.sh" "$M"
suite "repositorio privado: se prueba por SSH (1.40.1)" "$HERE/clonar-ssh.sh" "$M"
suite "parches nuevos de los componentes (1.40.1)" "$HERE/componentes.sh" "$M"
suite "pestaña Repositorios (1.40.1)" "$HERE/repos.sh" "$M"
suite "buscar plugins, módulos y ficheros en los repositorios (1.60.11)" "$HERE/buscar-repositorios.sh" "$M"
suite "cargar un volcado con varias conexiones (1.60.14)" "$HERE/carga-paralelo.sh" "$M"
suite "parar los proyectos sin visitas (1.40.1)" "$HERE/reposo.sh" "$M"
suite "terminal en la ventana (1.40.1)" "$HERE/terminal.sh" "$M"
suite "rendimiento de la ventana (1.40.2)" "$HERE/rendimiento.sh" "$M"
suite "icono en la barra de menús (1.40.3)" "$HERE/bandeja.sh" "$M"
suite "visor: botón del repositorio (1.57.15)" "$HERE/visor-repositorio.sh" "$M"
suite "aviso de la versión activa arrancada (1.57.15)" "$HERE/aviso-version.sh" "$M"
suite "imágenes de PrestaShop: DNS cifrado una vez y --resolve (1.57.16)" "$HERE/ps-imagenes.sh" "$M"
suite "intermediario de imágenes de producción (1.57.17)" "$HERE/imagenes-intermediario.sh" "$M"
suite "asistente de nuevo proyecto (1.40.1)" "$HERE/nuevo-proyecto.sh" "$M"
suite "actualizar proyecto (1.40.9)" "$HERE/actualizar-proyecto.sh" "$M"
suite "pasos de las tareas (1.40.13)" "$HERE/pasos-tareas.sh" "$M"
suite "bandeja de correo en la ventana (1.40.14)" "$HERE/correo-visor.sh" "$M"
suite "proyectos de Node (1.41.0)" "$HERE/node.sh" "$M"
suite "Nginx, aparte de Apache (1.57.38)" "$HERE/nginx.sh" "$M"
suite "tareas en segundo plano (1.41.0)" "$HERE/segundo-plano.sh" "$M"
suite "apariencia (1.41.0)" "$HERE/apariencia.sh" "$M"
suite "apariencia: tamaño y cristal (1.57.35)" "$HERE/apariencia-tamano.sh" "$M"
suite "configuración, avisos y terminal (1.41.1)" "$HERE/configuracion.sh" "$M"
suite "descargas: suma de ProFTPD y motivo del error (1.41.2)" "$HERE/descargas.sh" "$M"
suite "cache de descargas (1.57.6)" "$HERE/cache-descargas.sh" "$M"
suite "copias de seguridad opcionales y ~/nexum-backups (1.57.7)" "$HERE/copias.sh" "$M"
suite "MariaDB temporal: esperar a que arranque (1.57.8)" "$HERE/mariadb-temporal.sh" "$M"
suite "BBDD marcadas para borrar (1.57.48)" "$HERE/marcas-bd.sh" "$M"
suite "desplegables con buscador y ▶ / ■ en el visor (1.57.9)" "$HERE/buscador-visor.sh" "$M"
suite "limpieza (1.57.9)" "$HERE/limpieza.sh" "$M"
suite "el manual dentro del programa (1.57.10)" "$HERE/manual.sh" "$M"
suite "vhosts de carpetas que ya no existen (1.57.12)" "$HERE/vhosts-sin-carpeta.sh" "$M"
suite "exportar proyecto (1.57.14)" "$HERE/exportar-proyecto.sh" "$M"
suite "rama de trabajo y proyecto sin BBDD (1.57.15)" "$HERE/rama-proyecto.sh" "$M"
suite "la carpeta de los ajustes: ~/.nexum (1.57.14)" "$HERE/carpeta-nexum.sh" "$M"
suite "barrera en Docker, imagen fijada y copias del Mac (1.57.12)" "$HERE/seguridad-docker.sh" "$M"
suite "volcados con el usuario de la base, --como-root y arreglos de seguridad (1.60.1)" "$HERE/seguridad-1601.sh" "$M"
suite "memoria para desarrollo: Apache, MariaDB y PHP-FPM (1.60.2)" "$HERE/memoria-1602.sh" "$M"
suite "WP-CLI en las imagenes de PHP de Docker (1.57.37)" "$HERE/docker-wp-cli.sh" "$M"
suite "PostgreSQL y Nginx comunes de Docker (1.57.39)" "$HERE/docker-postgres-nginx.sh" "$M"
suite "avisos largos con sus botones debajo (1.57.38)" "$HERE/avisos-largos.sh" "$M"
suite "cola de tareas, Avisos en amarillo, registro y logotipo de NGINX (1.57.40)" "$HERE/cola-tareas.sh" "$M"
suite "webs permitidas de la barrera y espacios de trabajo de VS Code (1.57.41)" "$HERE/webs-permitidas.sh" "$M"
suite "una versión nueva o rehecha, ya protegida (1.57.42)" "$HERE/proteger-al-instalar.sh" "$M"
suite "Apache con la configuracion de antes (1.57.20)" "$HERE/apache-recargado.sh" "$M"
suite "diálogos con los cambios numerados (1.41.3)" "$HERE/dialogos.sh" "$M"
suite "contraseña de administrador recordada" "$HERE/clave-sudo.sh" "$M"
suite "FileZilla en el visor del proyecto" "$HERE/filezilla.sh" "$M"
suite "con una tarea en marcha, se puede pulsar y avisa (1.57.34)" "$HERE/tarea-ocupada.sh" "$M"
suite "Configuración: título del apartado, Apariencia y seguridad entre webs (1.57.5)" "$HERE/apartados.sh" "$M"
suite "Configuración, General y el registro de tareas" "$HERE/registro-tareas.sh" "$M"
suite "otro parche concreto de PHP (1.57.5)" "$HERE/parches-mac.sh" "$M"
suite "fuentes en src/ y construir.sh (1.57.5)" "$HERE/fuentes.sh"
suite "BBDD y phpMyAdmin comunes, con su plataforma (1.61.0)" "$HERE/plataforma.sh"
suite "órdenes en una tabla, para Linux y Mac (1.62.0)" "$HERE/ordenes.sh"
suite "campos con nombre de lo que da el script a las ventanas (1.63.0)" "$HERE/registros.sh"
suite "versión y novedades en un solo sitio (1.64.0)" "$HERE/version.sh"
suite "unificar una versión de PHP con lo último de su rama (1.67.8)" "$HERE/unificar.sh" "$L"
suite "WordPress se puede actualizar en local (1.67.8)" "$HERE/wp-actualizar.sh" "$L"
suite "unificar una versión de PHP con lo último de su rama, Mac (1.67.8)" "$HERE/unificar.sh" "$M"
suite "actualizaciones desde Descargas y releases/latest (1.65.0)" "$HERE/actualizaciones-descargas.sh"
suite "con qué está hecho cada proyecto, en gui-proyectos (1.66.0)" "$HERE/tecnologia.sh"
suite "BBDD de XAMPP-X en Docker, en vivo (1.40.1)" "$HERE/bd-vivo-mac.sh" "$M"
report
echo "Total: $total pruebas, $bad fallos"
[ $bad -eq 0 ]
