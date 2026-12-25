# Inventory Analytics Dashboard

## Project overview

This project explores retail transaction history to understand product performance, demand patterns and revenue concentration. The objective is to identify which products deserve greater attention in inventory planning using revenue-based ABC segmentation.

![Inventory Analytics Dashboard](images/dashboard.png)

## Business problem

A retailer with thousands of products needs a practical way to prioritize its assortment. Which products contribute most to revenue, and how can sales history help guide inventory decisions?

## Data and tools

- 541,909 retail transaction lines, December 2010 to December 2011.
- Python and pandas for product-level aggregation and ABC classification.
- PostgreSQL for a reconstructed, complementary data validation and analytics workflow.
- Power BI for the original dashboard and KPI visualization (screenshot included; editable report not supplied).

## Methodology

1. Profile transaction data and convert invoice dates to datetime.
2. Group by stock code and product description, excluding missing grouping keys as pandas does by default. Retain negative quantities and revenue adjustments for net metrics.
3. Calculate total quantity, total revenue, transaction-line counts and average units per transaction line.
4. Rank product-description groups by revenue and calculate cumulative revenue share. Classify A (up to 70%), B (up to 90%) and C (remaining).
5. Visualize revenue, quantity, average demand, product rankings and ABC revenue distribution in Power BI.
6. Add a PostgreSQL script to reproduce the aggregations and explore data quality, monthly trends and country-level revenue. This is a reconstructed parallel workflow, not a recovered historical SQL pipeline; it has not been executed in PostgreSQL.

## Key findings

| Metric | Result |
|---|---:|
| Original transaction lines | 541,909 |
| Included transaction lines | 540,455 |
| Product-description groups | 4,792 |
| Distinct stock codes in processed data | 3,958 |
| Net revenue | 9,747,747.93 |
| Net quantity (processed data) | 5,190,059 |
| Average net units per transaction line | 9.60 |
| Category A revenue share | 69.98% |
| Category B revenue share | 20.02% |
| Category C revenue share | 10.00% |

Category A accounts for approximately 70% of revenue, providing a starting point for prioritizing product reviews. The dashboard displays approximately 3.8K SKUs; the processed dataset contains 3,958 distinct stock codes. The original Power BI measure or filter behind that difference has not been verified.

## Repository structure

- `data/simple_onnn.csv` — transaction-level source file supplied for the project.
- `data/inventory_analysis_dataset.csv` — original processed dashboard dataset.
- `python/inventory_analysis.ipynb` — original analysis with portable paths and cleared outputs.
- `sql/inventory_raw_to_dashboard.sql` — PostgreSQL reconstruction and optional analyses.
- `images/dashboard.png` — original Power BI dashboard screenshot.

## Reproduce the analysis

Install dependencies with `pip install -r requirements.txt`, open the notebook in Jupyter and run its cells. It writes a separate reproduced CSV in `data/` without overwriting the original dashboard dataset. For SQL, create the raw table using section A, import the source CSV in pgAdmin as described in section B, then run the remaining sections. Equal-revenue ties may produce slightly different ABC assignments.

## Limitations and data provenance

The data describes historical retail transactions, not current stock-on-hand. Average demand is net units per transaction line, not a forecast. Negative quantities may represent returns or adjustments. The project does not establish stockouts, replenishment requirements or XYZ demand variability. Revenue is shown in source monetary units. The original dataset distribution license has not been verified; confirm permission before publicly redistributing the data.

## Author

Nishant Chavan
