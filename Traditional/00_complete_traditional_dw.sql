-- ============================================================================
-- COMPLETE TRADITIONAL DATA WAREHOUSE PRACTICAL (PART A – POSTGRESQL + PYTHON ETL)
-- Master SQL File: From Initial Environment & Database Setup through A1–A6
--
-- Project Folder : freshcart_dw
-- Dataset        : FreshCart_Traditional_10000.csv (10,000 rows)
-- Architecture   : PostgreSQL Source -> Python Batch ETL -> PostgreSQL Warehouse -> Power BI
--                  - source_db    (PostgreSQL 16, localhost:5433, db: source)
--                  - warehouse_db (PostgreSQL 16, localhost:5434, db: warehouse)
-- ============================================================================

-- ============================================================================
-- PART 1: INITIAL ENVIRONMENT, CONTAINER STARTUP & DATABASE CREATION
-- ============================================================================
-- [EXTERNAL POWERSHELL / DOCKER COMMANDS]
-- Run these in PowerShell from the project root before executing SQL:
--
--   1. Start source_db (5433) and warehouse_db (5434):
--      docker compose up -d
--      docker compose ps
--
--   2. Connect to source_db:
--      docker exec -it source_db psql -U postgres -d postgres
--
--   3. Connect to warehouse_db:
--      docker exec -it warehouse_db psql -U postgres -d postgres
-- ----------------------------------------------------------------------------


-- ============================================================================
-- PART 2: COMPLETE PRACTICAL IMPLEMENTATION (A1 – A6)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- A1: SOURCE DATABASE SETUP & 10,000-ROW CSV IMPORT (Run on source_db)
-- ----------------------------------------------------------------------------
SELECT 'CREATE DATABASE source'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'source')\gexec

\c source

CREATE TABLE IF NOT EXISTS grocery_orders (
    order_id         INTEGER PRIMARY KEY,
    customer_name    VARCHAR(100) NOT NULL,
    city             VARCHAR(50)  NOT NULL,
    product_category VARCHAR(50)  NOT NULL,
    order_date       DATE         NOT NULL,
    amount           NUMERIC(12, 2) NOT NULL
);

-- Safely clear prior rows if rerunning from scratch
TRUNCATE TABLE grocery_orders;

-- [PSQL META-COMMAND] Import FreshCart_Traditional_10000.csv with header
-- \copy grocery_orders(order_id, customer_name, city, product_category, order_date, amount) FROM 'data/raw/FreshCart_Traditional_10000.csv' WITH (FORMAT csv, HEADER true);

-- Verify imported row count (expected: 10,000) and total amount (expected: 2045830.00)
SELECT COUNT(*) AS row_count, SUM(amount) AS total_amount FROM grocery_orders;
SELECT MIN(order_date) AS min_date, MAX(order_date) AS max_date, COUNT(DISTINCT order_date) AS distinct_dates FROM grocery_orders;


-- ----------------------------------------------------------------------------
-- A2: WAREHOUSE STAR SCHEMA CREATION (Run on warehouse_db)
-- ----------------------------------------------------------------------------
SELECT 'CREATE DATABASE warehouse'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'warehouse')\gexec

\c warehouse

