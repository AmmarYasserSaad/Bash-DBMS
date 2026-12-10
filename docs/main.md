# `main.sh`

[`main.sh`](../main.sh) is the entry point for the Bash DBMS. It loads the database, table, and SQL functions and opens the mode picker.

## Run the program

From the project directory, run:

```bash
bash main.sh
```

You can also run `./main.sh` when the script has execute permission. Use Bash because the menus use Bash's `select` command and the scripts use Bash syntax such as `[[ ... ]]` and arrays.

## How startup works

`main.sh` loads `database.sh`, `table.sh`, and `sql.sh` from its own directory. The functions run in the same Bash process and share the same databases. The `modeMenu` call starts the interface.

| Choice | What happens |
| --- | --- |
| 1 | Opens Menu Mode. |
| 2 | Opens SQL Mode. |
| 3 | Exits the program. |

On an interactive exit, option `3` prints `GoodBye....` and 👋 😊, waits three seconds, and clears the screen on supported terminals. Scripted runs print the farewell and exit immediately.

## How the menu works

`PS3` sets the `Enter your choice: ` prompt. `COLUMNS=1` makes Bash display the numbered options in one column. `select` reads a choice, and `case $REPLY` uses the number entered to call the corresponding function.

| Choice | Menu item | What happens |
| --- | --- | --- |
| 1 | Create Database | Calls `createDatabase` and asks for a new name. |
| 2 | List Databases | Shows the database directories. In a terminal, press Enter to return to the main menu after a blank line. |
| 3 | Connect To Database | Calls `connectDatabase` and opens the table menu when the named database exists. |
| 4 | Drop Database | Calls `dropDatabase` and asks for confirmation before deletion. |
| 5 | Back | Returns to the mode picker. |

After choices 1–4, `break` exits the inner `select` and the outer loop displays the main menu again. When you connect to a database, the call to `tableMenu` pauses that flow until you choose `8` to leave the table menu. An invalid choice prints `Invalid choice!` on the next line. In an interactive terminal, the program waits one second, then leaves a blank line before redrawing the menu.

Success messages also stay visible for one second in an interactive terminal, followed by a blank line before the next menu. A successful connection shows this message before opening the table menu.

## Example session

Start from a checkout without a database named `school`. Enter these values at the prompts:

| Prompt | Input | Result |
| --- | --- | --- |
| Mode picker | `1` | Opens Menu Mode. |
| Main menu | `1`, then `school` | Creates `databases/school/`. |
| Main menu | `2` | Shows `school` in the list. Press Enter to return in an interactive terminal. |
| Main menu | `3`, then `school` | Opens the table menu for `school`. |
| Table menu | `8` | Returns to the main menu. |
| Main menu | `5` | Returns to the mode picker. |
| Mode picker | `3` | Exits the application. |

If standard input closes, the menus return and the program exits.

## SQL Mode

Choose `2` in the mode picker and enter one statement per line. `EXIT` returns to the mode picker. SQL Mode supports `CREATE DATABASE`, `DROP DATABASE`, `SHOW DATABASES`, `USE`, `CREATE TABLE`, `DROP TABLE`, `SHOW TABLES`, `INSERT`, `SELECT *`, `DELETE`, and `UPDATE`. The `WHERE` clause supports one column equality. Use simple values, since the parser splits column definitions and insert values on commas.

`sqlExecute` reads the first word and routes it to a parser such as `sqlParseInsert`. The parser extracts the table and values and passes them to `insertRecord`. Menu Mode calls that same function after choosing Insert, so both modes use the same validation, primary-key cache, and data file. Database and table creation and deletion also use shared functions. `USE` checks that the database exists and sets the database for subsequent SQL commands.

```sql
CREATE DATABASE school;
USE school;
CREATE TABLE students (id INT PRIMARY KEY, name TEXT, score INT);
INSERT INTO students VALUES (08, 'Mona', 90);
SELECT * FROM students WHERE name='Mona';
UPDATE students SET score=95 WHERE name='Mona';
DELETE FROM students WHERE id=8;
```

An integer primary key entered as `08` is stored as `8`. `DELETE FROM students;` asks for confirmation before removing all rows. `SELECT` and SQL `UPDATE` compare filter values with the stored text. Results, validation messages, and success messages leave a blank line before the next SQL prompt.

See the [database guide](database.md) for storage and error handling and the [table guide](table.md) for a complete table example.
