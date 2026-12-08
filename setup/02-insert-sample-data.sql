-- =====================================================================
-- E-Book Lending System - SAMPLE DATA
-- Run after 01-create-schema.sql. Re-run both scripts to reset the data.
--
-- All dates are relative to the moment you run this script, so the
-- "active", "overdue" and "last 6 months" examples always return rows.
--
-- Every user's password is "password". The hash below is the widely
-- published bcrypt demo hash of that word - never use it in production.
-- =====================================================================

USE ebook_lending;

SET @now = NOW();
SET @demo_hash = '$2y$10$92IXUNpkjO0rOQ5byMi.Ye4oKoEa3Ro9llC/.og/at2.uheWG/igi';

-- ---------------------------------------------------------------------
-- roles
-- ---------------------------------------------------------------------
INSERT INTO roles (role_id, role_name, description) VALUES
    (1, 'admin',   'Library administrator'),
    (2, 'teacher', 'Teaching staff'),
    (3, 'student', 'Enrolled student');

-- ---------------------------------------------------------------------
-- users  (1-2 admin, 3-6 teacher, 7-20 student)
-- ---------------------------------------------------------------------
INSERT INTO users (user_id, role_id, email, password_hash, full_name, class_name, is_active, created_at) VALUES
    ( 1, 1, 'siti.rahmawati@polinema.edu', @demo_hash, 'Siti Rahmawati', NULL,   TRUE,  @now - INTERVAL 400 DAY),
    ( 2, 1, 'joko.susilo@polinema.edu',    @demo_hash, 'Joko Susilo',    NULL,   TRUE,  @now - INTERVAL 380 DAY),
    ( 3, 2, 'bambang.wijaya@polinema.edu', @demo_hash, 'Bambang Wijaya', NULL,   TRUE,  @now - INTERVAL 370 DAY),
    ( 4, 2, 'ani.lestari@polinema.edu',    @demo_hash, 'Ani Lestari',    NULL,   TRUE,  @now - INTERVAL 365 DAY),
    ( 5, 2, 'dedi.kurniawan@polinema.edu', @demo_hash, 'Dedi Kurniawan', NULL,   TRUE,  @now - INTERVAL 300 DAY),
    ( 6, 2, 'maria.ulfa@polinema.edu',     @demo_hash, 'Maria Ulfa',     NULL,   TRUE,  @now - INTERVAL 200 DAY),
    ( 7, 3, 'andi.saputra@polinema.edu',   @demo_hash, 'Andi Saputra',   '10-A', TRUE,  @now - INTERVAL 190 DAY),
    ( 8, 3, 'bella.safitri@polinema.edu',  @demo_hash, 'Bella Safitri',  '10-A', TRUE,  @now - INTERVAL 190 DAY),
    ( 9, 3, 'citra.dewi@polinema.edu',     @demo_hash, 'Citra Dewi',     '10-A', TRUE,  @now - INTERVAL 190 DAY),
    (10, 3, 'dimas.pratama@polinema.edu',  @demo_hash, 'Dimas Pratama',  '10-B', TRUE,  @now - INTERVAL 189 DAY),
    (11, 3, 'eka.putri@polinema.edu',      @demo_hash, 'Eka Putri',      '10-B', TRUE,  @now - INTERVAL 189 DAY),
    (12, 3, 'fajar.nugroho@polinema.edu',  @demo_hash, 'Fajar Nugroho',  '11-A', TRUE,  @now - INTERVAL 188 DAY),
    (13, 3, 'gita.permata@polinema.edu',   @demo_hash, 'Gita Permata',   '11-A', TRUE,  @now - INTERVAL 188 DAY),
    (14, 3, 'hadi.kusuma@polinema.edu',    @demo_hash, 'Hadi Kusuma',    '11-B', TRUE,  @now - INTERVAL 187 DAY),
    (15, 3, 'indah.sari@polinema.edu',     @demo_hash, 'Indah Sari',     '11-B', TRUE,  @now - INTERVAL 187 DAY),
    (16, 3, 'joni.hartono@polinema.edu',   @demo_hash, 'Joni Hartono',   '12-A', TRUE,  @now - INTERVAL 186 DAY),
    (17, 3, 'kartika.ayu@polinema.edu',    @demo_hash, 'Kartika Ayu',    '12-A', TRUE,  @now - INTERVAL 186 DAY),
    (18, 3, 'lukman.hakim@polinema.edu',   @demo_hash, 'Lukman Hakim',   '12-A', TRUE,  @now - INTERVAL 186 DAY),
    (19, 3, 'mega.wati@polinema.edu',      @demo_hash, 'Mega Wati',      '10-B', TRUE,  @now - INTERVAL  20 DAY),
    (20, 3, 'nanda.rizki@polinema.edu',    @demo_hash, 'Nanda Rizki',    '11-A', FALSE, @now - INTERVAL 185 DAY);

