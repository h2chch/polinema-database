# Lesson 09 - CTEs and window functions

**You will learn:** naming subqueries with `WITH` (CTE), recursive CTEs for trees and calendars, and window functions: `ROW_NUMBER`, `RANK`, `DENSE_RANK`, `NTILE`, `PARTITION BY`, running totals, moving averages, `LAG`/`LEAD` and share of total. These examples work with MariaDB 10.6+.

```sql
USE ebook_lending;
```

---

## Step 1 - A simple CTE

A CTE is a named subquery written **before** the main query. It reads top to bottom instead of inside out.

```sql
WITH active_loans AS (
    SELECT book_id, COUNT(*) AS in_use
    FROM loans
    WHERE returned_at IS NULL
    GROUP BY book_id
)
SELECT b.title,
       b.total_licenses,
       COALESCE(a.in_use, 0)                    AS in_use,
       b.total_licenses - COALESCE(a.in_use, 0) AS available
FROM books b
LEFT JOIN active_loans a ON a.book_id = b.book_id
ORDER BY available, b.title;
```

**Expected result:** the same as the correlated subquery in lesson 07, with _Learning SQL_ first (0 available).

## Step 2 - Chained CTEs

Each CTE can use the ones defined before it.

```sql
WITH loans_per_user AS (
    SELECT user_id, COUNT(*) AS loans
    FROM loans
    GROUP BY user_id
),
stats AS (
    SELECT AVG(loans) AS avg_loans FROM loans_per_user
)
SELECT u.full_name, lpu.loans, ROUND(s.avg_loans, 2) AS avg_loans
FROM loans_per_user lpu
JOIN users u ON u.user_id = lpu.user_id
CROSS JOIN stats s
WHERE lpu.loans > s.avg_loans
ORDER BY lpu.loans DESC;
```

**Expected result:** 14 users above the average of 2.95. Compare this with practice 2 of lesson 07: same answer, easier to read.

## Step 3 - Recursive CTE: category tree

A recursive CTE has an **anchor** part (the starting rows) and a **recursive** part that joins back to the CTE, connected with `UNION ALL`. It repeats until the recursive part returns no new rows.

```sql
WITH RECURSIVE category_tree AS (
    -- anchor: top-level categories
    SELECT category_id, category_name, parent_category_id,
           0 AS depth,
           CAST(category_name AS CHAR(200)) AS path
    FROM categories
    WHERE parent_category_id IS NULL

    UNION ALL

    -- recursive: children of rows found so far
    SELECT c.category_id, c.category_name, c.parent_category_id,
           t.depth + 1,
           CONCAT(t.path, ' > ', c.category_name)
    FROM categories c
    JOIN category_tree t ON t.category_id = c.parent_category_id
)
SELECT CONCAT(REPEAT('    ', depth), category_name) AS tree, path
FROM category_tree
ORDER BY path;
```

**Expected result:** 11 rows shown as an indented tree, for example `Science > Physics`.

> The `CAST(... AS CHAR(200))` matters: the anchor part decides the column type. Without it, `path` would be cut off at the length of the longest top-level name.

## Step 4 - Recursive CTE: calendar without gaps

`GROUP BY` only produces months that have data. To show months with 0 loans, generate the months first and then `LEFT JOIN` the loans to them.

```sql
WITH RECURSIVE months AS (
    SELECT DATE_FORMAT(CURDATE() - INTERVAL 5 MONTH, '%Y-%m-01') AS month_start
    UNION ALL
    SELECT DATE_FORMAT(month_start + INTERVAL 1 MONTH, '%Y-%m-01')
    FROM months
    WHERE month_start < DATE_FORMAT(CURDATE(), '%Y-%m-01')
)
SELECT DATE_FORMAT(m.month_start, '%Y-%m') AS month,
       COUNT(l.loan_id)                   AS loans
FROM months m
LEFT JOIN loans l
       ON l.borrowed_at >= m.month_start
      AND l.borrowed_at <  m.month_start + INTERVAL 1 MONTH
GROUP BY m.month_start
ORDER BY m.month_start;
```

