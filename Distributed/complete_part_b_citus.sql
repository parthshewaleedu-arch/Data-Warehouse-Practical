-- ============================================================================
-- Distributed Data Warehouse Practical (Part B – Citus 12.1)
-- Complete End-to-End SQL Script (B1 through B6)
-- Dataset: FreshCart_Distributed_100000.csv (100,000 rows)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- B1: Enable Citus Extension & Register Worker Nodes (Run on Coordinator)
-- ----------------------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS citus;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_dist_node WHERE nodename = 'citus_worker1' AND nodeport = 5432) THEN
        PERFORM citus_add_node('citus_worker1', 5432);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_dist_node WHERE nodename = 'citus_worker2' AND nodeport = 5432) THEN
        PERFORM citus_add_node('citus_worker2', 5432);
    END IF;
END $$;

SELECT * FROM citus_get_active_worker_nodes();

-- ----------------------------------------------------------------------------
-- B2: Create Distributed Table & Import 100,000-Row CSV
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS orders_distributed (
    id SERIAL,
    city TEXT,
    product_category TEXT,
    order_date DATE,
    amount NUMERIC
);

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM citus_tables WHERE table_name::text = 'orders_distributed') THEN
        PERFORM create_distributed_table('orders_distributed', 'city');
    END IF;
END $$;

TRUNCATE TABLE orders_distributed;

\copy orders_distributed(id, city, product_category, order_date, amount) FROM '/data/FreshCart_Distributed_100000.csv' WITH (FORMAT csv, HEADER true);

-- Verification queries
SELECT COUNT(*) AS total_rows FROM orders_distributed;
SELECT SUM(amount) AS total_amount FROM orders_distributed;
SELECT MIN(order_date) AS min_date, MAX(order_date) AS max_date FROM orders_distributed;
SELECT city, COUNT(*) AS city_count FROM orders_distributed GROUP BY city ORDER BY city;
SELECT DISTINCT product_category FROM orders_distributed ORDER BY product_category;

-- ----------------------------------------------------------------------------
-- B3: Inspect Shards and Worker Placements
-- ----------------------------------------------------------------------------
SELECT
    shardid,
    shard_name,
    nodename,
    nodeport,
    shard_size
FROM citus_shards
WHERE table_name = 'orders_distributed'::regclass
ORDER BY shardid;

SELECT
    nodename,
    nodeport,
    COUNT(*) AS shard_count
FROM citus_shards
WHERE table_name = 'orders_distributed'::regclass
GROUP BY nodename, nodeport
ORDER BY nodename;

-- ----------------------------------------------------------------------------
-- B4: Distributed SQL Analysis & EXPLAIN
-- ----------------------------------------------------------------------------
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

-- ----------------------------------------------------------------------------
-- B5: Worker Failure & Recovery Query (Run before/during/after stopping citus_worker2)
-- ----------------------------------------------------------------------------
SELECT
    city,
    COUNT(*) AS total_orders,
    SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city
ORDER BY city;

-- ----------------------------------------------------------------------------
-- B6: Local vs. Distributed Performance Comparison
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS orders_local (
    id SERIAL,
    city TEXT,
    product_category TEXT,
    order_date DATE,
    amount NUMERIC
);

TRUNCATE TABLE orders_local;
INSERT INTO orders_local SELECT * FROM orders_distributed;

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
