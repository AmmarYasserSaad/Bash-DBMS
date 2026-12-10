# `table.sh`

[`table.sh`](../table.sh) implements the table menu and record operations. After [connecting to a database](database.md), `tableMenu` receives that database's directory as its first argument and passes it to the chosen function. In the examples below, that directory is `databases/school/`.

## Table menu

| Choice | Function | Purpose |
| --- | --- | --- |
| 1 | `createTable` | Define columns, choose a primary key, and create the table files. |
| 2 | `listTables` | Print the names of tables in the connected database. |
| 3 | `dropTable` | Remove a table directory after confirmation. |
| 4 | `insertRecord` | Validate values and append a row. |
| 5 | `selectRecord` | Display all rows or filter by a column and value. |
| 6 | `deleteRecord` | Delete matching rows or delete all rows after confirmation. |
| 7 | `updateRecord` | Find a row by primary key and change one non-key column. |
| 8 | `return` | Leave the table menu and go back to the main menu. |

Insert, Select, Delete, and Update show the `|r` shortcut above the table name prompt. Type `|r` and press Enter at any prompt in those operations to cancel and return to the table menu. An insert or update cancelled midway discards the values entered so far before writing any rows.

Invalid choices and values, including duplicate primary keys, appear on the next line. In an interactive terminal, the script waits one second, then leaves a blank line before the next prompt or menu.

## How a table is stored

`createTable` checks that the database directory exists, rejects duplicate table and column names, and collects the column count, names, types, and primary-key choice. Table and column names start with a letter or `_`, followed by letters, digits, or `_`. The datatypes are `int` and `string`.

Menu Mode and SQL Mode both pass the column definitions to `createTableWithSchema`. It validates the schema, creates `metadata` and an empty `data` file, and writes one `column:type` line per column. The chosen key has an additional `:PK`. Values in `data` follow the schema order and are separated by `|`. Each line is a row.

If creating `data` or writing `metadata` fails, `createTableWithSchema` prints `Error: Could not save the table files!` followed by `Filesystem failure`, tries to remove the incomplete table directory, and returns with a failure status. If cleanup also fails, it prints `Error: Could not remove the incomplete table!` The success message appears after the full schema has been written.

For a table named `students`, `databases/school/students/metadata` can contain:

```text
id:int:PK
name:string
score:int
```

After adding two rows, `databases/school/students/data` can contain:

```text
1|Mona|90
2|Omar|84
```

## Table checks and record helpers

`isTableDirectory` checks for a directory containing both a `metadata` file and a `data` file. List, Drop, and `getTable` all use it. For example, an empty `students/` folder is skipped by List and rejected by Drop before confirmation. A `students` table with an empty `data` file still passes because a table can have zero rows. Record operations then use `loadTableMetadata` to validate the schema itself.

| Function or variable | How it is used |
| --- | --- |
| `getTable` | Prompts for a table name, validates it, and calls `isTableDirectory` before using the path in `TABLE_DIR`. |
| `loadTableMetadata` | Reads the schema into `TABLE_COLUMNS` and `TABLE_TYPES`. Rejects invalid column names, types, duplicate columns, and schemas without exactly one primary key. |
| `TABLE_PK_INDEX` | Stores the zero-based position of the primary-key column. It is `0` when the first column is the key. |
| `validateValue` | Rejects empty values. For `int`, accepts digits with an optional leading minus sign. For `string`, rejects `\|` because it is the row separator. |
| `normalizeIntegerKey` | Removes leading zeros from an integer key, so `08` becomes `8` and `-0` becomes `0`. |
| `loadTableKeys` | Loads the selected table's keys for Insert. It normalizes integer keys from older rows and reports a conflict if two stored keys are equivalent. |
| `TABLE_KEYS` and `TABLE_KEYS_DIR` | Hold the keys for one table in memory and record which table was loaded. The path also marks an empty table as loaded. |
| `findRecordKey` | Finds the stored key for Update or Delete. Integer keys are compared in normalized form, and string keys use exact text. |

## What each operation does

