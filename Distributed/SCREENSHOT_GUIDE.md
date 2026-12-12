# Final Screenshot Checklist & Demonstration Guide (Part B – Citus)

Save all screenshots in: `D:\DW-Practical\distributed-dw-lab\screenshots`  
(Create the folder once in PowerShell: `New-Item -ItemType Directory -Force -Path "D:\DW-Practical\distributed-dw-lab\screenshots"`)

**Tip before every screenshot:**
- Run `cls` in PowerShell so the terminal is clean and both your **command** and its **output** are visible together.
- Do **not** rerun imports, benchmarks, or stop containers during screenshot capture—use the live read-only queries and saved `results/*.txt` files below.

---

### Screenshot 1 — `B1_cluster.png`
- **Proves:** Three-node Citus cluster (`citus_master`, `citus_worker1`, `citus_worker2`) is healthy and both workers are registered/active.
- **Where to run:** PowerShell
- **Command:**
  ```powershell
  cls
  cd D:\DW-Practical\distributed-dw-lab
  docker compose ps
  docker exec citus_master psql -U postgres -d freshcart -c "SELECT * FROM citus_get_active_worker_nodes();"
  ```
- **What to look for:** All 3 containers `Up (healthy)` and `citus_get_active_worker_nodes()` showing `citus_worker1` and `citus_worker2` on port `5432` (`2 rows`).
- **Caption:** *B1: Three-node Citus 12.1 cluster status and active worker node registration.*

---

### Screenshot 2 — `B2_import.png`
- **Proves:** `orders_distributed` table schema, 100,000 imported rows, and exact `SUM(amount)`.
- **Where to run:** PowerShell
- **Command:**
  ```powershell
  cls
  docker exec citus_master psql -U postgres -d freshcart -c "\d orders_distributed"
  Get-Content "D:\DW-Practical\distributed-dw-lab\results\b2_import.txt"
  ```
- **What to look for:** `orders_distributed` columns (`id`, `city`, `product_category`, `order_date`, `amount`), `COPY 100000`, `total_rows = 100000`, `total_amount = 20506168`.
- **Caption:** *B2: `orders_distributed` schema and verified 100,000-row CSV import.*

---

### Screenshot 3 — `B3_shards.png`
- **Proves:** 32 shards distributed across `citus_worker1` (16) and `citus_worker2` (16), with 4 non-empty shards.
- **Where to run:** PowerShell
- **Command:**
  ```powershell
  cls
  docker exec citus_master psql -U postgres -d freshcart -f /sql/b3_shard_inspection.sql
  ```
- **What to look for:** 32 rows (`102008`–`102039`) and summary table showing `16` shards on `citus_worker1` and `16` on `citus_worker2`.
- **Caption:** *B3: Citus shard placements across `citus_worker1` and `citus_worker2`.*

---

### Screenshot 4 — `B4_queries_explain.png`
- **Proves:** City-wise `COUNT`/`SUM` results and distributed `EXPLAIN` plan.
- **Where to run:** PowerShell
- **Command:**
  ```powershell
  cls
  docker exec citus_master psql -U postgres -d freshcart -f /sql/b4_distributed_queries.sql
  ```
- **What to look for:** 4 city rows (`Mumbai`, `Nagpur`, `Nashik`, `Pune`) and `Custom Scan (Citus Adaptive)` with `Task Count: 32`.
- **Caption:** *B4: City-wise distributed aggregation and `EXPLAIN` plan.*

---

### Screenshot 5 — `B5_failure_recovery.png` *(Uses saved historical evidence)*
- **Proves:** Query failure when `citus_worker2` was stopped and successful recovery after restart.
- **Where to run:** PowerShell
- **Command:**
  ```powershell
  cls
  Get-Content "D:\DW-Practical\distributed-dw-lab\results\b5_failure_test.txt"
  ```
- **What to look for:** Baseline results, `could not translate host name "citus_worker2"` error while stopped, and successful recovery after restart.
- **Caption:** *B5: Worker failure (`citus_worker2` stopped) and recovery verification.*

---

### Screenshot 6 — `B6_performance.png` *(Uses saved historical evidence)*
- **Proves:** `orders_local` vs `orders_distributed` matching counts/totals (`100000`, `20506168`), 6 actual `\timing on` runs, and medians (`35.848 ms` vs `54.265 ms`).
- **Where to run:** PowerShell
- **Command:**
  ```powershell
  cls
  Get-Content "D:\DW-Practical\distributed-dw-lab\results\b6_performance.txt" | Select-String -Pattern "table_name|orders_local|orders_distributed|100000|Time:|Median"
  ```
- **What to look for:** Matching `100000` / `20506168` totals, all 6 `Time:` lines, and the median summary.
- **Caption:** *B6: Local vs. distributed query timing comparison and median results.*
