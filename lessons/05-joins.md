# Lesson 05 - JOINs

**You will learn:** combining tables with `INNER JOIN`, `LEFT JOIN`, `RIGHT JOIN`, self join, anti join, `CROSS JOIN`, many-to-many through a junction table, and the difference between filtering in `ON` and in `WHERE`.

```sql
USE ebook_lending;
```

How the main tables connect:

```mermaid
flowchart LR
    roles --> users
    users --> loans
    books --> loans
    categories --> books
    publishers --> books
    books --> book_authors
    authors --> book_authors
    categories -. parent .-> categories
```

---

## Step 1 - INNER JOIN

`INNER JOIN` (or just `JOIN`) keeps only the rows that have a match on both sides. Short table aliases (`u`, `r`) keep queries readable.

```sql
SELECT u.full_name, u.email, r.role_name
FROM users u
INNER JOIN roles r ON r.role_id = u.role_id
ORDER BY r.role_name, u.full_name;
```

**Expected result:** 20 rows: every user with the name of their role instead of a number.

## Step 2 - Join three or more tables

Add one `JOIN` per table and follow the foreign keys.

```sql
SELECT b.title, c.category_name, p.publisher_name
FROM books b
JOIN categories c ON c.category_id  = b.category_id
JOIN publishers p ON p.publisher_id = b.publisher_id
ORDER BY c.category_name, b.title;
```

```sql
SELECT l.loan_id, u.full_name, r.role_name, b.title, l.borrowed_at, l.returned_at
FROM loans l
JOIN users u ON u.user_id = l.user_id
JOIN roles r ON r.role_id = u.role_id
JOIN books b ON b.book_id = l.book_id
ORDER BY l.borrowed_at DESC;
```

**Expected result:** 20 books; 56 loans with readable names.

## Step 3 - Many-to-many

A book can have several authors and an author several books. The `book_authors` junction table connects them.

```sql
SELECT b.title, a.full_name AS author, ba.author_order
FROM books b
JOIN book_authors ba ON ba.book_id  = b.book_id
JOIN authors a       ON a.author_id = ba.author_id
ORDER BY b.title, ba.author_order;
```

**Expected result:** 21 rows. _Matematika Wajib Kelas X_ and _Pemrograman Web dengan PHP dan MariaDB_ appear twice (2 authors each). _Kamus Bahasa Indonesia Pelajar_ is **missing** because it has no author.

## Step 4 - LEFT JOIN

`LEFT JOIN` keeps **every** row of the left table. When there is no match, the right-side columns are `NULL`.

```sql
SELECT b.title, a.full_name AS author
FROM books b
LEFT JOIN book_authors ba ON ba.book_id  = b.book_id
LEFT JOIN authors a       ON a.author_id = ba.author_id
ORDER BY b.book_id;
```

**Expected result:** 22 rows. _Kamus Bahasa Indonesia Pelajar_ now appears with author `NULL`.

Count loans per user, **including users with 0 loans**:

```sql
SELECT u.full_name, COUNT(l.loan_id) AS total_loans
FROM users u
LEFT JOIN loans l ON l.user_id = u.user_id
GROUP BY u.user_id, u.full_name
ORDER BY total_loans DESC;
```

**Expected result:** 20 rows, Mega Wati with 0. `COUNT(l.loan_id)` skips `NULL`s, while `COUNT(*)` would wrongly count 1.

## Step 5 - Anti join: find rows WITHOUT a match

`LEFT JOIN` + `WHERE right.key IS NULL` = "has no ...".

```sql
-- books never borrowed
SELECT b.book_id, b.title
FROM books b
LEFT JOIN loans l ON l.book_id = b.book_id
WHERE l.loan_id IS NULL;
```

**Expected result:** books 16, 17 and 20.

```sql
-- authors without books
SELECT a.full_name
FROM authors a
LEFT JOIN book_authors ba ON ba.author_id = a.author_id
WHERE ba.book_id IS NULL;
```

**Expected result:** Tere Liye.

## Step 6 - Condition in ON vs. WHERE

This is one of the most common join mistakes. Run both queries and compare.

```sql
-- A: condition in ON -> every book is kept, only ACTIVE loans are attached
SELECT b.title, l.loan_id AS active_loan
FROM books b
LEFT JOIN loans l ON l.book_id = b.book_id AND l.returned_at IS NULL
ORDER BY b.book_id;
```