CREATE TABLE IF NOT EXISTS dim_date (
    date_key  INTEGER PRIMARY KEY,
    full_date DATE    NOT NULL UNIQUE,
    year      INTEGER NOT NULL,
    month     INTEGER NOT NULL,
    day       INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS dim_city (
    city_key  SERIAL PRIMARY KEY,
    city_name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS dim_product_category (
    product_category_key  SERIAL PRIMARY KEY,
    product_category_name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS fact_orders (
    fact_id              SERIAL PRIMARY KEY,
    date_key             INTEGER NOT NULL REFERENCES dim_date(date_key),
    city_key             INTEGER NOT NULL REFERENCES dim_city(city_key),
    product_category_key INTEGER NOT NULL REFERENCES dim_product_category(product_category_key),
    amount               NUMERIC(12, 2) NOT NULL
);

-- Indexes on foreign key columns for faster star-schema joins
CREATE INDEX IF NOT EXISTS idx_fact_orders_date_key ON fact_orders(date_key);
CREATE INDEX IF NOT EXISTS idx_fact_orders_city_key ON fact_orders(city_key);
CREATE INDEX IF NOT EXISTS idx_fact_orders_product_category_key ON fact_orders(product_category_key);

-- Verify 4 tables exist
\dt


-- ----------------------------------------------------------------------------
-- A3: PYTHON BATCH ETL (FULL REFRESH)
-- ----------------------------------------------------------------------------
-- [EXTERNAL POWERSHELL COMMAND]
-- Run the object-oriented Python ETL job (truncates & reloads inside 1 transaction):
--   cd freshcart_dw
--   .\venv\Scripts\Activate.ps1
--   python etl\etl_batch_job.py
--
-- Verify warehouse counts after ETL (expected: dim_date=61, dim_city=4, dim_product_category=3, fact_orders=10000):
SELECT COUNT(*) AS dim_date_cnt FROM dim_date;
SELECT COUNT(*) AS dim_city_cnt FROM dim_city;
SELECT COUNT(*) AS dim_cat_cnt  FROM dim_product_category;
SELECT COUNT(*) AS fact_cnt, SUM(amount) AS fact_total FROM fact_orders;


-- ----------------------------------------------------------------------------
-- A4: OLAP QUERIES ON WAREHOUSE STAR SCHEMA (Run on warehouse_db)
-- ----------------------------------------------------------------------------
-- (i) Roll-up: total amount by city
SELECT
    c.city_name,
    COUNT(*) AS order_count,
    SUM(f.amount) AS total_amount
FROM fact_orders f
JOIN dim_city c ON f.city_key = c.city_key
GROUP BY c.city_name
ORDER BY total_amount DESC;

-- (ii) Drill-down: total amount by city and product category
SELECT
    c.city_name,
    p.product_category_name,
    COUNT(*) AS order_count,
    SUM(f.amount) AS total_amount
FROM fact_orders f
JOIN dim_city c ON f.city_key = c.city_key
JOIN dim_product_category p ON f.product_category_key = p.product_category_key
GROUP BY c.city_name, p.product_category_name
ORDER BY c.city_name, total_amount DESC;

-- (iii) Slice: total amount by product category for November 2026
SELECT
    p.product_category_name,
    COUNT(*) AS order_count,
    SUM(f.amount) AS total_amount
FROM fact_orders f
JOIN dim_date d ON f.date_key = d.date_key
JOIN dim_product_category p ON f.product_category_key = p.product_category_key
WHERE d.year = 2026 AND d.month = 11
GROUP BY p.product_category_name
ORDER BY total_amount DESC;

-- [EXTRA] Dice: total amount for Pune & Mumbai in November 2026 for Dairy & Vegetables
SELECT
    c.city_name,
    p.product_category_name,
    SUM(f.amount) AS total_amount
FROM fact_orders f
JOIN dim_date d ON f.date_key = d.date_key
JOIN dim_city c ON f.city_key = c.city_key
JOIN dim_product_category p ON f.product_category_key = p.product_category_key
WHERE d.year = 2026 AND d.month = 11
  AND c.city_name IN ('Pune', 'Mumbai')
  AND p.product_category_name IN ('Dairy', 'Vegetables')
GROUP BY c.city_name, p.product_category_name
ORDER BY c.city_name, p.product_category_name;

-- [EXTRA] Pivot (crosstab-style): city vs product category total amount
SELECT
    c.city_name,
    SUM(CASE WHEN p.product_category_name = 'Dairy' THEN f.amount ELSE 0 END) AS dairy_amount,
    SUM(CASE WHEN p.product_category_name = 'Vegetables' THEN f.amount ELSE 0 END) AS vegetables_amount,
    SUM(CASE WHEN p.product_category_name = 'Fruits' THEN f.amount ELSE 0 END) AS fruits_amount,
    SUM(f.amount) AS total_amount
FROM fact_orders f
JOIN dim_city c ON f.city_key = c.city_key
JOIN dim_product_category p ON f.product_category_key = p.product_category_key
GROUP BY c.city_name
ORDER BY total_amount DESC;


-- ----------------------------------------------------------------------------
-- A5: POWER BI DESKTOP (IMPORT MODE)
-- ----------------------------------------------------------------------------
-- Connect Power BI Desktop to PostgreSQL:
--   Server   : localhost:5434
--   Database : warehouse
--   Mode     : Import
--   Tables   : dim_city, dim_date, dim_product_category, fact_orders
--   Visuals  : (1) City-wise total amount bar chart, (2) Category table, (3) Month slicer
--   See powerbi/POWERBI_GUIDE.md for exact click-by-click steps.


-- ----------------------------------------------------------------------------
-- A6: REFRESH TEST (STALENESS BEFORE ETL vs UPDATED AFTER ETL)
-- ----------------------------------------------------------------------------
-- Step 1 (Run on source_db): Insert one extra order (ID 10001)
INSERT INTO grocery_orders (order_id, customer_name, city, product_category, order_date, amount)
VALUES (10001, 'Customer_NEW', 'Pune', 'Dairy', '2026-11-30', 300.00)
ON CONFLICT (order_id) DO NOTHING;

-- Step 2 (BEFORE ETL):
--   source.grocery_orders -> 10,001 rows, SUM = 2046130.00
--   warehouse.fact_orders -> 10,000 rows, SUM = 2045830.00 (stale until ETL runs)
SELECT COUNT(*) AS source_count, SUM(amount) AS source_total FROM grocery_orders;

-- Step 3 [EXTERNAL POWERSHELL COMMAND]: Rerun ETL:
--   python etl\etl_batch_job.py

-- Step 4 (AFTER ETL - Run on warehouse_db):
--   warehouse.fact_orders -> 10,001 rows, SUM = 2046130.00 (+300.00)
SELECT COUNT(*) AS fact_count, SUM(amount) AS fact_total FROM fact_orders;
