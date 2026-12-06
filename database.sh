#!/bin/bash

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DB_PATH="$SCRIPT_DIR/databases"
mkdir -p "$DB_PATH"

isValidDatabaseName()
{
    [[ "$1" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]
}

createDatabase()
{
    local name=""

    while [[ -z "$name" || -d "$DB_PATH/$name" ]]; do
        read -rp "Enter database name: " name

        if [[ -z "$name" ]]; then
            echo "Error: Database name cannot be empty."

        elif ! isValidDatabaseName "$name"; then
            echo "Invalid database name! Use letters, numbers, and underscores, starting with a letter or underscore."
            name=""

        elif [[ -d "$DB_PATH/$name" ]]; then
            echo "Database '$name' already exists! Try another name."
            name=""

        else
            if mkdir -p -- "$DB_PATH/$name"; then
                echo "Database '$name' created successfully."
            else
                echo "Error: Could not create database '$name'."
                echo "Filesystem failure"
                return 1
            fi
	    break
        fi
    done
}

listDatabases()
{
    local found=false

    for db in "$DB_PATH"/*/; do
        if [[ -d "$db" ]]; then
            echo "$(basename "$db")"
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

    read -rp "Enter database name: " name

    if ! isValidDatabaseName "$name"; then
        echo "Invalid database name! Use letters, numbers, and underscores, starting with a letter or underscore."
        return 1
    fi

    if [[ -d "$DB_PATH/$name" ]]; then
        CURRENT_DB="$DB_PATH/$name"
        echo "Connected to '$name' successfully."
        tableMenu "$CURRENT_DB"

        if [[ -t 1 && -n "${TERM:-}" && "${TERM:-}" != "dumb" ]]; then
            clear
        fi
    else
        echo "Database does not exist!"
    fi
}

dropDatabase()
{
    local name

    read -rp "Enter database name to delete: " name

    if ! isValidDatabaseName "$name"; then
        echo "Invalid database name! Use letters, numbers, and underscores, starting with a letter or underscore."
        return 1
    fi

    if [[ -d "$DB_PATH/$name" ]]; then
        read -rp "Are you sure you want to delete '$name'? (y/n): " confirm

        if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then
            if rm -r -- "$DB_PATH/$name"; then
                echo "Database deleted successfully."
            else
                echo "Error: Could not delete database '$name'."
                echo "Filesystem failure"
                return 1
            fi
        else
            echo "Deletion cancelled."
        fi
    else
        echo "Database does not exist!"
    fi
}

