# FreshCart Traditional Data Warehouse (Part A: A1–A6)

## Environment
- **OS:** Windows 11
- **Python:** 3.12 (`venv\` inside `freshcart_dw\`)
- **PostgreSQL (Docker):** `source_db` (`localhost:5433`, db `source`), `warehouse_db` (`localhost:5434`, db `warehouse`)

## Setup & Run (PowerShell)
```powershell
cd freshcart_dw
.\venv\Scripts\Activate.ps1
# Ensure .env is configured (copy from .env.example)
python etl\etl_batch_job.py
```

## Evidence Checklist
- [x] `evidence/a1_source_check.txt` — `source.grocery_orders` schema, row count, and `SUM(amount)`
- [x] `evidence/a2_warehouse_schema.txt` — `warehouse` star schema tables and row counts
- [x] `evidence/a3_etl_output.txt` — `etl_batch_job.py` execution output
- [x] `evidence/a4_olap_results.txt` — Roll-up, drill-down, slice, dice, and pivot query results
- [x] `evidence/a6_refresh_test.txt` — Before/after ETL counts and totals
- [x] `docs/star_schema.png` & `docs/architecture.png`
- [ ] `powerbi/FreshCart_DW.pbix` — Create in Power BI Desktop using `powerbi/POWERBI_GUIDE.md`
