-- ============================================================
-- 05_late_delivery_reviews.sql - Late delivery vs review score
--
-- Late = delivered to the customer after the estimated date.
-- The CSV holds the estimated date at midnight (00:00).
--
-- Query 1: On time vs Late.
-- Query 2: By how many days late (buckets).
-- ============================================================

-- Query 1: On time vs Late
WITH delivered_orders AS (
    SELECT o.order_id,
           CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                THEN 1 ELSE 0 END                                      AS late_flag,
           EXTRACT(EPOCH FROM (o.order_delivered_customer_date - o.order_purchase_timestamp)) / 86400.0 AS delivery_days
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
order_review AS (
    SELECT order_id, AVG(review_score) AS review_score
    FROM reviews
    GROUP BY order_id
)
SELECT CASE WHEN d.late_flag = 1 THEN 'Late' ELSE 'On time' END                    AS delivery_status,
       COUNT(*)                                                                    AS orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)                          AS share_of_orders_pct,
       ROUND(AVG(r.review_score), 2)                                               AS avg_review_score,
       ROUND(100.0 * COUNT(*) FILTER (WHERE r.review_score <= 2)
             / NULLIF(COUNT(r.review_score), 0), 1)                                AS low_review_pct,
       ROUND(AVG(d.delivery_days), 1)                                              AS avg_delivery_days
FROM delivered_orders d
LEFT JOIN order_review r ON r.order_id = d.order_id
GROUP BY 1
ORDER BY 1 DESC;

-- Query 2: By lateness bucket.
-- Shows where the review score starts to drop.
WITH delivered_orders AS (
    SELECT o.order_id,
           o.order_purchase_timestamp,
           o.order_delivered_customer_date,
           o.order_estimated_delivery_date
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
classified AS (
    SELECT order_id,
           CASE WHEN order_delivered_customer_date <= order_estimated_delivery_date
                    THEN 'On time'
                WHEN order_delivered_customer_date <= order_estimated_delivery_date + INTERVAL '3 days'
                    THEN '1-3 days late'
                WHEN order_delivered_customer_date <= order_estimated_delivery_date + INTERVAL '7 days'
                    THEN '4-7 days late'
                ELSE '8+ days late'
           END AS delivery_bucket,
           EXTRACT(EPOCH FROM (order_delivered_customer_date - order_purchase_timestamp)) / 86400.0 AS delivery_days
    FROM delivered_orders
),
order_review AS (
    SELECT order_id, AVG(review_score) AS review_score
    FROM reviews
    GROUP BY order_id
)
SELECT c.delivery_bucket,
       COUNT(*)                                                                    AS orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)                          AS share_of_orders_pct,
       ROUND(AVG(r.review_score), 2)                                               AS avg_review_score,
       ROUND(100.0 * COUNT(*) FILTER (WHERE r.review_score <= 2)
             / NULLIF(COUNT(r.review_score), 0), 1)                                AS low_review_pct,
       ROUND(AVG(c.delivery_days), 1)                                              AS avg_delivery_days
FROM classified c
LEFT JOIN order_review r ON r.order_id = c.order_id
GROUP BY c.delivery_bucket
ORDER BY CASE c.delivery_bucket
             WHEN 'On time'      THEN 1
             WHEN '1-3 days late' THEN 2
             WHEN '4-7 days late' THEN 3
             ELSE 4
         END;
