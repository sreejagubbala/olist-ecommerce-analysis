-- ============================================================
-- 04_repeat_customers.sql - One-time vs repeat customers
--
-- Key point: customer_id is per order, not per person.
-- Use customer_unique_id to count a real customer once.
--
-- Query 1: repeat purchase summary.
-- Query 2: distribution of orders per customer.
-- psql prints the result of each query in turn.
-- ============================================================

-- Query 1: summary
WITH delivered_orders AS (
    SELECT o.order_id,
           c.customer_unique_id,
           SUM(oi.price + oi.freight_value) AS order_revenue
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
    GROUP BY o.order_id, c.customer_unique_id
),
customer_orders AS (
    SELECT customer_unique_id,
           COUNT(*)                AS order_count,
           SUM(order_revenue)      AS total_spent
    FROM delivered_orders
    GROUP BY customer_unique_id
)
SELECT COUNT(*)                                                               AS total_customers,
       COUNT(*) FILTER (WHERE order_count > 1)                                AS repeat_customers,
       ROUND(100.0 * COUNT(*) FILTER (WHERE order_count > 1) / COUNT(*), 2)   AS repeat_rate_pct,
       ROUND(AVG(order_count), 2)                                             AS avg_orders_per_customer,
       ROUND(AVG(total_spent) FILTER (WHERE order_count > 1), 2)              AS avg_spend_repeat_customers,
       ROUND(AVG(total_spent) FILTER (WHERE order_count = 1), 2)              AS avg_spend_one_time_customers
FROM customer_orders;

-- Query 2: distribution of orders per customer
WITH delivered_orders AS (
    SELECT o.order_id,
           c.customer_unique_id,
           SUM(oi.price + oi.freight_value) AS order_revenue
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
    GROUP BY o.order_id, c.customer_unique_id
),
customer_orders AS (
    SELECT customer_unique_id,
           COUNT(*)                AS order_count,
           SUM(order_revenue)      AS total_spent
    FROM delivered_orders
    GROUP BY customer_unique_id
)
SELECT order_count,
       COUNT(*)                                             AS customers,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)   AS customer_share_pct,
       ROUND(SUM(total_spent), 2)                           AS revenue
FROM customer_orders
GROUP BY order_count
ORDER BY order_count;
