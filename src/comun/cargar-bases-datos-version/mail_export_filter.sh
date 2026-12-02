# Copias de una base (exportar-bd, copiar-bd, Docker): sin MAIL_TABLE (va a skip) y con lo que habia
# antes del correo de pruebas al final (mail_sql, que se añade al volcado). Usa query (el cliente)
function mail_export_filter() {
    local db=$1 rows
    rows=$(mail_db_rows "$db" "${query[@]}") || return 0
    grep -q "^T"$'\t'"$MAIL_TABLE"$'\t' <<< "$rows" || return 0
    skip+=(--ignore-table="$db.$MAIL_TABLE")
    mail_sql=$(python3 -I -c "$MAIL_DB_PY" copia <<< "$rows")
    return 0
}
