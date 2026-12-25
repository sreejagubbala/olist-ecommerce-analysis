# E-commerce Business Analysis - Olist (Brazil)

SQL and Power BI analysis of the Olist Brazilian e-commerce dataset.

Data source: [Olist Brazilian E-Commerce Public Dataset on Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce). Real order data from a Brazilian marketplace, made anonymous.

## Revenue definition

Revenue = `price + freight_value` of delivered orders (GMV). Olist has no cost data, so profit is not calculated.

## Folder structure

```
sql/            9 SQL scripts (load, analysis, Power BI views)
dashboard/      Power BI file (olist_dashboard.pbix)
screenshots/    Dashboard screenshots for the README
data/           Kaggle CSV files (ignored by git)
```

## How to run

Run all commands from the project root.

1. Create the database:

   ```
   createdb -U postgres olist
   ```

2. Download the Kaggle files and unzip them into `data/`.

3. Load the data, tables and indexes:

   ```
   psql -U postgres -d olist -f sql/00_load.sql
   ```

4. Run each analysis script. For example:

   ```
   psql -U postgres -d olist -f sql/01_kpis.sql
   ```

   Scripts: `01_kpis.sql`, `02_monthly_revenue.sql`, `03_category_revenue.sql`, `04_repeat_customers.sql`, `05_late_delivery_reviews.sql`, `06_rfm_segmentation.sql`, `07_cohort_retention.sql`.

5. Create or refresh the Power BI views:

   ```
   psql -U postgres -d olist -f sql/08_powerbi_views.sql
   ```

6. Connect Power BI to `localhost`, database `olist`. Load the views `vw_orders`, `vw_customers`, `vw_category`.

## Dashboard

The Power BI file is `dashboard/olist_dashboard.pbix`. It has 5 pages:

**1. Overview** - top numbers and monthly revenue trend.

![Overview](screenshots/01_overview.png)

**2. Products** - revenue by product category.

![Products](screenshots/02_products.png)

**3. Delivery** - late delivery and review score.

![Delivery](screenshots/03_delivery.png)

**4. Customers** - repeat customers and RFM segments.

![Customers](screenshots/04_customers.png)

**5. Insights** - the main findings on one page.

![Insights](screenshots/05_insights.png)

## Findings

1. **Revenue held near R$ 1M per month in 2018.** Revenue grew from R$ 127K in Jan 2017 to R$ 1.15M in Nov 2017. In 2018 it stayed at R$ 0.97M to R$ 1.13M per month.
2. **health_beauty is the top category.** It made R$ 1.41M, 9.2% of all revenue, from 8,647 orders. watches_gifts is second with R$ 1.26M.
3. **Late delivery damages review score.** On-time orders score 4.29 on average; late orders score 2.57. Orders 8+ days late score 1.73, and 78.3% of them get a low review.
4. **Few customers buy again.** Only 2,801 of 93,350 customers (3.00%) made a second order. Repeat buyers spend R$ 308.53 on average, against R$ 160.73 for one-time buyers.
5. **High-value customers are leaving.** The "At risk (high value)" segment is 15.5% of customers but 29.2% of revenue (R$ 4.50M). Their last order was 393 days ago on average.
