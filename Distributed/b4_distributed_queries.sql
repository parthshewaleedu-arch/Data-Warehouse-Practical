-- B4: Distributed SQL analysis and EXPLAIN
SELECT
    city,
    COUNT(*) AS total_orders,
    SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city
ORDER BY city;

EXPLAIN
SELECT
    city,
    COUNT(*) AS total_orders,
    SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city
ORDER BY city;

EXPLAIN ANALYZE
SELECT
    city,
    COUNT(*) AS total_orders,
    SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city
ORDER BY city;
