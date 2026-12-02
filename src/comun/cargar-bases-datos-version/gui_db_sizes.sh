# Tamaño de cada BBDD (datos e indices, de information_schema) de la version activa en marcha. Se
# guarda para enseñar tambien el de las demas versiones (sus carpetas de datos no se pueden leer sin
# sudo): Z|version de las BBDD|base|bytes|cuando se midio (segundos desde 1970). La cache se
# rehace en un fichero nuevo que sustituye al anterior (sin sed -i)
function gui_db_sizes() {
    local cache=$LOG_DIR/cache/bbdd-tamanos active owner out check now
    now=$(date +%s)
    mkdir -p -m 700 "$LOG_DIR/cache" || return 0
    active=$(active_dir)
    if [ -n "$active" ] && check=$(gui_db_check) && [[ "$check" == ok\|* ]]; then
        owner=$(db_cache_key "$active")
        out=$("${DB_SAFE[@]}" "$DB_CLIENT" -uroot -N -B -e "SELECT table_schema, SUM(data_length + index_length) FROM information_schema.tables GROUP BY table_schema" < /dev/null 2> /dev/null)
        if [ -n "$out" ] && valid_version_name "$owner"; then
            { [ -f "$cache" ] && awk -F'|' -v v="$owner" '$1 != v' "$cache"
              awk -F'\t' -v v="$owner" -v t="$now" '$1 ~ /^[A-Za-z0-9_-]+$/ && $2 ~ /^[0-9]+$/ { print v "|" $1 "|" $2 "|" t }' <<< "$out"
            } > "$cache.nuevo" && mv -f "$cache.nuevo" "$cache"
        fi
    fi
    [ -f "$cache" ] && grep -E '^[A-Za-z0-9._-]+\|[A-Za-z0-9_-]+\|[0-9]+\|[0-9]+$' "$cache" | sed 's/^/Z|/'
    return 0
}
