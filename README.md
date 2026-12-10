# Welcome to Bash-DBMS

Bash-DBMS is a terminal database manager with Menu Mode and SQL Mode. Use it to create local databases and tables, then insert, view, update, and delete records. Tables support `int` and `string` columns and require one primary key.

## Quick start

From the project directory, run the following command with Bash.

```bash
bash main.sh
```

1. Choose **Menu Mode** (`1`) from the opening menu.
2. Choose **Create Database** (`1`) and enter a name such as `school`.
3. Choose **Connect To Database** (`3`) and enter the same name.
4. Choose **Create Table** (`1`) to define your first table and its primary key.

Choose **SQL Mode** (`2`) in the opening menu to [enter SQL commands](docs/main.md#sql-mode).

Databases are stored locally in `databases/`. Each table has a `metadata` file for its schema and a `data` file for its records.

## Script guides

| Script | Guide |
| --- | --- |
| `main.sh` | [Startup and the main menu](docs/main.md) |
| `database.sh` | [Database operations and storage](docs/database.md) |
| `table.sh` | [Table setup and record operations](docs/table.md) |
| `sql.sh` | [Supported SQL commands and examples](docs/main.md#sql-mode) |
