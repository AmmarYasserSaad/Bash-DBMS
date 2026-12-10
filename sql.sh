#!/bin/bash
# A deliberately small SQL-like interpreter for this educational file-based DBMS.
# Supported statements:
# CREATE DATABASE, DROP DATABASE, SHOW DATABASES, USE,
# CREATE TABLE, DROP TABLE, SHOW TABLES, INSERT, SELECT, DELETE, UPDATE.

SQL_CURRENT_DB=""
SQL_IDENTIFIER='[a-zA-Z_][a-zA-Z0-9_]*'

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

# Match SQL keywords without changing the case of captured identifiers and values.
sqlMatch()
{
    if shopt -q nocasematch; then
        [[ "$1" =~ $2 ]]
        return
    fi

    local result=0
    shopt -s nocasematch
    [[ "$1" =~ $2 ]] || result=$?
    shopt -u nocasematch
    return "$result"
}

sqlSyntaxError()
{
    showInvalidInput "Syntax error or unsupported SQL command."
    return 2
}

sqlRequireDatabase()
{
    if [[ -z "$SQL_CURRENT_DB" || ! -d "$DB_PATH/$SQL_CURRENT_DB" ]]; then
        showInvalidInput "Error: Select a database first using USE database_name;"
        return 1
    fi
}

sqlParseCreate()
{
    local arguments="$1" definition column type marker
    local -a parts=() schema=()

    if sqlMatch "$arguments" "^DATABASE[[:space:]]+($SQL_IDENTIFIER)$"; then
        createDatabase "${BASH_REMATCH[1]}"
        return
    fi
    sqlMatch "$arguments" "^TABLE[[:space:]]+($SQL_IDENTIFIER)[[:space:]]*\((.*)\)$" ||
        { sqlSyntaxError; return; }
    local table="${BASH_REMATCH[1]}" columns="${BASH_REMATCH[2]}"
    sqlRequireDatabase || return 1

    IFS=',' read -r -a parts <<< "$columns"
    for definition in "${parts[@]}"; do
        sqlTrim "$definition"
        sqlMatch "$REPLY" "^($SQL_IDENTIFIER)[[:space:]]+([[:alpha:]]+)([[:space:]]+PRIMARY[[:space:]]+KEY)?$" ||
            { sqlSyntaxError; return; }
        column="${BASH_REMATCH[1]}"
        type="${BASH_REMATCH[2],,}"
        marker="${BASH_REMATCH[3]}"
        case "$type" in
            int|integer) type=int ;;
            string|text) type=string ;;
            *) showInvalidInput "Unsupported datatype for '$column'."; return 1 ;;
        esac
        if [[ -n "$marker" ]]; then
            type+=":PK"
        fi
        schema+=("$column:$type")
    done

    createTableWithSchema "$DB_PATH/$SQL_CURRENT_DB" "$table" "${schema[@]}" || return 1
    echo "Table '$table' created."
    pauseAfterMessage
}

sqlParseDrop()
{
    sqlMatch "$1" "^(DATABASE|TABLE)[[:space:]]+($SQL_IDENTIFIER)$" || { sqlSyntaxError; return; }
    local object="${BASH_REMATCH[1]^^}" name="${BASH_REMATCH[2]}"
    if [[ "$object" == DATABASE ]]; then
        dropDatabase "$name" || return 1
        if [[ "$SQL_CURRENT_DB" == "$name" ]]; then
            SQL_CURRENT_DB=""
        fi
    else
        sqlRequireDatabase || return 1
        dropTable "$DB_PATH/$SQL_CURRENT_DB" "$name"
    fi
}

sqlParseInsert()
{
    local value
    local -a parts=() fields=()

    sqlMatch "$1" "^INTO[[:space:]]+($SQL_IDENTIFIER)[[:space:]]+VALUES[[:space:]]*\((.*)\)$" ||
        { sqlSyntaxError; return; }
    local table="${BASH_REMATCH[1]}" values="${BASH_REMATCH[2]}"
    sqlRequireDatabase || return 1

    IFS=',' read -r -a parts <<< "$values"
    for value in "${parts[@]}"; do
        sqlTrim "$value"
        sqlUnquote "$REPLY"
        fields+=("$REPLY")
    done
    insertRecord "$DB_PATH/$SQL_CURRENT_DB" "$table" "${fields[@]}"
}

