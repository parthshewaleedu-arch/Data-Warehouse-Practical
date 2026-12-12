# Final Report: Distributed Data Warehouse Practical (Part B – Citus)

## 1. Objective
Deploy a 3-node Citus 12.1 distributed PostgreSQL cluster using Docker Compose, distribute a 100,000-row FreshCart orders dataset by `city`, inspect shard placement, analyze distributed query execution plans, test worker failure and recovery, and benchmark local vs. distributed query performance.

## 2. Architecture
```mermaid
flowchart TB
    Client["psql / Client"] --> Master["citus_master (Coordinator :5432)"]
    Master -->|"Citus Adaptive Tasks"| W1["citus_worker1 (16 shards)"]
    Master -->|"Citus Adaptive Tasks"| W2["citus_worker2 (16 shards)"]
```

## 3. Tools & Technologies
- **Database:** Citus 12.1 (`citusdata/citus:12.1`) on PostgreSQL
- **Containerization:** Docker Desktop (WSL2) & Docker Compose
- **Dataset:** `FreshCart_Distributed_100000.csv` (100,000 rows, 0 missing/invalid/duplicate records)

## 4. Implementation & Results (B1–B6)
- **B1 (Cluster Setup):** Started `citus_master`, `citus_worker1`, and `citus_worker2`. Enabled `citus` extension on all 3 nodes and registered both workers (`citus_get_active_worker_nodes()` returned 2 active workers).
- **B2 (Data Import):** Created `orders_distributed`, distributed by `city`, and imported `100,000` rows (`SUM(amount) = 20506168`, dates `2026-10-01` to `2026-11-30`).
- **B3 (Shard Inspection):** Verified 32 total shards (16 on `citus_worker1`, 16 on `citus_worker2`). Only 4 shards contain data because there are 4 distinct cities.
- **B4 (Distributed Queries):** Executed city-wise `COUNT`/`SUM` and `EXPLAIN`/`EXPLAIN ANALYZE`, confirming `Custom Scan (Citus Adaptive)` with `Task Count: 32` pushing `HashAggregate` down to workers.
- **B5 (Failure & Recovery):** Stopping `citus_worker2` caused the distributed query to fail (`could not translate host name "citus_worker2" to address`), demonstrating that sharding without replication (`shard_replication_factor = 1`) does not provide high availability. Restarting `citus_worker2` restored full query execution.
- **B6 (Performance Comparison):**
  - `orders_local` (100,000 rows): `35.129 ms`, `36.879 ms`, `35.848 ms` → **Median: `35.848 ms`**
  - `orders_distributed` (100,000 rows): `50.085 ms`, `54.265 ms`, `72.210 ms` → **Median: `54.265 ms`**

## 5. Challenges & Solutions
- **Idempotent Scripts:** Added `IF NOT EXISTS` and `TRUNCATE` guards in SQL scripts so re-running scripts never duplicates nodes or rows.

## 6. Conclusion
Citus successfully distributes data and parallelizes aggregations across worker nodes, but for small datasets (100,000 rows), network and coordination overhead makes local execution faster. High availability requires shard replication in addition to distribution.
