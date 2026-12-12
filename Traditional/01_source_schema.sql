-- A1: Source database schema (PostgreSQL: source_db -> database: source)
CREATE TABLE IF NOT EXISTS grocery_orders (
    order_id         INTEGER PRIMARY KEY,
    customer_name    VARCHAR(100) NOT NULL,
    city             VARCHAR(50)  NOT NULL,
    product_category VARCHAR(50)  NOT NULL,
    order_date       DATE         NOT NULL,
    amount           NUMERIC(12, 2) NOT NULL
);

-- Verification query
SELECT COUNT(*) AS row_count, SUM(amount) AS total_amount FROM grocery_orders;
