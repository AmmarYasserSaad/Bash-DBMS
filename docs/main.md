# `main.sh`

[`main.sh`](../main.sh) is the entry point for the Bash DBMS. It loads the database and table functions and opens the main menu.

## Run the program

From the project directory, run:

```bash
bash main.sh
```

You can also run `./main.sh` when the script has execute permission. Use Bash because the menus use Bash's `select` command and the scripts use Bash syntax such as `[[ ... ]]` and arrays.

## How startup works

The two `source` lines load `database.sh` and `table.sh` from the directory containing `main.sh`. Sourcing runs the files in the same Bash process, so `mainMenu` can call the database functions and `connectDatabase` can call `tableMenu`. Both menus use the return prompts and invalid-input messages defined in `database.sh`. Loading `database.sh` also resolves the storage path and runs `mkdir -p` for the `databases/` directory. At the end of `main.sh`, the `mainMenu` call starts the interface.

## How the menu works

`PS3` sets the `Enter your choice: ` prompt. `COLUMNS=1` makes Bash display the numbered options in one column. `select` reads a choice, and `case $REPLY` uses the number entered to call the corresponding function.

| Choice | Menu item | What happens |
| --- | --- | --- |
| 1 | Create Database | Calls `createDatabase` and asks for a new name. |
| 2 | List Databases | Shows the database directories. In a terminal, press Enter to return to the main menu after a blank line. |
| 3 | Connect To Databases | Calls `connectDatabase` and opens the table menu when the named database exists. |
| 4 | Drop Database | Calls `dropDatabase` and asks for confirmation before deletion. |
| 5 | Exit | Prints `GoodBye....` and ends the program. |

After choices 1–4, `break` exits the inner `select` and the outer loop displays the main menu again. When you connect to a database, the call to `tableMenu` pauses that flow until you choose `8` to leave the table menu. An invalid choice prints `Invalid choice!` on the next line. In an interactive terminal, the program waits one second, then leaves a blank line before redrawing the menu.

Success messages also stay visible for one second in an interactive terminal, followed by a blank line before the next menu. A successful connection shows this message before opening the table menu.

On an interactive exit, option `5` shows a wave and a smile for three seconds, then clears the screen if the terminal supports it. With scripted input or redirected output, the message prints and the program exits immediately.

## Example session

Start from a checkout without a database named `school`. Enter these values at the prompts:

| Prompt | Input | Result |
| --- | --- | --- |
| Main menu | `1`, then `school` | Creates `databases/school/`. |
| Main menu | `2` | Shows `school` in the list. Press Enter to return in an interactive terminal. |
| Main menu | `3`, then `school` | Opens the table menu for `school`. |
| Table menu | `8` | Returns to the main menu. |
| Main menu | `5` | Exits the application. |

Use the numbered Exit choices to show the farewell messages. If standard input closes, the menus return and the program exits.

See the [database guide](database.md) for storage and error handling and the [table guide](table.md) for a complete table example.
