#!/bin/bash

pauseTableOutput()
{
    local input

    if [[ -t 0 && -t 1 ]]; then
        printf '\nPress Enter to return...'
        IFS= read -r input || return 0
    fi
}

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
                    pauseTableOutput
                    break
                    ;;
		3)
                    dropTable "$current_db"
                    break
                    ;;

                4)
                    insertRecord "$current_db"
                    break
                    ;;

                5)
                    selectRecord "$current_db"
                    pauseTableOutput
                    break
                    ;;
		6)
                    deleteRecord "$current_db"
                    break
                    ;;
		7)
                    updateRecord "$current_db"
                    break
                    ;;
		8)
                    clearTableKeys
                    echo "Disconnected."
                    if [[ -t 0 && -t 1 ]]; then
                        sleep 3
                    fi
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
    local metadata_line

    for ((i = 0; i < num_columns; i++)); do
        metadata_line="${columns[i]}:${types[i]}"

        if (( i + 1 == pk_choice )); then
            metadata_line+=":PK"
        fi

        if ! printf '%s\n' "$metadata_line" >> "$table_dir/metadata"; then
            echo "Error: Could not write table metadata!"
            echo "Filesystem failure"

            if ! rm -r -- "$table_dir"; then
                echo "Error: Could not remove the incomplete table!"
            fi

            return 1
        fi
    done

    echo
    echo "Table '$table_name' created successfully!"
    echo "Primary key: ${columns[pk_choice-1]}"
}

isTableDirectory()
{
    local table_dir="$1"

    [[ -d "$table_dir" &&
       -f "$table_dir/metadata" &&
       -f "$table_dir/data" ]]
}

