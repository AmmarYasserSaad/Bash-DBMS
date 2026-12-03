#!/bin/bash

DB_PATH="$HOME/DBMS/databases"
mkdir -p "$DB_PATH"
createDatabase()
{
    local name=""

    while [[ -z "$name" || -d "$HOME/DBMS/databases/$name" ]]; do
        read -rp "Enter database name: " name

        if [[ -z "$name" ]]; then
            echo "Error: Database name cannot be empty."

        elif [[ -d "$HOME/DBMS/databases/$name" ]]; then
            echo "Database '$name' already exists! Try another name."
            name=""

        else
            mkdir -p "$HOME/DBMS/databases/$name"
            echo "Database '$name' created successfully."
	    break
        fi
    done
}

listDatabases()
{
    if [[ -d "$DB_PATH" ]] && [[ -n "$(ls -A "$DB_PATH")" ]]; then
        ls "$DB_PATH"
    else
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

