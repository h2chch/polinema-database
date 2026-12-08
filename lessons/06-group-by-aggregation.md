# Lesson 06 - GROUP BY and aggregation

**You will learn:** `COUNT`, `SUM`, `AVG`, `MIN`, `MAX`, `GROUP BY`, `HAVING`, conditional aggregation (pivot), `GROUP_CONCAT` and `WITH ROLLUP`.

```sql
USE ebook_lending;
```

---

## Step 1 - Aggregate the whole table

Aggregate functions turn many rows into one value.

```sql
SELECT COUNT(*)            AS total_books,
       SUM(total_licenses) AS total_licenses,
       AVG(page_count)     AS avg_pages,
       MIN(published_year) AS oldest_year,
       MAX(published_year) AS newest_year
FROM books;
```

**Expected result:** one row: 20 books, 56 licenses, oldest 1945, newest 2022.

The three kinds of `COUNT`:

```sql
SELECT COUNT(*)                AS all_loans,
       COUNT(returned_at)      AS returned_loans,
       COUNT(DISTINCT user_id) AS distinct_borrowers,
       COUNT(DISTINCT book_id) AS distinct_books
FROM loans;
```

**Expected result:** 56, 43, 19, 17.

| Form                  | Counts                         |
| --------------------- | ------------------------------ |
| `COUNT(*)`            | rows                           |
| `COUNT(col)`          | rows where `col` is not `NULL` |
| `COUNT(DISTINCT col)` | different non-`NULL` values    |

## Step 2 - GROUP BY

`GROUP BY` makes one group per distinct value, and the aggregate runs **per group**.

```sql
SELECT language, COUNT(*) AS books
FROM books
GROUP BY language;
```

**Expected result:** English 6, Indonesian 14.

```sql
SELECT r.role_name, COUNT(*) AS users
FROM users u
JOIN roles r ON r.role_id = u.role_id
GROUP BY r.role_name;
```

**Expected result:** admin 2, teacher 4, student 14.

```sql
-- most popular books
SELECT b.title, COUNT(l.loan_id) AS times_borrowed
FROM books b
LEFT JOIN loans l ON l.book_id = b.book_id
GROUP BY b.book_id, b.title
ORDER BY times_borrowed DESC, b.title;
```

**Expected result:** _Laskar Pelangi_ first with 7, then _Belajar Python untuk Pemula_ and _Learning SQL_ with 6.

> [!NOTE]
> For predictable results, put every non-aggregated selected column in `GROUP BY`. With `ONLY_FULL_GROUP_BY` enabled, MariaDB rejects queries that do not follow this rule; it is not enabled by default.

Group by several columns:

```sql
SELECT u.class_name, b.language, COUNT(*) AS loans
FROM loans l
JOIN users u ON u.user_id = l.user_id
JOIN books b ON b.book_id = l.book_id
WHERE u.class_name IS NOT NULL
GROUP BY u.class_name, b.language
ORDER BY u.class_name, b.language;
```

Group by an expression, such as loans per month:

```sql
SELECT DATE_FORMAT(borrowed_at, '%Y-%m') AS loan_month,
       COUNT(*)                          AS loans
FROM loans
GROUP BY loan_month
ORDER BY loan_month;
```

## Step 3 - HAVING filters groups

The order in which MariaDB logically processes a query:

```mermaid
flowchart LR
    A[FROM / JOIN] --> B[WHERE<br/>filters rows] --> C[GROUP BY] --> D[HAVING<br/>filters groups] --> E[SELECT] --> F[ORDER BY] --> G[LIMIT]
```

```sql
-- books borrowed at least 4 times
SELECT b.title, COUNT(*) AS times_borrowed
FROM loans l
JOIN books b ON b.book_id = l.book_id
GROUP BY b.book_id, b.title
HAVING COUNT(*) >= 4
ORDER BY times_borrowed DESC;
```

**Expected result:** 7 books.

Both `WHERE` and `HAVING` in one query:

```sql
SELECT u.full_name, u.class_name, COUNT(*) AS loans
FROM loans l
JOIN users u ON u.user_id = l.user_id
WHERE u.role_id = 3
  AND l.borrowed_at >= NOW() - INTERVAL 6 MONTH   -- row filter
GROUP BY u.user_id, u.full_name, u.class_name
HAVING loans > 3                                  -- group filter
ORDER BY loans DESC;
```

**Expected result:** Andi Saputra with 6 loans, then Bella Safitri, Citra Dewi, Fajar Nugroho and Hadi Kusuma with 4 each.

## Step 4 - Conditional aggregation (pivot)

In MariaDB a comparison returns 1 (true) or 0 (false), so `SUM(condition)` counts the rows where the condition is true.

