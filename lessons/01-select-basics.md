# Lesson 01 - SELECT basics

**You will learn:** `SELECT`, column aliases, `WHERE`, `AND`/`OR`/`NOT`, `IN`, `BETWEEN`, `LIKE`, `IS NULL`, `ORDER BY`, `LIMIT`/`OFFSET`, `DISTINCT`.

**Before you start:** complete [Lesson 00](00-getting-started.md) and run:

```sql
USE ebook_lending;
```

---

## Step 1 - Explore the database

Before writing queries, look at what exists.

```sql
SHOW TABLES;
DESCRIBE books;
SHOW CREATE TABLE loans;
```

**Expected result:** 11 tables. `DESCRIBE` lists every column of `books` with its type, whether it allows `NULL`, and keys (`PRI`, `UNI`, `MUL`). `SHOW CREATE TABLE` prints the full DDL including foreign keys and indexes.

## Step 2 - Select all columns vs. chosen columns

`*` means "all columns". It is handy for exploring, but in real queries list the columns you need.

```sql
SELECT * FROM roles;

SELECT book_id, title, published_year
FROM books;
```

**Expected result:** 3 roles; 20 books with 3 columns.

## Step 3 - Aliases and expressions

`AS` renames a column in the output. You can also calculate values.

```sql
SELECT title           AS book_title,
       page_count      AS pages,
       page_count / 30 AS approx_days_at_30_pages_per_day
FROM books;
```

**Expected result:** the headers show the alias names; the last column is a decimal number.

## Step 4 - Filter rows with WHERE

```sql
SELECT title, language, published_year
FROM books
WHERE language = 'English';
```

**Expected result:** 6 English books.

```sql
SELECT title, page_count
FROM books
WHERE page_count > 400;
```

**Expected result:** 7 books.

## Step 5 - Combine conditions with AND, OR, NOT

`AND` is evaluated before `OR`. Use parentheses to make the intent explicit.

```sql
SELECT title, language, file_format
FROM books
WHERE language = 'Indonesian'
  AND (file_format = 'EPUB' OR page_count < 300);

SELECT full_name, email
FROM users
WHERE NOT is_active;
```

**Expected result:** the second query returns only **Nanda Rizki**.

> Try it: remove the parentheses from the first query and compare the result. Why is it different?

## Step 6 - IN, BETWEEN and LIKE

```sql
-- IN: match one of a list
SELECT full_name, class_name
FROM users
WHERE class_name IN ('10-A', '10-B');

-- BETWEEN: inclusive range
SELECT title, published_year
FROM books
WHERE published_year BETWEEN 2019 AND 2021;
```

**Expected result:** 6 students in 10-A/10-B; 10 books published 2019-2021.

`LIKE` uses two wildcards: `%` = any number of characters, `_` = exactly one character.

```sql
SELECT title FROM books WHERE title LIKE 'Python%';   -- starts with
SELECT title FROM books WHERE title LIKE '%SMA%';     -- contains
SELECT email FROM users WHERE email LIKE '_ndi%';     -- one char, then "ndi"
```

**Expected result:** _Python Crash Course_ (but not _Belajar Python..._); the two "untuk SMA" books; `andi.saputra@...`.

## Step 7 - NULL needs IS NULL

`NULL` means "unknown". Comparing anything with `= NULL` is never true.

```sql
SELECT full_name, class_name FROM users WHERE class_name IS NULL;

SELECT loan_id, user_id, book_id, borrowed_at
FROM loans
WHERE returned_at IS NULL;
```

**Expected result:** 6 staff members (no class); 13 loans that are still borrowed.

Now the classic mistake:

```sql
SELECT full_name FROM users WHERE class_name = NULL;
```

**Expected result:** **0 rows**, without any error. Always use `IS NULL` / `IS NOT NULL`.

## Step 8 - Sort with ORDER BY

```sql
SELECT title, published_year
FROM books
ORDER BY published_year DESC, title ASC;
```

**Expected result:** newest books first (2022), and books with the same year sorted alphabetically.

## Step 9 - Paging with LIMIT and OFFSET

This is how an application shows "page 1, page 2, ...". Always combine it with `ORDER BY`, otherwise the order is not guaranteed.

```sql
SELECT book_id, title FROM books ORDER BY book_id LIMIT 5;            -- page 1
SELECT book_id, title FROM books ORDER BY book_id LIMIT 5 OFFSET 5;   -- page 2
```

**Expected result:** book ids 1-5, then 6-10.

## Step 10 - Remove duplicates with DISTINCT

```sql
SELECT DISTINCT language FROM books;

SELECT DISTINCT class_name
FROM users
WHERE class_name IS NOT NULL
ORDER BY class_name;
```

**Expected result:** 2 languages; 5 classes (10-A, 10-B, 11-A, 11-B, 12-A).

---

## Practice

1. List the e-mail and full name of every teacher (`role_id = 2`).
2. List the 3 thickest books (most pages): title and page count.
3. List the EPUB books published before 2000.
4. Which distinct `user_id`s have ever borrowed book 1?

<details>
<summary>Solutions</summary>

```sql
-- 1  (4 teachers)
SELECT email, full_name FROM users WHERE role_id = 2;

-- 2  (Kamus Bahasa Indonesia Pelajar, Python Crash Course, Bumi Manusia)
SELECT title, page_count FROM books ORDER BY page_count DESC LIMIT 3;

-- 3  (Bumi Manusia, Animal Farm, Nineteen Eighty-Four)
SELECT title, published_year
FROM books
WHERE file_format = 'EPUB' AND published_year < 2000;

-- 4  (7 users)
SELECT DISTINCT user_id FROM loans WHERE book_id = 1 ORDER BY user_id;
```

</details>

Previous: [Lesson 00 - Getting started](00-getting-started.md) | Next: [Lesson 02 - Functions and CASE](02-functions-and-case.md)
