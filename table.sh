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
                    pauseMenuOutput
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
                    if selectRecord "$current_db"; then
                        pauseMenuOutput
                    fi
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
                    showInvalidInput "Invalid choice!"
                    break
                    ;;


            esac
        done || {
            clearTableKeys
            return 0
        }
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
        read -rp "Enter table name: " table_name || return 1

        if [[ ! "$table_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
            showInvalidInput "Invalid table name! Use letters, numbers, and underscores."

        elif [[ -e "$current_db/$table_name" ]]; then
            showInvalidInput "Table already exists! Try another name."

        else
            break
        fi
    done

    # 3. Get number of columns
    while true; do
        read -rp "Enter number of columns: " num_columns || return 1

        if [[ "$num_columns" =~ ^[1-9][0-9]*$ ]]; then
            break
        else
            showInvalidInput "Please enter a valid positive number."
        fi
    done

    # 4. Get column names and datatypes
    for ((i = 1; i <= num_columns; i++)); do

        # Get column name
        while true; do
            read -rp "Enter column $i name: " col_name || return 1

            if [[ ! "$col_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
                showInvalidInput "Invalid column name!"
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
                showInvalidInput "Column already exists! Try another name."
            else
                break
            fi
        done

        columns+=("$col_name")

        # Get datatype
        echo
        while true; do
            echo "Choose datatype for '$col_name':"
            echo "1. int"
            echo "2. string"

            read -rp "Your choice: " datatype || return 1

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
                    showInvalidInput "Invalid datatype choice!"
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
        read -rp "Choose primary key column number: " pk_choice || return 1

        if [[ "$pk_choice" =~ ^[1-9][0-9]*$ ]] &&
           (( pk_choice >= 1 && pk_choice <= num_columns )); then
            break
        else
            showInvalidInput "Invalid choice! Choose a number between 1 and $num_columns."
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
    pauseAfterMessage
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

    read -rp "Enter table name to delete: " table_name || return 1

    if [[ ! "$table_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
        showInvalidInput "Invalid table name!"
        return 1
    fi

    if ! isTableDirectory "$current_db/$table_name"; then
        showInvalidInput "Table does not exist or is incomplete!"
        return 1
    fi

    read -rp "Are you sure you want to delete '$table_name'? (y/n): " confirm || return 1

    if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then

        if rm -r -- "$current_db/$table_name"; then
            if [[ "$TABLE_KEYS_DIR" == "$current_db/$table_name" ]]; then
                clearTableKeys
            fi
            echo "Table '$table_name' deleted successfully."
            pauseAfterMessage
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
    local allow_return="${2:-false}"
    local table_name

    if [[ ! -d "$current_db" ]]; then
        echo "Database does not exist!"
        return 1
    fi

    if [[ "$allow_return" == true ]]; then
        showReturnHint table
        readMenuInput "Enter table name" table_name table || return 1
    else
        read -rp "Enter table name: " table_name || return 1
    fi

    if [[ ! "$table_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
        showInvalidInput "Invalid table name!"
        return 1
    fi

    TABLE_DIR="$current_db/$table_name"

    if ! isTableDirectory "$TABLE_DIR"; then
        showInvalidInput "Table does not exist or is incomplete!"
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
        showInvalidInput "Value cannot be empty!"
        return 1
    fi

    case "$datatype" in
        int)
            if [[ ! "$value" =~ ^-?[0-9]+$ ]]; then
                showInvalidInput "Invalid integer! Please enter a valid number."
                return 1
            fi
            ;;
        string)
            if [[ "$value" == *"|"* ]]; then
                showInvalidInput "String cannot contain | character!"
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


# Find the stored spelling of a unique matching key.
findRecordKey()
{
    local pk_value="$1"
    local -n matched_key="$2"
    local datatype="${TABLE_TYPES[TABLE_PK_INDEX]}"
    local line
    local key
    local -a fields

    matched_key=""
    if [[ "$datatype" == "int" ]]; then
        normalizeIntegerKey pk_value
    fi

    while IFS= read -r line || [[ -n "$line" ]]; do
        IFS='|' read -r -a fields <<< "$line"

        if (( ${#fields[@]} != ${#TABLE_COLUMNS[@]} )); then
            continue
        fi

        key="${fields[TABLE_PK_INDEX]}"
        if [[ "$datatype" == "int" &&
              ( "$key" == 0?* || "$key" == -0* ) &&
              "$key" =~ ^-?[0-9]+$ ]]; then
            normalizeIntegerKey key
        fi

        if [[ "$key" == "$pk_value" ]]; then
            if [[ -n "$matched_key" ]]; then
                showInvalidInput "Error: Multiple records match primary key '$pk_value'."
                return 1
            fi
            matched_key="${fields[TABLE_PK_INDEX]}"
        fi
    done < "$TABLE_DIR/data" || {
        echo "Error: Could not read table data!"
        echo "Filesystem failure"
        return 1
    }

    if [[ -z "$matched_key" ]]; then
        showInvalidInput "Record not found!"
        return 1
    fi
}


# Copy all rows, deleting the match unless an update column was supplied.
writeTableRows()
{
    local stored_key="$1"
    local col_index="${2:-}"
    local new_value="${3:-}"
    local matched=false
    local line
    local -a fields
    local IFS='|'

    while IFS= read -r line || [[ -n "$line" ]]; do
        read -r -a fields <<< "$line"

        if (( ${#fields[@]} == ${#TABLE_COLUMNS[@]} )) &&
           [[ "${fields[TABLE_PK_INDEX]}" == "$stored_key" ]]; then
            if [[ "$matched" == true ]]; then
                return 2
            fi

            matched=true
            if [[ -z "$col_index" ]]; then
                continue
            fi

            fields[col_index]="$new_value"
            line="${fields[*]}"
        fi

        printf '%s\n' "$line" || return 1
    done

    if [[ "$matched" == false ]]; then
        return 2
    fi
}


rewriteTableData()
{
    local temp_file
    local rewrite_status=0

    temp_file=$(mktemp -- "$TABLE_DIR/data.XXXXXX") || {
        echo "Error: Could not create a temporary data file!"
        echo "Filesystem failure"
        return 1
    }

    # Check both sides so a failed source read also prevents replacement.
    (
        cat -- "$TABLE_DIR/data" | writeTableRows "$@" > "$temp_file"
        local -a statuses=("${PIPESTATUS[@]}")
        if (( statuses[0] != 0 )); then
            exit 1
        fi
        exit "${statuses[1]}"
    ) || rewrite_status=$?

    if (( rewrite_status != 0 )); then
        rm -f -- "$temp_file"
        if (( rewrite_status == 2 )); then
            showInvalidInput "Error: The selected row changed before the rewrite."
        else
            echo "Error: Could not rewrite the table data!"
            echo "Filesystem failure"
        fi
        return 1
    fi

    if ! mv -- "$temp_file" "$TABLE_DIR/data"; then
        rm -f -- "$temp_file"
        echo "Error: Could not replace the table data!"
        echo "Filesystem failure"
        return 1
    fi

    if [[ "$TABLE_KEYS_DIR" == "$TABLE_DIR" ]]; then
        clearTableKeys
    fi
}

insertRecord()
{
    local current_db="$1"
    local value
    local record=""
    local pk_value

    local -a values=()

    # Get table
    if ! getTable "$current_db" true; then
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

            readMenuInput "Enter ${TABLE_COLUMNS[i]} (${TABLE_TYPES[i]})" value table || return 1

            if ! validateValue "$value" "${TABLE_TYPES[i]}"; then
                continue
            fi

            # Check primary key
            if (( i == TABLE_PK_INDEX )); then

                if [[ "${TABLE_TYPES[i]}" == "int" ]]; then
                    normalizeIntegerKey value
                fi

                if [[ -n "${TABLE_KEYS[$value]+present}" ]]; then
                    showInvalidInput "Error: Primary key already exists!"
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
        pauseAfterMessage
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
    local cell_width=30
    local border="+"
    local segment
    local i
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

    # Build the border with room for the spaces on either side of a cell.
    printf -v segment '%*s' "$((cell_width + 2))" ''
    segment="${segment// /-}"
    for ((i = 0; i < ${#TABLE_COLUMNS[@]}; i++)); do
        border+="$segment+"
    done
    printf '\n%s\n' "$border"

    # Print column names
    for col in "${TABLE_COLUMNS[@]}"; do
        printf '| %-*s ' "$cell_width" "$col"
    done
    printf '|\n%s\n' "$border"

    # Print records
    while IFS= read -r line || [[ -n "$line" ]]; do

        IFS='|' read -r -a fields <<< "$line"

        if (( ${#fields[@]} != ${#TABLE_COLUMNS[@]} )); then
            echo "Warning: Invalid record found, skipping it." >&2
            continue
        fi

        for value in "${fields[@]}"; do
            printf '| %-*s ' "$cell_width" "$value"
        done

        printf "|\n"

    done < "$TABLE_DIR/data"

    printf '%s\n' "$border"
}

deleteRecord()
{
    local current_db="$1"
    local pk_value
    local stored_key

    if ! getTable "$current_db" true; then
        return 1
    fi

    if ! loadTableMetadata; then
        return 1
    fi

    # Get primary key value
    while true; do
        readMenuInput "Enter ${TABLE_COLUMNS[TABLE_PK_INDEX]} to delete" pk_value table || return 1

        if validateValue "$pk_value" "${TABLE_TYPES[TABLE_PK_INDEX]}"; then
            break
        fi
    done

    findRecordKey "$pk_value" stored_key || return 1
    rewriteTableData "$stored_key" || return 1

    echo "Record deleted successfully!"
    pauseAfterMessage
}

updateRecord()
{
    local current_db="$1"
    local pk_value
    local stored_key
    local col_choice
    local new_value
    local col_index

    if ! getTable "$current_db" true; then
        return 1
    fi

    if ! loadTableMetadata; then
        return 1
    fi

    # Get primary key value
    while true; do
        readMenuInput "Enter ${TABLE_COLUMNS[TABLE_PK_INDEX]} of record to update" pk_value table || return 1

        if validateValue "$pk_value" "${TABLE_TYPES[TABLE_PK_INDEX]}"; then
            break
        fi
    done

    findRecordKey "$pk_value" stored_key || return 1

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
        readMenuInput "Choose column number" col_choice table || return 1

        if [[ "$col_choice" =~ ^[1-9][0-9]*$ ]] &&
           (( col_choice >= 1 && col_choice <= option )); then
            break
        fi

        showInvalidInput "Invalid choice!"
    done

    col_index=${editable_columns[col_choice-1]}

    # Get new value and validate datatype
    while true; do
        readMenuInput "Enter new value for ${TABLE_COLUMNS[col_index]}" new_value table || return 1

        if validateValue "$new_value" "${TABLE_TYPES[col_index]}"; then
            break
        fi
    done

    rewriteTableData "$stored_key" "$col_index" "$new_value" || return 1

    echo "Record updated successfully!"
    pauseAfterMessage
}


# ---------------------------------------------------------------------------
# Argument-aware SELECT and DELETE operations.
# Usage:
#   selectRecord DB [TABLE [COLUMN VALUE]]
#   deleteRecord DB [TABLE [all | COLUMN VALUE]]
# When arguments are omitted, the menu asks the user interactively.
# ---------------------------------------------------------------------------

printSelectedRows()
{
    local condition_index="${1:--1}"
    local condition_value="${2-}"
    local line value
    local cell_width=30
    local border="+"
    local segment
    local i
    local matched=false
    local -a fields=()

    printf -v segment '%*s' "$((cell_width + 2))" ''
    segment="${segment// /-}"
    for ((i = 0; i < ${#TABLE_COLUMNS[@]}; i++)); do
        border+="$segment+"
    done

    printf '\n%s\n' "$border"
    for value in "${TABLE_COLUMNS[@]}"; do
        printf '| %-*s ' "$cell_width" "$value"
    done
    printf '|\n%s\n' "$border"

    while IFS= read -r line || [[ -n "$line" ]]; do
        IFS='|' read -r -a fields <<< "$line"
        if (( ${#fields[@]} != ${#TABLE_COLUMNS[@]} )); then
            echo "Warning: Invalid record found, skipping it." >&2
            continue
        fi

        if (( condition_index >= 0 )) &&
           [[ "${fields[condition_index]}" != "$condition_value" ]]; then
            continue
        fi

        matched=true
        for value in "${fields[@]}"; do
            printf '| %-*s ' "$cell_width" "$value"
        done
        printf '|\n'
    done < "$TABLE_DIR/data"

    printf '%s\n' "$border"
    if [[ "$matched" == false ]]; then
        echo "No matching records found."
    fi
}

selectRecord()
{
    local current_db="$1"
    local table_name="${2-}"
    local condition_column="${3-}"
    local condition_value="${4-}"
    local choice
    local condition_index=-1
    local i

    if [[ -z "$current_db" || ! -d "$current_db" ]]; then
        echo "Error: Database does not exist!"
        return 1
    fi

    if [[ -z "$table_name" ]]; then
        getTable "$current_db" || return 1
    else
        TABLE_DIR="$current_db/$table_name"
        if ! isTableDirectory "$TABLE_DIR"; then
            echo "Error: Table '$table_name' does not exist!"
            TABLE_DIR=""
            return 1
        fi
    fi

    loadTableMetadata || return 1

    if [[ ! -s "$TABLE_DIR/data" ]]; then
        echo "Table is empty!"
        return 0
    fi

    if [[ -n "$condition_column" ]]; then
        for ((i = 0; i < ${#TABLE_COLUMNS[@]}; i++)); do
            [[ "${TABLE_COLUMNS[i]}" == "$condition_column" ]] && condition_index=$i
        done
        if (( condition_index < 0 )); then
            echo "Error: Unknown column '$condition_column'."
            return 1
        fi
        validateValue "$condition_value" "${TABLE_TYPES[condition_index]}" || return 1
    elif [[ -z "$table_name" ]]; then
        echo "1. Select all records"
        echo "2. Select by condition"
        read -rp "Choose: " choice || return 1
        case "$choice" in
            1) ;;
            2)
                read -rp "Column name: " condition_column || return 1
                read -rp "Value: " condition_value || return 1
                for ((i = 0; i < ${#TABLE_COLUMNS[@]}; i++)); do
                    [[ "${TABLE_COLUMNS[i]}" == "$condition_column" ]] && condition_index=$i
                done
                if (( condition_index < 0 )); then
                    echo "Error: Unknown column '$condition_column'."
                    return 1
                fi
                validateValue "$condition_value" "${TABLE_TYPES[condition_index]}" || return 1
                ;;
            *) echo "Invalid choice."; return 1 ;;
        esac
    fi

    printSelectedRows "$condition_index" "$condition_value"
}

# Delete matching rows by rewriting the data file through a temporary file.
deleteMatchingRows()
{
    local condition_index="${1:--1}"
    local condition_value="${2-}"
    local line
    local deleted=0
    local temp_file
    local -a fields=()

    temp_file=$(mktemp -- "$TABLE_DIR/data.XXXXXX") || {
        echo "Error: Could not create temporary file."
        return 1
    }

    while IFS= read -r line || [[ -n "$line" ]]; do
        IFS='|' read -r -a fields <<< "$line"
        if (( ${#fields[@]} != ${#TABLE_COLUMNS[@]} )); then
            printf '%s\n' "$line" >> "$temp_file" || {
                rm -f -- "$temp_file"; return 1;
            }
            continue
        fi

        if (( condition_index < 0 )) ||
           [[ "${fields[condition_index]}" == "$condition_value" ]]; then
            ((deleted++))
            continue
        fi

        printf '%s\n' "$line" >> "$temp_file" || {
            rm -f -- "$temp_file"; return 1;
        }
    done < "$TABLE_DIR/data"

    if ! mv -- "$temp_file" "$TABLE_DIR/data"; then
        rm -f -- "$temp_file"
        echo "Error: Could not replace table data."
        return 1
    fi

    clearTableKeys
    printf '%s record(s) deleted.\n' "$deleted"
}

deleteRecord()
{
    local current_db="$1"
    local table_name="${2-}"
    local mode="${3-}"
    local condition_column="${4-}"
    local condition_value="${5-}"
    local choice
    local condition_index=-1
    local i

    if [[ -z "$current_db" || ! -d "$current_db" ]]; then
        echo "Error: Database does not exist!"
        return 1
    fi

    if [[ -z "$table_name" ]]; then
        getTable "$current_db" true || return 1
    else
        TABLE_DIR="$current_db/$table_name"
        if ! isTableDirectory "$TABLE_DIR"; then
            echo "Error: Table '$table_name' does not exist!"
            TABLE_DIR=""
            return 1
        fi
    fi
    loadTableMetadata || return 1

    if [[ -z "$mode" && -z "$table_name" ]]; then
        echo "1. Delete all records"
        echo "2. Delete by condition"
        read -rp "Choose: " choice || return 1
        case "$choice" in
            1) mode="all" ;;
            2)
                mode="where"
                read -rp "Column name: " condition_column || return 1
                read -rp "Value: " condition_value || return 1
                ;;
            *) echo "Invalid choice."; return 1 ;;
        esac
    elif [[ "$mode" == "all" ]]; then
        :
    elif [[ "$mode" == "where" ]]; then
        :
    elif [[ -n "$mode" ]]; then
        # SQL-style shorthand: deleteRecord DB TABLE COLUMN VALUE
        condition_value="$condition_column"
        condition_column="$mode"
        mode="where"
    fi

    if [[ "$mode" == "where" ]]; then
        for ((i = 0; i < ${#TABLE_COLUMNS[@]}; i++)); do
            [[ "${TABLE_COLUMNS[i]}" == "$condition_column" ]] && condition_index=$i
        done
        if (( condition_index < 0 )); then
            echo "Error: Unknown column '$condition_column'."
            return 1
        fi
        validateValue "$condition_value" "${TABLE_TYPES[condition_index]}" || return 1
    elif [[ "$mode" != "all" ]]; then
        # Interactive mode may have obtained the table through getTable above.
        echo "Error: Invalid delete operation."
        return 1
    fi

    if [[ "$mode" == "all" ]]; then
        read -rp "Delete ALL records from '$table_name'? (y/n): " choice || return 1
        if [[ "$choice" != "y" && "$choice" != "Y" ]]; then
            echo "Deletion cancelled."
            return 0
        fi
        deleteMatchingRows -1 ""
    else
        deleteMatchingRows "$condition_index" "$condition_value"
    fi
}
