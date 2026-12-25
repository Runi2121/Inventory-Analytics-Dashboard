-- INVENTORY ANALYTICS DASHBOARD | RECONSTRUCTED POSTGRESQL WORKFLOW
-- Source: simple_onnn.csv (the original file was supplied as simple_onnn.xls
--         but its contents are CSV text).
-- This SQL is a new, documented reconstruction of the supplied Python notebook.
-- It is NOT recovered historical SQL code.
-- SQL uses the same product-description grouping and retains negative quantities/
-- returns to reconcile with the existing Python/Power BI figures.

-- A. CREATE THE ORIGINAL TRANSACTION TABLE
CREATE TABLE IF NOT EXISTS inventory_transactions_raw (
    invoiceno   TEXT,
    stockcode   TEXT,
    description TEXT,
    quantity    INTEGER,
    invoicedate TIMESTAMP,
    unitprice   NUMERIC(14, 4),
    customerid  TEXT,
    country     TEXT,
    revenue     NUMERIC(18, 2)
);

-- B. IMPORT DATA ONCE USING PGADMIN 4
-- Right-click public.inventory_transactions_raw > Import/Export Data.
-- Import = Yes; Filename = simple_onnn.csv; Format = CSV;
-- Header = Yes; Delimiter = comma; Encoding = UTF-8.
-- IMPORTANT: avoid importing twice. To start over, TRUNCATE TABLE
-- inventory_transactions_raw; then reimport once.

-- 1. RAW DATA PROFILE / DATA QUALITY AUDIT
SELECT
    COUNT(*) AS raw_transaction_rows,
    COUNT(*) FILTER (
        WHERE description IS NULL OR BTRIM(description) = ''
    ) AS missing_description_rows,
    COUNT(*) FILTER (
        WHERE customerid IS NULL OR BTRIM(customerid) = ''
    ) AS missing_customerid_rows,
    COUNT(*) FILTER (WHERE quantity < 0) AS negative_quantity_rows,
    COUNT(*) FILTER (WHERE revenue < 0) AS negative_revenue_rows,
    COUNT(*) FILTER (WHERE invoiceno LIKE 'C%') AS cancellation_invoice_rows,
    MIN(invoicedate)::date AS first_invoice_date,
    MAX(invoicedate)::date AS last_invoice_date
FROM inventory_transactions_raw;
-- Expected from original CSV:
-- raw_transaction_rows 541909; missing_description_rows 1454;
-- missing_customerid_rows 135080; negative_quantity_rows 10624;
-- negative_revenue_rows 9290; cancellation_invoice_rows 9288;
-- dates 2010-12-01 through 2011-12-09.

-- 2. EXPLAIN WHY RAW AND DASHBOARD QUANTITIES DIFFER
-- Pandas groupby(['stockcode','description']) dropped null descriptions.
-- We replicate that behavior, but preserve the raw table for auditing.
SELECT
    COUNT(*) AS raw_rows,
    SUM(quantity) AS raw_net_quantity,
    ROUND(SUM(revenue), 2) AS raw_net_revenue,
    COUNT(*) FILTER (
        WHERE description IS NULL OR BTRIM(description) = ''
    ) AS excluded_rows,
    SUM(quantity) FILTER (
        WHERE description IS NULL OR BTRIM(description) = ''
    ) AS excluded_net_quantity,
    SUM(quantity) FILTER (
        WHERE description IS NOT NULL AND BTRIM(description) <> ''
    ) AS dashboard_net_quantity
FROM inventory_transactions_raw;
-- Expected: raw_net_quantity 5176450; excluded_net_quantity -13609;
-- dashboard_net_quantity 5190059. The excluded rows have 0 net revenue.

-- 3. RECREATE THE PRODUCT-LEVEL METRICS FROM THE PYTHON NOTEBOOK
CREATE OR REPLACE VIEW inventory_product_metrics AS
SELECT
    stockcode,
    description,
    SUM(quantity) AS total_quantity,
    ROUND(SUM(revenue), 2) AS total_revenue,
    COUNT(*) AS total_orders,  -- transaction/order LINES, not distinct invoices
    SUM(quantity)::NUMERIC / NULLIF(COUNT(*), 0) AS average_demand
FROM inventory_transactions_raw
WHERE stockcode IS NOT NULL AND BTRIM(stockcode) <> ''
  AND description IS NOT NULL AND BTRIM(description) <> ''
GROUP BY stockcode, description;

