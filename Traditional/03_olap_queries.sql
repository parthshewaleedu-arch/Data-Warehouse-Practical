-- A4: OLAP Queries on Warehouse Star Schema

-- (i) Roll-up: total amount by city
SELECT
    c.city_name,
    COUNT(*) AS order_count,
    SUM(f.amount) AS total_amount
FROM fact_orders f
JOIN dim_city c ON f.city_key = c.city_key
GROUP BY c.city_name
ORDER BY total_amount DESC;

-- (ii) Drill-down: total amount by city and product category
SELECT
    c.city_name,
    p.product_category_name,
    COUNT(*) AS order_count,
    SUM(f.amount) AS total_amount
FROM fact_orders f
JOIN dim_city c ON f.city_key = c.city_key
JOIN dim_product_category p ON f.product_category_key = p.product_category_key
GROUP BY c.city_name, p.product_category_name
ORDER BY c.city_name, total_amount DESC;

-- (iii) Slice: total amount by product category for November 2026
SELECT
    p.product_category_name,
    COUNT(*) AS order_count,
    SUM(f.amount) AS total_amount
FROM fact_orders f
JOIN dim_date d ON f.date_key = d.date_key
JOIN dim_product_category p ON f.product_category_key = p.product_category_key
WHERE d.year = 2026 AND d.month = 11
GROUP BY p.product_category_name
ORDER BY total_amount DESC;

-- [EXTRA] Dice: total amount for Pune & Mumbai in November 2026 for Dairy & Vegetables
SELECT
    c.city_name,
    p.product_category_name,
    SUM(f.amount) AS total_amount
FROM fact_orders f
JOIN dim_date d ON f.date_key = d.date_key
JOIN dim_city c ON f.city_key = c.city_key
JOIN dim_product_category p ON f.product_category_key = p.product_category_key
WHERE d.year = 2026 AND d.month = 11
  AND c.city_name IN ('Pune', 'Mumbai')
  AND p.product_category_name IN ('Dairy', 'Vegetables')
GROUP BY c.city_name, p.product_category_name
ORDER BY c.city_name, p.product_category_name;

-- [EXTRA] Pivot (crosstab-style): city vs product category total amount
SELECT
    c.city_name,
    SUM(CASE WHEN p.product_category_name = 'Dairy' THEN f.amount ELSE 0 END) AS dairy_amount,
    SUM(CASE WHEN p.product_category_name = 'Vegetables' THEN f.amount ELSE 0 END) AS vegetables_amount,
    SUM(CASE WHEN p.product_category_name = 'Fruits' THEN f.amount ELSE 0 END) AS fruits_amount,
    SUM(f.amount) AS total_amount
FROM fact_orders f
JOIN dim_city c ON f.city_key = c.city_key
JOIN dim_product_category p ON f.product_category_key = p.product_category_key
GROUP BY c.city_name
ORDER BY total_amount DESC;
