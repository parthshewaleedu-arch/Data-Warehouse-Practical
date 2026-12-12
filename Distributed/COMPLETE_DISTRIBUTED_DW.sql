-- ============================================================================
-- COMPLETE DISTRIBUTED DATA WAREHOUSE PRACTICAL (PART B – CITUS 12.1)
-- Master SQL File: From Initial Environment & Database Setup through B1–B6
--
-- Project Folder : D:\DW-Practical\distributed-dw-lab
-- Dataset        : FreshCart_Distributed_100000.csv (100,000 rows)
-- Architecture   : 3-Node Citus 12.1 Cluster
--                  - citus_master  (Coordinator, port 5432)
--                  - citus_worker1 (Worker 1,    port 5432)
--                  - citus_worker2 (Worker 2,    port 5432)
-- ============================================================================

-- ============================================================================
-- PART 1: INITIAL ENVIRONMENT, CONTAINER STARTUP & DATABASE CREATION
-- ============================================================================
-- [EXTERNAL POWERSHELL / DOCKER COMMANDS]
-- SQL cannot create Docker containers or OS services. Run these in PowerShell
-- from D:\DW-Practical\distributed-dw-lab before executing this SQL file:
--
--   1. Start the 3-node Citus cluster and wait until all nodes are healthy:
--      cd D:\DW-Practical\distributed-dw-lab
--      docker compose up -d --wait
--      docker compose ps
--
--   2. Enable the Citus extension on both worker nodes:
--      docker exec citus_worker1 psql -U postgres -d freshcart -c "CREATE EXTENSION IF NOT EXISTS citus;"
--      docker exec citus_worker2 psql -U postgres -d freshcart -c "CREATE EXTENSION IF NOT EXISTS citus;"
--
--   3. Connect to the coordinator (citus_master) using psql:
--      docker exec -it citus_master psql -U postgres -d postgres
-- ----------------------------------------------------------------------------

-- [STANDARD SQL] Create the 'freshcart' database if it does not already exist
-- (Note: docker-compose.yml sets POSTGRES_DB=freshcart, so it is usually
-- created on startup; this check ensures idempotency if starting from 'postgres'.)
SELECT 'CREATE DATABASE freshcart'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'freshcart')\gexec

-- [PSQL META-COMMAND] Connect to the freshcart database on the coordinator
\c freshcart

-- ============================================================================
-- PART 2: COMPLETE PRACTICAL IMPLEMENTATION (B1 – B6)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- B1: CITUS CLUSTER SETUP, WORKER REGISTRATION & VERIFICATION
-- ----------------------------------------------------------------------------
-- Enable the Citus extension on the coordinator
CREATE EXTENSION IF NOT EXISTS citus;

-- Verify coordinator node metadata
SELECT citus_version();

-- Register citus_worker1 and citus_worker2 idempotently (avoids duplicates on rerun)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_dist_node WHERE nodename = 'citus_worker1' AND nodeport = 5432) THEN
        PERFORM citus_add_node('citus_worker1', 5432);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_dist_node WHERE nodename = 'citus_worker2' AND nodeport = 5432) THEN
        PERFORM citus_add_node('citus_worker2', 5432);
    END IF;
END $$;

-- Verify that both worker nodes are active
SELECT * FROM citus_get_active_worker_nodes();


-- ----------------------------------------------------------------------------
-- B2: DISTRIBUTED TABLE CREATION & 100,000-ROW CSV IMPORT
-- ----------------------------------------------------------------------------
-- Create the orders_distributed table on the coordinator
CREATE TABLE IF NOT EXISTS orders_distributed (
    id SERIAL,
    city TEXT,
    product_category TEXT,
    order_date DATE,
    amount NUMERIC
);

-- Distribute the table by 'city' (creates 32 hash-partitioned shards by default)
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM citus_tables WHERE table_name::text = 'orders_distributed') THEN
        PERFORM create_distributed_table('orders_distributed', 'city');
    END IF;
END $$;

-- Safely clear any prior rows before importing so reruns do not duplicate data
TRUNCATE TABLE orders_distributed;

-- [PSQL META-COMMAND] Import the 100,000-row CSV mounted read-only at /data/
\copy orders_distributed(id, city, product_category, order_date, amount) FROM '/data/FreshCart_Distributed_100000.csv' WITH (FORMAT csv, HEADER true);

-- Verify imported row count (expected: 100,000), total amount, date range, and categories
SELECT COUNT(*) AS total_rows FROM orders_distributed;
SELECT SUM(amount) AS total_amount FROM orders_distributed;
SELECT MIN(order_date) AS min_date, MAX(order_date) AS max_date FROM orders_distributed;
SELECT city, COUNT(*) AS city_count FROM orders_distributed GROUP BY city ORDER BY city;
SELECT DISTINCT product_category FROM orders_distributed ORDER BY product_category;