- **Create.** `createTableWithSchema` writes the schema and initializes an empty `data` file. If either step fails, it attempts to remove the new directory.
- **List.** `listTables` shows each directory that passes `isTableDirectory`. It prints `No tables found!` when none pass.
- **Drop.** `dropTable` checks the name and required files. Menu Mode asks for confirmation and proceeds after `y` or `Y`. SQL supplies the table name directly. Both check the result of `rm -r --` before printing success.
- **Insert.** `insertRecord` loads the schema. Menu Mode prompts for each value and allows retries. SQL supplies the values in column order. Both normalize integer primary keys, check uniqueness in `TABLE_KEYS`, and append the row to `data`. The new key is added to the array after the append succeeds. String keys are compared exactly as entered.
- **Select.** `selectRecord` loads the schema and prints the field values in a bordered table. Choose all rows or filter by the stored value of one column. It warns and skips rows with an unexpected number of fields. An empty file produces `Table is empty!`
- **Delete.** `deleteRecord` accepts a column and value or asks for confirmation to delete all rows. A condition on the primary key must identify a single row. Other conditions may match several rows.
- **Update.** `updateRecord` validates the key and finds the matching row. It numbers the non-key columns and uses `editable_columns` to map the chosen option to a field index. It validates the new value before rewriting the table with the selected field changed.

## How Update and Delete save changes

For Menu Mode Update and Delete by primary key, entering `08` finds a row stored with `8`, and entering `8` also finds an older row stored with `08`. An update keeps the row's stored key spelling. If both forms already exist in the same table, the operation reports multiple matches and leaves the data in place. Filters on other columns compare the stored text.

Both operations write a complete replacement to a temporary file beside `data`. The script checks the source read and each write before using `mv` to replace the original. If the rewrite or move fails, it reports `Filesystem failure` and attempts to remove the temporary file. For example, if writing the mouse row fails while updating the keyboard row, the original file still contains both rows with their original values.

## How the primary-key cache works

In either mode, the first insert into `students` reads the file once and loads its keys into memory. Later inserts into `students` look up keys directly in the array. Inserting into another table replaces the cached keys. A successful update, record deletion, or drop clears the cache if it affected the cached table. A failed append or leaving the table menu also clears it.

For example, an older row with ID `08` adds key `8` to the array, so a new insert with either spelling is rejected. The cache is local to the running Bash process. This design assumes one CLI session writes to a table at a time.

## Example from creation to deletion

Start in the table menu for the `school` database. Create a new `students` table with choice `1` and enter the following values in order:

| Prompt | Input |
| --- | --- |
| Table name | `students` |
| Number of columns | `3` |
| Column 1 name and datatype | `id`, then `1` for `int` |
| Column 2 name and datatype | `name`, then `2` for `string` |
| Column 3 name and datatype | `score`, then `1` for `int` |
| Primary key column number | `1` for `id` |

Use the following menu choices. In an interactive terminal, choices `2` and `5` keep the results on screen until you press Enter. The table menu then redraws after a blank line.

| Choice | Inputs after the choice | Expected result |
| --- | --- | --- |
| `2` | — | Lists `students`. |
| `4` | `students`, `1`, `Mona`, `90` | Inserts the first row. |
| `4` | `students`, `2`, `Omar`, `84` | Inserts the second row. |
| `5` | `students`, `1` | Shows all rows under `id`, `name`, and `score`. |
| `7` | `students`, `1`, `2`, `95` | Updates Mona's score. Here `2` is the second editable column, `score`, because `id` is excluded from the update choices. |
| `6` | `students`, `2`, `id`, `2` | Chooses Delete by condition and deletes Omar's row by primary key. |
| `5` | `students`, `1` | Shows Mona with a score of `95`. |
| `3` | `students`, then `n` | Cancels the table drop and keeps the table. |
| `8` | — | Returns to the main menu. |

To try input validation, enter `abc` at an `int` prompt or `Mona|Ali` at a `string` prompt. The function asks for that value again. With the sample `students` table, entering `01` at the `id` prompt also causes a retry because ID `1` already exists. If ID `8` is free, entering `08` saves it as `8`.

## Current edge cases

- The display reserves a minimum width of 30 characters for each field. A field wider than that can shift the printed borders.
