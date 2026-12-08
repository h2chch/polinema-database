# Lesson 10 - Views, stored procedures, triggers and indexes

**You will learn:** saving queries as **views**, putting business rules in **stored procedures** with error handling (`SIGNAL`), auditing changes automatically with **triggers**, and making queries fast with **indexes** and `EXPLAIN`.

```sql
USE ebook_lending;
SET SQL_SAFE_UPDATES = 0;   -- see lesson 03
```

> [!IMPORTANT]
> Unlike the earlier lessons, the procedure calls in Step 4 **commit** their changes. Re-run the setup scripts afterwards if you want the original data back. The views, procedures and triggers you create stay in the database until you drop them (see Step 9).

---

## Step 1 - Create views

A view is a saved `SELECT` that you can query like a table. It stores no data; the query runs every time you use the view.

```sql
CREATE OR REPLACE VIEW v_loan_details AS
SELECT l.loan_id,
       u.user_id,
       u.full_name,
       u.class_name,
       r.role_name,
       b.book_id,
       b.title,
       c.category_name,
       l.borrowed_at,
       l.due_at,
       l.returned_at,
       CASE
           WHEN l.returned_at IS NULL AND l.due_at < NOW() THEN 'OVERDUE'
           WHEN l.returned_at IS NULL                     THEN 'ACTIVE'
           WHEN l.returned_at > l.due_at                  THEN 'RETURNED_LATE'
           ELSE 'RETURNED'
       END AS status,
       GREATEST(DATEDIFF(COALESCE(l.returned_at, NOW()), l.due_at), 0) AS days_late
FROM loans l
JOIN users u      ON u.user_id     = l.user_id
JOIN roles r      ON r.role_id     = u.role_id
JOIN books b      ON b.book_id     = l.book_id
JOIN categories c ON c.category_id = b.category_id;
```

```sql
CREATE OR REPLACE VIEW v_book_availability AS
SELECT b.book_id,
       b.title,
       b.total_licenses,
       COUNT(l.loan_id)                    AS in_use,
       b.total_licenses - COUNT(l.loan_id) AS available
FROM books b
LEFT JOIN loans l ON l.book_id = b.book_id AND l.returned_at IS NULL
GROUP BY b.book_id, b.title, b.total_licenses;
```

## Step 2 - Use the views

Compare how short these queries are now:

```sql
SELECT full_name, title, due_at, days_late
FROM v_loan_details
WHERE status = 'OVERDUE';

SELECT * FROM v_book_availability WHERE available = 0;

SELECT status, COUNT(*) FROM v_loan_details GROUP BY status;
```

**Expected result:** 4 overdue loans; _Learning SQL_; status counts RETURNED 27, RETURNED_LATE 16, ACTIVE 9, OVERDUE 4.

## Step 3 - Create stored procedures

A stored procedure is a named program stored in the database. Here it enforces all the lending rules from lesson 04 and returns a clear error message when a rule fails.

`DELIMITER //` temporarily changes the statement terminator so the `;` characters inside the procedure body do not end the `CREATE PROCEDURE` statement too early. Run this **whole block at once**: in Workbench, select everything and press `Ctrl+Shift+Enter`; in the CLI, paste it all.

```sql
DROP PROCEDURE IF EXISTS sp_borrow_book;
DROP PROCEDURE IF EXISTS sp_return_book;

DELIMITER //

CREATE PROCEDURE sp_borrow_book(
    IN  p_user_id INT UNSIGNED,
    IN  p_book_id INT UNSIGNED,
    OUT p_loan_id INT UNSIGNED
)
BEGIN
    DECLARE v_is_active   BOOLEAN;
    DECLARE v_licenses    SMALLINT;
    DECLARE v_book_in_use INT;

    -- on any error: undo and pass the error on to the caller
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET p_loan_id = NULL;
    START TRANSACTION;

    SELECT is_active INTO v_is_active
    FROM users
    WHERE user_id = p_user_id;

    -- lock the book row so concurrent borrowers wait here
    SELECT total_licenses INTO v_licenses
    FROM books WHERE book_id = p_book_id
    FOR UPDATE;

    IF v_is_active IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'User not found';
    ELSEIF NOT v_is_active THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'User account is disabled';
    ELSEIF v_licenses IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Book not found';
    END IF;

    IF EXISTS (SELECT 1 FROM loans
               WHERE user_id = p_user_id AND book_id = p_book_id AND returned_at IS NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'You already borrowed this book';
    END IF;

    SELECT COUNT(*) INTO v_book_in_use
    FROM loans WHERE book_id = p_book_id AND returned_at IS NULL;

    IF v_book_in_use >= v_licenses THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No free license, try again later';
    END IF;

    INSERT INTO loans (user_id, book_id, borrowed_at, due_at)
    VALUES (p_user_id, p_book_id, NOW(), NOW() + INTERVAL 14 DAY);

    SET p_loan_id = LAST_INSERT_ID();
    COMMIT;
END //

CREATE PROCEDURE sp_return_book(
    IN p_loan_id INT UNSIGNED,
    IN p_user_id INT UNSIGNED
)
BEGIN
    UPDATE loans
    SET returned_at = NOW()
    WHERE loan_id = p_loan_id
      AND user_id = p_user_id
      AND returned_at IS NULL;

    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Loan not found or already returned';
    END IF;
END //

DELIMITER ;
```

