#!/bin/bash

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DB_PATH="$SCRIPT_DIR/databases"
mkdir -p "$DB_PATH"
createDatabase()
{
    local name=""

    while [[ -z "$name" || -d "$DB_PATH/$name" ]]; do
        read -rp "Enter database name: " name

        if [[ -z "$name" ]]; then
            echo "Error: Database name cannot be empty."

        elif [[ -d "$DB_PATH/$name" ]]; then
            echo "Database '$name' already exists! Try another name."
            name=""

        else
            mkdir -p "$DB_PATH/$name"
            echo "Database '$name' created successfully."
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

    if [[ -d "$DB_PATH/$name" ]]; then
        CURRENT_DB="$DB_PATH/$name"
        echo "Connected to '$name' successfully."
        tableMenu "$CURRENT_DB"
    else
        echo "Database does not exist!"
    fi
}

dropDatabase()
{
    local name

    read -rp "Enter database name to delete: " name

    if [[ -d "$DB_PATH/$name" ]]; then
        read -rp "Are you sure you want to delete '$name'? (y/n): " confirm

        if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then
            rm -r -- "$DB_PATH/$name"
            echo "Database deleted successfully."
        else
            echo "Deletion cancelled."
        fi
    else
        echo "Database does not exist!"
    fi
}

