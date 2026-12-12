-- B2: Create orders_distributed, distribute by city, and import CSV
CREATE TABLE IF NOT EXISTS orders_distributed (
    id SERIAL,
    city TEXT,
    product_category TEXT,
    order_date DATE,
    amount NUMERIC
);

-- Distribute by city if not already distributed
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM citus_tables WHERE table_name::text = 'orders_distributed') THEN
        PERFORM create_distributed_table('orders_distributed', 'city');
    END IF;
END $$;

-- Truncate before import to prevent duplicate rows on re-runs
TRUNCATE TABLE orders_distributed;

-- Import 100,000-row CSV from mounted path
\copy orders_distributed(id, city, product_category, order_date, amount) FROM '/data/FreshCart_Distributed_100000.csv' WITH (FORMAT csv, HEADER true);

-- Verification queries
SELECT COUNT(*) AS total_rows FROM orders_distributed;
SELECT SUM(amount) AS total_amount FROM orders_distributed;
SELECT MIN(order_date) AS min_date, MAX(order_date) AS max_date FROM orders_distributed;
SELECT city, COUNT(*) AS city_count FROM orders_distributed GROUP BY city ORDER BY city;
SELECT DISTINCT product_category FROM orders_distributed ORDER BY product_category;
