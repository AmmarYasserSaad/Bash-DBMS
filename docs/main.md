# `main.sh`

[`main.sh`](../main.sh) is the entry point for the Bash DBMS. It loads the database and table functions and opens the main menu.

## Run the program

From the project directory, run:

```bash
bash main.sh
```

You can also run `./main.sh` when the script has execute permission. Use Bash because the menus use Bash's `select` command and the scripts use Bash syntax such as `[[ ... ]]` and arrays.

## How startup works

The two `source` lines load `database.sh` and `table.sh` from the directory containing `main.sh`. Sourcing runs the files in the same Bash process, so `mainMenu` can call the database functions and `connectDatabase` can call `tableMenu`. Loading `database.sh` also resolves the storage path and runs `mkdir -p` for the `databases/` directory. At the end of `main.sh`, the `mainMenu` call starts the interface.

## How the menu works

`PS3` sets the `Enter your choice: ` prompt. `COLUMNS=1` makes Bash display the numbered options in one column. `select` reads a choice, and `case $REPLY` uses the number entered to call the corresponding function.

| Choice | Menu item | What happens |
| --- | --- | --- |
| 1 | Create Database | Calls `createDatabase` and asks for a new name. |
| 2 | List Databases | Calls `listDatabases` to show the database directories. |
| 3 | Connect To Databases | Calls `connectDatabase` and opens the table menu when the named database exists. |
| 4 | Drop Database | Calls `dropDatabase` and asks for confirmation before deletion. |
| 5 | Exit | Prints `GoodBye....` and ends the program. |

After choices 1–4, `break` exits the inner `select` and the outer loop displays the main menu again. When you connect to a database, the call to `tableMenu` pauses that flow until you choose `8` to leave the table menu. Entering a number outside the menu options prints `Invalid choice!` and redisplays the menu.

On an interactive exit, option `5` shows a wave and a smile for three seconds, then clears the screen if the terminal supports it. With scripted input or redirected output, the message prints and the program exits immediately.

## Example session

Start from a checkout without a database named `school`. Enter these values at the prompts:

| Prompt | Input | Result |
| --- | --- | --- |
| Main menu | `1`, then `school` | Creates `databases/school/`. |
| Main menu | `2` | Shows `school` in the list. |
| Main menu | `3`, then `school` | Opens the table menu for `school`. |
| Table menu | `8` | Returns to the main menu. |
| Main menu | `5` | Exits the application. |

The current loops rely on the numbered Exit choices. Closing standard input can cause the menu to repeat instead of exiting, so end scripted input with the appropriate Exit choices.

See the [database guide](database.md) for storage and error handling and the [table guide](table.md) for a complete table example.
