# Lesson 11 - Reporting case studies

**You will learn:** how to answer real business questions by combining everything from the earlier lessons: joins, `GROUP BY`/`HAVING`, conditional aggregation, subqueries, `UNION ALL`, CTEs and window functions.

Each case follows the same steps:

1. **Read the question**: who asks and why.
2. **Plan**: which tables, which grain (one row per what?), which techniques.
3. **Run the query**.
4. **Check the result** against the notes.

```sql
USE ebook_lending;
```

This lesson does not depend on the views from lesson 10. For the best results, reload the sample data first so all the numbers below match.

---

## R1 - Dashboard KPIs

**Question (librarian):** _"Give me the key numbers on one screen."_

**Plan:** one row, with each number from its own scalar subquery.

```sql
SELECT
    (SELECT COUNT(*) FROM books)                                              AS total_titles,
    (SELECT SUM(total_licenses) FROM books)                                   AS total_licenses,
    (SELECT COUNT(*) FROM users WHERE is_active)                              AS active_users,
    (SELECT COUNT(*) FROM loans WHERE returned_at IS NULL)                    AS loans_out_now,
    (SELECT COUNT(*) FROM loans WHERE returned_at IS NULL AND due_at < NOW()) AS overdue_now,
    (SELECT COUNT(*) FROM loans WHERE borrowed_at >= NOW() - INTERVAL 30 DAY) AS loans_last_30_days,
    (SELECT COUNT(*) FROM users
      WHERE last_login_at >= NOW() - INTERVAL 30 DAY)                         AS users_logged_in_30_days,
    (SELECT ROUND(AVG(rating), 2) FROM book_reviews)                          AS avg_rating;
```

**Check:** 20 titles, 56 licenses, 19 active users, 13 out, 4 overdue, 15 loans in 30 days, 15 users logged in, average rating 4.00.

---

## R2 - Monthly circulation report

**Question (headmaster):** _"How many loans and returns per month over the last 6 months, and how many returns were on time? Show months with no activity too."_

**Plan:**

- Generate 6 months with a recursive CTE (lesson 09), so empty months still appear.
- Aggregate loans by borrow month and returns by return month **separately**. They are different events in different months.
- `LEFT JOIN` both to the calendar; `NULLIF` prevents division by zero; a window `SUM` adds a cumulative total.

```sql
WITH RECURSIVE months AS (
    SELECT CAST(DATE_FORMAT(CURDATE() - INTERVAL 5 MONTH, '%Y-%m-01') AS DATE) AS month_start
    UNION ALL
    SELECT month_start + INTERVAL 1 MONTH FROM months
    WHERE month_start < CAST(DATE_FORMAT(CURDATE(), '%Y-%m-01') AS DATE)
),
borrowed AS (
    SELECT CAST(DATE_FORMAT(borrowed_at, '%Y-%m-01') AS DATE) AS month_start,
           COUNT(*)                AS loans,
           COUNT(DISTINCT user_id) AS borrowers
    FROM loans
    GROUP BY month_start
),
returned AS (
    SELECT CAST(DATE_FORMAT(returned_at, '%Y-%m-01') AS DATE) AS month_start,
           COUNT(*)                  AS returns,
           SUM(returned_at > due_at) AS late_returns
    FROM loans
    WHERE returned_at IS NOT NULL
    GROUP BY month_start
)
SELECT DATE_FORMAT(m.month_start, '%Y-%m')                                    AS month,
       COALESCE(b.loans, 0)                                                   AS loans,
       COALESCE(b.borrowers, 0)                                               AS unique_borrowers,
       COALESCE(r.returns, 0)                                                 AS returns,
       COALESCE(r.late_returns, 0)                                            AS late_returns,
       ROUND(100 * (1 - COALESCE(r.late_returns, 0) / NULLIF(r.returns, 0)), 1) AS on_time_pct,
       SUM(COALESCE(b.loans, 0)) OVER (ORDER BY m.month_start)                AS cumulative_loans
FROM months m
LEFT JOIN borrowed b ON b.month_start = m.month_start
LEFT JOIN returned r ON r.month_start = m.month_start
ORDER BY m.month_start;
```

