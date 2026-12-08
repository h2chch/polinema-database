# polinema-database

A hands-on MariaDB course built around a school **e-book lending system**. It starts with basic `SELECT` statements and builds up to joins, grouping, `UNION`, CTEs, window functions, stored procedures and reporting queries.

## Requirements

- MariaDB Server **10.6 or later**.
- A client: the `mariadb` CLI, DBeaver or another MariaDB-compatible client.

## Setup

```bash
mariadb -u root -p
```

From the MariaDB prompt, run the scripts in order from the repository folder:

```sql
SOURCE setup/01-create-schema.sql;
SOURCE setup/02-insert-sample-data.sql;
```

The first script drops and recreates `ebook_lending`. Run both again any time you want to reset the data. Sample dates are relative to when you load the data, so "active" and "overdue" loans always show up. See [getting started](lessons/00-getting-started.md) for Docker and GUI instructions.

Every sample user has the password `password`. The stored value is a well-known bcrypt demo hash, so never use it in production.

## Course outline

| #   | Lesson                                                                          | Topics                                                                                         |
| --- | ------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------- |
| 00  | [Getting started](lessons/00-getting-started.md)                                | install MariaDB, load the sample data, how to run the examples                                 |
| 01  | [SELECT basics](lessons/01-select-basics.md)                                    | `SELECT`, `WHERE`, `LIKE`, `IN`, `BETWEEN`, `NULL`, `ORDER BY`, `LIMIT`, `DISTINCT`            |
| 02  | [Functions and CASE](lessons/02-functions-and-case.md)                          | string, number and date functions, `CASE`, `IF`, `COALESCE`                                    |
| 03  | [INSERT, UPDATE, DELETE](lessons/03-insert-update-delete.md)                    | `INSERT`, `INSERT ... SELECT`, `UPDATE`, `DELETE`, transactions, constraints                   |
| 04  | [Authentication and lending flows](lessons/04-auth-and-lending-flows.md)        | login, request authorisation, password reset with a reset token, borrowing and returning books |
| 05  | [JOINs](lessons/05-joins.md)                                                    | `INNER`, `LEFT`, `RIGHT`, self join, anti join, `CROSS JOIN`, many-to-many                     |
| 06  | [GROUP BY and aggregation](lessons/06-group-by-aggregation.md)                  | `COUNT`, `SUM`, `AVG`, `GROUP BY`, `HAVING`, `GROUP_CONCAT`, `WITH ROLLUP`                     |
| 07  | [Subqueries](lessons/07-subqueries.md)                                          | scalar and correlated subqueries, `IN`, `EXISTS`, derived tables, `ANY`/`ALL`                  |
| 08  | [UNION and set operations](lessons/08-union-and-set-operations.md)              | `UNION`, `UNION ALL`, `INTERSECT`, `EXCEPT`, activity timeline                                 |
| 09  | [CTEs and window functions](lessons/09-cte-and-window-functions.md)             | `WITH`, recursive CTE, `ROW_NUMBER`, `RANK`, `LAG`, running totals                             |
| 10  | [Views, procedures, triggers, indexes](lessons/10-views-procedures-triggers.md) | views, stored procedures, `SIGNAL`, triggers, indexes, `EXPLAIN`                               |
| 11  | [Reporting case studies](lessons/11-reporting-case-studies.md)                  | 14 reports for the librarian and headmaster, plus challenges                                   |

Each lesson is a step-by-step tutorial: an explanation, the SQL to run, and the expected result. Most lessons end with **practice** questions; the solutions are hidden in a collapsible section.

Tips:

- Run one statement at a time. Some statements in lessons 03 and 10 fail **on purpose** to show how constraints and error handling work.
- Changes in lessons 03 and 04 sit inside `START TRANSACTION ... ROLLBACK`, so your data stays the same. Procedure calls in lesson 10 do commit. Re-run the setup scripts to reset.

## The system

- One school. Users log in with their **e-mail**. Each user has one role: `admin`, `teacher` or `student`.
- Only a `password_hash` is stored. The API checks passwords with bcrypt and issues a stateless **JWT**. Tokens are not stored or tracked in the database; only `users.last_login_at` is updated on login.
- **Forgot password:** a random reset token is e-mailed to the user. The application hashes it with SHA-256 and only that hash is stored in `users.reset_token`, with `reset_token_expiry` 30 minutes later. Both columns are cleared once the password is reset. All hashing happens in the application, never in SQL.
- **Loans:** every loan lasts **14 days**, and there is no limit on how many books a user can hold.
  An e-book has `total_licenses`, which is how many people can borrow it at the same time. A loan is _active_ while `returned_at IS NULL`, and _overdue_ when it is still active after `due_at`.

## Entity relationship diagram

```mermaid
erDiagram
    roles ||--o{ users : has
    users ||--o{ loans : borrows
    users ||--o{ book_reviews : writes
    books ||--o{ loans : "is borrowed in"
    books ||--o{ book_reviews : receives
    books ||--o{ book_authors : has
    authors ||--o{ book_authors : writes
    categories ||--o{ books : groups
    categories ||--o{ categories : "parent of"
    publishers ||--o{ books : publishes

    roles {
        tinyint role_id PK
        varchar role_name UK
        varchar description
    }
    users {
        int user_id PK
        tinyint role_id FK
        varchar email UK
        varchar password_hash
        varchar full_name
        varchar class_name
        boolean is_active
        char reset_token UK
        datetime reset_token_expiry
        datetime last_login_at
    }
    books {
        int book_id PK
        varchar isbn UK
        varchar title
        smallint category_id FK
        smallint publisher_id FK
        smallint total_licenses
    }
    loans {
        int loan_id PK
        int user_id FK
        int book_id FK
        datetime borrowed_at
        datetime due_at
        datetime returned_at
    }
    book_reviews {
        int review_id PK
        int user_id FK
        int book_id FK
        tinyint rating
    }
```

## Sample data at a glance

- 20 users: 2 admins, 4 teachers and 14 students in classes 10-A to 12-A. Nanda Rizki's account is disabled, and Mega Wati has never borrowed a book.
- 20 books in 11 categories (with sub-categories), from 7 publishers, by 16 authors. Tere Liye has no books, and book 16 has no author.
- 56 loans over the last ~6 months: returned on time, returned late, active and overdue. _Learning SQL_ is fully borrowed, and books 16, 17 and 20 have never been borrowed.
- 17 reviews. Two users have a pending password reset: Gita Permata (expired) and Indah Sari (valid: `demo-reset-token-003`).
