-- B6: Local vs Distributed Performance Comparison
CREATE TABLE IF NOT EXISTS orders_local (
    id SERIAL,
    city TEXT,
    product_category TEXT,
    order_date DATE,
    amount NUMERIC
);

TRUNCATE TABLE orders_local;
INSERT INTO orders_local SELECT * FROM orders_distributed;

-- Verify row counts and totals match
SELECT 'orders_local' AS table_name, COUNT(*) AS total_rows, SUM(amount) AS total_amount FROM orders_local
UNION ALL
SELECT 'orders_distributed' AS table_name, COUNT(*) AS total_rows, SUM(amount) AS total_amount FROM orders_distributed;

\timing on

-- Local analytical query (3 runs)
SELECT city, product_category, COUNT(*) AS total_orders, SUM(amount) AS total_amount
FROM orders_local
GROUP BY city, product_category
ORDER BY city, product_category;

SELECT city, product_category, COUNT(*) AS total_orders, SUM(amount) AS total_amount
FROM orders_local
GROUP BY city, product_category
ORDER BY city, product_category;

SELECT city, product_category, COUNT(*) AS total_orders, SUM(amount) AS total_amount
FROM orders_local
GROUP BY city, product_category
ORDER BY city, product_category;

-- Distributed analytical query (3 runs)
SELECT city, product_category, COUNT(*) AS total_orders, SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city, product_category
ORDER BY city, product_category;

SELECT city, product_category, COUNT(*) AS total_orders, SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city, product_category
ORDER BY city, product_category;

SELECT city, product_category, COUNT(*) AS total_orders, SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city, product_category
ORDER BY city, product_category;

\timing off