-- ---------------------------------------------------------------------
-- categories (parents first, then sub-categories)
-- ---------------------------------------------------------------------
INSERT INTO categories (category_id, category_name, parent_category_id) VALUES
    ( 1, 'Fiction',     NULL),
    ( 2, 'Science',     NULL),
    ( 3, 'Mathematics', NULL),
    ( 4, 'History',     NULL),
    ( 5, 'Technology',  NULL),
    ( 6, 'Language',    NULL),
    ( 7, 'Physics',     2),
    ( 8, 'Biology',     2),
    ( 9, 'Programming', 5),
    (10, 'Novel',       1),
    (11, 'English',     6);

-- note the escaped quote in O''Reilly
INSERT INTO publishers (publisher_id, publisher_name, city, country) VALUES
    (1, 'Gramedia Pustaka Utama', 'Jakarta',    'Indonesia'),
    (2, 'Erlangga',               'Jakarta',    'Indonesia'),
    (3, 'Andi Publisher',         'Yogyakarta', 'Indonesia'),
    (4, 'O''Reilly Media',        'Sebastopol', 'USA'),
    (5, 'No Starch Press',        'San Francisco', 'USA'),
    (6, 'Penguin Books',          'London',     'United Kingdom'),
    (7, 'Bentang Pustaka',        'Yogyakarta', 'Indonesia');

INSERT INTO authors (author_id, full_name, country) VALUES
    ( 1, 'Andrea Hirata',         'Indonesia'),
    ( 2, 'Pramoedya Ananta Toer', 'Indonesia'),
    ( 3, 'Ahmad Fuadi',           'Indonesia'),
    ( 4, 'Marthen Kanginan',      'Indonesia'),
    ( 5, 'Sri Wahyuni',           'Indonesia'),
    ( 6, 'Budi Santoso',          'Indonesia'),
    ( 7, 'Rina Kartika',          'Indonesia'),
    ( 8, 'Hendra Gunawan',        'Indonesia'),
    ( 9, 'Agus Prasetyo',         'Indonesia'),
    (10, 'Dewi Anggraini',        'Indonesia'),
    (11, 'Alan Beaulieu',         'USA'),
    (12, 'Eric Matthes',          'USA'),
    (13, 'George Orwell',         'United Kingdom'),
    (14, 'Sarah Johnson',         'United Kingdom'),
    (15, 'Joel Grus',             'USA'),
    (16, 'Tere Liye',             'Indonesia');   -- has no books yet (LEFT JOIN practice)

-- ISBNs are fictional practice values
INSERT INTO books (book_id, isbn, title, category_id, publisher_id, published_year, language, page_count, file_format, total_licenses) VALUES
    ( 1, '978-0-0000-0001-1', 'Laskar Pelangi',                       10, 7, 2005, 'Indonesian', 529, 'EPUB', 3),
    ( 2, '978-0-0000-0002-2', 'Bumi Manusia',                         10, 1, 1980, 'Indonesian', 535, 'EPUB', 2),
    ( 3, '978-0-0000-0003-3', 'Negeri 5 Menara',                      10, 1, 2009, 'Indonesian', 423, 'EPUB', 2),
    ( 4, '978-0-0000-0004-4', 'Fisika Dasar Kelas X',                  7, 2, 2019, 'Indonesian', 312, 'PDF',  5),
    ( 5, '978-0-0000-0005-5', 'Biologi untuk SMA Kelas XI',            8, 2, 2020, 'Indonesian', 356, 'PDF',  3),
    ( 6, '978-0-0000-0006-6', 'Matematika Wajib Kelas X',              3, 2, 2021, 'Indonesian', 280, 'PDF',  5),
    ( 7, '978-0-0000-0007-7', 'Matematika Peminatan Kelas XII',        3, 2, 2021, 'Indonesian', 298, 'PDF',  3),
    ( 8, '978-0-0000-0008-8', 'Sejarah Indonesia Modern',              4, 1, 2008, 'Indonesian', 410, 'PDF',  2),
    ( 9, '978-0-0000-0009-9', 'Belajar Python untuk Pemula',           9, 3, 2022, 'Indonesian', 240, 'PDF',  4),
    (10, '978-0-0000-0010-5', 'Pemrograman Web dengan PHP dan MariaDB', 9, 3, 2021, 'Indonesian', 366, 'PDF',  3),
    (11, '978-0-0000-0011-6', 'Learning SQL',                          9, 4, 2020, 'English',    380, 'EPUB', 2),
    (12, '978-0-0000-0012-7', 'Python Crash Course',                   9, 5, 2019, 'English',    544, 'EPUB', 2),
    (13, '978-0-0000-0013-8', 'Animal Farm',                           1, 6, 1945, 'English',    112, 'EPUB', 2),
    (14, '978-0-0000-0014-9', 'Nineteen Eighty-Four',                  1, 6, 1949, 'English',    328, 'EPUB', 2),
    (15, '978-0-0000-0015-0', 'English Grammar for High School',      11, 2, 2018, 'English',    260, 'PDF',  4),
    (16, '978-0-0000-0016-1', 'Kamus Bahasa Indonesia Pelajar',        6, 1, 2017, 'Indonesian', 720, 'PDF',  3),
    (17, '978-0-0000-0017-2', 'Sejarah Dunia untuk SMA',               4, 2, 2019, 'Indonesian', 344, 'PDF',  3),
    (18, '978-0-0000-0018-3', 'Kimia Dasar',                           2, 2, 2020, 'Indonesian', 300, 'PDF',  3),
    (19, '978-0-0000-0019-4', 'Sang Pemimpi',                         10, 7, 2006, 'Indonesian', 292, 'EPUB', 2),
    (20, '978-0-0000-0020-0', 'Data Science from Scratch',             9, 4, 2019, 'English',    406, 'EPUB', 1);

