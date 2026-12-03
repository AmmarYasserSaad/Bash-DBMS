#!/bin/bash

tableMenu()
{
local current_db="$1"
PS3="Enter your choice: "

    while true
    do
    COLUMNS=1

        select choice in "Create Table" "List Tables" "Drop Table" "Insert into Table" "Select From Table" "Delete From Table" "Update Table" "Exit"
        do
            case $REPLY in

                1)
                    createTable "$current_db"
                    break
                    ;;

                2)
                    listTables "$current_db"
                    break
                    ;;
		3)
                    dropTable "$current_db"
                    break
                    ;;

                4)
                    insertRecord 
                    break
                    ;;

                5)
                    selectRecord
                    break
                    ;;
		6)
                    deleteRecord
                    break
                    ;;
		7)
                    updateRecord
                    break
                    ;;
		8)
                    echo "Goodbye"
                    return
                    ;;
		*)
                    echo "Invalid choice!"
                    break
                    ;;


            esac
        done
    done
}


createTable()
{
    local current_db="$1"
    local table_name
    local num_columns
    local col_name
    local datatype
    local pk_choice
    local table_dir
    local duplicate
    local existing_col

    local -a columns=()
    local -a types=()

    # 1. Validate database path
    if [[ -z "$current_db" || ! -d "$current_db" ]]; then
        echo "Error: Database does not exist!"
        return 1
    fi

    # 2. Get table name
    while true; do
        read -rp "Enter table name: " table_name

        if [[ ! "$table_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
            echo "Invalid table name! Use letters, numbers, and underscores."

        elif [[ -e "$current_db/$table_name" ]]; then
            echo "Table already exists! Try another name."

        else
            break
        fi
    done

    # 3. Get number of columns
    while true; do
        read -rp "Enter number of columns: " num_columns

        if [[ "$num_columns" =~ ^[1-9][0-9]*$ ]]; then
            break
        else
            echo "Please enter a valid positive number."
        fi
    done

    # 4. Get column names and datatypes
    for ((i = 1; i <= num_columns; i++)); do

        # Get column name
        while true; do
            read -rp "Enter column $i name: " col_name

            if [[ ! "$col_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
                echo "Invalid column name!"
                continue
            fi

            # Check duplicate column names
            duplicate=false

            for existing_col in "${columns[@]}"; do
                if [[ "$existing_col" == "$col_name" ]]; then
                    duplicate=true
                    break
                fi
            done

            if [[ "$duplicate" == true ]]; then
                echo "Column already exists! Try another name."
            else
                break
            fi
        done

        columns+=("$col_name")

        # Get datatype
        while true; do
            echo
            echo "Choose datatype for '$col_name':"
            echo "1. int"
            echo "2. string"

            read -rp "Your choice: " datatype

            case "$datatype" in
                1)
                    types+=("int")
                    break
                    ;;
                2)
                    types+=("string")
                    break
                    ;;
                *)
                    echo "Invalid datatype choice!"
                    ;;
            esac
        done
    done

    # 5. Choose primary key
    echo
    echo "Available columns:"

    for ((i = 0; i < num_columns; i++)); do
        echo "$((i + 1)). ${columns[i]} (${types[i]})"
    done

    while true; do
        read -rp "Choose primary key column number: " pk_choice

        if [[ "$pk_choice" =~ ^[1-9][0-9]*$ ]] &&
           (( pk_choice >= 1 && pk_choice <= num_columns )); then
            break
        else
            echo "Invalid choice! Choose a number between 1 and $num_columns."
        fi
    done

    # 6. Create table directory
    table_dir="$current_db/$table_name"

    if ! mkdir -- "$table_dir"; then
        echo "Error: Could not create table directory!"
        return 1
    fi

    # 7. Create metadata and data files
    if ! touch "$table_dir/metadata" "$table_dir/data"; then
        echo "Error: Could not create table files!"
        rm -r -- "$table_dir"
        return 1
    fi

    # 8. Write metadata
    for ((i = 0; i < num_columns; i++)); do

        if (( i + 1 == pk_choice )); then
            printf '%s:%s:PK\n' "${columns[i]}" "${types[i]}" >> "$table_dir/metadata"
        else
            printf '%s:%s\n' "${columns[i]}" "${types[i]}" >> "$table_dir/metadata"
        fi

    done

    echo
    echo "Table '$table_name' created successfully!"
    echo "Primary key: ${columns[pk_choice-1]}"
}