# SELECT and DELETE share the optional WHERE grammar.
# The regex captures the table and column. REPLY holds the unquoted value.
sqlParseTableFilter()
{
    local arguments="$1" prefix="$2"
    local where="[[:space:]]+WHERE[[:space:]]+($SQL_IDENTIFIER)[[:space:]]*=[[:space:]]*(.*)"
    sqlMatch "$arguments" "^$prefix[[:space:]]+($SQL_IDENTIFIER)($where)?$" ||
        { sqlSyntaxError; return; }
    sqlUnquote "${BASH_REMATCH[4]}"
    sqlRequireDatabase
}

sqlParseSelect()
{
    sqlParseTableFilter "$1" '\*[[:space:]]+FROM' || return
    selectRecord "$DB_PATH/$SQL_CURRENT_DB" "${BASH_REMATCH[1]}" "${BASH_REMATCH[3]}" "$REPLY" &&
        printf '\n'
}

sqlParseUpdate()
{
    local assignment="($SQL_IDENTIFIER)[[:space:]]*=[[:space:]]*"

    sqlMatch "$1" "^($SQL_IDENTIFIER)[[:space:]]+SET[[:space:]]+${assignment}([^[:space:]]+)[[:space:]]+WHERE[[:space:]]+${assignment}(.*)$" ||
        { sqlSyntaxError; return; }
    local table="${BASH_REMATCH[1]}" set_column="${BASH_REMATCH[2]}" new_value="${BASH_REMATCH[3]}"
    local condition_column="${BASH_REMATCH[4]}" condition_value="${BASH_REMATCH[5]}"
    sqlRequireDatabase || return 1

    sqlUnquote "$new_value"
    new_value="$REPLY"
    sqlUnquote "$condition_value"
    updateRecordsWhere "$DB_PATH/$SQL_CURRENT_DB" "$table" "$set_column" "$new_value" "$condition_column" "$REPLY"
}

sqlParseDelete()
{
    sqlParseTableFilter "$1" FROM || return
    local table="${BASH_REMATCH[1]}" column="${BASH_REMATCH[3]}"

    if [[ -n "$column" ]]; then
        deleteRecord "$DB_PATH/$SQL_CURRENT_DB" "$table" where "$column" "$REPLY"
    else
        deleteRecord "$DB_PATH/$SQL_CURRENT_DB" "$table" all
    fi
}

sqlParseUse()
{
    local name="$1"

    requireExistingDatabase "$name" || return 1
    SQL_CURRENT_DB="$name"
    echo "Using database '$name'."
    pauseAfterMessage
}

sqlParseShow()
{
    case "${1^^}" in
        DATABASES) listDatabases ;;
        TABLES) sqlRequireDatabase && listTables "$DB_PATH/$SQL_CURRENT_DB" ;;
        *) sqlSyntaxError; return ;;
    esac && printf '\n'
}

sqlExecute()
{
    local command verb arguments

    sqlTrim "$1"
    command="${REPLY%;}"
    verb="${command%%[[:space:]]*}"
    sqlTrim "${command#"$verb"}"
    arguments="$REPLY"

    case "${verb^^}" in
        CREATE) sqlParseCreate "$arguments" ;;
        DROP)   sqlParseDrop "$arguments" ;;
        INSERT) sqlParseInsert "$arguments" ;;
        SELECT) sqlParseSelect "$arguments" ;;
        UPDATE) sqlParseUpdate "$arguments" ;;
        DELETE) sqlParseDelete "$arguments" ;;
        USE)    sqlParseUse "$arguments" ;;
        SHOW)   sqlParseShow "$arguments" ;;
        "")     return 0 ;;
        *)      sqlSyntaxError ;;
    esac
}

sqlMode()
{
    local command
    echo "SQL Mode (type EXIT to return to mode selection)."
    echo "Current SQL commands: CREATE/DROP DATABASE, SHOW DATABASES, USE,"
    echo "CREATE/DROP TABLE, SHOW TABLES, INSERT, SELECT, DELETE, UPDATE."
    printf '\n'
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
