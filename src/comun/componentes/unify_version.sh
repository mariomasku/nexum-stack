# unificar <version> <php> [--sustituir <base,base,...>]: la version pasa a la carpeta con el numero entero de PHP y
# lo ultimo de su rama (lampp-8.5 -> lampp-8.5.14, lampp-8.3.37 -> lampp-8.3.38, lampp-8.2.4 -> lampp-8.2.37). En
# este orden, y si un paso falla, la de antes se queda como estaba:
#   1. instala PHP <php> en su carpeta (si no esta ya)
#   2. le copia las BBDD de la de antes con sus vinculos a los proyectos (copiar-bd: se cargan en su MariaDB, sea
#      la misma o no). Las que ya tiene con el mismo nombre se quedan como estan, salvo las de --sustituir, que se
#      sustituyen por las de antes (con una copia de la que se sustituye)
#   3. lo que guarda el nombre de la version, a la nueva: la ultima activa, las marcadas para borrar, las
#      importaciones y los proyectos de Docker con la BBDD de la de antes (docker-bd)
#   4. si la de antes era la activa, se activa la nueva
#   5. se comprueba que todo ha quedado bien (unify_version_check)
# La de antes NO se desinstala: se pregunta (en la terminal, aqui; en la ventana, al acabar la tarea) y, si se dice
# que si, unificar-quitar la desinstala con una copia de sus BBDD. Si se dice que no, se quedan las dos
function unify_version() {
    local from=$1 php=$2 src dst old db link replace="," n=0 failed=() kept=() opts have slug f
    shift 2 2> /dev/null
    if [ "$1" == "--sustituir" ]; then
        replace=",$2,"
        shift 2 2> /dev/null
    fi
    if [ -z "$from" ] || ! [[ "$php" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || [ $# -gt 0 ]; then
        echo "Uso: nexum unificar <version instalada> <version de PHP, como 8.5.14> [--sustituir <base,base,...>]"
        return 1
    fi
    valid_version_name "$from" || { echo "Version no valida"; return 1; }
    src=$(version_dir "$from") dst=$(version_dir "$php")
    [ -d "$src" ] && [ ! -L "$src" ] || { echo "No existe $(version_label "$from")"; return 1; }
    if [ "$src" == "$dst" ]; then
        echo "$(version_label "$from") ya lleva el numero entero de su PHP: no hay nada que unificar"
        return 0
    fi
    old=$(php_version "$src")
    if [ "${old%.*}" != "${php%.*}" ]; then
        echo "$(version_label "$from") es PHP ${old:-?}: solo se unifica con su rama (${old%.*}.x)"
        return 1
    fi
    if [ "$(printf '%s\n' "$old" "$php" | vsort | tail -1)" != "$php" ]; then
        echo "PHP $php es anterior a PHP $old: no se unifica hacia atras"
        return 1
    fi
    if [ "$DRY" -eq 1 ]; then
        [ -e "$dst" ] || echo "  [simulacion] instalar PHP $php en $(version_label "$php")"
        echo "  [simulacion] copiar las BBDD de $(version_label "$from") a $(version_label "$php"), con sus vinculos"
        echo "  [simulacion] comprobar que $(version_label "$php") responde y tiene las BBDD y los vinculos"
        echo "  [simulacion] $(version_label "$from") se queda: se pregunta si se desinstala (unificar-quitar)"
        return 0
    fi

    # 1. La nueva
    if [ -e "$dst" ]; then
        if [ "$(php_version "$dst")" != "$php" ]; then
            echo "Ya existe $dst y no es PHP $php: no se cambia nada"
            return 1
        fi
        echo "$(version_label "$php") ya esta instalada: se le pasan las BBDD de $(version_label "$from")"
    else
        echo "Se instala PHP $php en $(version_label "$php") ($(version_label "$from") sigue funcionando mientras)"
        UI=text
        install_plan "php:$php" || { echo "$(version_label "$from") se queda como estaba."; return 1; }
        [ -d "$dst" ] || { echo "No se ha instalado $(version_label "$php"): $(version_label "$from") se queda como estaba."; return 1; }
    fi

    # 2. Sus BBDD (en Linux, una que usa las de otra version no tiene propias)
    f=""
    declare -F data_owner > /dev/null && f=$(data_owner "$src")
    if [ -n "$f" ] && [ "$f" != "$from" ]; then
        echo "$(version_label "$from") usa las BBDD de $(version_label "$f"): no tiene propias que pasar"
    else
        have=" $(db_names "$dst" | tr '\n' ' ') "
        for db in $(db_names "$src"); do
            n=$((n + 1))
            opts=()
            if [[ "$have" == *" $db "* ]]; then
                if [[ "$replace" != *",$db,"* ]]; then
                    kept+=("$db")
                    continue
                fi
                opts=(--sustituir --copia)
            fi
            echo ""
            echo "== BBDD $db =="
            link=$(linked_folder "$db" "$from")
            # (cada copia en un subproceso: copiar-bd usa trap y exit)
            ( copy_database "$db" "$from" "$php" ${link:+--carpeta "$link"} "${opts[@]}" ) || failed+=("$db")
        done
    fi
    echo ""
    [ ${#kept[@]} -gt 0 ] && echo "Se quedan las de $(version_label "$php") (la de $(version_label "$from") va en la copia): ${kept[*]}"
    if [ ${#failed[@]} -gt 0 ]; then
        echo "No se han podido pasar: ${failed[*]}. $(version_label "$from") se queda, con sus BBDD, hasta que lo arregles"
        echo "(copialas con copiar-bd y vuelve a unificar)."
        return 1
    fi

    # 3. Lo que guarda el nombre de la version
    unify_version_state "$from" "$php" "$src" "$dst"
    for slug in $(docker_web_projects 2> /dev/null); do
        [ "$(docker_conf "$slug" LAMPP_BD)" == "$from" ] || continue
        echo "Docker: $slug pasa a la BBDD de $(version_label "$php")"
        ( docker_db_mode "$slug" lampp "$php" ) || echo "No se ha podido cambiar: en Docker, «BBDD de LAMPP», elige $(version_label "$php")"
    done

    # 4. La activa
    if [ "$(active_name)" == "$from" ]; then
        echo "$(version_label "$from") era la activa: se activa $(version_label "$php")"
        if ! ( version_use "$php" ); then
            echo "No se ha podido activar $(version_label "$php"): $(version_label "$from") se queda; activala y desinstala la de antes"
            return 1
        fi
    fi

    # 5. La comprobacion. La de antes se queda hasta que se diga
    echo ""
    if ! unify_version_check "$from" "$php"; then
        echo ""
        echo "$(version_label "$from") se queda instalada, con sus BBDD: arregla lo que falta y vuelve a unificar."
        return 1
    fi
    echo ""
    echo "Unificada: $(version_label "$php") (PHP $php) tiene todo lo de $(version_label "$from") ($n BBDD)."
    echo "$(version_label "$from") sigue instalada."
    # (en la terminal se pregunta aqui; en la ventana (LVM_TAREA=1), al acabar la tarea)
    if [ "${LVM_TAREA:-}" != 1 ] && [ -t 0 ]; then
        local answer
        read -r -p "¿Desinstalar $(version_label "$from") (con una copia de sus BBDD en ~/nexum-backups)? [s/N]: " answer
        if [[ "$answer" =~ ^[sS] ]]; then
            unify_version_remove "$from" "$php" --comprobada
            return
        fi
        echo "Se quedan las dos. Para quitarla mas adelante: nexum unificar-quitar $from $php"
    elif [ "${LVM_TAREA:-}" != 1 ]; then
        echo "Para desinstalarla: nexum unificar-quitar $from $php (se queda si no lo haces)"
    fi
}

# unificar-quitar <version> <php>: desinstala la de antes de una unificacion, con una copia de sus BBDD, y quita sus
# vinculos. Antes vuelve a comprobar que la nueva tiene todo (sin --comprobada); si falta algo, no se toca nada
function unify_version_remove() {
    local from=$1 php=$2
    if [ -z "$from" ] || ! [[ "$php" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "Uso: nexum unificar-quitar <version de antes> <version de PHP en la que se ha unificado>"
        return 1
    fi
    valid_version_name "$from" || { echo "Version no valida"; return 1; }
    [ "$from" != "$php" ] || { echo "Es la misma version: no se quita"; return 1; }
    [ -d "$(version_dir "$from")" ] || { echo "$(version_label "$from") ya no esta instalada"; return 0; }
    if [ "$3" != "--comprobada" ]; then
        if ! unify_version_check "$from" "$php"; then
            echo ""
            echo "No se desinstala $(version_label "$from"): $(version_label "$php") no tiene todo lo suyo."
            return 1
        fi
        echo ""
    fi
    echo "Desinstalando $(version_label "$from"), con una copia de sus BBDD en ~/nexum-backups..."
    if ! ( cli_remove "$from" --copia ); then
        echo "No se ha podido desinstalar $(version_label "$from"): sigue instalada, con sus BBDD."
        return 1
    fi
    [ "$DRY" -eq 1 ] || unify_version_links "$from"
    echo "$(version_label "$from") desinstalada: queda $(version_label "$php")."
}

# Que la nueva tiene todo lo de la de antes, con una linea por cada cosa: esta y es PHP <php>, sus programas estan
# y responden (stack_broken), estan todas las BBDD de la de antes (copiar-bd ya las ha cargado en su MariaDB), cada
# una con su proyecto vinculado, es la activa si lo era la de antes y no queda en Docker ningun proyecto con la BBDD
# de la de antes. Falla si falta algo
function unify_version_check() {
    local from=$1 php=$2 src dst bad=0 db missing=() unlinked=() f broken slug left=()
    src=$(version_dir "$from") dst=$(version_dir "$php")
    echo "Comprobando $(version_label "$php")..."
    if [ "$DRY" -eq 1 ]; then
        echo "  [simulacion] PHP, programas, BBDD, vinculos, la activa y Docker"
        return 0
    fi
    if [ ! -d "$dst" ] || [ "$(php_version "$dst")" != "$php" ]; then
        echo "  ✗ $(version_label "$php") no esta instalada o no es PHP $php"
        return 1
    fi
    echo "  ✓ Instalada: PHP $php"
    broken=""
    if ! declare -F is_stack_install > /dev/null || is_stack_install "$dst"; then
        broken=$(stack_broken "$(version_files "$dst")")
    fi
    if [ -n "$broken" ]; then
        echo "  ✗ No estan o no responden: $broken"
        bad=1
    else
        echo "  ✓ Sus programas responden (PHP, Apache, MariaDB, ProFTPD, Perl y phpMyAdmin)"
    fi
    f=""
    declare -F data_owner > /dev/null && [ -d "$src" ] && f=$(data_owner "$src")
    if [ -d "$src" ] && { [ -z "$f" ] || [ "$f" == "$from" ]; }; then
        local have=" $(db_names "$dst" | tr '\n' ' ') " total=0
        for db in $(db_names "$src"); do
            total=$((total + 1))
            [[ "$have" == *" $db "* ]] || missing+=("$db")
            # (aunque falte: su proyecto tampoco esta vinculado en la nueva)
            if [ -n "$(linked_folder "$db" "$from")" ] && [ -z "$(linked_folder "$db" "$php")" ]; then
                unlinked+=("$db")
            fi
        done
        if [ ${#missing[@]} -gt 0 ]; then
            echo "  ✗ Faltan BBDD: ${missing[*]}"
            bad=1
        else
            echo "  ✓ Estan sus $total BBDD"
        fi
        if [ ${#unlinked[@]} -gt 0 ]; then
            echo "  ✗ Sin su proyecto vinculado: ${unlinked[*]}"
            bad=1
        else
            echo "  ✓ Cada BBDD, con su proyecto vinculado"
        fi
    fi
    if [ "$(active_name)" == "$from" ]; then
        echo "  ✗ La activa sigue siendo $(version_label "$from")"
        bad=1
    elif [ "$(active_name)" == "$php" ]; then
        echo "  ✓ Es la activa"
    fi
    for slug in $(docker_web_projects 2> /dev/null); do
        [ "$(docker_conf "$slug" LAMPP_BD)" == "$from" ] && left+=("$slug")
    done
    if [ ${#left[@]} -gt 0 ]; then
        echo "  ✗ En Docker, siguen con la BBDD de $(version_label "$from"): ${left[*]}"
        bad=1
    fi
    return $bad
}

# Lo que guarda el nombre de una version, a la nueva: la ultima activa (la que enciende el boton), las marcadas para
# borrar (las que se han pasado) y las importaciones (por la ruta de sus datos)
function unify_version_state() {
    local from=$1 to=$2 src=$3 dst=$4 last=$LOG_DIR/ultima-version line
    if [ -f "$last" ] && [ ! -L "$last" ] && read -r line < "$last" && [ "$line" == "$from" ]; then
        printf '%s\n' "$to" > "$last.nuevo" && mv "$last.nuevo" "$last"
    fi
    if [ -f "$DROP_MARKS_FILE" ] && [ ! -L "$DROP_MARKS_FILE" ]; then
        awk -F'|' -v a="$from" -v b="$to" 'BEGIN { OFS = "|" } $1 == a { $1 = b } { print }' "$DROP_MARKS_FILE" \
            > "$DROP_MARKS_FILE.nuevo" && mv "$DROP_MARKS_FILE.nuevo" "$DROP_MARKS_FILE"
    fi
    if [ -f "$IMPORTS_FILE" ] && [ ! -L "$IMPORTS_FILE" ]; then
        awk -F'|' -v a="$(version_files "$src")/var/mysql" -v b="$(version_files "$dst")/var/mysql" \
            'BEGIN { OFS = "|" } $1 == a { $1 = b } { print }' "$IMPORTS_FILE" \
            > "$IMPORTS_FILE.nuevo" && mv "$IMPORTS_FILE.nuevo" "$IMPORTS_FILE"
    fi
}

# Los vinculos de una version que ya no esta (base@<version>=carpeta), fuera: copiar-bd ya los ha puesto en la nueva
function unify_version_links() {
    [ -f "$PROJECTS_FILE" ] && [ ! -L "$PROJECTS_FILE" ] || return 0
    awk -v s="@$1=" 'index($0, s) == 0' "$PROJECTS_FILE" > "$PROJECTS_FILE.nuevo" \
        && chmod 600 "$PROJECTS_FILE.nuevo" && mv "$PROJECTS_FILE.nuevo" "$PROJECTS_FILE"
}
