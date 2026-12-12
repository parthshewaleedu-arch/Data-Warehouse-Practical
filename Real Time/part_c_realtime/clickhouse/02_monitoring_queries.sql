-- Part C5: Monitoring queries for ClickHouse streaming ingestion
SELECT
    now('UTC') AS observed_utc,
    count() AS total_orders,
    round(sum(amount), 2) AS total_amount
FROM freshcart_realtime.orders_stream;

SELECT
    city,
    count() AS order_count,
    round(sum(amount), 2) AS total_amount
FROM freshcart_realtime.orders_stream
GROUP BY city
ORDER BY total_amount DESC;
