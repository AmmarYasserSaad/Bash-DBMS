# `database.sh`

[`database.sh`](../database.sh) handles database creation, listing, connection, and deletion. Its functions run through the [main menu](main.md).

## Where databases are stored

`BASH_SOURCE[0]` identifies `database.sh` when `main.sh` sources it. The script uses `dirname`, `cd`, and `pwd` to determine `SCRIPT_DIR`, then sets `DB_PATH` to `$SCRIPT_DIR/databases`. It runs `mkdir -p` during loading so the storage root can be created if needed. The root is based on the script's location, so it stays the same when you launch the CLI from another working directory.

After creating the `school` database and a `students` table, the layout is:

```text
databases/
├── .gitkeep
└── school/
    └── students/
        ├── metadata
        └── data
```

Each database is a directory. A table's `metadata` file holds its schema, and its `data` file holds its rows. Git tracks the `.gitkeep` placeholder. The [ignore rules](../.gitignore) keep databases, including their metadata and data, local to each clone. Two colleagues can both create a database called `school` in their own clones, with different tables and rows.

## Database names

`isValidDatabaseName` follows the same naming rule as the [table functions](table.md). A name starts with a letter or underscore. The remaining characters can be letters, digits, or underscores. For example, `school_2026` and `_school` are valid. `2026_school`, `school/class`, and `school-db` are rejected.

Create asks again after an invalid name. Connect and Drop report the error and return to the main menu. All three validate the name before using it to look up or change a directory. List can still show visible directories with legacy names that fail the current rule.

Create, Connect, and Drop show the `|r` shortcut above their first prompt. Type `|r` and press Enter at any prompt in those operations to return to the main menu, including at the Drop confirmation.

Invalid or duplicate names and names that refer to a missing database are reported on the next line. In an interactive terminal, the program waits one second, then leaves a blank line before the next prompt or menu.

## `createDatabase`

Main menu choice `1` uses `readMenuInput` to ask for a name. It uses `read -rp` to keep backslashes literal and display the prompt. SQL `CREATE DATABASE` passes the name directly to `createDatabase`. Both use the same checks for empty, invalid, and duplicate names. For a new valid name, `mkdir -- "$DB_PATH/$name"` attempts to create the directory. Quoting keeps the path together, and `--` marks the end of command options.

The function uses the exit status of `mkdir` to decide what to print. Exit status `0` prints `Database 'school' created successfully.` for the name `school`. A failure prints `Error: Could not create database 'school'.` followed by `Filesystem failure` and returns `1`.

## `listDatabases`

Main menu choice `2` leaves a blank line, then loops over `"$DB_PATH"/*/`. It checks `[[ -d "$db" ]]` and uses `basename` to print one database name per line. The `found` flag tracks whether it printed a name. An empty checkout displays `No databases found.` Hidden entries are excluded by the normal shell glob. In an interactive terminal, press Enter to return to the main menu after a blank line.

## `connectDatabase`

Main menu choice `3` asks for a name. `requireExistingDatabase` validates the name and checks that its path is a directory. A successful connection assigns the path to `CURRENT_DB` and calls `tableMenu "$CURRENT_DB"`. SQL `USE` uses the same check and sets `SQL_CURRENT_DB`. Entering a missing name prints `Database does not exist!`

When you choose `8` in the table menu, `tableMenu` prints `Disconnected.` and waits three seconds in an interactive terminal. It then returns to `connectDatabase`, which clears the screen on supported terminals before the main menu redraws.

## `dropDatabase`

Main menu choice `4` checks that the database directory exists before asking for confirmation. Entering `y` or `Y` runs `rm -r --` on the database directory. `-r` removes its tables and files together with the directory. Enter `|r` to return to the main menu or `n` to print `Deletion cancelled.`

SQL `DROP DATABASE` passes the name directly to `dropDatabase` and runs the same filesystem operation without an interactive confirmation.

If `rm` returns `0`, the function prints `Database deleted successfully.` If it fails, the function prints `Error: Could not delete database 'school'.` for the name `school`, then prints `Filesystem failure` and returns `1`.

## Example session

| Main menu choice | Inputs after the choice | Expected result |
| --- | --- | --- |
| `1` | `school` | Creates a new database named `school`. |
| `2` | — | Lists `school`. |
| `3` | `school` | Connects to the database. Choose `8` in the table menu to return. |
| `4` | `school`, then `n` | Prints `Deletion cancelled.` and retains the database. |
| `4` | `school`, then `y` | Removes `school` and its contents. Use this step when the sample database is no longer needed. |

The startup `mkdir -p` runs separately from the checked create and drop operations.
