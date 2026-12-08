-- =====================================================================
-- E-Book Lending System (school edition) - SCHEMA
-- Target: MySQL 8.0.19+ (8.0.31+ for INTERSECT / EXCEPT in lesson 07)
--
-- WARNING: this script drops and recreates the database `ebook_lending`.
-- Run it, then run 02-insert-sample-data.sql.
-- =====================================================================

DROP DATABASE IF EXISTS ebook_lending;
CREATE DATABASE ebook_lending
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_0900_ai_ci;   -- case-insensitive: 'Andi@X' = 'andi@x'

USE ebook_lending;

-- ---------------------------------------------------------------------
-- roles: admin, teacher, student.
-- ---------------------------------------------------------------------
CREATE TABLE roles (
    role_id          TINYINT UNSIGNED NOT NULL AUTO_INCREMENT,
    role_name        VARCHAR(20)      NOT NULL,
    description      VARCHAR(255)     NULL,
    CONSTRAINT pk_roles PRIMARY KEY (role_id),
    CONSTRAINT uq_roles_name UNIQUE (role_name)
);

-- ---------------------------------------------------------------------
-- users: email is the login name; only the password HASH is stored.
-- reset_token holds the SHA-256 hash of the e-mailed reset token, so a
-- DB leak cannot be used to reset passwords. NULL = no pending reset.
-- ---------------------------------------------------------------------
CREATE TABLE users (
    user_id            INT UNSIGNED     NOT NULL AUTO_INCREMENT,
    role_id            TINYINT UNSIGNED NOT NULL,
    email              VARCHAR(255)     NOT NULL,
    password_hash      VARCHAR(255)     NOT NULL COMMENT 'bcrypt/argon2 hash produced by the application',
    full_name          VARCHAR(100)     NOT NULL,
    class_name         VARCHAR(20)      NULL     COMMENT 'Student class, e.g. 10-A. NULL for staff',
    is_active          BOOLEAN          NOT NULL DEFAULT TRUE,
    reset_token        CHAR(64)         NULL     COMMENT 'SHA-256 hex, computed by the application',
    reset_token_expiry DATETIME         NULL,
    last_login_at      DATETIME         NULL,
    created_at         DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at         DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT pk_users PRIMARY KEY (user_id),
    CONSTRAINT uq_users_email UNIQUE (email),
    CONSTRAINT uq_users_reset_token UNIQUE (reset_token),
    CONSTRAINT fk_users_role FOREIGN KEY (role_id) REFERENCES roles (role_id),
    CONSTRAINT chk_users_reset_token CHECK ((reset_token IS NULL) = (reset_token_expiry IS NULL))
);

-- ---------------------------------------------------------------------
-- Catalogue
-- ---------------------------------------------------------------------
CREATE TABLE categories (
    category_id        SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
    category_name      VARCHAR(50)       NOT NULL,
    parent_category_id SMALLINT UNSIGNED NULL COMMENT 'Self reference: sub-category',
    CONSTRAINT pk_categories PRIMARY KEY (category_id),
    CONSTRAINT uq_categories_name UNIQUE (category_name),
    CONSTRAINT fk_categories_parent FOREIGN KEY (parent_category_id) REFERENCES categories (category_id)
);

CREATE TABLE publishers (
    publisher_id   SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
    publisher_name VARCHAR(100)      NOT NULL,
    city           VARCHAR(50)       NULL,
    country        VARCHAR(50)       NULL,
    CONSTRAINT pk_publishers PRIMARY KEY (publisher_id),
    CONSTRAINT uq_publishers_name UNIQUE (publisher_name)
);

CREATE TABLE authors (
    author_id INT UNSIGNED NOT NULL AUTO_INCREMENT,
    full_name VARCHAR(100) NOT NULL,
    country   VARCHAR(50)  NULL,
    CONSTRAINT pk_authors PRIMARY KEY (author_id)
);

