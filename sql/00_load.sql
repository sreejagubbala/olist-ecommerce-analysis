-- ============================================================
-- 00_load.sql - Olist Brazilian E-Commerce dataset
-- Creates the tables, loads the CSV files, adds indexes,
-- and runs quick sanity checks.
--
-- Run from the project root:
--   psql -U postgres -d olist -f sql/00_load.sql
--
-- Before you run:
--   1. Create the database:  createdb -U postgres olist
--   2. Put the Kaggle CSV files in the data/ folder.
--
-- Notes:
--   - File paths are relative to the project root.
--     Change 'data/...' if you run psql from another folder.
--   - Only the 6 tables used by the scripts are loaded.
--     Skip the geolocation, payments and sellers files.
--   - The typos "lenght" in the products file are real.
--   - The script stops at the first error.
-- ============================================================

\set ON_ERROR_STOP on
SET client_encoding = 'UTF8';

-- ------------------------------------------------------------
-- 1. Drop old objects
--    CASCADE also drops the views from 08_powerbi_views.sql.
-- ------------------------------------------------------------
DROP TABLE IF EXISTS order_items CASCADE;
DROP TABLE IF EXISTS reviews CASCADE;
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS customers CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS category_translation CASCADE;

-- ------------------------------------------------------------
-- 2. Create tables
-- ------------------------------------------------------------
CREATE TABLE customers (
    customer_id              TEXT PRIMARY KEY,
    customer_unique_id       TEXT NOT NULL,
    customer_zip_code_prefix INTEGER,
    customer_city            TEXT,
    customer_state           TEXT
);

CREATE TABLE orders (
    order_id                      TEXT PRIMARY KEY,
    customer_id                   TEXT NOT NULL,
    order_status                  TEXT,
    order_purchase_timestamp      TIMESTAMP,
    order_approved_at             TIMESTAMP,
    order_delivered_carrier_date  TIMESTAMP,
    order_delivered_customer_date TIMESTAMP,
    order_estimated_delivery_date TIMESTAMP
);

CREATE TABLE order_items (
    order_id            TEXT NOT NULL,
    order_item_id       INTEGER NOT NULL,
    product_id          TEXT NOT NULL,
    seller_id           TEXT NOT NULL,
    shipping_limit_date TIMESTAMP,
    price               NUMERIC(10, 2),
    freight_value       NUMERIC(10, 2),
    PRIMARY KEY (order_id, order_item_id)
);

-- No primary key: review_id is not unique in this file.
CREATE TABLE reviews (
    review_id               TEXT,
    order_id                TEXT,
    review_score            INTEGER,
    review_comment_title    TEXT,
    review_comment_message  TEXT,
    review_creation_date    TIMESTAMP,
    review_answer_timestamp TIMESTAMP
);

CREATE TABLE products (
    product_id                 TEXT PRIMARY KEY,
    product_category_name      TEXT,
    product_name_lenght        INTEGER,
    product_description_lenght INTEGER,
    product_photos_qty         INTEGER,
    product_weight_g           INTEGER,
    product_length_cm          INTEGER,
    product_height_cm          INTEGER,
    product_width_cm           INTEGER
);

CREATE TABLE category_translation (
    product_category_name         TEXT PRIMARY KEY,
    product_category_name_english TEXT
);

-- ------------------------------------------------------------
-- 3. Load the CSV files
-- ------------------------------------------------------------
\copy customers            FROM 'data/olist_customers_dataset.csv'             WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy orders               FROM 'data/olist_orders_dataset.csv'                WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy order_items          FROM 'data/olist_order_items_dataset.csv'           WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy reviews              FROM 'data/olist_order_reviews_dataset.csv'         WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy products             FROM 'data/olist_products_dataset.csv'              WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
\copy category_translation FROM 'data/product_category_name_translation.csv'  WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')

-- ------------------------------------------------------------
-- 4. Indexes for join keys
-- ------------------------------------------------------------
CREATE INDEX idx_customers_unique_id    ON customers (customer_unique_id);
CREATE INDEX idx_orders_customer_id     ON orders (customer_id);
CREATE INDEX idx_order_items_product_id ON order_items (product_id);
CREATE INDEX idx_reviews_order_id       ON reviews (order_id);

-- ------------------------------------------------------------
-- 5. Sanity checks
-- ------------------------------------------------------------

-- Row counts. Compare with the expected values.
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL SELECT 'orders',               COUNT(*) FROM orders
UNION ALL SELECT 'order_items',          COUNT(*) FROM order_items
UNION ALL SELECT 'reviews',              COUNT(*) FROM reviews
UNION ALL SELECT 'products',             COUNT(*) FROM products
UNION ALL SELECT 'category_translation', COUNT(*) FROM category_translation
ORDER BY table_name;

-- Expected counts (Kaggle release, Oct 2018):
--   category_translation     71
--   customers            99,441
--   order_items         112,650
--   orders               99,441
--   products             32,951
--   reviews              99,224

-- Order status mix. Most rows must be "delivered".
SELECT order_status, COUNT(*) AS orders
FROM orders
GROUP BY order_status
ORDER BY orders DESC;

-- Date range. The data covers Sep 2016 to Oct 2018.
SELECT MIN(order_purchase_timestamp) AS first_purchase,
       MAX(order_purchase_timestamp) AS last_purchase
FROM orders;

-- Delivered orders without a delivery date. Must be small or zero.
SELECT COUNT(*) AS delivered_without_date
FROM orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NULL;
