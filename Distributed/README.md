# Distributed Data Warehouse Practical (Part B – Citus)

This project implements a 3-node Citus 12.1 distributed PostgreSQL cluster (`citus_master`, `citus_worker1`, `citus_worker2`) using Docker Compose and the `FreshCart_Distributed_100000.csv` dataset.

## Project Structure

- `docker-compose.yml` – 3-node Citus 12.1 cluster configuration
- `sql/` – SQL scripts for B1 through B6
- `results/` – Captured outputs for dataset validation and B1–B6
- `execution_log.txt` – Chronological log of steps and outcomes
- `FINAL_REPORT.md` – Complete practical report with architecture diagram
- `VIVA_PREPARATION.md` – Common viva questions and answers

## Quick Start Commands

Start the cluster:
```powershell
cd D:\DW-Practical\distributed-dw-lab
docker compose up -d --wait
```

Connect to the coordinator (`citus_master`) with `psql`:
```powershell
docker exec -it citus_master psql -U postgres -d freshcart
```

Run any stage script:
```powershell
docker exec citus_master psql -U postgres -d freshcart -f /sql/b1_init.sql
docker exec citus_master psql -U postgres -d freshcart -f /sql/b2_create_and_import.sql
docker exec citus_master psql -U postgres -d freshcart -f /sql/b3_shard_inspection.sql
docker exec citus_master psql -U postgres -d freshcart -f /sql/b4_distributed_queries.sql
docker exec citus_master psql -U postgres -d freshcart -f /sql/b6_local_comparison.sql
```
