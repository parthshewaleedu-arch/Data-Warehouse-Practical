-- B5: City-wise aggregation query for worker failure & recovery test
SELECT
    city,
    COUNT(*) AS total_orders,
    SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city
ORDER BY city;
