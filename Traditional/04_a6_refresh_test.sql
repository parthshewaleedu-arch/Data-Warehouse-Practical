-- A6: Refresh Test SQL
-- Step 1: Insert one extra order in source (run against source_db)
INSERT INTO grocery_orders (order_id, customer_name, city, product_category, order_date, amount)
VALUES (10001, 'Customer_NEW', 'Pune', 'Dairy', '2026-11-30', 300.00)
ON CONFLICT (order_id) DO NOTHING;

-- Step 2: Check source count and sum (expect 10001, 2046130.00)
SELECT COUNT(*) AS source_count, SUM(amount) AS source_total FROM grocery_orders;

-- Step 3: Check warehouse count and sum BEFORE ETL (expect 10000, 2045830.00)
-- and AFTER ETL (expect 10001, 2046130.00)
SELECT COUNT(*) AS fact_count, SUM(amount) AS fact_total FROM fact_orders;
