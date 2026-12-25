-- ============================================================
-- 06_rfm_segmentation.sql - RFM customer segmentation
--
-- R (Recency):   days since the last delivered order. Score 1-5.
-- F (Frequency): number of delivered orders. Score 1-3 (explicit).
-- M (Monetary):  total revenue. Score 1-5.
--
-- Why F uses explicit rules, not NTILE():
--   Almost all Olist customers buy only once. NTILE(5) would
--   give most one-time buyers a score of 2 or 3 and hide them.
--   Score 1 = one order, 2 = 2-3 orders, 3 = 4+ orders.
--   Check 04_repeat_customers.sql to see the real repeat rate.
--
-- R and M use NTILE(5). Score 5 = best (most recent, highest spend).
-- "Today" = the latest purchase date in the data.
-- ============================================================

WITH delivered_orders AS (
    SELECT o.order_id,
           c.customer_unique_id,
           o.order_purchase_timestamp,
           SUM(oi.price + oi.freight_value) AS order_revenue
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
    GROUP BY o.order_id, c.customer_unique_id, o.order_purchase_timestamp
),
customer_orders AS (
    SELECT customer_unique_id,
           COUNT(*)                  AS order_count,
           SUM(order_revenue)        AS monetary,
           MAX(order_purchase_timestamp) AS last_order_at
    FROM delivered_orders
    GROUP BY customer_unique_id
),
snapshot AS (
    SELECT MAX(order_purchase_timestamp)::date AS snapshot_date
    FROM delivered_orders
),
rfm AS (
    SELECT co.customer_unique_id,
           (s.snapshot_date - co.last_order_at::date) AS recency_days,
           co.order_count,
           co.monetary
    FROM customer_orders co
    CROSS JOIN snapshot s
),
scored AS (
    SELECT customer_unique_id,
           recency_days,
           order_count,
           monetary,
           -- Largest recency (oldest) gets 1. Smallest recency (newest) gets 5.
           NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
           CASE WHEN order_count = 1 THEN 1
                WHEN order_count <= 3 THEN 2
                ELSE 3 END                         AS f_score,
           -- Smallest spend gets 1. Largest spend gets 5.
           NTILE(5) OVER (ORDER BY monetary ASC)      AS m_score
    FROM rfm
),
segmented AS (
    SELECT *,
           CASE
               WHEN r_score >= 4 AND f_score >= 2 AND m_score >= 4 THEN 'Champions'
               WHEN r_score >= 3 AND f_score >= 2                 THEN 'Loyal'
               WHEN r_score <= 2 AND m_score >= 4                 THEN 'At risk (high value)'
               WHEN r_score = 1                                   THEN 'Lost'
               WHEN r_score >= 4 AND f_score = 1                  THEN 'Recent one-time buyers'
               ELSE 'Regular'
           END AS segment
    FROM scored
)
SELECT segment,
       COUNT(*)                                                   AS customers,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)         AS customer_share_pct,
       ROUND(SUM(monetary), 2)                                    AS revenue,
       ROUND(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 1) AS revenue_share_pct,
       ROUND(AVG(recency_days), 0)                                AS avg_recency_days,
       ROUND(AVG(order_count), 1)                                 AS avg_orders,
       ROUND(AVG(monetary), 2)                                    AS avg_spend
FROM segmented
GROUP BY segment
ORDER BY revenue DESC;
