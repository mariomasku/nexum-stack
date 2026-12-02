# Proyectos con las imagenes de produccion en pausa (una carpeta por linea): guardan su dominio, pero no se
# pide nada a produccion (ni el intermediario ni las redirecciones) hasta que se reanudan. Para cortar en
# seco las peticiones a la web real sin perder lo configurado
MEDIA_PAUSED_FILE="$MEDIA_PROJECTS_FILE-pausa"

# ¿Las imagenes de produccion de esta carpeta, en pausa?
function media_paused() {
    grep -qxF -- "$1" "$MEDIA_PAUSED_FILE" 2> /dev/null
}

# El dominio guardado (este o no en pausa)
function media_saved_domain() {
    awk -F'|' -v f="$1" '$1 == f { d = $2 } END { if (d != "") print d }' "$MEDIA_PROJECTS_FILE" 2> /dev/null
}

# El dominio al que se piden ahora las imagenes: ninguno si esta en pausa
function media_saved() {
    media_paused "$1" && return 0
    media_saved_domain "$1"
}

# Pone o quita la pausa de una carpeta
function media_pause_set() {
    local folder=$1 on=$2 rest
    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] $folder: imagenes de produccion $([ "$on" -eq 1 ] && echo "en pausa" || echo "reanudadas") en $MEDIA_PAUSED_FILE"
        return 0
    fi
    mkdir -p -m 700 "$(dirname "$MEDIA_PAUSED_FILE")" || return 1
    rest=$(grep -vxF -- "$folder" "$MEDIA_PAUSED_FILE" 2> /dev/null)
    [ "$on" -eq 1 ] && rest+=$'\n'"$folder"
    ( umask 077; sed '/^$/d' <<< "$rest" > "$MEDIA_PAUSED_FILE" ) || return 1
}

# media-proyecto <carpeta> <dominio de produccion> [activo|pausado] | quitar | pausar | reanudar: las imagenes que le falten a un WordPress (de
# wp-content/uploads) o a una tienda PrestaShop (de img) se traen de su web real al pedirlas la pagina,
# por el intermediario de imagenes (media_local_vhosts), reducidas y a la cache de la sesion del navegador (no a su
# carpeta): tambien con su dominio real falseado. En un WordPress, los videos y los PDF se piden a su web real con una redireccion
# mientras este cargado (por web.local, que es un .local: sin bucles) y en el Apache de Docker.
# pausar: deja de pedir nada a produccion (el intermediario lo corta al momento) sin olvidar el dominio;
# reanudar, lo contrario. Con un dominio, el tercer valor dice si queda activo o en pausa (si no se dice,
# como estaba)
function media_project() {
    local folder=${1%/} prod=$(tr 'A-Z' 'a-z' <<< "$2") state=${3:-} rest
    if [ -z "$folder" ] || [ -z "$prod" ]; then
        echo "Uso: nexum media-proyecto <carpeta> <dominio de produccion> [activo|pausado] | quitar | pausar | reanudar"

        return 1
    fi
    valid_project "$folder" || return 1
    if [ "$prod" == pausar ] || [ "$prod" == reanudar ]; then
        if [ -z "$(media_saved_domain "$folder")" ]; then
            echo "$folder no tiene imagenes de produccion: no hay nada que $prod"

            return 1
        fi
        media_pause_set "$folder" "$([ "$prod" == pausar ] && echo 1 || echo 0)" || return 1
        if [ "$prod" == pausar ]; then
            echo "$folder: imagenes de produccion en pausa. No se pide nada a https://$(media_saved_domain "$folder")"
            echo "(lo que ya esta en local se sigue viendo; lo que falte, no)"
        else
            echo "$folder vuelve a traer de https://$(media_saved_domain "$folder") las imagenes que le faltan"
        fi
        media_project_apply "$folder"
        return 0
    fi
    case "$state" in
        ""|activo|pausado) ;;
        *) echo "Uso: nexum media-proyecto <carpeta> <dominio de produccion> [activo|pausado]"; return 1 ;;
    esac
    if [ "$prod" != quitar ]; then
        prod=${prod#https://}; prod=${prod#http://}; prod=${prod%/}
        if ! valid_domain "$prod" || [[ "$prod" == *.local || "$prod" == localhost || "$prod" == *.localhost ]]; then
            echo "El dominio de produccion no es valido: $prod (solo el dominio, como ejemplo.com)"

            return 1
        fi
    fi
    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] $folder: $([ "$prod" == quitar ] && echo "se olvida su dominio de produccion" || echo "imagenes de $prod") en $MEDIA_PROJECTS_FILE"
    else
        mkdir -p -m 700 "$(dirname "$MEDIA_PROJECTS_FILE")" || return 1
        rest=$(awk -F'|' -v f="$folder" '$1 != f' "$MEDIA_PROJECTS_FILE" 2> /dev/null)
        [ "$prod" != quitar ] && rest+=$'\n'"$folder|$prod"
        ( umask 077; sed '/^$/d' <<< "$rest" > "$MEDIA_PROJECTS_FILE" ) || return 1
    fi
    if [ "$prod" == quitar ] || [ "$state" == activo ]; then
        media_pause_set "$folder" 0 || return 1
    elif [ "$state" == pausado ]; then
        media_pause_set "$folder" 1 || return 1
    fi
    if [ "$prod" == quitar ]; then
        echo "$folder ya no pide a produccion las imagenes que le faltan"
    elif is_prestashop "$folder"; then
        echo "$folder trae de https://$prod las imagenes que le falten en img al pedirlas la tienda (con LAMPP,"
        echo "tambien con su dominio falseado): solo las que se ven, reducidas y a una cache que se pierde al cerrar el navegador"
    else
        echo "$folder trae de https://$prod las imagenes que le falten en wp-content/uploads al pedirlas la web"
        echo "(con LAMPP, tambien con su dominio falseado): solo las que se ven, reducidas y a una cache que se pierde al"
        echo "cerrar el navegador. Los videos y los PDF se piden a su web real con una redireccion (mientras este cargado y"
        echo "en el Apache de Docker)"
    fi
    [ "$prod" != quitar ] && media_paused "$folder" && echo "En pausa: por ahora no se pide nada a produccion (nexum media-proyecto $folder reanudar)"
    media_project_apply "$folder"
}

# Lo de media-proyecto, aplicado: los vhosts de LAMPP (y el intermediario) y, si la carpeta esta en el
# Apache de Docker, los suyos
function media_project_apply() {
    local folder=$1
    media_sync
    # (en el Apache de Docker, en sus vhosts: se rehacen y se recargan)
    local p
    for p in $(docker_web_projects 2> /dev/null); do
        if [ "$(docker_conf "$p" CARPETA)" == "$folder" ] && [ "$DRY" -eq 0 ]; then
            docker_web_reload || echo "Aviso: el Apache de Docker no ha recargado su configuracion"
            break
        fi
    done
}

