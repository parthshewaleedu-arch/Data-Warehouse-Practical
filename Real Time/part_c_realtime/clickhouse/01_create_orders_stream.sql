-- Part C2: Create orders_stream in ClickHouse
CREATE DATABASE IF NOT EXISTS freshcart_realtime;

DROP TABLE IF EXISTS freshcart_realtime.orders_stream;

CREATE TABLE freshcart_realtime.orders_stream (
    city String,
    product_category String,
    amount Float64,
    event_time DateTime('UTC')
) ENGINE = MergeTree()
ORDER BY event_time;

DESCRIBE TABLE freshcart_realtime.orders_stream;
SHOW CREATE TABLE freshcart_realtime.orders_stream;