-- book 16 intentionally has no author row
INSERT INTO book_authors (book_id, author_id, author_order) VALUES
    ( 1,  1, 1), ( 2,  2, 1), ( 3,  3, 1), ( 4,  4, 1), ( 5,  5, 1),
    ( 6,  6, 1), ( 6,  7, 2), ( 7,  6, 1), ( 8,  8, 1), ( 9,  9, 1),
    (10,  9, 1), (10, 10, 2), (11, 11, 1), (12, 12, 1), (13, 13, 1),
    (14, 13, 1), (15, 14, 1), (17,  8, 1), (18,  5, 1), (19,  1, 1),
    (20, 15, 1);

-- ---------------------------------------------------------------------
-- loans
-- Each row: who, which book, borrowed N days ago, returned M days ago
-- (NULL = still borrowed). Every loan lasts 14 days.
-- ---------------------------------------------------------------------
CREATE TEMPORARY TABLE sample_loans (
    user_id INT UNSIGNED NOT NULL,
    book_id INT UNSIGNED NOT NULL,
    borrowed_days_ago INT NOT NULL,
    returned_days_ago INT NULL
);

INSERT INTO sample_loans (user_id, book_id, borrowed_days_ago, returned_days_ago) VALUES
    ( 7,  1, 178, 165), ( 8, 13, 176, 160), ( 3,  4, 175, 150),
    (12,  9, 172, 162), ( 9,  1, 170, 158), (10,  6, 168, 155),
    ( 4,  8, 165, 150), (13, 11, 160, 140), (14,  2, 158, 146),
    (15,  3, 150, 139), ( 7,  9, 145, 133), (16, 12, 142, 130),
    ( 5, 10, 140, 125), (17, 14, 138, 120), (11, 15, 135, 124),
    ( 1, 11, 130, 110), ( 8,  1, 128, 115), (12, 10, 120, 108),
    (18,  7, 118, 100), ( 9, 13, 115, 104), ( 6, 18, 112,  95),
    (10,  4, 108,  96), (14,  9, 100,  88), ( 7, 19,  98,  86),
    (13,  6,  95,  85), ( 3, 12,  92,  70), (15,  2,  90,  80),
    (16, 11,  85,  64), (20,  1,  82,  70), ( 8,  3,  80,  69),
    (17,  5,  75,  60), (11, 14,  70,  59), (12,  9,  65,  52),
    ( 4,  6,  60,  45), ( 9, 19,  58,  47), (18, 10,  55,  40),
    ( 7, 11,  50,  38), ( 2, 15,  45,  30), (14,  1,  40,  28),
    (10, 13,  35,  22), (13,  4,  30,  18), ( 5,  9,  28,  10),
    (15, 12,  25,  12),
    ( 6,  4,  25, NULL), ( 7,  2,  20, NULL), ( 8,  9,  18, NULL),
    (16,  3,  16, NULL), ( 3,  7,  12, NULL), (12,  1,  10, NULL),
    (14, 10,   8, NULL), ( 4, 11,   6, NULL), ( 9, 14,   5, NULL),
    ( 7, 11,   4, NULL), (17,  1,   3, NULL), (11,  6,   2, NULL),
    (18, 13,   1, NULL);

INSERT INTO loans (user_id, book_id, borrowed_at, due_at, returned_at)
SELECT v.user_id,
       v.book_id,
       @now - INTERVAL v.borrowed_days_ago DAY,
       @now - INTERVAL v.borrowed_days_ago DAY + INTERVAL 14 DAY,
       @now - INTERVAL v.returned_days_ago DAY      -- NULL stays NULL
