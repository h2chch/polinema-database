# Lesson 00 - Getting started

In this lesson you install a MySQL client, create the `ebook_lending` database, load the sample data and learn how to run the examples in the rest of the course.

## Step 1 - Install MySQL 8

Pick one option:

| Option                    | How                                                                                                                                     |
| ------------------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| MySQL Installer (Windows) | Download _MySQL Installer_ from the MySQL website and choose **Server** + **Workbench**. Write down the `root` password you set.        |
| Docker                    | `docker run --name mysql-course -e MYSQL_ROOT_PASSWORD=<your-password> -p 3306:3306 -d mysql:8.4`                                       |
| XAMPP / Laragon           | Their bundled MariaDB is **not** fully compatible (no `VALUES ROW(...)`, different `EXCEPT` support). Use real MySQL 8 for this course. |

Check the version once you are connected:

```sql
SELECT VERSION();
```

You need **8.0.19 or later** (8.0.31+ for `INTERSECT`/`EXCEPT` in lesson 08).

## Step 2 - Connect

**MySQL CLI**

```bash
mysql -u root -p
```

With Docker: `docker exec -it mysql-course mysql -u root -p`

**MySQL Workbench**: _Database > Connect to Database_, host `127.0.0.1`, port `3306`, user `root`.

## Step 3 - Create the database and load the sample data

From a terminal in the repository folder:

```bash
mysql -u root -p < setup/01-create-schema.sql
mysql -u root -p < setup/02-insert-sample-data.sql
```

With Docker, pipe the files in:

```powershell
Get-Content setup/01-create-schema.sql      | docker exec -i mysql-course mysql -u root -p<your-password>
Get-Content setup/02-insert-sample-data.sql | docker exec -i mysql-course mysql -u root -p<your-password>
```

In Workbench: _File > Open SQL Script_, open each file in order and click the lightning icon (**Execute all**).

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
   - **Workbench**: put the cursor in a statement and press `Ctrl+Enter` (current statement) or select several lines and press `Ctrl+Shift+Enter` (selection).
3. Compare your output with the **Expected result** note under the block.
4. Try the **Practice** questions before opening the hidden solutions.

Conventions used in the lessons:

- `-- comment` lines in SQL are explanations and are ignored by MySQL.
- Blocks wrapped in `START TRANSACTION; ... ROLLBACK;` change data only temporarily. Run the **whole block** in one go; the `ROLLBACK` undoes everything. Replace `ROLLBACK` with `COMMIT` if you really want to keep the change.
- Blocks marked **fails on purpose** show an error message. That is the expected outcome.
- MySQL Workbench's _safe update mode_ rejects some `UPDATE`/`DELETE` examples (error 1175). Run `SET SQL_SAFE_UPDATES = 0;` once per session to allow them.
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

Next: [Lesson 01 - SELECT basics](01-select-basics.md)
