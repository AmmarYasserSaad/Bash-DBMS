#!/bin/bash

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/database.sh"
source "$SCRIPT_DIR/table.sh"
source "$SCRIPT_DIR/sql.sh"

mainMenu()
{
    PS3="Enter your choice: "
    while true; do
        COLUMNS=1
        select choice in "Create Database" "List Databases" "Connect To Database" "Drop Database" "Back"; do
            case $REPLY in
                1) createDatabase; break ;;
                2) listDatabases; pauseMenuOutput; break ;;
                3) connectDatabase; break ;;
                4) dropDatabase; break ;;
                5) return 0 ;;
                *) showInvalidInput "Invalid choice!"; break ;;
            esac
        done || return 0
    done
}

modeMenu()
{
    while true; do
        echo
        echo "Choose your mode:"
        echo "1. Menu Mode"
        echo "2. SQL Mode"
        echo "3. Exit"
        read -rp "Your choice: " mode || break
        case "$mode" in
            1) mainMenu ;;
            2) sqlMode ;;
            3) echo "Goodbye!"; return 0 ;;
            *) echo "Invalid choice." ;;
        esac
    done
}

modeMenu
