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

## `createDatabase`

Main menu choice `1` asks for a name using `read -rp`. `-r` keeps backslashes literal and `-p` supplies the prompt. The loop rejects empty or invalid names and reports when a directory with the same name already exists. For a new valid name, `mkdir -p -- "$DB_PATH/$name"` attempts to create the directory. Quoting keeps the path together, and `--` marks the end of command options.

The function uses the exit status of `mkdir` to decide what to print. Exit status `0` prints `Database 'school' created successfully.` for the name `school`. A failure prints `Error: Could not create database 'school'.` followed by `Filesystem failure` and returns `1`.

## `listDatabases`

Main menu choice `2` loops over `"$DB_PATH"/*/`. It checks `[[ -d "$db" ]]` and uses `basename` to print each directory's name. The `found` flag tracks whether it printed a name. An empty checkout displays `No databases found.` Hidden entries are excluded by the normal shell glob.

## `connectDatabase`

Main menu choice `3` asks for a name and uses `[[ -d "$DB_PATH/$name" ]]` to check that the path is a directory. A successful connection assigns the path to `CURRENT_DB` and calls `tableMenu "$CURRENT_DB"`. The table menu passes that path to each table operation. Entering a missing name prints `Database does not exist!`

When you choose `8` in the table menu, `tableMenu` prints `Disconnected.` and waits three seconds in an interactive terminal. It then returns to `connectDatabase`, which clears the screen on supported terminals before the main menu redraws.

## `dropDatabase`

Main menu choice `4` checks that the database directory exists before asking for confirmation. Entering `y` or `Y` runs `rm -r --` on the database directory. `-r` removes its tables and files together with the directory. Any other response prints `Deletion cancelled.`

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