**Check:** 6 rows. `on_time_pct` is `NULL` (not an error) in a month without returns.

---

## R3 - Overdue list with fine estimate

**Question (librarian):** _"Who must return what, how late is it, and what would the fine be at Rp 1.000 per day?"_

**Plan:** active loans past `due_at`; `COUNT(*) OVER (PARTITION BY user)` flags users with several overdue books without collapsing the rows.

```sql
SELECT u.full_name,
       COALESCE(u.class_name, r.role_name)    AS class_or_role,
       u.email,
       b.title,
       DATE(l.due_at)                         AS due_date,
       DATEDIFF(NOW(), l.due_at)              AS days_late,
       DATEDIFF(NOW(), l.due_at) * 1000       AS fine_estimate_idr,
       COUNT(*) OVER (PARTITION BY u.user_id) AS overdue_books_of_user
FROM loans l
JOIN users u ON u.user_id = l.user_id
JOIN roles r ON r.role_id = u.role_id
JOIN books b ON b.book_id = l.book_id
WHERE l.returned_at IS NULL
  AND l.due_at < NOW()
ORDER BY days_late DESC;
```

**Check:** 4 rows. Maria Ulfa tops the list at 11 days late.

---

## R4 - License utilisation (last 90 days)

**Question (headmaster):** _"We pay per license. Which e-books need more licenses and which are wasted money?"_

**Plan:** for each loan, count only the days that fall inside the 90-day window, using `GREATEST`/`LEAST`-style clipping. Then compare used license-days with available license-days (`licenses × 90`).

```mermaid
gantt
    dateFormat  YYYY-MM-DD
    axisFormat  %d %b
    section Window
    90-day period             :w, 2026-09-09, 90d
    section Loans
    counted from window start :a, 2026-09-01, 20d
    fully counted             :b, 2026-10-10, 14d
    still active (until today):c, 2026-11-28, 10d
```

```sql
SET @period_start = NOW() - INTERVAL 90 DAY;

WITH usage_days AS (
    SELECT l.book_id,
           SUM(GREATEST(0, DATEDIFF(COALESCE(l.returned_at, NOW()),
                                    GREATEST(l.borrowed_at, @period_start)))) AS used_days
    FROM loans l
    WHERE COALESCE(l.returned_at, NOW()) > @period_start
    GROUP BY l.book_id
)
SELECT b.title,
       b.total_licenses,
       COALESCE(ud.used_days, 0)                                           AS used_license_days,
       b.total_licenses * 90                                               AS available_license_days,
       ROUND(100 * COALESCE(ud.used_days, 0) / (b.total_licenses * 90), 1) AS utilisation_pct,
       CASE
           WHEN COALESCE(ud.used_days, 0) / (b.total_licenses * 90) >= 0.5 THEN 'Buy more licenses'
           WHEN COALESCE(ud.used_days, 0) = 0                               THEN 'Not used - promote or drop'
           ELSE 'OK'
       END AS advice
FROM books b
LEFT JOIN usage_days ud ON ud.book_id = b.book_id
ORDER BY utilisation_pct DESC;
```

**Check:** 20 rows. Books never borrowed in the window are advised _Not used_.

---

## R5 - Category popularity per role

**Question (librarian):** _"Which main categories do students and teachers read? We want to plan purchases."_

**Plan:** roll sub-categories up to their parent with a self join, then pivot by role with `SUM(condition)` and add a share of the total with a window function.

```sql
SELECT COALESCE(parent.category_name, c.category_name)  AS main_category,
       SUM(r.role_name = 'student')                     AS student_loans,
       SUM(r.role_name = 'teacher')                     AS teacher_loans,
       SUM(r.role_name = 'admin')                       AS admin_loans,
       COUNT(*)                                         AS total_loans,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_all
FROM loans l
JOIN users u                ON u.user_id     = l.user_id
JOIN roles r                ON r.role_id     = u.role_id
JOIN books b                ON b.book_id     = l.book_id
JOIN categories c           ON c.category_id = b.category_id
LEFT JOIN categories parent ON parent.category_id = c.parent_category_id
GROUP BY main_category
ORDER BY total_loans DESC;
```