listTables()
{
    local current_db="$1"
    local table_dir
    local found=false

    if [[ ! -d "$current_db" ]]; then
        echo "Error: Database does not exist!"
        return 1
    fi

    echo "Tables in database:"

    for table_dir in "$current_db"/*; do

        if isTableDirectory "$table_dir"; then
            echo "- $(basename "$table_dir")"
            found=true
        fi

    done

    if [[ "$found" == false ]]; then
        echo "No tables found!"
    fi
}

dropTable()
{
    local current_db="$1"
    local table_name
    local confirm

    if [[ ! -d "$current_db" ]]; then
        echo "Error: Database does not exist!"
        return 1
    fi

    read -rp "Enter table name to delete: " table_name

    if [[ ! "$table_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
        echo "Invalid table name!"
        return 1
    fi

    if ! isTableDirectory "$current_db/$table_name"; then
        echo "Table does not exist or is incomplete!"
        return 1
    fi

    read -rp "Are you sure you want to delete '$table_name'? (y/n): " confirm

    if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then

        if rm -r -- "$current_db/$table_name"; then
            if [[ "$TABLE_KEYS_DIR" == "$current_db/$table_name" ]]; then
                clearTableKeys
            fi
            echo "Table '$table_name' deleted successfully."
        else
            echo "Error: Could not delete table!"
            return 1
        fi

    else
        echo "Deletion cancelled."
    fi
}

# Global variables used by table operations
TABLE_DIR=""
TABLE_COLUMNS=()
TABLE_TYPES=()
TABLE_PK_INDEX=-1
declare -A TABLE_KEYS=()
TABLE_KEYS_DIR=""


# Get table directory
getTable()
{
    local current_db="$1"
    local table_name

    if [[ ! -d "$current_db" ]]; then
        echo "Database does not exist!"
        return 1
    fi

    read -rp "Enter table name: " table_name

    if [[ ! "$table_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
        echo "Invalid table name!"
        return 1
    fi

    TABLE_DIR="$current_db/$table_name"

    if ! isTableDirectory "$TABLE_DIR"; then
        echo "Table does not exist or is incomplete!"
        TABLE_DIR=""
        return 1
    fi
}


# Load table metadata
loadTableMetadata()
{
    local line
    local col
    local type
    local marker
    local extra
    local found_duplicate
    local existing
    local count=0

    TABLE_COLUMNS=()
    TABLE_TYPES=()
    TABLE_PK_INDEX=-1

    while IFS=: read -r col type marker extra || [[ -n "$col$type$marker$extra" ]]; do

        if [[ -z "$col" || -n "$extra" ]]; then
            echo "Invalid metadata format!"
            return 1
        fi

        if [[ ! "$col" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
            echo "Invalid column name in metadata!"
            return 1
        fi

        if [[ "$type" != "int" && "$type" != "string" ]]; then
            echo "Invalid datatype in metadata!"
            return 1
        fi

        if [[ -n "$marker" && "$marker" != "PK" ]]; then
            echo "Invalid primary key definition!"
            return 1
        fi

        found_duplicate=false

        for existing in "${TABLE_COLUMNS[@]}"; do
            if [[ "$existing" == "$col" ]]; then
                found_duplicate=true
                break
            fi
        done

        if [[ "$found_duplicate" == true ]]; then
            echo "Duplicate column in metadata!"
            return 1
        fi

        TABLE_COLUMNS+=("$col")
        TABLE_TYPES+=("$type")

        if [[ "$marker" == "PK" ]]; then
            if (( TABLE_PK_INDEX != -1 )); then
                echo "Multiple primary keys found!"
                return 1
            fi

            TABLE_PK_INDEX=$count
        fi

        ((count++))

    done < "$TABLE_DIR/metadata"

    if (( count == 0 || TABLE_PK_INDEX == -1 )); then
        echo "Invalid metadata: columns or primary key missing!"
        return 1
    fi
}


# Validate value according to datatype
validateValue()
{
    local value="$1"
    local datatype="$2"

    if [[ -z "$value" ]]; then
        echo "Value cannot be empty!"
        return 1
    fi

    case "$datatype" in
        int)
            if [[ ! "$value" =~ ^-?[0-9]+$ ]]; then
                echo "Invalid integer! Please enter a valid number."
                return 1
            fi
            ;;
        string)
            if [[ "$value" == *"|"* ]]; then
                echo "String cannot contain | character!"
                return 1
            fi
            ;;
        *)
            echo "Unsupported datatype!"
            return 1
            ;;
    esac

    return 0
}


normalizeIntegerKey()
{
    local -n key_ref="$1"
    local digits="${key_ref#-}"
    local sign=""

    if [[ "$key_ref" == -* ]]; then
        sign="-"
    fi

    # Remove the leading zeros without converting the key to a Bash integer.
    digits="${digits#"${digits%%[!0]*}"}"

    if [[ -z "$digits" ]]; then
        key_ref="0"
    else
        key_ref="$sign$digits"
    fi
}


clearTableKeys()
{
    TABLE_KEYS=()
    TABLE_KEYS_DIR=""
}


loadTableKeys()
{
    local line
    local key
    local datatype="${TABLE_TYPES[TABLE_PK_INDEX]}"
    local -a fields=()

    if [[ "$TABLE_KEYS_DIR" == "$TABLE_DIR" ]]; then
        return 0
    fi

    clearTableKeys

    while IFS= read -r line || [[ -n "$line" ]]; do
        IFS='|' read -r -a fields <<< "$line"

        if (( ${#fields[@]} != ${#TABLE_COLUMNS[@]} )); then
            continue
        fi

        key="${fields[TABLE_PK_INDEX]}"
        validateValue "$key" "$datatype" || return 1

        if [[ "$datatype" == "int" ]]; then
            normalizeIntegerKey key
        fi

        if [[ -n "${TABLE_KEYS[$key]+present}" ]]; then
            echo "Error: Duplicate primary key in existing data: $key"
            return 1
        fi

        TABLE_KEYS["$key"]=1
    done < "$TABLE_DIR/data" || {
        echo "Error: Could not read table data!"
        echo "Filesystem failure"
        return 1
    }

    TABLE_KEYS_DIR="$TABLE_DIR"
}


# Find the exact key used to identify a row for update or delete.
primaryKeyExists()
{
    local pk_value="$1"
    local line
    local -a fields

    while IFS= read -r line || [[ -n "$line" ]]; do
        IFS='|' read -r -a fields <<< "$line"

        if (( ${#fields[@]} == ${#TABLE_COLUMNS[@]} )) &&
           [[ "${fields[TABLE_PK_INDEX]}" == "$pk_value" ]]; then
            return 0
        fi
    done < "$TABLE_DIR/data"

    return 1
}

insertRecord()
{
    local current_db="$1"
    local value
    local record=""
    local pk_value

    local -a values=()

    # Get table
    if ! getTable "$current_db"; then
        return 1
    fi

    # Load metadata
    if ! loadTableMetadata; then
        return 1
    fi

    if ! loadTableKeys; then
        return 1
    fi

    echo
    echo "Insert new record into table"

    # Get values for all columns
    for ((i = 0; i < ${#TABLE_COLUMNS[@]}; i++)); do

        while true; do

            read -rp "Enter ${TABLE_COLUMNS[i]} (${TABLE_TYPES[i]}): " value

            if ! validateValue "$value" "${TABLE_TYPES[i]}"; then
                continue
            fi

            # Check primary key
            if (( i == TABLE_PK_INDEX )); then

                if [[ "${TABLE_TYPES[i]}" == "int" ]]; then
                    normalizeIntegerKey value
                fi

                if [[ -n "${TABLE_KEYS[$value]+present}" ]]; then
                    echo "Error: Primary key already exists!"
                    continue
                fi

                pk_value="$value"
            fi

            values+=("$value")
            break

        done
    done

    # Build record
    for ((i = 0; i < ${#values[@]}; i++)); do

        if (( i > 0 )); then
            record+="|"
        fi

        record+="${values[i]}"

    done

    # Save record
    if printf '%s\n' "$record" >> "$TABLE_DIR/data"; then
        TABLE_KEYS["$pk_value"]=1
        echo "Record inserted successfully!"
    else
        clearTableKeys
        echo "Error inserting record!"
        return 1
    fi
}

selectRecord()
{
    local current_db="$1"
    local line
    local -a fields

    if ! getTable "$current_db"; then
        return 1
    fi

    if ! loadTableMetadata; then
        return 1
    fi

    if [[ ! -s "$TABLE_DIR/data" ]]; then
        echo "Table is empty!"
        return 0
    fi

    echo

    # Print table separator
    for ((i = 0; i < ${#TABLE_COLUMNS[@]}; i++)); do
        printf "+----------------------"
    done
    printf "+\n"

    # Print column names
    for col in "${TABLE_COLUMNS[@]}"; do
        printf "| %-20s " "$col"
    done
    printf "|\n"

    # Print separator
    for ((i = 0; i < ${#TABLE_COLUMNS[@]}; i++)); do
        printf "+----------------------"
    done
    printf "+\n"

    # Print records
    while IFS= read -r line || [[ -n "$line" ]]; do

        IFS='|' read -r -a fields <<< "$line"

        if (( ${#fields[@]} != ${#TABLE_COLUMNS[@]} )); then
            echo "Warning: Invalid record found, skipping it." >&2
            continue
        fi

        for value in "${fields[@]}"; do
            printf "| %-20s " "$value"
        done

        printf "|\n"

    done < "$TABLE_DIR/data"

    # Final separator
    for ((i = 0; i < ${#TABLE_COLUMNS[@]}; i++)); do
        printf "+----------------------"
    done
    printf "+\n"
}

deleteRecord()
{
    local current_db="$1"
    local pk_value
    local line
    local temp_file
    local deleted=false

    local -a fields=()

    if ! getTable "$current_db"; then
        return 1
    fi

    if ! loadTableMetadata; then
        return 1
    fi

    # Get primary key value
    while true; do
        read -rp "Enter ${TABLE_COLUMNS[TABLE_PK_INDEX]} to delete: " pk_value

        if validateValue "$pk_value" "${TABLE_TYPES[TABLE_PK_INDEX]}"; then
            break
        fi
    done

    # Check if primary key exists
    if ! primaryKeyExists "$pk_value"; then
        echo "Record not found!"
        return 1
    fi

    # Create temporary file
    temp_file=$(mktemp "$TABLE_DIR/data.XXXXXX") || {
        echo "Could not create temporary file!"
        return 1
    }

    # Copy all records except the selected one
    while IFS= read -r line || [[ -n "$line" ]]; do

        IFS='|' read -r -a fields <<< "$line"

        if (( ${#fields[@]} == ${#TABLE_COLUMNS[@]} )) &&
           [[ "${fields[TABLE_PK_INDEX]}" == "$pk_value" ]]; then

            deleted=true
            continue
        fi

        printf '%s\n' "$line" >> "$temp_file"

    done < "$TABLE_DIR/data"

    # Replace old data file
    if mv -- "$temp_file" "$TABLE_DIR/data"; then
        if [[ "$TABLE_KEYS_DIR" == "$TABLE_DIR" ]]; then
            clearTableKeys
        fi
        if [[ "$deleted" == true ]]; then
            echo "Record deleted successfully!"
        fi
    else
        rm -f -- "$temp_file"
        echo "Error deleting record!"
        return 1
    fi
}

updateRecord()
{
    local current_db="$1"
    local pk_value
    local col_choice
    local new_value
    local line
    local temp_file
    local updated=false
    local col_index

    local -a fields=()

    if ! getTable "$current_db"; then
        return 1
    fi

    if ! loadTableMetadata; then
        return 1
    fi

    # Get primary key value
    while true; do
        read -rp "Enter ${TABLE_COLUMNS[TABLE_PK_INDEX]} of record to update: " pk_value

        if validateValue "$pk_value" "${TABLE_TYPES[TABLE_PK_INDEX]}"; then
            break
        fi
    done

    # Check if record exists
    if ! primaryKeyExists "$pk_value"; then
        echo "Record not found!"
        return 1
    fi

    # Display columns except primary key
    echo
    echo "Available columns to update:"

    local option=0
    local -a editable_columns=()

    for ((i = 0; i < ${#TABLE_COLUMNS[@]}; i++)); do

        if (( i != TABLE_PK_INDEX )); then
            ((option++))
            editable_columns+=("$i")

            echo "$option. ${TABLE_COLUMNS[i]} (${TABLE_TYPES[i]})"
        fi

    done

    if (( option == 0 )); then
        echo "No columns available for update!"
        return 0
    fi

    # Choose column
    while true; do
        read -rp "Choose column number: " col_choice

        if [[ "$col_choice" =~ ^[1-9][0-9]*$ ]] &&
           (( col_choice >= 1 && col_choice <= option )); then
            break
        fi

        echo "Invalid choice!"
    done

    col_index=${editable_columns[col_choice-1]}

    # Get new value and validate datatype
    while true; do
        read -rp "Enter new value for ${TABLE_COLUMNS[col_index]}: " new_value

        if validateValue "$new_value" "${TABLE_TYPES[col_index]}"; then
            break
        fi
    done

    # Create temporary file
    temp_file=$(mktemp "$TABLE_DIR/data.XXXXXX") || {
        echo "Could not create temporary file!"
        return 1
    }

    # Update selected record
    while IFS= read -r line || [[ -n "$line" ]]; do

        IFS='|' read -r -a fields <<< "$line"

        if (( ${#fields[@]} == ${#TABLE_COLUMNS[@]} )) &&
           [[ "${fields[TABLE_PK_INDEX]}" == "$pk_value" ]]; then

            fields[col_index]="$new_value"
            updated=true

            # Rebuild updated record
            line=""

            for ((i = 0; i < ${#fields[@]}; i++)); do

                if (( i > 0 )); then
                    line+="|"
                fi

                line+="${fields[i]}"

            done
        fi

        printf '%s\n' "$line" >> "$temp_file"

    done < "$TABLE_DIR/data"

    # Replace old data file
    if mv -- "$temp_file" "$TABLE_DIR/data"; then
        if [[ "$TABLE_KEYS_DIR" == "$TABLE_DIR" ]]; then
            clearTableKeys
        fi
        if [[ "$updated" == true ]]; then
            echo "Record updated successfully!"
        fi
    else
        rm -f -- "$temp_file"
        echo "Error updating record!"
        return 1
    fi
}
