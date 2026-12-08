# Lesson 04 - Authentication and lending flows

**You will learn:** the SQL a backend API runs for login, request authorisation, forgot/reset password, borrowing and returning a book. You also use prepared statements, user variables (`@name`), `SELECT ... INTO`, `SELECT ... FOR UPDATE` and `ROW_COUNT()`.

```sql
USE ebook_lending;
SET SQL_SAFE_UPDATES = 0;   -- Workbench only, see lesson 03
```

In this lesson `@variables` play the role of the API's input parameters.

> [!IMPORTANT]
> **SQL injection:** in application code, always send user input as parameters of a prepared statement (Step 1). Never build SQL by concatenating strings such as `"... WHERE email = '" + email + "'"`.

```mermaid
sequenceDiagram
    participant C as Client
    participant A as API
    participant D as MySQL
    C->>A: POST /auth/login (email, password)
    A->>D: SELECT user + password_hash by email
    A->>A: bcrypt.verify(password, password_hash)
    A->>D: UPDATE users SET last_login_at
    A-->>C: JWT {sub, role, exp}
    C->>A: GET /me/loans (Bearer JWT)
    A->>A: verify JWT signature and exp
    A->>D: SELECT user WHERE user_id = sub AND is_active
    A->>D: SELECT loans of user
    A-->>C: loans
```

The JWT is **stateless**: the API signs it and the client keeps it. The database does not store or track tokens.

---

## Step 1 - Prepared statements

This is what database drivers (PHP PDO, Node `mysql2`, Java JDBC, .NET `MySqlConnector`) do for you when you use `?` placeholders.

```sql
PREPARE find_user FROM
    'SELECT user_id, full_name FROM users WHERE email = ?';

SET @email = 'andi.saputra@polinema.edu';
EXECUTE find_user USING @email;

DEALLOCATE PREPARE find_user;
```

**Expected result:** one row: user 7, _Andi Saputra_. The value of `@email` is never parsed as SQL, so input like `' OR 1=1 --` is harmless.

## Step 2 - Login: fetch the account

The API looks up the user by e-mail. It then compares the typed password with `password_hash` using bcrypt **in the application**. The plain password never goes to the database.

```sql
SET @email = 'andi.saputra@polinema.edu';

SELECT u.user_id, u.email, u.password_hash, u.full_name, r.role_name
FROM users u
JOIN roles r ON r.role_id = u.role_id
WHERE u.email = @email
  AND u.is_active = TRUE;
```

**Expected result:** one row with role `student`. Try `nanda.rizki@polinema.edu`: 0 rows, because the account is disabled.

## Step 3 - Login: record the login, then authorise requests

When the password is correct, the API updates `last_login_at` and returns a signed JWT with the claims `{ sub: user_id, role, exp }`. Nothing about the token is stored.

```sql
START TRANSACTION;

-- 3a. remember when the user last logged in
SET @user_id = 7;

UPDATE users SET last_login_at = NOW() WHERE user_id = @user_id;

-- 3b. authorise a request: the API has verified the JWT signature and exp,
--     and checks that the user from `sub` still exists and is active
SELECT u.user_id, r.role_name
FROM users u
JOIN roles r ON r.role_id = u.role_id
WHERE u.user_id = @user_id
  AND u.is_active = TRUE;

ROLLBACK;
```

**Expected result:** 3b returns `7, student`. For user 20 (disabled) it returns 0 rows, so the API answers `401 Unauthorized` even though the token itself is still valid.

> Logout needs no SQL: the client simply deletes the token. Because tokens are not tracked, a token stays usable until its `exp`, so keep the lifetime short (for example 1 hour).

## Step 4 - Forgot password: create a reset token

The API generates a random token with a cryptographically secure generator, e-mails it as a link, hashes it with SHA-256 **in the application**, and stores only the hash in `users.reset_token`. The token is valid for 30 minutes. If the database leaks, the hashes cannot be used to reset passwords.

A user has at most one pending reset: a new request simply overwrites the previous token.