**Check:** _Technology_ (all the programming books) and _Fiction_ lead; `pct_of_all` adds up to 100.

---

## R6 - Class leaderboard

**Question (headmaster):** _"Which class reads the most? How many students take part, and who is the top reader of each class?"_

**Plan:**

1. `student_stats`: one row per active student, including students with 0 loans (`LEFT JOIN`).
2. `top_reader`: `ROW_NUMBER` per class.
3. Group per class, join the top reader and rank the classes with `RANK()`.

```sql
WITH student_stats AS (
    SELECT u.user_id,
           u.full_name,
           u.class_name,
           COUNT(l.loan_id)              AS loans,
           SUM(l.returned_at > l.due_at) AS late
    FROM users u
    LEFT JOIN loans l ON l.user_id = u.user_id
    WHERE u.role_id = 3 AND u.is_active
    GROUP BY u.user_id, u.full_name, u.class_name
),
top_reader AS (
    SELECT class_name, full_name, loans,
           ROW_NUMBER() OVER (PARTITION BY class_name ORDER BY loans DESC, full_name) AS rn
    FROM student_stats
)
SELECT s.class_name,
       COUNT(*)                                    AS students,
       SUM(s.loans > 0)                            AS students_who_read,
       ROUND(100 * SUM(s.loans > 0) / COUNT(*), 0) AS participation_pct,
       SUM(s.loans)                                AS total_loans,
       ROUND(AVG(s.loans), 1)                      AS avg_loans_per_student,
       COALESCE(SUM(s.late), 0)                    AS late_returns,
       t.full_name                                 AS top_reader,
       RANK() OVER (ORDER BY SUM(s.loans) DESC)    AS class_rank
FROM student_stats s
JOIN top_reader t ON t.class_name = s.class_name AND t.rn = 1
GROUP BY s.class_name, t.full_name
ORDER BY class_rank;
```

**Check:** 5 classes. 10-A ranks first with Andi Saputra as top reader. 10-B shows less than 100% participation because of Mega Wati.

---

## R7 - Borrower reliability score

**Question (librarian):** _"Who returns books on time, and who should get a reminder?"_

```sql
WITH per_user AS (
    SELECT u.user_id, u.full_name, r.role_name,
           COUNT(*)                                        AS loans,
           SUM(l.returned_at IS NOT NULL)                  AS returned,
           SUM(l.returned_at <= l.due_at)                  AS on_time,
           SUM(l.returned_at IS NULL AND l.due_at < NOW()) AS overdue_now,
           MAX(GREATEST(DATEDIFF(COALESCE(l.returned_at, NOW()), l.due_at), 0)) AS worst_delay_days
    FROM loans l
    JOIN users u ON u.user_id = l.user_id
    JOIN roles r ON r.role_id = u.role_id
    GROUP BY u.user_id, u.full_name, r.role_name
)
SELECT full_name,
       role_name,
       loans,
       on_time,
       ROUND(100 * on_time / NULLIF(returned, 0), 0) AS on_time_pct,
       overdue_now,
       worst_delay_days,
       CASE
           WHEN overdue_now > 0                      THEN 'Has overdue books'
           WHEN on_time / NULLIF(returned, 0) >= 0.9 THEN 'Reliable'
           WHEN on_time / NULLIF(returned, 0) >= 0.6 THEN 'Sometimes late'
           ELSE 'Often late'
       END AS label
FROM per_user
ORDER BY overdue_now DESC, on_time_pct ASC;
```

**Check:** 19 rows; 4 users labelled _Has overdue books_ at the top.

---

## R8 - Trending books

**Question (librarian):** _"Which books are getting more popular? Compare the last 60 days with the 60 days before."_

