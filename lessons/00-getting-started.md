# Lesson 00 - Getting started

In this lesson you install MariaDB and a client, create the `ebook_lending` database, load the sample data and learn how to run the examples in the rest of the course.

## Step 1 - Install MariaDB

Pick one option:

| Option                   | How                                                                                                                                     |
| ------------------------ | --------------------------------------------------------------------------------------------------------------------------------------- |
| MariaDB Server (Windows) | Download and install MariaDB Server from the MariaDB website. Include the command-line client and remember the `root` password you set. |
| Docker                   | `docker run --name mariadb-course -e MARIADB_ROOT_PASSWORD=change-this-password -p 3306:3306 -d mariadb:10.11`                          |
| XAMPP / Laragon          | Use the bundled MariaDB server and client if the server version is 10.6 or later.                                                       |

Replace `change-this-password` with a password used only for this local course. The command can be visible in shell history and container configuration, so do not use a production password. If port 3306 is already in use, use another host port, such as `-p 3307:3306`.

Check the version once you are connected:

```sql
SELECT VERSION();
```

You need **MariaDB 10.6 or later**.

## Step 2 - Connect

**MariaDB CLI**

```bash
mariadb -u root -p
```

With Docker: `docker exec -it mariadb-course mariadb -u root -p`

**DBeaver**: create a MariaDB connection to host `127.0.0.1`, port `3306` (or your chosen Docker host port), user `root`.

## Step 3 - Create the database and load the sample data

Connect with the MariaDB CLI from the repository folder, then run:

```sql
SOURCE setup/01-create-schema.sql;
SOURCE setup/02-insert-sample-data.sql;
```

With Docker, first copy the files from the repository folder into the container:

```bash
docker cp setup/01-create-schema.sql mariadb-course:/tmp/01-create-schema.sql
docker cp setup/02-insert-sample-data.sql mariadb-course:/tmp/02-insert-sample-data.sql
docker exec -it mariadb-course mariadb -u root -p
```

At the container's MariaDB prompt, run `SOURCE /tmp/01-create-schema.sql;` and then `SOURCE /tmp/02-insert-sample-data.sql;`. In a GUI client, open and execute each script in order.

> [!WARNING]
> `01-create-schema.sql` **drops** the `ebook_lending` database first. Run both scripts again any time you want to reset all data.

## Step 4 - Verify

The last statement of the data script prints a row count per table. You should see:

| table_name   | row_count |
| ------------ | --------- |
| roles        | 3         |
| users        | 20        |
| categories   | 11        |
| publishers   | 7         |
| authors      | 16        |
| books        | 20        |
| book_authors | 21        |
| loans        | 56        |
| book_reviews | 17        |

## Step 5 - How to run the lesson examples

Every lesson is a sequence of numbered steps with one or more SQL blocks.

1. Select the database once per connection:
   ```sql
   USE ebook_lending;
   ```
2. Copy a block into your client and run it.
   - **CLI**: paste and press Enter. A statement runs when it reaches `;`.
   - **GUI**: use the client's commands to run the current statement or selected SQL.
3. Compare your output with the **Expected result** note under the block.
4. Try the **Practice** questions before opening the hidden solutions.

Conventions used in the lessons:

- `-- comment` lines in SQL are explanations and are ignored by MariaDB.
- Blocks wrapped in `START TRANSACTION; ... ROLLBACK;` change data only temporarily. Run the **whole block** in one go; the `ROLLBACK` undoes everything. Replace `ROLLBACK` with `COMMIT` if you really want to keep the change.
- Blocks marked **fails on purpose** show an error message. That is the expected outcome.
- MariaDB's optional `SQL_SAFE_UPDATES` mode rejects some `UPDATE`/`DELETE` examples. Lesson 03 explains how to set it for the session.
- Sample dates are relative to the moment you loaded the data, so dates in your output differ from your classmates', but counts stay the same as long as you load the data on the same day you query it.

## Step 6 - Get to know the data

| Table                                   | What it holds                                                                                                                            |
| --------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| `roles`                                 | `admin`, `teacher`, `student`                                                                                                            |
| `users`                                 | e-mail (login), `password_hash`, role, class (students only), `is_active`, `last_login_at`, pending `reset_token` + `reset_token_expiry` |
| `categories`                            | categories with optional parent (`Programming` is under `Technology`)                                                                    |
| `publishers`, `authors`, `book_authors` | catalogue data; `book_authors` links books to authors (many-to-many)                                                                     |
| `books`                                 | e-books with `total_licenses` = how many users may borrow it at the same time                                                            |
| `loans`                                 | who borrowed what, `due_at`, `returned_at` (`NULL` = still borrowed)                                                                     |
| `book_reviews`                          | 1-5 star ratings                                                                                                                         |

Interesting cases built into the data:

- Nanda Rizki's account is disabled; Mega Wati never borrowed a book.
- _Learning SQL_ is fully borrowed (2 of 2 licenses in use).
- Books 16, 17 and 20 were never borrowed. Book 16 has no author; author Tere Liye has no books.
- 13 loans are still active, 4 of them overdue.
- Reset token `demo-reset-token-003` stays valid for only 25 minutes after loading the data (reload the data before lesson 04 if needed).

Previous: [Course overview](../README.md) | Next: [Lesson 01 - SELECT basics](01-select-basics.md)
