#!/bin/bash

source "$(dirname "$0")/database.sh"
source "$(dirname "$0")/table.sh"

mainMenu()
{
    PS3="Enter your choice: "

    while true
    do
    COLUMNS=1

        select choice in "Create Database" "List Databases" "Connect To Databases" "Drop Database" "Exit"
        do
            case $REPLY in

                1)
                    createDatabase
                    break
                    ;;

                2)
                    listDatabases
                    pauseMenuOutput
                    break
                    ;;

                3)
                    connectDatabase
                    break
                    ;;

                4)
                    dropDatabase
                    break
                    ;;

                5)
                    echo "GoodBye...."
                    if [[ -t 0 && -t 1 ]]; then
                        echo "👋 😊"
                        sleep 3

                        if [[ -n "${TERM:-}" && "${TERM:-}" != "dumb" ]]; then
                            clear
                        fi
                    fi
                    return 0
                    ;;

                *)
                    showInvalidInput "Invalid choice!"
                    break
                    ;;

            esac
        done || return 0
    done
}

mainMenu
