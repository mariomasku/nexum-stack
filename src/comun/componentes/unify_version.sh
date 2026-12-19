# unificar <version> <php> [--sustituir <base,base,...>]: la version pasa a la carpeta con el numero entero de PHP y
# lo ultimo de su rama, y la de antes se quita (lampp-8.5 -> lampp-8.5.14, lampp-8.3.37 -> lampp-8.3.38, lampp-8.2.4
# -> lampp-8.2.37). En este orden, y si un paso falla, la de antes se queda como estaba:
#   1. instala PHP <php> en su carpeta (si no esta ya)
#   2. le copia las BBDD de la de antes con sus vinculos a los proyectos (copiar-bd: se cargan en su MariaDB, sea
#      la misma o no). Las que ya tiene con el mismo nombre se quedan como estan, salvo las de --sustituir, que se
#      sustituyen por las de antes (con una copia de la que se sustituye)
#   3. lo que guarda el nombre de la version, a la nueva: la ultima activa, las marcadas para borrar, las
#      importaciones y los proyectos de Docker con la BBDD de la de antes (docker-bd)
#   4. si la de antes era la activa, se activa la nueva
#   5. se desinstala la de antes, con una copia de sus BBDD en ~/nexum-backups, y se quitan sus vinculos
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
        echo "  [simulacion] desinstalar $(version_label "$from") con una copia de sus BBDD en ~/nexum-backups"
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

    # 5. Fuera la de antes, con copia de sus BBDD
    echo ""
    echo "Desinstalando $(version_label "$from"), con una copia de sus BBDD en ~/nexum-backups..."
    if ! ( cli_remove "$from" --copia ); then
        echo "Todo esta ya en $(version_label "$php"), pero no se ha podido desinstalar $(version_label "$from"): desinstalala"
        echo "desde Versiones de PHP (menu ⋮)."
        return 1
    fi
    unify_version_links "$from"
    echo "Unificada: $(version_label "$from") es ahora $(version_label "$php") (PHP $php, $n BBDD)."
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
