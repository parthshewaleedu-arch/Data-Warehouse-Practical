-- A2: Warehouse Star Schema (PostgreSQL: warehouse_db -> database: warehouse)
CREATE TABLE IF NOT EXISTS dim_date (
    date_key  INTEGER PRIMARY KEY,
    full_date DATE    NOT NULL UNIQUE,
    year      INTEGER NOT NULL,
    month     INTEGER NOT NULL,
    day       INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS dim_city (
    city_key  SERIAL PRIMARY KEY,
    city_name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS dim_product_category (
    product_category_key  SERIAL PRIMARY KEY,
    product_category_name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS fact_orders (
    fact_id              SERIAL PRIMARY KEY,
    date_key             INTEGER NOT NULL REFERENCES dim_date(date_key),
    city_key             INTEGER NOT NULL REFERENCES dim_city(city_key),
    product_category_key INTEGER NOT NULL REFERENCES dim_product_category(product_category_key),
    amount               NUMERIC(12, 2) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_fact_orders_date_key ON fact_orders(date_key);
CREATE INDEX IF NOT EXISTS idx_fact_orders_city_key ON fact_orders(city_key);
CREATE INDEX IF NOT EXISTS idx_fact_orders_product_category_key ON fact_orders(product_category_key);