-- 4. RECREATE ABC REVENUE CLASSIFICATION (70% / 90% THRESHOLDS)
CREATE OR REPLACE VIEW inventory_abc_analysis AS
WITH ranked AS (
    SELECT
        p.*,
        SUM(total_revenue) OVER (
            ORDER BY total_revenue DESC, stockcode, description
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_revenue,
        SUM(total_revenue) OVER () AS all_product_revenue
    FROM inventory_product_metrics p
), shares AS (
    SELECT *,
        cumulative_revenue / NULLIF(all_product_revenue, 0)
            AS cum_revenue_pct
    FROM ranked
)
SELECT
    stockcode,
    description,
    total_quantity,
    total_revenue,
    total_orders,
    average_demand,
    cum_revenue_pct,
    CASE
        WHEN cum_revenue_pct <= 0.70 THEN 'A'
        WHEN cum_revenue_pct <= 0.90 THEN 'B'
        ELSE 'C'
    END AS abc_category
FROM shares;
-- Equal-revenue ties may sort differently from the pandas notebook.
-- Consequently, a small number of borderline A/B/C assignments may differ.

-- 5. VERIFY DASHBOARD KPI VALUES
SELECT
    COUNT(*) AS product_description_rows,
    COUNT(DISTINCT stockcode) AS distinct_stockcodes,
    SUM(total_orders) AS transaction_lines_included,
    SUM(total_quantity) AS dashboard_total_quantity,
    ROUND(SUM(total_revenue), 2) AS dashboard_total_revenue,
    ROUND(
        SUM(total_quantity)::NUMERIC / NULLIF(SUM(total_orders), 0), 2
    ) AS average_units_per_order_line
FROM inventory_product_metrics;
-- Expected:
-- 4792 rows, 3958 stock codes, 540455 lines, 5190059 quantity,
-- 9747747.93 revenue, 9.60 average units per order line.

-- 6. TOP 10 PRODUCT-DESCRIPTION GROUPS BY REVENUE
SELECT stockcode, description,
       total_quantity, ROUND(total_revenue, 2) AS total_revenue,
       total_orders, ROUND(average_demand, 2) AS average_demand
FROM inventory_product_metrics
ORDER BY total_revenue DESC, stockcode, description
LIMIT 10;

-- 7. REVENUE SHARE BY ABC CATEGORY (POWER BI PIE CHART)
SELECT
    abc_category,
    COUNT(*) AS product_description_rows,
    ROUND(SUM(total_revenue), 2) AS revenue,
    ROUND(
        100 * SUM(total_revenue) /
        NULLIF((SELECT SUM(total_revenue) FROM inventory_abc_analysis), 0),
        2
    ) AS share_of_revenue_pct
FROM inventory_abc_analysis
GROUP BY abc_category
ORDER BY abc_category;

-- 8. ABC CATEGORY: UNITS, REVENUE AND WEIGHTED AVERAGE DEMAND
SELECT
    abc_category,
    SUM(total_quantity) AS units,
    ROUND(SUM(total_revenue), 2) AS revenue,
    ROUND(
        SUM(total_quantity)::NUMERIC / NULLIF(SUM(total_orders), 0), 2
    ) AS average_units_per_order_line
FROM inventory_abc_analysis
GROUP BY abc_category
ORDER BY abc_category;

-- 9. NEW OPTIONAL ANALYSIS: MONTHLY REVENUE TREND
-- This uses transaction dates and is not part of the supplied dashboard.
SELECT
    DATE_TRUNC('month', invoicedate)::date AS invoice_month,
    COUNT(*) AS transaction_lines,
    SUM(quantity) AS net_units,
    ROUND(SUM(revenue), 2) AS net_revenue
FROM inventory_transactions_raw
WHERE description IS NOT NULL AND BTRIM(description) <> ''
GROUP BY 1
ORDER BY 1;

-- 10. NEW OPTIONAL ANALYSIS: RETURN/CANCELLATION AUDIT
-- Negative quantity is a proxy for returns/adjustments, not a proven return.
SELECT
    COUNT(*) FILTER (WHERE quantity < 0) AS negative_quantity_lines,
    COUNT(*) FILTER (WHERE invoiceno LIKE 'C%') AS cancellation_lines,
    SUM(quantity) FILTER (WHERE quantity < 0) AS negative_net_units,
    ROUND(
        COALESCE(SUM(revenue) FILTER (WHERE revenue < 0), 0), 2
    ) AS negative_revenue_amount
FROM inventory_transactions_raw;

-- 11. NEW OPTIONAL ANALYSIS: COUNTRY-LEVEL REVENUE
SELECT
    country,
    COUNT(*) AS transaction_lines,
    SUM(quantity) AS net_units,
    ROUND(SUM(revenue), 2) AS net_revenue
FROM inventory_transactions_raw
WHERE description IS NOT NULL AND BTRIM(description) <> ''
GROUP BY country
ORDER BY net_revenue DESC
LIMIT 15;

-- 12. DATA-QUALITY TEST: REVENUE CALCULATION
SELECT COUNT(*) AS inconsistent_revenue_rows
FROM inventory_transactions_raw
WHERE ABS(revenue - quantity * unitprice) > 0.01;
-- Expected: 0 for the supplied file.

-- IMPORTANT:
-- - No inventory-on-hand, purchasing costs or replenishment records are provided.
--   Do not interpret sales quantities as current inventory or claim stockouts.
-- - The source is an older retail dataset, not a live business system.
-- - The existing screenshot's 3.8K SKU value may have filtering/measure logic.
-- - These scripts must be run in PostgreSQL before being called SQL-tested.