```sql
-- B: condition in WHERE -> filters AFTER the join
SELECT b.title, l.loan_id AS active_loan
FROM books b
LEFT JOIN loans l ON l.book_id = b.book_id
WHERE l.returned_at IS NULL;
```

**Expected result:**

- **A** lists all 20 books (books 1 and 11 twice). Books without an active loan show `NULL`.
- **B** loses books whose loans are all returned (for example _Biologi untuk SMA Kelas XI_), but keeps never-borrowed books, because their `returned_at` is `NULL` too. This is almost never what you want.

**Rule:** conditions on the **right** table of a `LEFT JOIN` go in `ON`.

## Step 7 - RIGHT JOIN

`RIGHT JOIN` is a `LEFT JOIN` with the tables swapped. Most people write `LEFT JOIN` only.

```sql
SELECT c.category_name, b.title
FROM books b
RIGHT JOIN categories c ON c.category_id = b.category_id
ORDER BY c.category_name;
```

**Expected result:** _Technology_ appears with title `NULL`; it only has books through its sub-category _Programming_.

## Step 8 - Self join

Join a table to itself using two different aliases.

```sql
-- each category with its parent
SELECT child.category_name  AS category,
       parent.category_name AS parent_category
FROM categories child
LEFT JOIN categories parent ON parent.category_id = child.parent_category_id
ORDER BY COALESCE(parent.category_name, child.category_name), child.category_name;
```

**Expected result:** _Physics_ and _Biology_ under _Science_, _Programming_ under _Technology_, and so on.

```sql
-- who borrowed the same books as Andi (user 7)?
SELECT DISTINCT other.full_name, b.title
FROM loans mine
JOIN loans other_loan ON other_loan.book_id = mine.book_id
                     AND other_loan.user_id <> mine.user_id
JOIN users other      ON other.user_id = other_loan.user_id
JOIN books b          ON b.book_id = mine.book_id
WHERE mine.user_id = 7
ORDER BY b.title, other.full_name;
```

This is the basis of "readers who borrowed this also borrowed ..." recommendations.

## Step 9 - CROSS JOIN

Every row of A combined with every row of B. It is useful as a skeleton for reports that must show all combinations.

```sql
SELECT r.role_name, f.file_format
FROM roles r
CROSS JOIN (SELECT DISTINCT file_format FROM books) f
ORDER BY r.role_name, f.file_format;
```

**Expected result:** 3 roles × 2 formats = 6 rows.

## Step 10 - JOIN ... USING

Shorthand when the column has the same name in both tables:

```sql
SELECT title, category_name
FROM books
JOIN categories USING (category_id);
```

---

## Practice

1. List currently borrowed books: borrower name, class, title and `due_at`, earliest due first.
2. List every publisher with its books, including publishers without books.
3. Which students have never borrowed anything?
4. Show each review with the reviewer's name, role, book title and rating.

<details>
<summary>Solutions</summary>

```sql
-- 1  (13 rows)
SELECT u.full_name, u.class_name, b.title, l.due_at
FROM loans l
JOIN users u ON u.user_id = l.user_id
JOIN books b ON b.book_id = l.book_id
WHERE l.returned_at IS NULL
ORDER BY l.due_at;

-- 2
SELECT p.publisher_name, b.title
FROM publishers p
LEFT JOIN books b ON b.publisher_id = p.publisher_id
ORDER BY p.publisher_name, b.title;

-- 3  (Mega Wati)
SELECT u.full_name, u.class_name
FROM users u
JOIN roles r ON r.role_id = u.role_id
LEFT JOIN loans l ON l.user_id = u.user_id
WHERE r.role_name = 'student'
  AND l.loan_id IS NULL;

-- 4  (17 rows)
SELECT u.full_name, r.role_name, b.title, br.rating
FROM book_reviews br
JOIN users u ON u.user_id = br.user_id
JOIN roles r ON r.role_id = u.role_id
JOIN books b ON b.book_id = br.book_id
ORDER BY br.rating DESC, b.title;
```

</details>

Previous: [Lesson 04](04-auth-and-lending-flows.md) | Next: [Lesson 06 - GROUP BY and aggregation](06-group-by-aggregation.md)
