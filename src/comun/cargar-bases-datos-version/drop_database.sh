# borrar-bd <base> [--copia]: elimina la base y todo su contenido. Con --copia guarda antes un
# volcado en ~/nexum-backups (se puede volver a cargar con importar-bd); si la copia falla, no se borra
function drop_database() {
    local db=$1 backup=0 rc
    [ "$2" == "--copia" ] && backup=1
    db_valid_name "$db" || return 1
    db_connect
    rc=$?
    [ $rc -ne 0 ] && return $rc

    if ! db_exists "$db"; then
        echo "No hay ninguna base de datos $db en $(version_label "$DB_FOLDER")"

        return 1
    fi

    if [ $backup -eq 1 ]; then
        # (con export_database: la copia no lleva el administrador de pruebas ni los cambios del correo de
        # pruebas, que son de este equipo, y la descarga es la misma que «Descargar»)
        local dest="$COPIES_DIR/bbdd/$(version_label "$DB_FOLDER")/$db-$(date +%Y%m%d-%H%M%S).sql.gz"
        echo "Guardando copia de $db..."
        copies_dir_of "$dest"
        if ! export_database "$db" "$dest" "$DB_FOLDER"; then
            rm -f "$dest"
            echo "No se ha podido guardar la copia, asi que NO se borra nada."

            return 1
        fi
    fi

    echo "Borrando la base de datos $db de $(version_label "$DB_FOLDER")..."
    run "${DB_SAFE[@]}" "$DB_CLIENT" -uroot -e "DROP DATABASE \`$db\`" < /dev/null || return 1
    db_note_import "$(active_files)/var/mysql" "$db"
    # (si estaba marcada para borrar, ya no)
    db_mark_set "$DB_FOLDER" "$db" ""
    echo "Base de datos $db borrada"
}
