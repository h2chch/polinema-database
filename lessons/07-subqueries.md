# Lesson 07 - Subqueries

**You will learn:** a query inside a query: scalar subqueries, `IN`, `EXISTS`/`NOT EXISTS`, correlated subqueries, derived tables, `ANY`/`ALL`, and subqueries in `UPDATE`. You will also see why `NOT IN` is dangerous with `NULL`.

```sql
USE ebook_lending;
```

---

## Step 1 - Scalar subquery

A subquery that returns exactly **one value** can be used anywhere a value is allowed.

```sql
-- books thicker than average
SELECT title, page_count
FROM books
WHERE page_count > (SELECT AVG(page_count) FROM books)
ORDER BY page_count DESC;
```

**Expected result:** 8 books. The average is 371.75 pages; run the inner `SELECT` alone to check.

As a column:

```sql
SELECT title,
       page_count,
       page_count - (SELECT ROUND(AVG(page_count)) FROM books) AS diff_from_avg
FROM books;
```

## Step 2 - IN with a subquery

The subquery returns a **list** of values.

```sql
-- users who currently hold an English book
SELECT full_name
FROM users
WHERE user_id IN (
    SELECT l.user_id
    FROM loans l
    JOIN books b ON b.book_id = l.book_id
    WHERE l.returned_at IS NULL
      AND b.language = 'English'
);
```

**Expected result:** 4 users: Ani Lestari, Andi Saputra, Citra Dewi and Lukman Hakim.

> Tip: run the inner query on its own first to see the list it produces.

## Step 3 - The NOT IN trap

```sql
-- books never borrowed: works
SELECT title FROM books
WHERE book_id NOT IN (SELECT book_id FROM loans);
```

**Expected result:** 3 books.

Now a subquery that contains `NULL`. All teachers have `class_name = NULL`:

```sql
SELECT full_name FROM users
WHERE class_name NOT IN (SELECT class_name FROM users WHERE role_id = 2);
```

**Expected result:** **0 rows**, without any error. `x NOT IN (..., NULL)` is never true, because "x is not unknown" is itself unknown.

Use `NOT EXISTS` instead. It is `NULL`-safe:

```sql
SELECT b.title
FROM books b
WHERE NOT EXISTS (SELECT 1 FROM loans l WHERE l.book_id = b.book_id);
```

## Step 4 - EXISTS

`EXISTS` asks "is there at least one row?". The `SELECT 1` value does not matter.

```sql
-- users who wrote at least one review
SELECT u.full_name
FROM users u
WHERE EXISTS (SELECT 1 FROM book_reviews br WHERE br.user_id = u.user_id);
```

**Expected result:** 15 users.

```sql
-- users who borrowed but never reviewed
SELECT u.full_name
FROM users u
WHERE EXISTS     (SELECT 1 FROM loans l        WHERE l.user_id = u.user_id)
  AND NOT EXISTS (SELECT 1 FROM book_reviews r WHERE r.user_id = u.user_id);
```

**Expected result:** Joko Susilo, Dedi Kurniawan, Maria Ulfa and Nanda Rizki.

## Step 5 - Correlated subquery

The inner query refers to the outer row (`b.book_id`), so it runs once **per outer row**.

```sql
-- available licenses per book
SELECT b.title,
       b.total_licenses,
       b.total_licenses - (SELECT COUNT(*)
                           FROM loans l
                           WHERE l.book_id = b.book_id
                             AND l.returned_at IS NULL) AS available
FROM books b
ORDER BY available, b.title;
```

**Expected result:** _Learning SQL_ first with 0 available.

```sql
-- each user's most recent loan
SELECT u.full_name, b.title, l.borrowed_at
FROM loans l
JOIN users u ON u.user_id = l.user_id
JOIN books b ON b.book_id = l.book_id
WHERE l.borrowed_at = (SELECT MAX(l2.borrowed_at)
                       FROM loans l2
                       WHERE l2.user_id = l.user_id)
ORDER BY l.borrowed_at DESC;
```

**Expected result:** 19 rows, one per borrower.

## Step 6 - Derived table (subquery in FROM)

A subquery in `FROM` acts like a temporary table and **must have an alias**.

```sql
-- average loans per student, per class
SELECT class_name,
       COUNT(*)             AS students,
       SUM(loans)           AS loans,
       ROUND(AVG(loans), 2) AS avg_loans_per_student
FROM (
    SELECT u.user_id, u.class_name, COUNT(l.loan_id) AS loans
    FROM users u
    LEFT JOIN loans l ON l.user_id = u.user_id
    WHERE u.role_id = 3
    GROUP BY u.user_id, u.class_name
) AS per_student
GROUP BY class_name
ORDER BY avg_loans_per_student DESC;
```

This is "aggregate of an aggregate": first count per student, then average per class.

## Step 7 - ANY / ALL

```sql
-- books longer than ALL English books
SELECT title, page_count
FROM books
WHERE page_count > ALL (SELECT page_count FROM books WHERE language = 'English');
```

**Expected result:** only _Kamus Bahasa Indonesia Pelajar_ (720 > 544). `> ANY (...)` would mean "longer than at least one".

## Step 8 - Subquery in UPDATE

MySQL does not allow a subquery to read the same table you are updating (error 1093). Wrapping it in a derived table works around this.

```sql
START TRANSACTION;

-- give 1 extra license to every book that is fully borrowed right now
UPDATE books
SET total_licenses = total_licenses + 1
WHERE book_id IN (
    SELECT book_id FROM (
        SELECT b.book_id
        FROM books b
        JOIN loans l ON l.book_id = b.book_id AND l.returned_at IS NULL
        GROUP BY b.book_id, b.total_licenses
        HAVING COUNT(*) >= b.total_licenses
    ) AS full_books
);

SELECT ROW_COUNT() AS books_updated;

ROLLBACK;
```

**Expected result:** `books_updated` = 1 (_Learning SQL_).

---

## Practice

1. Books in the same category as _Learning SQL_, excluding itself.
2. Users who borrowed more books than the average borrower.
3. Authors who have at least one book that was never borrowed.

<details>
<summary>Solutions</summary>

```sql
-- 1  (4 books)
SELECT title FROM books
WHERE category_id = (SELECT category_id FROM books WHERE title = 'Learning SQL')
  AND title <> 'Learning SQL';

-- 2  (14 users; the average is 56 / 19 = 2.95)
SELECT u.full_name, COUNT(*) AS loans
FROM loans l
JOIN users u ON u.user_id = l.user_id
GROUP BY u.user_id, u.full_name
HAVING COUNT(*) > (SELECT AVG(cnt)
                   FROM (SELECT COUNT(*) AS cnt FROM loans GROUP BY user_id) AS x);

-- 3  (Hendra Gunawan, Joel Grus)
SELECT DISTINCT a.full_name
FROM authors a
JOIN book_authors ba ON ba.author_id = a.author_id
WHERE NOT EXISTS (SELECT 1 FROM loans l WHERE l.book_id = ba.book_id);
```

</details>

Previous: [Lesson 06](06-group-by-aggregation.md) | Next: [Lesson 08 - UNION and set operations](08-union-and-set-operations.md)