-- ----------------------------------------------------------------------------
-- B3: SHARD INSPECTION & WORKER DISTRIBUTION
-- ----------------------------------------------------------------------------
-- Inspect all logical shards, their names, worker hostnames, and sizes
SELECT
    shardid,
    shard_name,
    nodename,
    nodeport,
    shard_size
FROM citus_shards
WHERE table_name = 'orders_distributed'::regclass
ORDER BY shardid;

-- Count shard placements per worker node
SELECT
    nodename,
    nodeport,
    COUNT(*) AS shard_count
FROM citus_shards
WHERE table_name = 'orders_distributed'::regclass
GROUP BY nodename, nodeport
ORDER BY nodename;

-- Note on hashing & uneven data distribution:
-- Citus creates 32 hash shards (16 on citus_worker1, 16 on citus_worker2).
-- Because the dataset has only 4 distinct cities (Mumbai, Nagpur, Nashik, Pune),
-- only 4 shards hold data (3 on citus_worker1, 1 on citus_worker2) while 28 remain empty.


-- ----------------------------------------------------------------------------
-- B4: DISTRIBUTED SQL ANALYSIS & EXPLAIN PLAN
-- ----------------------------------------------------------------------------
-- City-wise order count and total amount
SELECT
    city,
    COUNT(*) AS total_orders,
    SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city
ORDER BY city;

-- Show the distributed execution plan (Custom Scan (Citus Adaptive), Task Count: 32)
EXPLAIN
SELECT
    city,
    COUNT(*) AS total_orders,
    SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city
ORDER BY city;

-- Show actual execution statistics across coordinator and workers
EXPLAIN ANALYZE
SELECT
    city,
    COUNT(*) AS total_orders,
    SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city
ORDER BY city;


-- ----------------------------------------------------------------------------
-- B5: WORKER FAILURE & RECOVERY EXPERIMENT
-- ----------------------------------------------------------------------------
-- Step 1 (Baseline): Run city-wise aggregation while all 3 nodes are healthy
SELECT
    city,
    COUNT(*) AS total_orders,
    SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city
ORDER BY city;

-- Step 2 [EXTERNAL DOCKER COMMAND]: Stop ONLY citus_worker2 in PowerShell:
--   docker compose stop citus_worker2
--   docker compose ps citus_worker2

-- Step 3 (During Failure): Run the same query while citus_worker2 is stopped.
-- Observed behavior: Fails with:
--   ERROR: connection to the remote node postgres@citus_worker2:5432 failed
--   with the following error: could not translate host name "citus_worker2" to address
-- (Demonstrates that sharding without replication does not provide fault tolerance.)
SELECT
    city,
    COUNT(*) AS total_orders,
    SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city
ORDER BY city;

-- Step 4 [EXTERNAL DOCKER COMMAND]: Restart ONLY citus_worker2 in PowerShell:
--   docker compose start citus_worker2
--   docker compose ps

-- Step 5 (Recovery Verification): Confirm both workers are active and rerun query
SELECT * FROM citus_get_active_worker_nodes();

SELECT
    city,
    COUNT(*) AS total_orders,
    SUM(amount) AS total_amount
FROM orders_distributed
GROUP BY city
ORDER BY city;


-- ----------------------------------------------------------------------------
-- B6: LOCAL VERSUS DISTRIBUTED PERFORMANCE COMPARISON
-- ----------------------------------------------------------------------------
-- Create a regular (non-distributed) local PostgreSQL table on the coordinator
CREATE TABLE IF NOT EXISTS orders_local (
    id SERIAL,
    city TEXT,
    product_category TEXT,
    order_date DATE,
    amount NUMERIC
);

-- Populate orders_local with the exact same 100,000 rows from orders_distributed
TRUNCATE TABLE orders_local;
INSERT INTO orders_local SELECT * FROM orders_distributed;

-- Verify equal row counts (100,000) and total amounts (20506168)
SELECT 'orders_local' AS table_name, COUNT(*) AS total_rows, SUM(amount) AS total_amount FROM orders_local
UNION ALL
SELECT 'orders_distributed' AS table_name, COUNT(*) AS total_rows, SUM(amount) AS total_amount FROM orders_distributed;

-- [PSQL META-COMMAND] Enable query execution timing in milliseconds
\timing on

-- Run analytical query 3 times on orders_local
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

-- Run the exact same analytical query 3 times on orders_distributed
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

-- Median Comparison (from recorded benchmark runs):
--   orders_local       : 35.129 ms, 36.879 ms, 35.848 ms -> Median = 35.848 ms
--   orders_distributed : 50.085 ms, 54.265 ms, 72.210 ms -> Median = 54.265 ms
-- Conclusion: For 100,000 rows, local execution is faster because distributed
-- execution adds coordinator planning, network round-trips, and result-merging overhead.