**Plan:** two time buckets as conditional sums in the same `GROUP BY`.

```sql
SELECT b.title,
       SUM(l.borrowed_at >= NOW() - INTERVAL 60 DAY)          AS last_60,
       SUM(l.borrowed_at <  NOW() - INTERVAL 60 DAY
           AND l.borrowed_at >= NOW() - INTERVAL 120 DAY)     AS prev_60,
       SUM(l.borrowed_at >= NOW() - INTERVAL 60 DAY)
     - SUM(l.borrowed_at <  NOW() - INTERVAL 60 DAY
           AND l.borrowed_at >= NOW() - INTERVAL 120 DAY)     AS trend
FROM books b
JOIN loans l ON l.book_id = b.book_id
WHERE l.borrowed_at >= NOW() - INTERVAL 120 DAY
GROUP BY b.book_id, b.title
ORDER BY trend DESC, last_60 DESC;
```

---

## R9 - Author report and the double-counting trap

**Question (librarian):** _"Loans and average rating per author."_

**The trap:** joining `loans` **and** `book_reviews` to `books` in one query multiplies rows. See it for yourself:

```sql
SELECT b.title,
       COUNT(l.loan_id)          AS wrong_loans,
       COUNT(DISTINCT l.loan_id) AS right_loans
FROM books b
LEFT JOIN loans l         ON l.book_id  = b.book_id
LEFT JOIN book_reviews br ON br.book_id = b.book_id
WHERE b.book_id = 1
GROUP BY b.title;
```

**Check:** `wrong_loans` = 21 (7 loans × 3 reviews), `right_loans` = 7.

**Plan:** aggregate each child table in its own CTE first (one row per book), and only then join.

```sql
WITH loan_counts AS (
    SELECT book_id, COUNT(*) AS loans FROM loans GROUP BY book_id
),
rating_stats AS (
    SELECT book_id, COUNT(*) AS reviews, SUM(rating) AS rating_sum
    FROM book_reviews GROUP BY book_id
)
SELECT a.full_name                                               AS author,
       COUNT(DISTINCT ba.book_id)                                AS books,
       COALESCE(SUM(lc.loans), 0)                                AS loans,
       COALESCE(SUM(rs.reviews), 0)                              AS reviews,
       ROUND(SUM(rs.rating_sum) / NULLIF(SUM(rs.reviews), 0), 2) AS avg_rating,
       GROUP_CONCAT(b.title ORDER BY b.title SEPARATOR '; ')     AS titles
FROM authors a
LEFT JOIN book_authors ba ON ba.author_id = a.author_id
LEFT JOIN books b         ON b.book_id    = ba.book_id
LEFT JOIN loan_counts lc  ON lc.book_id   = ba.book_id
LEFT JOIN rating_stats rs ON rs.book_id   = ba.book_id
GROUP BY a.author_id, a.full_name
ORDER BY loans DESC;
```

**Check:** Andrea Hirata leads with 9 loans (_Laskar Pelangi_ 7 + _Sang Pemimpi_ 2). Tere Liye appears with 0.

---

## R10 - Login activity

**Question (admin):** _"How many users actually use the system? Who has not logged in for a month?"_

```sql
SELECT r.role_name,
       COUNT(*)                                          AS users,
       SUM(u.last_login_at >= NOW() - INTERVAL 7 DAY)    AS logged_in_7d,
       SUM(u.last_login_at >= NOW() - INTERVAL 30 DAY)   AS logged_in_30d,
       SUM(u.last_login_at IS NULL)                      AS never_logged_in
FROM users u
JOIN roles r ON r.role_id = u.role_id
WHERE u.is_active
GROUP BY r.role_name WITH ROLLUP;
```

**Check:** the last row (`role_name` = `NULL`) is the grand total from `WITH ROLLUP`: 19 active users, 4 of whom never logged in.

```sql
-- active users to remind
SELECT u.full_name, u.email, u.last_login_at
FROM users u
WHERE u.is_active
  AND (u.last_login_at IS NULL OR u.last_login_at < NOW() - INTERVAL 30 DAY);
```