**Expected result:** exactly 6 rows, one per month including the current one.

## Step 5 - Window functions: aggregate without collapsing rows

`GROUP BY` returns one row per group. A window function (`... OVER (...)`) keeps **every row** and adds the group's value next to it.

```sql
SELECT b.title,
       b.page_count,
       c.category_name,
       AVG(b.page_count) OVER ()                           AS avg_all_books,
       AVG(b.page_count) OVER (PARTITION BY b.category_id) AS avg_in_category,
       COUNT(*)          OVER (PARTITION BY b.category_id) AS books_in_category
FROM books b
JOIN categories c ON c.category_id = b.category_id
ORDER BY c.category_name, b.title;
```

**Expected result:** 20 rows. `OVER ()` uses all rows (371.75 on every row); `PARTITION BY` restarts the calculation for each category.

## Step 6 - Ranking functions

```sql
WITH book_popularity AS (
    SELECT b.book_id, b.title, COUNT(l.loan_id) AS times_borrowed
    FROM books b
    LEFT JOIN loans l ON l.book_id = b.book_id
    GROUP BY b.book_id, b.title
)
SELECT title,
       times_borrowed,
       ROW_NUMBER() OVER (ORDER BY times_borrowed DESC, title) AS row_num,
       RANK()       OVER (ORDER BY times_borrowed DESC)        AS rnk,
       DENSE_RANK() OVER (ORDER BY times_borrowed DESC)        AS dense_rnk,
       NTILE(4)     OVER (ORDER BY times_borrowed DESC)        AS quartile
FROM book_popularity
ORDER BY row_num;
```

**Expected result:** look at rows 2 and 3 (_Belajar Python_ and _Learning SQL_, both 6):

| Function     | Ties                | After a tie      |
| ------------ | ------------------- | ---------------- |
| `ROW_NUMBER` | always unique: 2, 3 | 4                |
| `RANK`       | same: 2, 2          | skips to 4       |
| `DENSE_RANK` | same: 2, 2          | continues with 3 |

## Step 7 - Top-N per group

This is one of the most useful patterns: rank inside each group, then filter on the rank.

```sql
-- most borrowed book in each category
WITH ranked AS (
    SELECT c.category_name,
           b.title,
           COUNT(l.loan_id) AS times_borrowed,
           RANK() OVER (PARTITION BY c.category_id
                        ORDER BY COUNT(l.loan_id) DESC) AS rnk
    FROM books b
    JOIN categories c ON c.category_id = b.category_id
    LEFT JOIN loans l ON l.book_id = b.book_id
    GROUP BY c.category_id, c.category_name, b.book_id, b.title
)
SELECT category_name, title, times_borrowed
FROM ranked
WHERE rnk = 1
ORDER BY times_borrowed DESC;
```

**Expected result:** _Laskar Pelangi_ for _Novel_. Categories with a tie show several books.

> A window function cannot be used in `WHERE`, because `WHERE` runs before the window is calculated. That is why the rank is computed in a CTE and filtered outside it.

```sql
-- top 2 readers in every class
WITH reader_counts AS (
    SELECT u.class_name, u.full_name, COUNT(*) AS loans,
           DENSE_RANK() OVER (PARTITION BY u.class_name ORDER BY COUNT(*) DESC) AS pos
    FROM loans l
    JOIN users u ON u.user_id = l.user_id
    WHERE u.class_name IS NOT NULL
    GROUP BY u.class_name, u.user_id, u.full_name
)
SELECT class_name, pos, full_name, loans
FROM reader_counts
WHERE pos <= 2
ORDER BY class_name, pos;
```

## Step 8 - Running total and moving average

With `ORDER BY` inside `OVER`, the window grows row by row.

