# Final Submission-Readiness Audit — Part B (Distributed DW, Citus)

**Project Folder:** `D:\DW-Practical\distributed-dw-lab`  
**Assignment Reference:** `D:\DW-Practical\Fresh Cart Project\Fresh Cart Project\FreshCart_Dataset_Based_Assignment.docx`  
**Role:** Member 3 (Part B: B1–B6)

---

## 1. Detailed Audit Table

| Requirement | Expected Deliverable | Found / Missing | Status | Exact File Location or Evidence | Action Needed |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **B1: Cluster Setup** | 3-node Citus cluster (`citus_master`, `citus_worker1`, `citus_worker2`) with 2 active workers | Found | **PASS** | `docker-compose.yml`, `sql/b1_init.sql`, `results/b1_cluster.txt` | None |
| **B2: Table & CSV Import** | `orders_distributed` distributed by `city`, 100,000 rows imported from `FreshCart_Distributed_100000.csv` | Found | **PASS** | `sql/b2_create_and_import.sql`, `results/b2_import.txt` (`100000` rows, `SUM(amount) = 20506168`) | None |
| **B3: Shard Inspection** | Inspect `citus_shards`, show shard IDs, worker names, placement counts, and explain city-hash skew | Found | **PASS** | `sql/b3_shard_inspection.sql`, `results/b3_shards.txt` (32 shards: 16 on `citus_worker1`, 16 on `citus_worker2`; 4 non-empty) | None |
| **B4: Distributed SQL & EXPLAIN** | City-wise `COUNT`/`SUM` with `GROUP BY` and `EXPLAIN` showing distributed task info | Found | **PASS** | `sql/b4_distributed_queries.sql`, `results/b4_queries.txt` (`Custom Scan (Citus Adaptive)`, `Task Count: 32`) | None |
| **B5: Worker Failure & Recovery** | Stop `citus_worker2`, run query, record error, restart `citus_worker2`, rerun query, explain fault tolerance | Found | **PASS** | `sql/b5_failure_test.sql`, `results/b5_failure_test.txt` (`could not translate host name "citus_worker2"`) | None |
| **B6: Local vs. Distributed** | `orders_local` with matching 100,000 rows / `20506168` total; 3x `\timing on` runs each + medians | Found | **PASS** | `sql/b6_local_comparison.sql`, `results/b6_performance.txt` (Local median: `35.848 ms`; Distributed median: `54.265 ms`) | None |
| **Documentation** | `README.md`, `FINAL_REPORT.md`, `VIVA_PREPARATION.md`, `execution_log.txt` | Found | **PASS** | `README.md`, `FINAL_REPORT.md`, `VIVA_PREPARATION.md`, `execution_log.txt` | None |
| **Screenshots ("Show" Checkpoints)** | Image screenshots for each "Show" checkpoint if required by faculty | Missing (`.txt` outputs exist; `.png` screenshots not captured) | **PARTIAL** | `results/*.txt` | Take terminal screenshots if faculty requires `.png` images |
| **Group Submission ZIP** | One combined ZIP per group with Parts A, B, C, member names/PRNs, and 3-architecture recommendation | Missing at workspace root | **PARTIAL** | `D:\DW-Practical` (only original dataset ZIP present) | Coordinate with Members 1, 2, 4, 5 to package final group ZIP |

---

## 2. Final Readiness Answers

- **A. Is my Part B ready for submission?** **YES** (all technical deliverables, SQL scripts, and verified outputs for B1–B6 are complete; only optional `.png` screenshots and group-level packaging remain).
- **B. Is my Part B ready for live demonstration?** **YES** (all three Citus containers are running and healthy).
- **C. What exactly is still missing, if anything?**
  1. Optional `.png` screenshots of the "Show" checkpoints (all actual outputs are already saved in `results/*.txt`).
  2. Group-level items outside Part B: combined group ZIP file, member names/PRNs/contributions, and the 3-architecture recommendation section in the combined group report.
- **D. What should I do before handing it to my group?**
  1. Share `D:\DW-Practical\distributed-dw-lab` with Member 5 (report compiler).
  2. Provide your Name, PRN, and contribution ("Member 3: Part B – Distributed DW using Citus, B1–B6").
  3. Capture `.png` screenshots of your terminal outputs if your faculty requires image files in the group ZIP.
- **E. What should I keep running for the practical?**
  Keep `citus_master`, `citus_worker1`, and `citus_worker2` running (`docker compose ps` in `D:\DW-Practical\distributed-dw-lab`). Do **not** run `docker compose down -v`.
