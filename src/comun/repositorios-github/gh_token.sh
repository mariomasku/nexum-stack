# El token de la sesion de gh, sin esperar mas de 15 s (con el llavero bloqueado o sin el, gh se queda
# esperandolo)
function gh_token() {
    local out pid
    out=$(mktemp "${TMPDIR:-/tmp}/lvm-gh.XXXXXX") || return 1
    gh auth token > "$out" 2> /dev/null < /dev/null &
    pid=$!
    # (el vigilante, con su salida a /dev/null: si no, $(gh_token) espera a que acabe su sleep, 15 s en
    # cada llamada aunque gh conteste al momento; y se lleva su sleep al acabar)
    ( sleep 15 & s=$!; trap 'kill $s 2> /dev/null; exit 0' TERM; wait $s; kill $pid 2> /dev/null ) > /dev/null 2>&1 &
    wait $pid 2> /dev/null
    kill $! 2> /dev/null
    cat "$out"
    rm -f "$out"
}

# GET a la API de GitHub: github_api <ruta o direccion> [fichero para las cabeceras]. El token, por la
# entrada de curl (-K -): en la linea de ordenes se veria con ps
function github_api() {
    local url=$1 hdr=${2:-/dev/null} token
    token=$(github_token)
    [ -n "$token" ] || return 2
    [[ "$url" == https://api.github.com/* ]] || url=https://api.github.com$url
    printf 'header = "Authorization: Bearer %s"\n' "$token" | curl -q --proto =https --proto-redir =https -fsS --max-time 30 -K - \
        -H "Accept: application/vnd.github+json" -H "X-GitHub-Api-Version: 2022-11-28" -H "User-Agent: nexum-dev-stack" \
        -D "$hdr" "$url"
}


# Comprueba un token con GitHub (GET /user) antes de guardarlo: github_token_login <token>. Saca el usuario y vuelve
# con 0; si no vale, dice por qué, con lo que ha contestado GitHub (o curl, si no se ha podido llegar a GitHub), y
# vuelve con 1. El token va por la entrada de curl (-K -): en la linea de ordenes se veria con ps
function github_token_login() {
    local out code body msg hdr reset=""
    hdr=$(mktemp "${TMPDIR:-/tmp}/lvm-github.XXXXXX") || return 1
    out=$(printf 'header = "Authorization: Bearer %s"\n' "$1" | curl -q --proto =https -sS --max-time 30 -K - \
        -H "Accept: application/vnd.github+json" -H "X-GitHub-Api-Version: 2022-11-28" -H "User-Agent: nexum-dev-stack" \
        -D "$hdr" -w '\n%{http_code}' https://api.github.com/user 2>&1)
    code=${out##*$'\n'} body=${out%$'\n'*}
    # (cuándo se renueva el límite de peticiones, si se ha llegado a él)
    reset=$(tr -d '\r' < "$hdr" | sed -n 's/^[Xx]-[Rr]ate[Ll]imit-[Rr]eset: *\([0-9]*\).*/\1/p' | head -1)
    rm -f "$hdr"
    [ -n "$reset" ] && reset=$(date -d "@$reset" +%H:%M 2> /dev/null || date -r "$reset" +%H:%M 2> /dev/null)
    msg=$(printf '%s' "$body" | python3 -I -c 'import json, sys
try:
    print(str(json.load(sys.stdin).get("message", ""))[:200])
except Exception:
    pass' 2> /dev/null)
    case $code in
        200)
            printf '%s' "$body" | python3 -I -c 'import json, sys; print(json.load(sys.stdin)["login"])' 2> /dev/null && return 0
            echo "GitHub ha contestado, pero sin el usuario del token: prueba otra vez" ;;
        401)
            echo "GitHub no acepta ese token: dice «${msg:-Bad credentials}». Suele ser que no se ha copiado entero (GitHub" \
                 "solo lo enseña una vez, al crearlo), que ha caducado o que se ha borrado. Copia uno nuevo y pégalo entero." ;;
        403|429)
            if [[ "${msg,,}" == *"rate limit"* ]]; then
                echo "GitHub ha llegado al límite de peticiones de tu usuario (5.000 por hora, con todos sus tokens" \
                     "juntos): el token no tiene nada mal. Se renueva${reset:+ a las $reset}; prueba entonces."
                return 1
            fi
            echo "GitHub reconoce el token, pero no deja usarlo: «${msg:-Forbidden}». Si es de una organización, puede que" \
                 "tenga que aprobarlo su administrador o autorizarlo con SSO (en GitHub, Settings → Developer settings → tokens)." ;;
        000|"")
            echo "No se ha podido llegar a GitHub para comprobar el token: $(printf '%s' "$body" | grep -m1 'curl:' | sed 's/^curl: ([0-9]*) //')." \
                 "Mira la conexión a internet (o el proxy) y prueba otra vez." ;;
        *)
            echo "GitHub ha contestado $code al comprobar el token${msg:+: «$msg»}. Prueba otra vez en un momento." ;;
    esac
    return 1
}