CREATE TABLE books (
    book_id        INT UNSIGNED      NOT NULL AUTO_INCREMENT,
    isbn           VARCHAR(17)       NOT NULL,
    title          VARCHAR(200)      NOT NULL,
    category_id    SMALLINT UNSIGNED NOT NULL,
    publisher_id   SMALLINT UNSIGNED NOT NULL,
    published_year SMALLINT          NULL COMMENT 'SMALLINT, because YEAR only supports 1901-2155',
    language       VARCHAR(20)       NOT NULL DEFAULT 'Indonesian',
    page_count     SMALLINT          NULL,
    file_format    ENUM('PDF', 'EPUB') NOT NULL DEFAULT 'PDF',
    total_licenses SMALLINT          NOT NULL DEFAULT 1 COMMENT 'How many users may borrow it at the same time',
    added_at       DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_books PRIMARY KEY (book_id),
    CONSTRAINT uq_books_isbn UNIQUE (isbn),
    CONSTRAINT fk_books_category FOREIGN KEY (category_id) REFERENCES categories (category_id),
    CONSTRAINT fk_books_publisher FOREIGN KEY (publisher_id) REFERENCES publishers (publisher_id),
    CONSTRAINT chk_books_licenses CHECK (total_licenses > 0),
    CONSTRAINT chk_books_pages CHECK (page_count IS NULL OR page_count > 0)
);

-- many-to-many: a book can have several authors, an author several books
CREATE TABLE book_authors (
    book_id      INT UNSIGNED NOT NULL,
    author_id    INT UNSIGNED NOT NULL,
    author_order TINYINT      NOT NULL DEFAULT 1 COMMENT '1 = main author',
    CONSTRAINT pk_book_authors PRIMARY KEY (book_id, author_id),
    CONSTRAINT fk_book_authors_book FOREIGN KEY (book_id) REFERENCES books (book_id) ON DELETE CASCADE,
    CONSTRAINT fk_book_authors_author FOREIGN KEY (author_id) REFERENCES authors (author_id)
);

-- ---------------------------------------------------------------------
-- Lending
-- A loan is ACTIVE while returned_at IS NULL, OVERDUE when also due_at < NOW().
-- ---------------------------------------------------------------------
CREATE TABLE loans (
    loan_id     INT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id     INT UNSIGNED NOT NULL,
    book_id     INT UNSIGNED NOT NULL,
    borrowed_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    due_at      DATETIME     NOT NULL,
    returned_at DATETIME     NULL,
    CONSTRAINT pk_loans PRIMARY KEY (loan_id),
    CONSTRAINT fk_loans_user FOREIGN KEY (user_id) REFERENCES users (user_id),
    CONSTRAINT fk_loans_book FOREIGN KEY (book_id) REFERENCES books (book_id),
    CONSTRAINT chk_loans_due CHECK (due_at > borrowed_at),
    CONSTRAINT chk_loans_returned CHECK (returned_at IS NULL OR returned_at >= borrowed_at),
    INDEX ix_loans_user_returned (user_id, returned_at),
    INDEX ix_loans_book_returned (book_id, returned_at)
);

CREATE TABLE book_reviews (
    review_id   INT UNSIGNED NOT NULL AUTO_INCREMENT,
    user_id     INT UNSIGNED NOT NULL,
    book_id     INT UNSIGNED NOT NULL,
    rating      TINYINT      NOT NULL,
    review_text VARCHAR(500) NULL,
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_book_reviews PRIMARY KEY (review_id),
    CONSTRAINT uq_book_reviews_user_book UNIQUE (user_id, book_id),
    CONSTRAINT fk_book_reviews_user FOREIGN KEY (user_id) REFERENCES users (user_id),
    CONSTRAINT fk_book_reviews_book FOREIGN KEY (book_id) REFERENCES books (book_id) ON DELETE CASCADE,
    CONSTRAINT chk_book_reviews_rating CHECK (rating BETWEEN 1 AND 5)
);