```sql
START TRANSACTION;

SET @email            = 'gita.permata@polinema.edu';
-- SHA-256 of 'demo-reset-token-004', computed by the API
SET @reset_token_hash = '4d50877ce7ef756485f890c3fb00b0e7c41ddf3c3f06e05584fdcd7c07ca8e2e';

UPDATE users
SET reset_token        = @reset_token_hash,
    reset_token_expiry = NOW() + INTERVAL 30 MINUTE
WHERE email = @email
  AND is_active = TRUE;

SELECT user_id, email, reset_token, reset_token_expiry FROM users WHERE email = @email;

ROLLBACK;
```

**Expected result:** Gita's expired token is replaced by the new one, valid for 30 minutes.

> The API always answers _"If the e-mail exists, you will receive a link"_, even when no row was inserted. That way attackers cannot find out which e-mails are registered.

## Step 5 - Reset password with the token

User 15 has the valid token `demo-reset-token-003`. It expires 25 minutes after you loaded the data, so re-run the setup scripts first if needed.

The API receives the token from the link, hashes it with SHA-256 and the new password with bcrypt, and passes both hashes to SQL.

```sql
START TRANSACTION;

-- SHA-256 of 'demo-reset-token-003', computed by the API
SET @reset_token_hash = 'c5cc4b43a9fde93f01e3c490a14841e82dbec51eac3c776d0d6d264fbd23294a';
SET @new_hash         = '$2y$10$NEW.HASH.CREATED.BY.THE.API.WITH.BCRYPT...........';

-- 5a. find and LOCK the user (SELECT ... INTO keeps old values on no match, so reset first)
SET @reset_user_id = NULL;

SELECT user_id
INTO @reset_user_id
FROM users
WHERE reset_token = @reset_token_hash
  AND reset_token_expiry > NOW()
  AND is_active = TRUE
FOR UPDATE;

SELECT @reset_user_id;

-- 5b. store the new password and clear the token so it cannot be used again
UPDATE users
SET password_hash      = @new_hash,
    reset_token        = NULL,
    reset_token_expiry = NULL
WHERE user_id = @reset_user_id;

SELECT user_id, email, password_hash, reset_token, updated_at FROM users WHERE user_id = 15;

ROLLBACK;
```

**Expected result:** `@reset_user_id` = 15, the new hash is stored and `reset_token` is `NULL`. If you get `NULL`, the token is invalid, already used or expired, and the API answers `400 Bad Request`. Try the hash of `demo-reset-token-002` (expired, `5df2729c66fb9f2c90e94653591816a79a0cbd969625dd423edd14613a559a43`).

`FOR UPDATE` locks the user row until `COMMIT`/`ROLLBACK`, so two parallel requests cannot use the same token twice.

## Step 6 - Borrow a book: check the rules

Business rules:

1. the user is active
2. the user does not already hold this book
3. the book has a free license (active loans below `total_licenses`)

There is no limit on how many books a user may hold, and every loan lasts 14 days.

First, show all the facts the rules need. This is useful for a helpful error message.

```sql
SET @user_id = 7;   -- Andi, already holds 2 books
SET @book_id = 1;

SELECT u.full_name,
       u.is_active,
       (SELECT COUNT(*) FROM loans l
         WHERE l.user_id = u.user_id AND l.book_id = @book_id
           AND l.returned_at IS NULL)                                  AS already_holding,
       b.total_licenses,
       (SELECT COUNT(*) FROM loans l
         WHERE l.book_id = b.book_id AND l.returned_at IS NULL)        AS licenses_in_use
FROM users u
CROSS JOIN books b
WHERE u.user_id = @user_id
  AND b.book_id = @book_id;
```

**Expected result:** `is_active` 1, `already_holding` 0, `total_licenses` 3, `licenses_in_use` 2. Every rule passes.

## Step 7 - Borrow a book: insert only when all rules pass

The `INSERT ... SELECT` only produces a row when every condition is true. Locking the book row with `FOR UPDATE` makes concurrent borrowers of the same book wait, so the last license cannot be given out twice.

