-- ============================================================
-- 07_cohort_retention.sql - Monthly cohort retention
--
-- Cohort: the month of the customer's first delivered order.
-- month_index: months after that first order (0 = same month).
--
-- Output is a long table: one row per cohort month per month_index.
-- In Power BI or Excel, pivot month_index into columns to see
-- the classic retention triangle.
--
-- Note: Olist has few repeat buyers. Percentages will be low.
-- That is a real finding, not a bug.
-- ============================================================

WITH delivered_orders AS (
    SELECT DISTINCT
           c.customer_unique_id,
           date_trunc('month', o.order_purchase_timestamp)::date AS order_month
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
cohorts AS (
    SELECT customer_unique_id,
           MIN(order_month) AS cohort_month
    FROM delivered_orders
    GROUP BY customer_unique_id
),
activity AS (
    SELECT d.customer_unique_id,
           c.cohort_month,
           d.order_month,
           (EXTRACT(YEAR  FROM d.order_month)::int - EXTRACT(YEAR  FROM c.cohort_month)::int) * 12
         + (EXTRACT(MONTH FROM d.order_month)::int - EXTRACT(MONTH FROM c.cohort_month)::int) AS month_index
    FROM delivered_orders d
    JOIN cohorts c ON c.customer_unique_id = d.customer_unique_id
),
sizes AS (
    SELECT cohort_month, COUNT(*) AS cohort_size
    FROM cohorts
    GROUP BY cohort_month
)
SELECT a.cohort_month,
       a.month_index,
       s.cohort_size,
       COUNT(DISTINCT a.customer_unique_id)                                  AS active_customers,
       ROUND(100.0 * COUNT(DISTINCT a.customer_unique_id) / s.cohort_size, 2) AS retention_pct
FROM activity a
JOIN sizes s ON s.cohort_month = a.cohort_month
WHERE a.cohort_month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01'
  AND a.month_index BETWEEN 0 AND 6
GROUP BY a.cohort_month, a.month_index, s.cohort_size
ORDER BY a.cohort_month, a.month_index;
