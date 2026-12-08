# Lesson 08 - UNION and set operations

**You will learn:** stacking result sets on top of each other with `UNION` and `UNION ALL`, plus `INTERSECT` and `EXCEPT`. Use cases include a directory built from several tables, a user activity timeline, total rows and an alerts dashboard.

```sql
USE ebook_lending;
```

**Rules for combining queries:**

1. Every query must return the **same number of columns** with compatible types.
2. Column names come from the **first** query.
3. A final `ORDER BY` / `LIMIT` sorts or limits the **whole** result.

```mermaid
flowchart LR
    A[Query A] --> U{UNION ALL<br/>A + B}
    B[Query B] --> U
    A --> I{INTERSECT<br/>in A and B}
    B --> I
    A --> E{EXCEPT<br/>in A, not in B}
    B --> E
```

---

## Step 1 - UNION vs. UNION ALL

```sql
SELECT country FROM authors
UNION
SELECT country FROM publishers;
```

**Expected result:** 3 rows. `UNION` removes duplicates.

```sql
SELECT country FROM authors
UNION ALL
SELECT country FROM publishers;
```

**Expected result:** 23 rows (16 + 7). `UNION ALL` keeps everything and is faster because it does not need to remove duplicates. Use it unless you actually need duplicates removed.

## Step 2 - One list from different tables

Add a constant column to show where each row comes from.

```sql
SELECT 'Author'    AS kind, full_name      AS name, country FROM authors
UNION ALL
SELECT 'Publisher' AS kind, publisher_name AS name, country FROM publishers
ORDER BY kind, name;
```

**Expected result:** 23 rows, authors first.

## Step 3 - Activity timeline

The classic `UNION` use case: merge different events into one feed, sorted by time.

```sql
SET @user_id = 7;

SELECT borrowed_at AS event_time, 'BORROWED' AS event, b.title AS detail
FROM loans l JOIN books b ON b.book_id = l.book_id
WHERE l.user_id = @user_id

UNION ALL

SELECT returned_at, 'RETURNED', b.title
FROM loans l JOIN books b ON b.book_id = l.book_id
WHERE l.user_id = @user_id AND l.returned_at IS NOT NULL

UNION ALL

SELECT created_at, CONCAT('REVIEWED (', rating, '/5)'), b.title
FROM book_reviews r JOIN books b ON b.book_id = r.book_id
WHERE r.user_id = @user_id

UNION ALL

SELECT last_login_at, 'LAST LOGIN', ''
FROM users
WHERE user_id = @user_id AND last_login_at IS NOT NULL

ORDER BY event_time DESC;
```

**Expected result:** 12 events for Andi: 6 borrowed, 4 returned, 1 review and the last login, newest first.

**Try it:** change `@user_id` to 12 and run it again.

## Step 4 - Detail rows plus a TOTAL row

```sql
SELECT label, loans
FROM (
    SELECT r.role_name AS label, COUNT(*) AS loans, 1 AS sort_key
    FROM loans l
    JOIN users u ON u.user_id = l.user_id
    JOIN roles r ON r.role_id = u.role_id
    GROUP BY r.role_name

    UNION ALL

    SELECT 'TOTAL', COUNT(*), 2
    FROM loans
) AS t
ORDER BY sort_key, loans DESC;
```

**Expected result:** student 44, teacher 10, admin 2, TOTAL 56. The helper column `sort_key` keeps the total at the bottom.

## Step 5 - Alerts dashboard

Different problems, each found by its own query, shown as one list:

```sql
SELECT 'Overdue loan' AS alert,
       CONCAT(u.full_name, ' - ', b.title, ' (', DATEDIFF(NOW(), l.due_at), ' days late)') AS detail
FROM loans l
JOIN users u ON u.user_id = l.user_id
JOIN books b ON b.book_id = l.book_id
WHERE l.returned_at IS NULL AND l.due_at < NOW()

UNION ALL

SELECT 'Fully borrowed book', b.title
FROM books b
WHERE b.total_licenses <= (SELECT COUNT(*) FROM loans l
                           WHERE l.book_id = b.book_id AND l.returned_at IS NULL)

UNION ALL

SELECT 'Never borrowed book', b.title
FROM books b
WHERE NOT EXISTS (SELECT 1 FROM loans l WHERE l.book_id = b.book_id)

UNION ALL

SELECT 'Inactive user with history', u.full_name
FROM users u
WHERE u.is_active = FALSE
  AND EXISTS (SELECT 1 FROM loans l WHERE l.user_id = u.user_id);
```

**Expected result:** 9 alerts: 4 overdue loans, 1 fully borrowed book, 3 never-borrowed books and 1 inactive user.

## Step 6 - INTERSECT (MySQL 8.0.31+)

Rows that appear in **both** results.

```sql
-- users who borrowed an English AND an Indonesian book
SELECT l.user_id FROM loans l JOIN books b ON b.book_id = l.book_id WHERE b.language = 'English'
INTERSECT
SELECT l.user_id FROM loans l JOIN books b ON b.book_id = l.book_id WHERE b.language = 'Indonesian';
```

**Expected result:** 12 user ids.

## Step 7 - EXCEPT (MySQL 8.0.31+)

Rows in the first result that are **not** in the second.

```sql
-- users who borrowed books but never reviewed
SELECT user_id FROM loans
EXCEPT
SELECT user_id FROM book_reviews;
```

**Expected result:** user ids 2, 5, 6 and 20.

On older MySQL versions, write the same thing with `NOT EXISTS`:

```sql
SELECT DISTINCT l.user_id
FROM loans l
WHERE NOT EXISTS (SELECT 1 FROM book_reviews r WHERE r.user_id = l.user_id);
```

---

## Practice

1. Build one contact list with a `source` column: all user e-mails, plus `info@<publisher name in lower case without spaces or quotes>.example` for each publisher.
2. Books that teachers borrowed but students never did. Write it once with `EXCEPT` and once with `NOT EXISTS`.

<details>
<summary>Solutions</summary>

```sql
-- 1  (27 rows)
SELECT 'user' AS source, email FROM users
UNION ALL
SELECT 'publisher',
       CONCAT('info@', LOWER(REPLACE(REPLACE(publisher_name, ' ', ''), '''', '')), '.example')
FROM publishers;

-- 2  (book ids 8 and 18)
SELECT l.book_id FROM loans l JOIN users u ON u.user_id = l.user_id WHERE u.role_id = 2
EXCEPT
SELECT l.book_id FROM loans l JOIN users u ON u.user_id = l.user_id WHERE u.role_id = 3;

SELECT DISTINCT l.book_id
FROM loans l
JOIN users u ON u.user_id = l.user_id
WHERE u.role_id = 2
  AND NOT EXISTS (SELECT 1
                  FROM loans l2
                  JOIN users u2 ON u2.user_id = l2.user_id
                  WHERE u2.role_id = 3 AND l2.book_id = l.book_id);
```

</details>

Previous: [Lesson 07](07-subqueries.md) | Next: [Lesson 09 - CTEs and window functions](09-cte-and-window-functions.md)