**Expected result:** no output, just "0 row(s) affected". Check that the procedures exist:

```sql
SHOW PROCEDURE STATUS WHERE Db = 'ebook_lending';
```

## Step 4 - Call the procedures

Run these **one at a time** and read each result.

```sql
-- a. Mega borrows 'Biologi untuk SMA Kelas XI'
CALL sp_borrow_book(19, 5, @loan_id);
SELECT @loan_id, l.* FROM loans l WHERE loan_id = @loan_id;
```

**Expected:** a new loan id and a loan due in 14 days.

```sql
-- b. 'Learning SQL' is fully borrowed
CALL sp_borrow_book(19, 11, @loan_id);
```

**Expected:** `Error 1644: No free license, try again later`

```sql
-- c. disabled user
CALL sp_borrow_book(20, 5, @loan_id);
```

**Expected:** `Error 1644: User account is disabled`

```sql
-- d. the same book twice
CALL sp_borrow_book(19, 5, @loan_id);
```

**Expected:** `Error 1644: You already borrowed this book`

```sql
-- e. return it, then try to return it again
SET @last_loan_id = (SELECT MAX(loan_id) FROM loans WHERE user_id = 19);
CALL sp_return_book(@last_loan_id, 19);
CALL sp_return_book(@last_loan_id, 19);
```

**Expected:** the first call succeeds; the second fails with `Loan not found or already returned`.

**Try it:** let Mega Wati borrow _Data Science from Scratch_ (book 20, only 1 license), then let another user borrow it too. The second call fails with _No free license, try again later_.

## Step 5 - Triggers: automatic audit log

A trigger runs automatically when a row is inserted, updated or deleted. Inside it, `OLD` is the row before the change and `NEW` the row after it.

First create the log table:

```sql
CREATE TABLE IF NOT EXISTS user_audit_log (
    audit_id   BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id    INT UNSIGNED    NOT NULL,
    action     VARCHAR(50)     NOT NULL,
    old_value  VARCHAR(255)    NULL,
    new_value  VARCHAR(255)    NULL,
    changed_at DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_user_audit_log PRIMARY KEY (audit_id)
);
```

Then the trigger. Run it as **one block**, just like the procedures:

```sql
DROP TRIGGER IF EXISTS trg_users_after_update;

DELIMITER //

CREATE TRIGGER trg_users_after_update
AFTER UPDATE ON users
FOR EACH ROW
BEGIN
    -- never copy hashes into the log, only record THAT it changed
    IF NOT (NEW.password_hash <=> OLD.password_hash) THEN
        INSERT INTO user_audit_log (user_id, action) VALUES (NEW.user_id, 'PASSWORD_CHANGED');
    END IF;

    IF NOT (NEW.role_id <=> OLD.role_id) THEN
        INSERT INTO user_audit_log (user_id, action, old_value, new_value)
        VALUES (NEW.user_id, 'ROLE_CHANGED', OLD.role_id, NEW.role_id);
    END IF;

    IF NOT (NEW.is_active <=> OLD.is_active) THEN
        INSERT INTO user_audit_log (user_id, action, old_value, new_value)
        VALUES (NEW.user_id, IF(NEW.is_active, 'ACTIVATED', 'DEACTIVATED'), OLD.is_active, NEW.is_active);
    END IF;
END //

DELIMITER ;
```

`<=>` is the `NULL`-safe equals operator: `NULL <=> NULL` is true.

## Step 6 - Test the trigger

```sql
START TRANSACTION;

UPDATE users SET password_hash = '$2y$10$another.demo.hash' WHERE user_id = 8;
UPDATE users SET is_active = FALSE WHERE user_id = 19;

SELECT * FROM user_audit_log;

ROLLBACK;
```