```sql
SELECT u.full_name,
       COUNT(*)                                        AS total,
       SUM(l.returned_at IS NULL)                      AS active,
       SUM(l.returned_at IS NULL AND l.due_at < NOW()) AS overdue,
       SUM(l.returned_at > l.due_at)                   AS returned_late,
       ROUND(100 * AVG(l.returned_at <= l.due_at), 1)  AS pct_on_time
FROM loans l
JOIN users u ON u.user_id = l.user_id
GROUP BY u.user_id, u.full_name
ORDER BY total DESC;
```

`AVG()` ignores the `NULL`s of active loans, so `pct_on_time` only covers returned loans.

The portable version with `CASE`, which works in every database:

```sql
SELECT r.role_name,
       SUM(CASE WHEN b.language = 'English'    THEN 1 ELSE 0 END) AS english_loans,
       SUM(CASE WHEN b.language = 'Indonesian' THEN 1 ELSE 0 END) AS indonesian_loans
FROM loans l
JOIN users u ON u.user_id = l.user_id
JOIN roles r ON r.role_id = u.role_id
JOIN books b ON b.book_id = l.book_id
GROUP BY r.role_name;
```

## Step 5 - GROUP_CONCAT

Join the values of a group into one text cell.

```sql
SELECT b.title,
       GROUP_CONCAT(a.full_name ORDER BY ba.author_order SEPARATOR ', ') AS authors
FROM books b
LEFT JOIN book_authors ba ON ba.book_id  = b.book_id
LEFT JOIN authors a       ON a.author_id = ba.author_id
GROUP BY b.book_id, b.title;
```

**Expected result:** 20 rows. _Matematika Wajib Kelas X_ shows `Budi Santoso, Rina Kartika`.

```sql
SELECT class_name, GROUP_CONCAT(full_name ORDER BY full_name) AS students
FROM users
WHERE class_name IS NOT NULL
GROUP BY class_name;
```

## Step 6 - WITH ROLLUP: subtotals and a grand total

```sql
SELECT COALESCE(r.role_name, '== ALL ROLES ==')  AS role_name,
       COALESCE(b.file_format, '-- subtotal --') AS file_format,
       COUNT(*)                                  AS loans
FROM loans l
JOIN users u ON u.user_id = l.user_id
JOIN roles r ON r.role_id = u.role_id
JOIN books b ON b.book_id = l.book_id
GROUP BY r.role_name, b.file_format WITH ROLLUP;
```

**Expected result:** for every role an EPUB and a PDF row, a subtotal row, and a final `== ALL ROLES ==` row with 56.

## Step 7 - Average rating per book

```sql
SELECT b.title,
       COUNT(br.review_id)      AS reviews,
       ROUND(AVG(br.rating), 2) AS avg_rating
FROM books b
LEFT JOIN book_reviews br ON br.book_id = b.book_id
GROUP BY b.book_id, b.title
HAVING reviews > 0
ORDER BY avg_rating DESC, reviews DESC;
```

**Expected result:** _Bumi Manusia_ and _Belajar Python untuk Pemula_ come first (5.00, but only 1 review each), then _Laskar Pelangi_ (4.67 from 3 reviews). Think about it: is a single 5-star review really better?

---

## Practice

1. Number of books per category name, including empty categories.
2. Average loan duration in days (returned loans only) per role.
3. Classes whose students borrowed more than 6 books in total.
4. For each publisher: number of books and total licenses, most licenses first.

<details>
<summary>Solutions</summary>

```sql
-- 1
SELECT c.category_name, COUNT(b.book_id) AS books
FROM categories c
LEFT JOIN books b ON b.category_id = c.category_id
GROUP BY c.category_id, c.category_name
ORDER BY books DESC;

-- 2
SELECT r.role_name,
       ROUND(AVG(DATEDIFF(l.returned_at, l.borrowed_at)), 1) AS avg_days
FROM loans l
JOIN users u ON u.user_id = l.user_id
JOIN roles r ON r.role_id = u.role_id
WHERE l.returned_at IS NOT NULL
GROUP BY r.role_name;

-- 3
SELECT u.class_name, COUNT(*) AS loans
FROM loans l
JOIN users u ON u.user_id = l.user_id
WHERE u.class_name IS NOT NULL
GROUP BY u.class_name
HAVING COUNT(*) > 6;

-- 4
SELECT p.publisher_name,
       COUNT(b.book_id)                AS books,
       COALESCE(SUM(b.total_licenses), 0) AS licenses
FROM publishers p
LEFT JOIN books b ON b.publisher_id = p.publisher_id
GROUP BY p.publisher_id, p.publisher_name
ORDER BY licenses DESC;
```

</details>

Previous: [Lesson 05](05-joins.md) | Next: [Lesson 07 - Subqueries](07-subqueries.md)
