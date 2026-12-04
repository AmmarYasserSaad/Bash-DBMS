# Welcome to Bash-DBMS

Bash-DBMS is a menu-driven database manager that runs in your terminal. Use it to create local databases and tables, then insert, view, update, and delete records. Tables support `int` and `string` columns and require one primary key.

## Quick start

From the project directory, run the following command with Bash.

```bash
bash main.sh
```

1. Choose **Create Database** (`1`) and enter a name such as `school`.
2. Choose **Connect To Databases** (`3`) and enter the same name.
3. Choose **Create Table** (`1`) to define your first table and its primary key.

Databases are stored locally in `databases/`. Each table has a `metadata` file for its schema and a `data` file for its records.

## Script guides

| Script | Guide |
| --- | --- |
| `main.sh` | [Startup and the main menu](../readme.md/main.md) |
| `database.sh` | [Database operations and storage](../readme.md/database.md) |
| `table.sh` | [Table setup and record operations](../readme.md/table.md) |
