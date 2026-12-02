# ¿Se puede entrar en el MariaDB de la version activa? ok|version|mariadb / clave|version / no|motivo
function gui_db_check() {
    local active=$(active_dir)
    if [ -z "$active" ]; then
        echo "no|No hay ninguna versión activa."

        return 0
    fi

    local version=$(version_name "$active") out
    if [ ! -x "$DB_CLIENT" ]; then
        echo "no|$(version_label "$version") no tiene el cliente de MariaDB (bin/mysql)."

        return 0
    fi

    if out=$("${DB_SAFE[@]}" "$DB_CLIENT" -uroot -N -e 'SELECT VERSION()' < /dev/null 2>&1); then
        echo "ok|$version|${out%%-*}"
    elif [[ "$out" == *1045* ]] || [[ "$out" == *"Access denied"* ]]; then
        echo "clave|$version"
    else
        echo "no|El MariaDB de $(version_label "$version") no está en marcha. Arráncalo en Versiones de PHP."
    fi
}
