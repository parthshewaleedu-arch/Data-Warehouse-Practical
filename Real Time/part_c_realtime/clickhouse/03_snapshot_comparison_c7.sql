-- Part C7: Snapshot comparison between orders_stream and orders_batch
DROP TABLE IF EXISTS freshcart_realtime.orders_batch;

CREATE TABLE freshcart_realtime.orders_batch (
    city String,
    product_category String,
    amount Float64,
    event_time DateTime('UTC')
) ENGINE = MergeTree()
ORDER BY event_time;

INSERT INTO freshcart_realtime.orders_batch
SELECT city, product_category, amount, event_time
FROM freshcart_realtime.orders_stream;

SELECT
    'orders_stream' AS table_name,
    count() AS row_count,
    round(sum(amount), 2) AS total_amount
FROM freshcart_realtime.orders_stream
UNION ALL
SELECT
    'orders_batch' AS table_name,
    count() AS row_count,
    round(sum(amount), 2) AS total_amount
FROM freshcart_realtime.orders_batch;
