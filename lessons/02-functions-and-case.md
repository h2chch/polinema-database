# Lesson 02 - Functions and CASE

**You will learn:** string, numeric and date functions, handling `NULL` with `IFNULL`/`COALESCE`, turning values into labels with `CASE` and `IF`.

```sql
USE ebook_lending;
```

---

## Step 1 - String functions

```sql
SELECT full_name,
       UPPER(full_name)                    AS upper_name,
       LENGTH(full_name)                   AS name_length,
       SUBSTRING_INDEX(email, '@', 1)      AS username_part,
       SUBSTRING_INDEX(email, '@', -1)     AS domain_part,
       CONCAT(full_name, ' <', email, '>') AS mail_display
FROM users;
```

**Expected result:** `SUBSTRING_INDEX(email, '@', 1)` returns everything **before** the first `@`, and `-1` returns everything **after** the last `@` (`polinema.edu`).

```sql
SELECT title,
       LEFT(title, 15)                         AS short_title,
       REPLACE(title, 'Kelas', 'Grade')        AS translated,
       CONCAT_WS(' | ', isbn, title, language) AS catalogue_line
FROM books;
```

`CONCAT_WS` = "concat with separator": the first argument is placed between all others.

## Step 2 - Numeric functions

```sql
SELECT title,
       page_count,
       ROUND(page_count / 30, 1) AS days_rounded,
       CEIL(page_count / 30)     AS days_ceil,
       FLOOR(page_count / 30)    AS days_floor,
       MOD(page_count, 2)        AS odd_pages
FROM books;
```

**Expected result:** for _Laskar Pelangi_ (529 pages): 17.6, 18, 17, 1.

## Step 3 - Date and time functions

```sql
SELECT NOW(), CURDATE(), CURTIME();
```

```sql
SELECT loan_id,
       borrowed_at,
       DATE(borrowed_at)                          AS borrowed_date,
       YEAR(borrowed_at)                          AS y,
       MONTHNAME(borrowed_at)                     AS month_name,
       DAYNAME(borrowed_at)                       AS day_name,
       DATE_FORMAT(borrowed_at, '%d-%m-%Y %H:%i') AS formatted,
       DATEDIFF(due_at, borrowed_at)              AS loan_days,
       DATE_ADD(due_at, INTERVAL 7 DAY)           AS due_plus_one_week
FROM loans
ORDER BY loan_id
LIMIT 10;
```

**Expected result:** `loan_days` is always 14, the loan period for everyone.

Date arithmetic with `INTERVAL`:

```sql
-- loans borrowed in the last 30 days
SELECT loan_id, user_id, book_id, borrowed_at
FROM loans
WHERE borrowed_at >= NOW() - INTERVAL 30 DAY;
```

**Expected result:** 15 loans.

```sql
-- how long ago did each user last log in?
SELECT full_name,
       last_login_at,
       TIMESTAMPDIFF(HOUR, last_login_at, NOW()) AS hours_since_login
FROM users
WHERE last_login_at IS NOT NULL
ORDER BY last_login_at DESC;
```

## Step 4 - Replace NULL with a default

```sql
SELECT full_name,
       IFNULL(class_name, '(staff)')              AS class_or_staff,
       COALESCE(last_login_at, 'never logged in') AS last_login
FROM users;
```

`IFNULL(a, b)` takes 2 arguments; `COALESCE(a, b, c, ...)` returns the first non-`NULL` value of any number of arguments and works in every SQL database.

## Step 5 - CASE: turn values into labels

This is the loan status logic used throughout the course:

```sql
SELECT loan_id,
       due_at,
       returned_at,
       CASE
           WHEN returned_at IS NULL AND due_at < NOW() THEN 'OVERDUE'
           WHEN returned_at IS NULL                    THEN 'ACTIVE'
           WHEN returned_at > due_at                   THEN 'RETURNED LATE'
           ELSE 'RETURNED ON TIME'
       END AS loan_status
FROM loans
ORDER BY loan_id;
```

**Expected result:** 4 `OVERDUE`, 9 `ACTIVE`, the rest returned. `CASE` checks the `WHEN`s top to bottom and stops at the first match, so order matters.

```sql
SELECT title,
       page_count,
       CASE
           WHEN page_count < 250 THEN 'short'
           WHEN page_count < 400 THEN 'medium'
           ELSE 'long'
       END                                          AS size_class,
       IF(language = 'English', 'Foreign', 'Local') AS origin
FROM books;
```

`IF(condition, then, else)` is MariaDB shorthand for a two-way `CASE`.

> [!IMPORTANT]
> Hashing is **not** done in SQL. The application hashes passwords (bcrypt or Argon2) and reset tokens (SHA-256) and sends only the resulting hash to the database, which stores it in `password_hash` / `reset_token`.

---

## Practice

1. Show each user's e-mail domain and `'Active'` or `'Disabled'`.
2. For every loan, show how many days it was (or has been) borrowed. Hint: `COALESCE(returned_at, NOW())`.
3. Show every book with its age in years (current year minus `published_year`), oldest first.

<details>
<summary>Solutions</summary>

```sql
-- 1
SELECT email,
       SUBSTRING_INDEX(email, '@', -1)     AS domain,
       IF(is_active, 'Active', 'Disabled') AS account_status
FROM users;

-- 2
SELECT loan_id,
       DATEDIFF(COALESCE(returned_at, NOW()), borrowed_at) AS days_borrowed
FROM loans;

-- 3  (Animal Farm first)
SELECT title, YEAR(CURDATE()) - published_year AS age_years
FROM books
ORDER BY age_years DESC;
```

</details>

Previous: [Lesson 01](01-select-basics.md) | Next: [Lesson 03 - INSERT, UPDATE, DELETE](03-insert-update-delete.md)