```sql
WITH daily AS (
    SELECT DATE(borrowed_at) AS day, COUNT(*) AS loans
    FROM loans
    GROUP BY DATE(borrowed_at)
)
SELECT day,
       loans,
       SUM(loans) OVER (ORDER BY day) AS running_total,
       ROUND(AVG(loans) OVER (ORDER BY day
                              ROWS BETWEEN 6 PRECEDING AND CURRENT ROW), 2) AS moving_avg_7_rows
FROM daily
ORDER BY day;
```

**Expected result:** `running_total` ends at 56 on the last row.

## Step 9 - LAG and LEAD

`LAG` reads a value from the **previous** row in the window and `LEAD` from the **next** one. A named `WINDOW` clause avoids repeating the definition.

```sql
-- days between consecutive loans of the same user
SELECT u.full_name,
       b.title,
       l.borrowed_at,
       LAG(l.borrowed_at) OVER w                          AS previous_loan,
       DATEDIFF(l.borrowed_at, LAG(l.borrowed_at) OVER w) AS days_since_previous
FROM loans l
JOIN users u ON u.user_id = l.user_id
JOIN books b ON b.book_id = l.book_id
WINDOW w AS (PARTITION BY l.user_id ORDER BY l.borrowed_at)
ORDER BY u.full_name, l.borrowed_at;
```

**Expected result:** each user's first loan has `previous_loan = NULL`.

```sql
-- month-over-month growth
WITH monthly AS (
    SELECT DATE_FORMAT(borrowed_at, '%Y-%m') AS month, COUNT(*) AS loans
    FROM loans
    GROUP BY month
)
SELECT month,
       loans,
       LAG(loans) OVER (ORDER BY month)         AS prev_month,
       loans - LAG(loans) OVER (ORDER BY month) AS change_abs,
       ROUND(100 * (loans - LAG(loans) OVER (ORDER BY month))
                 / LAG(loans) OVER (ORDER BY month), 1) AS change_pct
FROM monthly
ORDER BY month;
```

## Step 10 - Share of total

A window function can wrap an aggregate: `SUM(COUNT(*)) OVER ()` = the sum of all group counts.

```sql
SELECT r.role_name,
       COUNT(*)                                         AS loans,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_all_loans
FROM loans l
JOIN users u ON u.user_id = l.user_id
JOIN roles r ON r.role_id = u.role_id
GROUP BY r.role_name;
```

**Expected result:** student 78.6%, teacher 17.9%, admin 3.6%.

---

## Practice

1. Number each user's loans 1..n in the order they were borrowed.
2. Show each user's **first** borrowed book (build on question 1).
3. For each book, show the latest reviewer and their rating.

<details>
<summary>Solutions</summary>

```sql
-- 1
SELECT user_id, loan_id, borrowed_at,
       ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY borrowed_at) AS loan_no
FROM loans;

-- 2  (19 rows)
WITH numbered AS (
    SELECT l.user_id, l.book_id, l.borrowed_at,
           ROW_NUMBER() OVER (PARTITION BY l.user_id ORDER BY l.borrowed_at) AS loan_no
    FROM loans l
)
SELECT u.full_name, b.title, n.borrowed_at
FROM numbered n
JOIN users u ON u.user_id = n.user_id
JOIN books b ON b.book_id = n.book_id
WHERE n.loan_no = 1;

-- 3
WITH r AS (
    SELECT br.*,
           ROW_NUMBER() OVER (PARTITION BY br.book_id ORDER BY br.created_at DESC) AS rn
    FROM book_reviews br
)
SELECT b.title, u.full_name, r.rating, r.created_at
FROM r
JOIN books b ON b.book_id = r.book_id
JOIN users u ON u.user_id = r.user_id
WHERE r.rn = 1;
```

</details>

Previous: [Lesson 08](08-union-and-set-operations.md) | Next: [Lesson 10 - Views, procedures, triggers, indexes](10-views-procedures-triggers.md)