---

## R11 - Password reset audit

**Question (admin):** _"Who has a password reset pending, and which reset links have expired without being used?"_

```sql
SELECT email,
       full_name,
       reset_token_expiry,
       CASE
           WHEN reset_token_expiry < NOW() THEN 'EXPIRED'
           ELSE 'PENDING'
       END AS reset_status
FROM users
WHERE reset_token IS NOT NULL
ORDER BY reset_token_expiry DESC;
```

**Check:** 2 rows: Indah Sari PENDING (or EXPIRED if you loaded the data more than 25 minutes ago) and Gita Permata EXPIRED. Note that the report never shows the token hash.

---

## R12 - Current holdings per user

**Question (librarian):** _"Who holds the most books right now, and how many of them are overdue?"_

```sql
SELECT u.full_name,
       r.role_name,
       COUNT(l.loan_id)      AS active_loans,
       SUM(l.due_at < NOW()) AS overdue
FROM users u
JOIN roles r ON r.role_id = u.role_id
LEFT JOIN loans l ON l.user_id = u.user_id AND l.returned_at IS NULL
WHERE u.is_active
GROUP BY u.user_id, u.full_name, r.role_name
ORDER BY active_loans DESC, u.full_name;
```

**Check:** 19 rows; Andi Saputra comes first with 2 active loans, one of them overdue.

---

## R13 - Busiest weekdays

**Question (librarian):** _"On which days should the help desk have the most staff?"_

```sql
SELECT DAYNAME(l.borrowed_at) AS weekday,
       SUM(u.role_id = 3)     AS students,
       SUM(u.role_id = 2)     AS teachers,
       SUM(u.role_id = 1)     AS admins,
       COUNT(*)               AS total
FROM loans l
JOIN users u ON u.user_id = l.user_id
GROUP BY WEEKDAY(l.borrowed_at), DAYNAME(l.borrowed_at)
ORDER BY WEEKDAY(l.borrowed_at);
```

`WEEKDAY()` returns 0 for Monday, so sorting by it gives Monday to Sunday instead of alphabetical order.

---

## R14 - One-page monthly summary

**Question (headmaster):** _"One short summary I can paste into the newsletter."_

**Plan:** several small queries stacked with `UNION ALL`. A query with its own `ORDER BY ... LIMIT` must be wrapped in parentheses.

```sql
(SELECT '1. Top books (30 days)' AS section, b.title AS item, COUNT(*) AS value
 FROM loans l JOIN books b ON b.book_id = l.book_id
 WHERE l.borrowed_at >= NOW() - INTERVAL 30 DAY
 GROUP BY b.title
 ORDER BY value DESC
 LIMIT 3)
UNION ALL
(SELECT '2. Top readers (30 days)', u.full_name, COUNT(*)
 FROM loans l JOIN users u ON u.user_id = l.user_id
 WHERE l.borrowed_at >= NOW() - INTERVAL 30 DAY
 GROUP BY u.full_name
 ORDER BY COUNT(*) DESC
 LIMIT 3)
UNION ALL
(SELECT '3. Overdue loans', 'count', COUNT(*)
 FROM loans WHERE returned_at IS NULL AND due_at < NOW())
UNION ALL
(SELECT '4. New users (30 days)', 'count', COUNT(*)
 FROM users WHERE created_at >= NOW() - INTERVAL 30 DAY)
ORDER BY section, value DESC;
```

**Check:** section 3 shows 4 and section 4 shows 1 (Mega Wati).

---

## Challenges

There are no solutions for these. Compare your answers with a classmate's and check each other's results.

1. For every class, which category do its students borrow most?
2. The average number of days between returning a book and the same user's next loan.
3. Books whose average rating is above the average rating of their category.
4. Per month, the percentage of active students who borrowed at least one book.
5. Users who borrowed a book in the last 30 days but have not logged in during the last 7 days.

Previous: [Lesson 10](10-views-procedures-triggers.md) | Back to the [course overview](../README.md)
