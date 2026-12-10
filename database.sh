#!/bin/bash

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DB_PATH="$SCRIPT_DIR/databases"
mkdir -p "$DB_PATH"

pauseAfterMessage()
{
    if [[ -t 0 && -t 1 ]]; then
        sleep 1
    fi

    printf '\n'
}

pauseMenuOutput()
{
    local input

    if [[ -t 0 && -t 1 ]]; then
        printf '\nPress Enter to return...'
        IFS= read -r input || return 0
        printf '\n'
    fi
}

showInvalidInput()
{
    printf '%s\n' "$1"
    pauseAfterMessage
}

showReturnHint()
{
    if [[ -t 0 ]]; then
        printf '\nType |r and press Enter to return to the %s menu.\n' "$1" >&2
    fi
}

readMenuInput()
{
    local -n menu_input="$2"

    if ! read -rp "$1: " menu_input || [[ "$menu_input" == "|r" ]]; then
        printf 'Returning to the %s menu.\n\n' "$3"
        return 1
    fi
}

isValidDatabaseName()
{
    [[ "$1" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]
}

requireExistingDatabase()
{
    local name="$1"

    if ! isValidDatabaseName "$name"; then
        showInvalidInput "Invalid database name! Use letters, numbers, and underscores, starting with a letter or underscore."
        return 1
    fi

    if [[ ! -d "$DB_PATH/$name" ]]; then
        showInvalidInput "Database does not exist!"
        return 1
    fi
}

createDatabase()
{
    local name="${1-}"
    local interactive=false

    if (( $# == 0 )); then
        interactive=true
        showReturnHint main
    fi

    while true; do
        if [[ "$interactive" == true ]]; then
            readMenuInput "Enter database name" name main || return 1
        fi

        if [[ -z "$name" ]]; then
            showInvalidInput "Error: Database name cannot be empty."

        elif ! isValidDatabaseName "$name"; then
            showInvalidInput "Invalid database name! Use letters, numbers, and underscores, starting with a letter or underscore."

        elif [[ -d "$DB_PATH/$name" ]]; then
            showInvalidInput "Database '$name' already exists! Try another name."

        else
            break
        fi

        [[ "$interactive" == true ]] || return 1
    done

    if ! mkdir -- "$DB_PATH/$name"; then
        echo "Error: Could not create database '$name'."
        echo "Filesystem failure"
        return 1
    fi

    echo "Database '$name' created successfully."
    pauseAfterMessage
}

listDatabases()
{
    local found=false

    printf '\n'
    for db in "$DB_PATH"/*/; do
        if [[ -d "$db" ]]; then
            printf '%s\n' "$(basename "$db")"
            found=true
        fi
    done

    if [[ "$found" == false ]]; then
        echo "No databases found."
    fi
}

connectDatabase()
{
    local name

    showReturnHint main
    readMenuInput "Enter database name" name main || return 1
    requireExistingDatabase "$name" || return 1

    CURRENT_DB="$DB_PATH/$name"
    echo "Connected to '$name' successfully."
    pauseAfterMessage
    tableMenu "$CURRENT_DB"

    if [[ -t 1 && -n "${TERM:-}" && "${TERM:-}" != "dumb" ]]; then
        clear
    fi
}

dropDatabase()
{
    local name="${1-}"
    local confirm

    if (( $# == 0 )); then
        showReturnHint main
        readMenuInput "Enter database name to delete" name main || return 1
    fi

    requireExistingDatabase "$name" || return 1

    if (( $# == 0 )); then
        readMenuInput "Are you sure you want to delete '$name'? (y/n)" confirm main || return 1
        if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
            printf 'Deletion cancelled.\n\n'
            return 0
        fi
    fi

    if ! rm -r -- "$DB_PATH/$name"; then
        echo "Error: Could not delete database '$name'."
        echo "Filesystem failure"
        return 1
    fi

    if [[ "${TABLE_KEYS_DIR:-}" == "$DB_PATH/$name/"* ]]; then
        clearTableKeys
    fi
    echo "Database deleted successfully."
    pauseAfterMessage
}