FROM sample_loans v
JOIN users u ON u.user_id = v.user_id
ORDER BY v.borrowed_days_ago DESC;

DROP TEMPORARY TABLE sample_loans;

-- ---------------------------------------------------------------------
-- book_reviews
-- ---------------------------------------------------------------------
INSERT INTO book_reviews (user_id, book_id, rating, review_text, created_at) VALUES
    ( 7,  1, 5, 'Inspiring story, I could not stop reading.', @now - INTERVAL 164 DAY),
    ( 8, 13, 4, 'Short but powerful.',                         @now - INTERVAL 158 DAY),
    ( 3,  4, 4, 'Good reference for class X physics.',         @now - INTERVAL 149 DAY),
    (12,  9, 5, 'Very easy to follow.',                        @now - INTERVAL 160 DAY),
    ( 9,  1, 5, 'My favourite Indonesian novel.',              @now - INTERVAL 157 DAY),
    (10,  6, 2, 'Too many exercises, too few explanations.',   @now - INTERVAL 150 DAY),
    ( 4,  8, 3, NULL,                                          @now - INTERVAL 149 DAY),
    (13, 11, 4, 'Clear explanation of joins.',                 @now - INTERVAL 139 DAY),
    (14,  2, 5, 'A masterpiece.',                              @now - INTERVAL 145 DAY),
    (15,  3, 4, 'Motivating.',                                 @now - INTERVAL 138 DAY),
    (16, 12, 4, 'Great projects at the end.',                  @now - INTERVAL 129 DAY),
    (17, 14, 3, 'Dark, but important.',                        @now - INTERVAL 119 DAY),
    ( 1, 11, 5, 'Recommended for all IT students.',            @now - INTERVAL 109 DAY),
    (12, 10, 4, NULL,                                          @now - INTERVAL 107 DAY),
    (18,  7, 3, 'Hard topics, decent examples.',               @now - INTERVAL  99 DAY),
    (11, 15, 4, 'Helpful for the English exam.',               @now - INTERVAL 123 DAY),
    ( 8,  1, 4, NULL,                                          @now - INTERVAL 114 DAY);

-- ---------------------------------------------------------------------
-- last_login_at (UPDATE with a JOIN). JWTs are stateless and not stored;
-- users 5, 10, 13, 15 and 20 have never logged in.
-- ---------------------------------------------------------------------
CREATE TEMPORARY TABLE sample_logins (user_id INT UNSIGNED NOT NULL, minutes_ago INT NOT NULL);
INSERT INTO sample_logins (user_id, minutes_ago) VALUES
    ( 1,    90), ( 2,  1440), ( 3, 30240), ( 4,  8640),
    ( 6,   600), ( 7,   240), ( 8, 25920), ( 9, 10080),
    (11,  2880), (12, 14400), (14, 11520), (16, 23040),
    (17,  4320), (18,  1440), (19,    30);

UPDATE users u
JOIN sample_logins v ON v.user_id = u.user_id
SET u.last_login_at = @now - INTERVAL v.minutes_ago MINUTE;

DROP TEMPORARY TABLE sample_logins;

-- ---------------------------------------------------------------------
-- pending password resets: SHA-256 hashes computed by the application.
--   user 13, demo-reset-token-002 : expired
--   user 15, demo-reset-token-003 : still valid (use it in lesson 04)
-- ---------------------------------------------------------------------
UPDATE users
SET reset_token        = '5df2729c66fb9f2c90e94653591816a79a0cbd969625dd423edd14613a559a43',
    reset_token_expiry = @now - INTERVAL 3 DAY + INTERVAL 30 MINUTE
WHERE user_id = 13;

UPDATE users
SET reset_token        = 'c5cc4b43a9fde93f01e3c490a14841e82dbec51eac3c776d0d6d264fbd23294a',
    reset_token_expiry = @now + INTERVAL 25 MINUTE
WHERE user_id = 15;

-- quick check
SELECT 'roles' AS table_name, COUNT(*) AS row_count FROM roles
UNION ALL SELECT 'users',                 COUNT(*) FROM users
UNION ALL SELECT 'categories',            COUNT(*) FROM categories
UNION ALL SELECT 'publishers',            COUNT(*) FROM publishers
UNION ALL SELECT 'authors',               COUNT(*) FROM authors
UNION ALL SELECT 'books',                 COUNT(*) FROM books
UNION ALL SELECT 'book_authors',          COUNT(*) FROM book_authors
UNION ALL SELECT 'loans',                 COUNT(*) FROM loans
UNION ALL SELECT 'book_reviews',          COUNT(*) FROM book_reviews;
