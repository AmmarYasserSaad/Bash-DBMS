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
    local duplicate
    local existing_col
    local metadata_line
    local i

    local -a columns=()
    local -a types=()
    local -a schema=()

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

    # 6. Build the schema and save it.
    for ((i = 0; i < num_columns; i++)); do
        metadata_line="${columns[i]}:${types[i]}"

        if (( i + 1 == pk_choice )); then
            metadata_line+=":PK"
        fi

        schema+=("$metadata_line")
    done

    createTableWithSchema "$current_db" "$table_name" "${schema[@]}" || return 1

    echo
    echo "Table '$table_name' created successfully!"
    echo "Primary key: ${columns[pk_choice-1]}"
    pauseAfterMessage
}

# The remaining arguments are column:type[:PK] lines in table column order.
createTableWithSchema()
{
    local current_db="$1" table_name="$2"
    shift 2
    local table_dir="$current_db/$table_name"
    local definition column primary_key_count=0
    local -A seen_columns=()

    if [[ ! -d "$current_db" ]]; then
        showInvalidInput "Error: Database does not exist!"
        return 1
    fi

    if [[ ! "$table_name" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
        showInvalidInput "Invalid table name!"
        return 1
    fi

    if [[ -e "$table_dir" ]]; then
        showInvalidInput "Table already exists!"
        return 1
    fi

    for definition in "$@"; do
        if [[ ! "$definition" =~ ^([a-zA-Z_][a-zA-Z0-9_]*):(int|string)(:PK)?$ ]]; then
            showInvalidInput "Invalid column definition: $definition"
            return 1
        fi

        column="${BASH_REMATCH[1]}"
        if [[ -n "${seen_columns[$column]+present}" ]]; then
            showInvalidInput "Duplicate column '$column'."
            return 1
        fi
        seen_columns["$column"]=1

        if [[ -n "${BASH_REMATCH[3]}" ]]; then
            ((primary_key_count += 1))
        fi
    done

    if (( primary_key_count != 1 )); then
        showInvalidInput "Define exactly one PRIMARY KEY."
        return 1
    fi

    if ! mkdir -- "$table_dir"; then
        echo "Error: Could not create table directory!"
        echo "Filesystem failure"
        return 1
    fi

    if ! touch -- "$table_dir/data" || ! printf '%s\n' "$@" > "$table_dir/metadata"; then
        echo "Error: Could not save the table files!"
        echo "Filesystem failure"
        if ! rm -r -- "$table_dir"; then
            echo "Error: Could not remove the incomplete table!"
        fi
        return 1
    fi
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

    printf '\nTables in database:\n'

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
    local table_name="${2-}"
    local confirm

    if [[ ! -d "$current_db" ]]; then
        echo "Error: Database does not exist!"
        return 1
    fi

    if (( $# == 1 )); then
        read -rp "Enter table name to delete: " table_name || return 1
    fi

    getTable "$current_db" false "$table_name" || return 1

    if (( $# == 1 )); then
        read -rp "Are you sure you want to delete '$table_name'? (y/n): " confirm || return 1
        if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
            printf 'Deletion cancelled.\n\n'
            return 0
        fi
    fi

    if ! rm -r -- "$TABLE_DIR"; then
        echo "Error: Could not delete table!"
        echo "Filesystem failure"
        return 1
    fi

    if [[ "$TABLE_KEYS_DIR" == "$TABLE_DIR" ]]; then
        clearTableKeys
    fi
    echo "Table '$table_name' deleted successfully."
    pauseAfterMessage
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
    local table_name="${3-}"

    if [[ ! -d "$current_db" ]]; then
        echo "Database does not exist!"
        return 1
    fi

    if (( $# < 3 )); then
        if [[ "$allow_return" == true ]]; then
            showReturnHint table
            readMenuInput "Enter table name" table_name table || return 1
        else
            read -rp "Enter table name: " table_name || return 1
        fi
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

validateInsertValue()
{
    local index="$1"
    local -n insert_value="$2"

    validateValue "$insert_value" "${TABLE_TYPES[index]}" || return 1

    if (( index == TABLE_PK_INDEX )); then
        if [[ "${TABLE_TYPES[index]}" == int ]]; then
            normalizeIntegerKey "$2"
        fi
        if [[ -n "${TABLE_KEYS[$insert_value]+present}" ]]; then
            showInvalidInput "Error: Primary key already exists!"
            return 1
        fi
    fi
}

# Usage: insertRecord DB [TABLE VALUE ...]
insertRecord()
{
    local current_db="$1"
    local interactive=true
    local value i
    local -a values=()

    if (( $# > 1 )); then
        interactive=false
        getTable "$current_db" false "$2" || return 1
        shift 2
        values=("$@")
    else
        getTable "$current_db" true || return 1
    fi

    loadTableMetadata || return 1

    if [[ "$interactive" == false ]] && (( ${#values[@]} != ${#TABLE_COLUMNS[@]} )); then
        showInvalidInput "Expected ${#TABLE_COLUMNS[@]} values, received ${#values[@]}."
        return 1
    fi
    loadTableKeys || return 1

    if [[ "$interactive" == true ]]; then
        echo
        echo "Insert new record into table"
        for ((i = 0; i < ${#TABLE_COLUMNS[@]}; i++)); do
            while true; do
                readMenuInput "Enter ${TABLE_COLUMNS[i]} (${TABLE_TYPES[i]})" value table || return 1
                if validateInsertValue "$i" value; then
                    values+=("$value")
                    break
                fi
            done
        done
    else
        for ((i = 0; i < ${#values[@]}; i++)); do
            validateInsertValue "$i" "values[$i]" || return 1
        done
    fi

    # "${values[*]}" joins the validated fields using the first character of IFS.
    local IFS='|'
    if ! printf '%s\n' "${values[*]}" >> "$TABLE_DIR/data"; then
        clearTableKeys
        echo "Error inserting record!"
        echo "Filesystem failure"
        return 1
    fi

    TABLE_KEYS["${values[TABLE_PK_INDEX]}"]=1
    if [[ "$interactive" == true ]]; then
        echo "Record inserted successfully!"
    else
        echo "1 record inserted."
    fi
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

findColumnIndex()
{
    local column_name="$1"
    local -n column_index="$2"
    local index

    for ((index = 0; index < ${#TABLE_COLUMNS[@]}; index++)); do
        if [[ "${TABLE_COLUMNS[index]}" == "$column_name" ]]; then
            column_index=$index
            return 0
        fi
    done

    showInvalidInput "Error: Unknown column '$column_name'."
    return 1
}

updateRecordsWhere()
{
    local current_db="$1" table_name="$2"
    local set_column="$3" new_value="$4" condition_column="$5" condition_value="$6"
    local set_index condition_index

    getTable "$current_db" false "$table_name" || return 1
    loadTableMetadata || return 1
    findColumnIndex "$set_column" set_index || return 1
    findColumnIndex "$condition_column" condition_index || return 1
    validateValue "$new_value" "${TABLE_TYPES[set_index]}" || return 1
    validateValue "$condition_value" "${TABLE_TYPES[condition_index]}" || return 1

    if (( set_index == TABLE_PK_INDEX )); then
        showInvalidInput "Updating the primary key is not supported."
        return 1
    fi

    rewriteMatchingRows "$condition_index" "$condition_value" "$set_index" "$new_value"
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

    if [[ -z "$table_name" ]]; then
        getTable "$current_db" true || return 1
    else
        getTable "$current_db" false "$table_name" || return 1
    fi

    loadTableMetadata || return 1

    if [[ ! -s "$TABLE_DIR/data" ]]; then
        printf '\nTable is empty!\n'
        return 0
    fi

    if [[ -n "$condition_column" ]]; then
        findColumnIndex "$condition_column" condition_index || return 1
        validateValue "$condition_value" "${TABLE_TYPES[condition_index]}" || return 1
    elif [[ -z "$table_name" ]]; then
        printf '\n1. Select all records\n'
        echo "2. Select by condition"
        readMenuInput "Choose" choice table || return 1
        case "$choice" in
            1) ;;
            2)
                readMenuInput "Column name" condition_column table || return 1
                readMenuInput "Value" condition_value table || return 1
                findColumnIndex "$condition_column" condition_index || return 1
                validateValue "$condition_value" "${TABLE_TYPES[condition_index]}" || return 1
                ;;
            *) showInvalidInput "Invalid choice!"; return 1 ;;
        esac
    fi

    printSelectedRows "$condition_index" "$condition_value"
}

# Rewrite all matching rows. Supplying a column updates it instead of deleting the row.
rewriteMatchingRows()
{
    local condition_index="${1:--1}"
    local condition_value="${2-}"
    local col_index="${3-}"
    local new_value="${4-}"
    local action="deleted"
    local affected
    local line
    local temp_file
    local -a fields=()

    if [[ -n "$col_index" ]]; then
        action="updated"
    fi

    temp_file=$(mktemp -- "$TABLE_DIR/data.XXXXXX") || {
        echo "Error: Could not create temporary file."
        echo "Filesystem failure"
        return 1
    }

    if ! affected=$(
        set -o pipefail
        cat -- "$TABLE_DIR/data" | {
            local count=0
            local IFS='|'

            while IFS= read -r line || [[ -n "$line" ]]; do
                read -r -a fields <<< "$line"
                if (( ${#fields[@]} == ${#TABLE_COLUMNS[@]} )) &&
                   { (( condition_index < 0 )) || [[ "${fields[condition_index]}" == "$condition_value" ]]; }; then
                    ((count++))
                    if [[ -z "$col_index" ]]; then
                        continue
                    fi
                    fields[col_index]="$new_value"
                    line="${fields[*]}"
                fi
                printf '%s\n' "$line" >&3 || exit 1
            done
            printf '%s\n' "$count"
        } 3> "$temp_file"
    ); then
        rm -f -- "$temp_file"
        echo "Error: Could not rewrite the table data!"
        echo "Filesystem failure"
        return 1
    fi

    if (( affected == 0 )); then
        rm -f -- "$temp_file"
    elif ! mv -- "$temp_file" "$TABLE_DIR/data"; then
        rm -f -- "$temp_file"
        echo "Error: Could not replace table data."
        echo "Filesystem failure"
        return 1
    else
        clearTableKeys
    fi

    printf '%s record(s) %s.\n' "$affected" "$action"
    pauseAfterMessage
}

deleteRecord()
{
    local current_db="$1"
    local table_name="${2-}"
    local mode="${3-}"
    local condition_column="${4-}"
    local condition_value="${5-}"
    local choice
    local stored_key
    local condition_index=-1

    if [[ -z "$table_name" ]]; then
        getTable "$current_db" true || return 1
    else
        getTable "$current_db" false "$table_name" || return 1
    fi
    loadTableMetadata || return 1

    if [[ -z "$mode" && -z "$table_name" ]]; then
        printf '\n1. Delete all records\n'
        echo "2. Delete by condition"
        readMenuInput "Choose" choice table || return 1
        case "$choice" in
            1) mode="all" ;;
            2)
                mode="where"
                readMenuInput "Column name" condition_column table || return 1
                readMenuInput "Value" condition_value table || return 1
                ;;
            *) showInvalidInput "Invalid choice!"; return 1 ;;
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
        findColumnIndex "$condition_column" condition_index || return 1
        validateValue "$condition_value" "${TABLE_TYPES[condition_index]}" || return 1
    elif [[ "$mode" != "all" ]]; then
        # Interactive mode may have obtained the table through getTable above.
        echo "Error: Invalid delete operation."
        return 1
    fi

    if [[ "$mode" == "all" ]]; then
        if [[ -z "$table_name" ]]; then
            readMenuInput "Delete ALL records from '${TABLE_DIR##*/}'? (y/n)" choice table || return 1
        else
            read -rp "Delete ALL records from '$table_name'? (y/n): " choice || return 1
        fi
        if [[ "$choice" != "y" && "$choice" != "Y" ]]; then
            printf 'Deletion cancelled.\n\n'
            return 0
        fi
        rewriteMatchingRows -1 ""
    elif (( condition_index == TABLE_PK_INDEX )); then
        findRecordKey "$condition_value" stored_key || return 1
        rewriteTableData "$stored_key" || return 1
        echo "1 record(s) deleted."
        pauseAfterMessage
    else
        rewriteMatchingRows "$condition_index" "$condition_value"
    fi
}