**Expected result:** 2 log rows, `PASSWORD_CHANGED` for user 8 and `DEACTIVATED` for user 19. You did not insert them yourself; the trigger did. The `ROLLBACK` also removes the log rows, because they were part of the same transaction.

## Step 7 - Indexes and EXPLAIN

An index works like the index at the back of a book: MariaDB can jump straight to matching rows instead of reading the whole table. `EXPLAIN` shows how MariaDB plans to run a query.

```sql
SHOW INDEX FROM loans;
```

```sql
EXPLAIN SELECT * FROM loans WHERE user_id = 7 AND returned_at IS NULL;
```

**Expected result:** `key = ix_loans_user_returned`; the index is used.

```sql
EXPLAIN SELECT * FROM loans WHERE due_at < NOW() AND returned_at IS NULL;
```

**Expected result:** `type = ALL`, meaning a full table scan, because no index starts with these columns.

Add an index and check again:

```sql
CREATE INDEX ix_loans_due_returned ON loans (returned_at, due_at);

EXPLAIN SELECT * FROM loans WHERE due_at < NOW() AND returned_at IS NULL;
```

**Expected result:** `key = ix_loans_due_returned`.

> With only 56 rows, MariaDB may still decide that a full scan is cheaper. That is normal for tiny tables. The plan changes as the table grows.

## Step 8 - Functions on a column disable its index

```sql
EXPLAIN SELECT * FROM users WHERE LOWER(email) = 'andi.saputra@polinema.edu';
EXPLAIN SELECT * FROM users WHERE email        = 'andi.saputra@polinema.edu';
```

**Expected result:** the first is a full scan (`type = ALL`), the second uses the unique index (`type = const`). Because the database collation is case-insensitive, `LOWER()` is not even needed.

MariaDB's `ANALYZE FORMAT=JSON` runs the query and shows the plan with actual execution statistics:

```sql
ANALYZE FORMAT=JSON
SELECT b.title, COUNT(*)
FROM loans l
JOIN books b ON b.book_id = l.book_id
GROUP BY b.title;
```

## Step 9 - Clean up (optional)

```sql
DROP INDEX ix_loans_due_returned ON loans;
DROP TRIGGER IF EXISTS trg_users_after_update;
DROP TABLE IF EXISTS user_audit_log;
DROP PROCEDURE IF EXISTS sp_borrow_book;
DROP PROCEDURE IF EXISTS sp_return_book;
DROP VIEW IF EXISTS v_loan_details, v_book_availability;
```

Or simply re-run the two setup scripts, which recreate the whole database.

---

## Practice

1. Create a view `v_student_activity` with one row per student: name, class, total loans and active loans.
2. Write a procedure `sp_user_summary(IN p_email VARCHAR(255))` that returns the user's name, role and number of active loans.
3. Which index would speed up `SELECT * FROM book_reviews WHERE book_id = 1 ORDER BY created_at DESC`? Check with `EXPLAIN` before and after.

<details>
<summary>Solutions</summary>

```sql
-- 1
CREATE OR REPLACE VIEW v_student_activity AS
SELECT u.user_id, u.full_name, u.class_name,
       COUNT(l.loan_id)           AS total_loans,
       SUM(l.returned_at IS NULL) AS active_loans
FROM users u
LEFT JOIN loans l ON l.user_id = u.user_id
WHERE u.role_id = 3
GROUP BY u.user_id, u.full_name, u.class_name;

-- 2
DELIMITER //
CREATE PROCEDURE sp_user_summary(IN p_email VARCHAR(255))
BEGIN
    SELECT u.full_name, r.role_name,
           (SELECT COUNT(*) FROM loans l
             WHERE l.user_id = u.user_id AND l.returned_at IS NULL) AS active_loans
    FROM users u
    JOIN roles r ON r.role_id = u.role_id
    WHERE u.email = p_email;
END //
DELIMITER ;

CALL sp_user_summary('andi.saputra@polinema.edu');

-- 3
EXPLAIN SELECT * FROM book_reviews WHERE book_id = 1 ORDER BY created_at DESC;
CREATE INDEX ix_book_reviews_book_created ON book_reviews (book_id, created_at);
EXPLAIN SELECT * FROM book_reviews WHERE book_id = 1 ORDER BY created_at DESC;
-- "Using filesort" disappears from the Extra column
```

</details>

Previous: [Lesson 09](09-cte-and-window-functions.md) | Next: [Lesson 11 - Reporting case studies](11-reporting-case-studies.md)