```sql
START TRANSACTION;

SELECT book_id FROM books WHERE book_id = @book_id FOR UPDATE;

INSERT INTO loans (user_id, book_id, borrowed_at, due_at)
SELECT u.user_id, b.book_id, NOW(), NOW() + INTERVAL 14 DAY
FROM users u
JOIN books b ON b.book_id = @book_id
WHERE u.user_id = @user_id
  AND u.is_active = TRUE
  AND NOT EXISTS (SELECT 1 FROM loans l
                   WHERE l.user_id = u.user_id AND l.book_id = b.book_id
                     AND l.returned_at IS NULL)
  AND (SELECT COUNT(*) FROM loans l
        WHERE l.book_id = b.book_id AND l.returned_at IS NULL) < b.total_licenses;

SELECT ROW_COUNT() AS loan_created;

SELECT * FROM loans WHERE user_id = @user_id AND returned_at IS NULL;

ROLLBACK;
```

**Expected result:** `loan_created` = 1, and Andi has 3 active loans with the new one due in 14 days.

**Try it:** set `@book_id = 11` (_Learning SQL_, both licenses in use) and run steps 6 and 7 again. `loan_created` = 0.

## Step 8 - Return a book

The `user_id` condition stops a user from returning someone else's loan. The `returned_at IS NULL` condition makes the call safe to repeat.

```sql
START TRANSACTION;

SET @user_id = 7, @loan_id = NULL;

SELECT loan_id INTO @loan_id
FROM loans
WHERE user_id = @user_id AND book_id = 2 AND returned_at IS NULL;

UPDATE loans
SET returned_at = NOW()
WHERE loan_id = @loan_id
  AND user_id = @user_id
  AND returned_at IS NULL;

SELECT ROW_COUNT() AS returned;

SELECT loan_id, borrowed_at, due_at, returned_at,
       GREATEST(DATEDIFF(returned_at, due_at), 0) AS days_late
FROM loans
WHERE loan_id = @loan_id;

ROLLBACK;
```

**Expected result:** `returned` = 1 and `days_late` = 6 (borrowed 20 days ago, 14-day loan).

## Step 9 - The "My loans" page

```sql
SET @user_id = 7;

SELECT l.loan_id,
       b.title,
       l.borrowed_at,
       l.due_at,
       l.returned_at,
       CASE
           WHEN l.returned_at IS NOT NULL THEN 'Returned'
           WHEN l.due_at < NOW()          THEN 'Overdue'
           ELSE CONCAT(DATEDIFF(l.due_at, NOW()), ' day(s) left')
       END AS status
FROM loans l
JOIN books b ON b.book_id = l.book_id
WHERE l.user_id = @user_id
ORDER BY l.returned_at IS NULL DESC, l.borrowed_at DESC;
```

**Expected result:** 6 loans. Active ones come first (`returned_at IS NULL` is 1 for them): _Learning SQL_ with days left, then _Bumi Manusia_ as overdue.

---

## Practice

1. Log in as Bambang Wijaya (`bambang.wijaya@polinema.edu`): which role does he have?
2. List active users who have not logged in during the last 7 days (or never), oldest login first.
3. Can Mega Wati (user 19) borrow _Data Science from Scratch_ (book 20)? Run steps 6-7 with her values.

<details>
<summary>Solutions</summary>

```sql
-- 1  (teacher)
SELECT u.user_id, r.role_name
FROM users u JOIN roles r ON r.role_id = u.role_id
WHERE u.email = 'bambang.wijaya@polinema.edu' AND u.is_active;

-- 2
SELECT email, full_name, last_login_at
FROM users
WHERE is_active
  AND (last_login_at IS NULL OR last_login_at < NOW() - INTERVAL 7 DAY)
ORDER BY last_login_at;

-- 3  yes: SET @user_id = 19; SET @book_id = 20; then run step 6 and step 7 -> loan_created = 1
```

</details>

Previous: [Lesson 03](03-insert-update-delete.md) | Next: [Lesson 05 - JOINs](05-joins.md)
