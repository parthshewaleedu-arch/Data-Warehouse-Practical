"""FreshCart Traditional Data Warehouse — Batch ETL Job (A3).

Extracts orders from PostgreSQL `source.grocery_orders`, transforms date
attributes, loads dimension and fact tables into `warehouse` using a
single-transaction full refresh, and validates row counts and amount totals.
"""

from __future__ import annotations

import os
import sys
from abc import ABC, abstractmethod
from decimal import Decimal

import pandas as pd
from dotenv import load_dotenv
from sqlalchemy import create_engine, text
from sqlalchemy.engine import Connection


class DimensionLoader(ABC):
    """Abstract base class for polymorphic dimension loaders."""

    @abstractmethod
    def load_and_get_map(self, conn: Connection, df: pd.DataFrame) -> dict:
        """Load unique dimension members and return a natural-key -> surrogate-key map."""


class DateDimensionLoader(DimensionLoader):
    """Loads `dim_date` with YYYYMMDD integer surrogate keys."""

    def load_and_get_map(self, conn: Connection, df: pd.DataFrame) -> dict:
        dates = pd.to_datetime(df["order_date"]).dt.date.unique()
        rows = [
            {
                "date_key": int(d.strftime("%Y%m%d")),
                "full_date": d,
                "year": d.year,
                "month": d.month,
                "day": d.day,
            }
            for d in sorted(dates)
        ]
        conn.execute(
            text(
                "INSERT INTO dim_date (date_key, full_date, year, month, day) "
                "VALUES (:date_key, :full_date, :year, :month, :day) "
                "ON CONFLICT (date_key) DO NOTHING"
            ),
            rows,
        )
        return {r["full_date"]: r["date_key"] for r in rows}


class CityDimensionLoader(DimensionLoader):
    """Loads `dim_city` and returns city_name -> city_key mapping."""

    def load_and_get_map(self, conn: Connection, df: pd.DataFrame) -> dict:
        cities = sorted(df["city"].dropna().unique())
        for city in cities:
            conn.execute(
                text(
                    "INSERT INTO dim_city (city_name) VALUES (:city_name) "
                    "ON CONFLICT (city_name) DO NOTHING"
                ),
                {"city_name": city},
            )
        result = conn.execute(text("SELECT city_key, city_name FROM dim_city"))
        return {row.city_name: row.city_key for row in result}


class CategoryDimensionLoader(DimensionLoader):
    """Loads `dim_product_category` and returns product_category_name -> key mapping."""

    def load_and_get_map(self, conn: Connection, df: pd.DataFrame) -> dict:
        categories = sorted(df["product_category"].dropna().unique())
        for cat in categories:
            conn.execute(
                text(
                    "INSERT INTO dim_product_category (product_category_name) "
                    "VALUES (:cat_name) ON CONFLICT (product_category_name) DO NOTHING"
                ),
                {"cat_name": cat},
            )
        result = conn.execute(
            text("SELECT product_category_key, product_category_name FROM dim_product_category")
        )
        return {row.product_category_name: row.product_category_key for row in result}


def build_pg_url(prefix: str) -> str:
    host = os.environ[f"{prefix}_HOST"]
    port = os.environ[f"{prefix}_PORT"]
    db = os.environ[f"{prefix}_DB"]
    user = os.environ[f"{prefix}_USER"]
    password = os.environ[f"{prefix}_PASSWORD"]
    return f"postgresql+psycopg2://{user}:{password}@{host}:{port}/{db}"


def run_etl() -> int:
    load_dotenv()
    source_engine = create_engine(build_pg_url("SOURCE"))
    warehouse_engine = create_engine(build_pg_url("WAREHOUSE"))

    # 1. Extract
    df = pd.read_sql(
        "SELECT order_id, customer_name, city, product_category, order_date, amount "
        "FROM grocery_orders ORDER BY order_id",
        source_engine,
    )
    extracted_count = len(df)
    source_total = Decimal(str(round(df["amount"].sum(), 2)))
    print(f"Extracted rows : {extracted_count}")
    print(f"Source total   : {source_total:.2f}")

    # 2. Transform + Load (Single-transaction full refresh)
    df["order_date_dt"] = pd.to_datetime(df["order_date"]).dt.date
    loaders: dict[str, DimensionLoader] = {
        "date": DateDimensionLoader(),
        "city": CityDimensionLoader(),
        "category": CategoryDimensionLoader(),
    }

    with warehouse_engine.begin() as conn:
        conn.execute(
            text(
                "TRUNCATE TABLE fact_orders, dim_date, dim_city, dim_product_category "
                "RESTART IDENTITY CASCADE"
            )
        )
        dim_maps = {name: loader.load_and_get_map(conn, df) for name, loader in loaders.items()}

        fact_rows = [
            {
                "date_key": dim_maps["date"][row.order_date_dt],
                "city_key": dim_maps["city"][row.city],
                "product_category_key": dim_maps["category"][row.product_category],
                "amount": Decimal(str(row.amount)),
            }
            for row in df.itertuples(index=False)
        ]

        conn.execute(
            text(
                "INSERT INTO fact_orders (date_key, city_key, product_category_key, amount) "
                "VALUES (:date_key, :city_key, :product_category_key, :amount)"
            ),
            fact_rows,
        )

    # 3. Verify
    with warehouse_engine.connect() as conn:
        res = conn.execute(
            text("SELECT COUNT(*) AS cnt, COALESCE(SUM(amount), 0) AS total FROM fact_orders")
        ).one()
        loaded_count = int(res.cnt)
        warehouse_total = Decimal(str(res.total)).quantize(Decimal("0.01"))

    print(f"Loaded rows    : {loaded_count}")
    print(f"Warehouse total: {warehouse_total:.2f}")

    if extracted_count != loaded_count or source_total != warehouse_total:
        print("ERROR: Row count or amount total mismatch!", file=sys.stderr)
        return 1

    print("SUCCESS: ETL completed with matching counts and totals.")
    return 0


if __name__ == "__main__":
    sys.exit(run_etl())
