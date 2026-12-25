-- ============================================================
-- 01_kpis.sql - Headline KPIs (Executive Overview page)
--
-- Definition of revenue:
--   Revenue = SUM(price + freight_value) of delivered orders.
--   This is GMV (goods value plus freight).
--   Olist has no cost data, so profit cannot be calculated.
--
-- Filters used in all scripts:
--   order_status = 'delivered'
--   order_delivered_customer_date IS NOT NULL
-- ============================================================

WITH delivered_orders AS (
    SELECT o.order_id,
           o.customer_id,
           COALESCE(SUM(oi.price + oi.freight_value), 0) AS order_revenue,
           CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                THEN 1 ELSE 0 END AS late_flag
    FROM orders o
    LEFT JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
    GROUP BY o.order_id, o.customer_id,
             o.order_delivered_customer_date, o.order_estimated_delivery_date
),
order_review AS (
    -- One review score per order. Some orders have more than one review.
    SELECT order_id, AVG(review_score) AS review_score
    FROM reviews
    GROUP BY order_id
)
SELECT COUNT(*)                                              AS total_orders,
       ROUND(SUM(d.order_revenue), 2)                        AS total_revenue,
       ROUND(AVG(d.order_revenue), 2)                        AS avg_order_value,
       ROUND(AVG(r.review_score), 2)                         AS avg_review_score,
       ROUND(100.0 * SUM(d.late_flag) / COUNT(*), 2)         AS late_delivery_pct
FROM delivered_orders d
LEFT JOIN order_review r ON r.order_id = d.order_id;
