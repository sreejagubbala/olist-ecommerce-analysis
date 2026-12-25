-- ============================================================
-- 02_monthly_revenue.sql - Monthly revenue trend
--
-- Uses window functions:
--   LAG()      -> month-over-month change
--   AVG() OVER -> 3-month moving average
--
-- Window: Jan 2017 to Aug 2018.
-- Sep and Oct 2016 have only a few orders. Sep 2018 is incomplete.
-- ============================================================

WITH delivered_orders AS (
    SELECT o.order_id,
           date_trunc('month', o.order_purchase_timestamp)::date AS month,
           SUM(oi.price + oi.freight_value) AS order_revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
    GROUP BY o.order_id, date_trunc('month', o.order_purchase_timestamp)::date
),
monthly AS (
    SELECT month,
           COUNT(*) AS order_count,
           SUM(order_revenue) AS revenue
    FROM delivered_orders
    GROUP BY month
),
windowed AS (
    SELECT month,
           order_count,
           revenue,
           LAG(revenue) OVER (ORDER BY month) AS prev_revenue
    FROM monthly
    WHERE month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01'
)
SELECT month,
       order_count,
       ROUND(revenue, 2)                                              AS revenue,
       ROUND(revenue - prev_revenue, 2)                               AS revenue_change,
       ROUND(100.0 * (revenue - prev_revenue) / NULLIF(prev_revenue, 0), 2) AS revenue_mom_pct,
       ROUND(AVG(revenue) OVER (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS revenue_3mo_moving_avg
FROM windowed
ORDER BY month;
