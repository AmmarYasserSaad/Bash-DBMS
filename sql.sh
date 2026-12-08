#!/bin/bash
# A deliberately small SQL-like interpreter for this educational file-based DBMS.
# Supported statements:
# CREATE DATABASE, DROP DATABASE, SHOW DATABASES, USE,
# CREATE TABLE, DROP TABLE, SHOW TABLES, INSERT, SELECT, DELETE, UPDATE.

SQL_CURRENT_DB=""

sqlTrim()
{
    local value="$1"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    REPLY="$value"
}

sqlUnquote()
{
    local value="$1"
    value="${value#\'}"; value="${value%\'}"
    value="${value#\"}"; value="${value%\"}"
    REPLY="$value"
}

sqlValidIdentifier()
{
    [[ "$1" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]
}

sqlRequireDatabase()
{
    if [[ -z "$SQL_CURRENT_DB" || ! -d "$DB_PATH/$SQL_CURRENT_DB" ]]; then
        echo "Error: Select a database first using USE database_name;"
        return 1
    fi
}

sqlCreateTable()
{
    local table="$1"; shift
    local definition col type marker
    local table_dir
    local -a definitions=("$@")
    local -a names=()
    local -a types=()
    local pk_count=0

    sqlRequireDatabase || return 1
    sqlValidIdentifier "$table" || { echo "Invalid table name."; return 1; }
    table_dir="$DB_PATH/$SQL_CURRENT_DB/$table"
    [[ ! -e "$table_dir" ]] || { echo "Table already exists."; return 1; }
    (( ${#definitions[@]} > 0 )) || { echo "No columns supplied."; return 1; }

    for definition in "${definitions[@]}"; do
        read -r col type marker <<< "$definition"
        sqlValidIdentifier "$col" || { echo "Invalid column: $col"; return 1; }
        [[ "$type" == "INT" || "$type" == "INTEGER" || "$type" == "STRING" || "$type" == "TEXT" ]] ||
            { echo "Unsupported datatype for '$col'."; return 1; }
        for existing in "${names[@]}"; do
            [[ "$existing" != "$col" ]] || { echo "Duplicate column '$col'."; return 1; }
        done
        names+=("$col")
        [[ "$type" == "INT" || "$type" == "INTEGER" ]] && types+=("int") || types+=("string")
        if [[ "$marker" == "PK" ]]; then ((pk_count++)); fi
    done

    (( pk_count == 1 )) || { echo "Define exactly one PRIMARY KEY."; return 1; }
    mkdir -- "$table_dir" || return 1
    : > "$table_dir/data"
    for ((i=0; i<${#names[@]}; i++)); do
        if [[ "${definitions[i]}" == *" PK" ]]; then
            printf '%s:%s:PK\n' "${names[i]}" "${types[i]}" >> "$table_dir/metadata"
        else
            printf '%s:%s\n' "${names[i]}" "${types[i]}" >> "$table_dir/metadata"
        fi
    done
    echo "Table '$table' created."
}

sqlInsert()
{
    local table="$1"; shift
    local value record=""
    local -a values=("$@")
    TABLE_DIR="$DB_PATH/$SQL_CURRENT_DB/$table"
    isTableDirectory "$TABLE_DIR" || { echo "Table does not exist."; return 1; }
    loadTableMetadata || return 1
    (( ${#values[@]} == ${#TABLE_COLUMNS[@]} )) ||
        { echo "Expected ${#TABLE_COLUMNS[@]} values, received ${#values[@]}."; return 1; }
    loadTableKeys || return 1
    for ((i=0; i<${#values[@]}; i++)); do
        validateValue "${values[i]}" "${TABLE_TYPES[i]}" || return 1
        [[ "${values[i]}" != *"|"* ]] || { echo "Values cannot contain |."; return 1; }
        if (( i == TABLE_PK_INDEX )); then
            key="${values[i]}"
            [[ "${TABLE_TYPES[i]}" != int ]] || normalizeIntegerKey key
            [[ -z "${TABLE_KEYS[$key]+x}" ]] || { echo "Duplicate primary key."; return 1; }
        fi
        (( i == 0 )) || record+="|"
        record+="${values[i]}"
    done
    printf '%s\n' "$record" >> "$TABLE_DIR/data" || return 1
    clearTableKeys
    echo "1 record inserted."
}

sqlUpdate()
{
    local table="$1" set_col="$2" new_value="$3" where_col="$4" where_value="$5"
    local set_index=-1 where_index=-1 line updated=0 temp_file
    local -a fields=()
    TABLE_DIR="$DB_PATH/$SQL_CURRENT_DB/$table"
    isTableDirectory "$TABLE_DIR" || { echo "Table does not exist."; return 1; }
    loadTableMetadata || return 1
    for ((i=0; i<${#TABLE_COLUMNS[@]}; i++)); do
        [[ "${TABLE_COLUMNS[i]}" == "$set_col" ]] && set_index=$i
        [[ "${TABLE_COLUMNS[i]}" == "$where_col" ]] && where_index=$i
    done
    (( set_index >= 0 && where_index >= 0 )) || { echo "Unknown column."; return 1; }
    validateValue "$new_value" "${TABLE_TYPES[set_index]}" || return 1
    validateValue "$where_value" "${TABLE_TYPES[where_index]}" || return 1
    (( set_index != TABLE_PK_INDEX )) || { echo "Updating the primary key is not supported."; return 1; }

    temp_file=$(mktemp -- "$TABLE_DIR/data.XXXXXX") || return 1
    while IFS= read -r line || [[ -n "$line" ]]; do
        IFS='|' read -r -a fields <<< "$line"
        if (( ${#fields[@]} == ${#TABLE_COLUMNS[@]} )) && [[ "${fields[where_index]}" == "$where_value" ]]; then
            fields[set_index]="$new_value"
            ((updated++))
            (IFS='|'; printf '%s\n' "${fields[*]}") >> "$temp_file"
        else
            printf '%s\n' "$line" >> "$temp_file"
        fi
    done < "$TABLE_DIR/data"
    mv -- "$temp_file" "$TABLE_DIR/data" || { rm -f "$temp_file"; return 1; }
    clearTableKeys
    printf '%s record(s) updated.\n' "$updated"
}

sqlExecute()
{
    local command="$1" name rest table cols def col type marker values where_col where_value set_col set_value
    local -a parts=() defs=() vals=()

    sqlTrim "$command"; command="$REPLY"
    command="${command%;}"
    sqlTrim "$command"; command="$REPLY"

    if [[ "$command" =~ ^([Ss][Hh][Oo][Ww])[[:space:]]+([Dd][Aa][Tt][Aa][Bb][Aa][Ss][Ee][Ss]|[Tt][Aa][Bb][Ll][Ee][Ss])$ ]]; then
        if [[ "${BASH_REMATCH[2],,}" == databases ]]; then listDatabases; else sqlRequireDatabase && listTables "$DB_PATH/$SQL_CURRENT_DB"; fi
    elif [[ "$command" =~ ^[Cc][Rr][Ee][Aa][Tt][Ee][[:space:]]+[Dd][Aa][Tt][Aa][Bb][Aa][Ss][Ee][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)$ ]]; then
        name="${BASH_REMATCH[1]}"
        [[ ! -d "$DB_PATH/$name" ]] || { echo "Database already exists."; return 1; }
        mkdir -p -- "$DB_PATH/$name" && echo "Database '$name' created."
    elif [[ "$command" =~ ^[Dd][Rr][Oo][Pp][[:space:]]+[Dd][Aa][Tt][Aa][Bb][Aa][Ss][Ee][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)$ ]]; then
        name="${BASH_REMATCH[1]}"
        [[ -d "$DB_PATH/$name" ]] || { echo "Database does not exist."; return 1; }
        rm -r -- "$DB_PATH/$name" && { [[ "$SQL_CURRENT_DB" != "$name" ]] || SQL_CURRENT_DB=""; echo "Database dropped."; }
    elif [[ "$command" =~ ^[Uu][Ss][Ee][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)$ ]]; then
        name="${BASH_REMATCH[1]}"
        [[ -d "$DB_PATH/$name" ]] || { echo "Database does not exist."; return 1; }
        SQL_CURRENT_DB="$name"; echo "Using database '$name'."
    elif [[ "$command" =~ ^[Cc][Rr][Ee][Aa][Tt][Ee][[:space:]]+[Tt][Aa][Bb][Ll][Ee][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)[[:space:]]*\((.*)\)$ ]]; then
        table="${BASH_REMATCH[1]}"; cols="${BASH_REMATCH[2]}"
        IFS=',' read -r -a parts <<< "$cols"
        for def in "${parts[@]}"; do
            read -r col type marker extra <<< "$def"
            col="${col//[[:space:]]/}"
            type="${type^^}"
            marker=""
            [[ "${def^^}" == *"PRIMARY KEY"* ]] && marker="PK"
            defs+=("$col $type $marker")
        done
        sqlCreateTable "$table" "${defs[@]}"
    elif [[ "$command" =~ ^[Dd][Rr][Oo][Pp][[:space:]]+[Tt][Aa][Bb][Ll][Ee][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)$ ]]; then
        sqlRequireDatabase || return 1
        table="${BASH_REMATCH[1]}"
        TABLE_DIR="$DB_PATH/$SQL_CURRENT_DB/$table"
        isTableDirectory "$TABLE_DIR" || { echo "Table does not exist."; return 1; }
        rm -r -- "$TABLE_DIR" && echo "Table dropped."
    elif [[ "$command" =~ ^[Ii][Nn][Ss][Ee][Rr][Tt][[:space:]]+[Ii][Nn][Tt][Oo][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)[[:space:]]+[Vv][Aa][Ll][Uu][Ee][Ss][[:space:]]*\((.*)\)$ ]]; then
        table="${BASH_REMATCH[1]}"; values="${BASH_REMATCH[2]}"
        IFS=',' read -r -a parts <<< "$values"
        for value in "${parts[@]}"; do
            sqlTrim "$value"; value="$REPLY"; sqlUnquote "$value"; vals+=("$REPLY")
        done
        sqlRequireDatabase && sqlInsert "$table" "${vals[@]}"
    elif [[ "$command" =~ ^[Ss][Ee][Ll][Ee][Cc][Tt][[:space:]]+\*[[:space:]]+[Ff][Rr][Oo][Mm][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)([[:space:]]+[Ww][Hh][Ee][Rr][Ee][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)[[:space:]]*=[[:space:]]*(.*))?$ ]]; then
        table="${BASH_REMATCH[1]}"; where_col="${BASH_REMATCH[3]}"; where_value="${BASH_REMATCH[4]}"
        sqlRequireDatabase || return 1
        if [[ -n "$where_col" ]]; then sqlUnquote "$where_value"; selectRecord "$DB_PATH/$SQL_CURRENT_DB" "$table" "$where_col" "$REPLY"
        else selectRecord "$DB_PATH/$SQL_CURRENT_DB" "$table"
        fi
    elif [[ "$command" =~ ^[Dd][Ee][Ll][Ee][Tt][Ee][[:space:]]+[Ff][Rr][Oo][Mm][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)([[:space:]]+[Ww][Hh][Ee][Rr][Ee][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)[[:space:]]*=[[:space:]]*(.*))?$ ]]; then
        table="${BASH_REMATCH[1]}"; where_col="${BASH_REMATCH[3]}"; where_value="${BASH_REMATCH[4]}"
        sqlRequireDatabase || return 1
        if [[ -n "$where_col" ]]; then sqlUnquote "$where_value"; deleteRecord "$DB_PATH/$SQL_CURRENT_DB" "$table" where "$where_col" "$REPLY"
        else deleteRecord "$DB_PATH/$SQL_CURRENT_DB" "$table" all
        fi
    elif [[ "$command" =~ ^[Uu][Pp][Dd][Aa][Tt][Ee][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)[[:space:]]+[Ss][Ee][Tt][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)[[:space:]]*=[[:space:]]*([^[:space:]]+)[[:space:]]+[Ww][Hh][Ee][Rr][Ee][[:space:]]+([a-zA-Z_][a-zA-Z0-9_]*)[[:space:]]*=[[:space:]]*(.*)$ ]]; then
        table="${BASH_REMATCH[1]}"; set_col="${BASH_REMATCH[2]}"; set_value="${BASH_REMATCH[3]}"
        where_col="${BASH_REMATCH[4]}"; where_value="${BASH_REMATCH[5]}"
        sqlUnquote "$set_value"; set_value="$REPLY"; sqlUnquote "$where_value"; where_value="$REPLY"
        sqlRequireDatabase && sqlUpdate "$table" "$set_col" "$set_value" "$where_col" "$where_value"
    elif [[ -z "$command" ]]; then
        return 0
    else
        echo "Syntax error or unsupported SQL command."
        return 2
    fi
}

sqlMode()
{
    local command
    echo "SQL Mode (type EXIT to return to mode selection)."
    echo "Current SQL commands: CREATE/DROP DATABASE, SHOW DATABASES, USE,"
    echo "CREATE/DROP TABLE, SHOW TABLES, INSERT, SELECT, DELETE, UPDATE."
    while true; do
        if [[ -n "$SQL_CURRENT_DB" ]]; then
            read -r -e -p "sql[$SQL_CURRENT_DB]> " command || break
        else
            read -r -e -p "sql> " command || break
        fi
        [[ "${command^^}" != "EXIT" ]] || break
        sqlExecute "$command"
    done
}
