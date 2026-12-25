-- ============================================================
-- 08_powerbi_views.sql - Views for Power BI
--
-- Load these 3 views in Power BI (Import mode, no relationships):
--   vw_orders    - one row per delivered order (fact table)
--   vw_customers - one row per real customer (RFM, standalone)
--   vw_category  - one row per category (summary, standalone)
--
-- Re-run this file after you change a view:
--   psql -U postgres -d olist -f sql/08_powerbi_views.sql
-- Then click Refresh in Power BI.
--
-- Definitions match the analysis scripts:
--   Revenue = price + freight_value of delivered orders (GMV).
--   main_category = category of the highest-priced item in the order.
--                   It is an approximation for the overview slicer.
-- ============================================================

-- ------------------------------------------------------------
-- vw_orders: one row per delivered order
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW vw_orders AS
WITH delivered AS (
    SELECT o.order_id,
           o.customer_id,
           o.order_purchase_timestamp,
           o.order_delivered_customer_date,
           o.order_estimated_delivery_date
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
items AS (
    SELECT oi.order_id,
           SUM(oi.price + oi.freight_value) AS order_revenue,
           COUNT(*)                         AS items_count
    FROM order_items oi
    GROUP BY oi.order_id
),
main_item AS (
    -- Category of the item with the highest price + freight in the order.
    SELECT DISTINCT ON (oi.order_id)
           oi.order_id,
           p.product_category_name
    FROM order_items oi
    -- LEFT JOIN: keep the order even if a product row is missing.
    LEFT JOIN products p ON p.product_id = oi.product_id
    ORDER BY oi.order_id, (oi.price + oi.freight_value) DESC, oi.order_item_id
),
review AS (
    SELECT order_id, AVG(review_score) AS review_score
    FROM reviews
    GROUP BY order_id
)
SELECT d.order_id,
       d.order_purchase_timestamp::date                             AS order_purchase_date,
       c.customer_unique_id,
       c.customer_state,
       COALESCE(ct.product_category_name_english,
                mi.product_category_name,
                'unknown')                                          AS main_category,
       i.order_revenue,
       i.items_count,
       r.review_score,
       CASE WHEN d.order_delivered_customer_date > d.order_estimated_delivery_date
            THEN 1 ELSE 0 END                                       AS late_flag,
       ROUND((EXTRACT(EPOCH FROM (d.order_delivered_customer_date - d.order_purchase_timestamp)) / 86400.0)::numeric, 1)
                                                                    AS delivery_days,
       ROUND((EXTRACT(EPOCH FROM (d.order_delivered_customer_date - d.order_estimated_delivery_date)) / 86400.0)::numeric, 1)
                                                                    AS days_vs_estimate
FROM delivered d
JOIN customers c        ON c.customer_id = d.customer_id
JOIN items i            ON i.order_id = d.order_id
LEFT JOIN main_item mi  ON mi.order_id = d.order_id
LEFT JOIN category_translation ct ON ct.product_category_name = mi.product_category_name
LEFT JOIN review r      ON r.order_id = d.order_id;

-- ------------------------------------------------------------
-- vw_customers: one row per real customer (customer_unique_id)
-- Includes RFM scores and segment. Same rules as 06_rfm_segmentation.sql.
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW vw_customers AS
WITH delivered AS (
    SELECT o.order_id,
           o.customer_id,
           o.order_purchase_timestamp
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
order_values AS (
    SELECT d.order_id,
           c.customer_unique_id,
           c.customer_state,
           d.order_purchase_timestamp,
           SUM(oi.price + oi.freight_value) AS order_revenue
    FROM delivered d
    JOIN customers c ON c.customer_id = d.customer_id
    JOIN order_items oi ON oi.order_id = d.order_id
    GROUP BY d.order_id, c.customer_unique_id, c.customer_state, d.order_purchase_timestamp
),
base AS (
    SELECT customer_unique_id,
           COUNT(*)                  AS order_count,
           SUM(order_revenue)        AS total_revenue,
           MIN(order_purchase_timestamp)::date AS first_order_date,
           MAX(order_purchase_timestamp)::date AS last_order_date,
           (ARRAY_AGG(customer_state ORDER BY order_purchase_timestamp DESC))[1] AS customer_state
    FROM order_values
    GROUP BY customer_unique_id
),
snapshot AS (
    SELECT MAX(order_purchase_timestamp)::date AS snapshot_date
    FROM order_values
),
rfm AS (
    SELECT b.*,
           (s.snapshot_date - b.last_order_date) AS recency_days
    FROM base b
    CROSS JOIN snapshot s
),
scored AS (
    SELECT r.*,
           NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
           CASE WHEN order_count = 1 THEN 1
                WHEN order_count <= 3 THEN 2
                ELSE 3 END                         AS f_score,
           NTILE(5) OVER (ORDER BY total_revenue ASC) AS m_score
    FROM rfm r
)
SELECT customer_unique_id,
       customer_state,
       first_order_date,
       last_order_date,
       order_count,
       total_revenue,
       ROUND(total_revenue / order_count, 2) AS avg_order_value,
       recency_days,
       r_score,
       f_score,
       m_score,
       CASE
           WHEN r_score >= 4 AND f_score >= 2 AND m_score >= 4 THEN 'Champions'
           WHEN r_score >= 3 AND f_score >= 2                 THEN 'Loyal'
           WHEN r_score <= 2 AND m_score >= 4                 THEN 'At risk (high value)'
           WHEN r_score = 1                                   THEN 'Lost'
           WHEN r_score >= 4 AND f_score = 1                  THEN 'Recent one-time buyers'
           ELSE 'Regular'
       END AS segment
FROM scored;

-- ------------------------------------------------------------
-- vw_category: one row per category (summary for the category page)
-- An order counts once per category it contains.
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW vw_category AS
WITH delivered AS (
    SELECT o.order_id,
           CASE WHEN o.order_delivered_customer_date > o.order_estimated_delivery_date
                THEN 1 ELSE 0 END AS late_flag
    FROM orders o
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
lines AS (
    SELECT d.order_id,
           d.late_flag,
           COALESCE(ct.product_category_name_english,
                    p.product_category_name,
                    'unknown')                      AS category,
           oi.price + oi.freight_value              AS revenue
    FROM delivered d
    JOIN order_items oi ON oi.order_id = d.order_id
    -- LEFT JOIN: keep the revenue even if a product row is missing.
    LEFT JOIN products p ON p.product_id = oi.product_id
    LEFT JOIN category_translation ct
           ON ct.product_category_name = p.product_category_name
),
review AS (
    SELECT order_id, AVG(review_score) AS review_score
    FROM reviews
    GROUP BY order_id
),
order_category AS (
    SELECT l.category,
           l.order_id,
           l.late_flag,
           r.review_score,
           SUM(l.revenue) AS category_revenue,
           COUNT(*)       AS items_count
    FROM lines l
    LEFT JOIN review r ON r.order_id = l.order_id
    GROUP BY l.category, l.order_id, l.late_flag, r.review_score
)
SELECT category,
       COUNT(*)                                    AS orders,
       SUM(items_count)                            AS items_sold,
       SUM(category_revenue)                       AS revenue,
       ROUND(SUM(category_revenue) / COUNT(*), 2)  AS revenue_per_order,
       ROUND(AVG(review_score), 2)                 AS avg_review_score,
       ROUND(100.0 * SUM(late_flag) / COUNT(*), 2) AS late_delivery_pct
FROM order_category
GROUP BY category;

-- ------------------------------------------------------------
-- Quick check: row counts of the 3 views
-- Expected: vw_orders about 96,000 rows (delivered orders)
--           vw_customers about 93,000 rows (real customers)
--           vw_category about 70 rows (categories)
-- ------------------------------------------------------------
SELECT 'vw_orders'    AS view_name, COUNT(*) AS row_count FROM vw_orders
UNION ALL SELECT 'vw_customers', COUNT(*) FROM vw_customers
UNION ALL SELECT 'vw_category',  COUNT(*) FROM vw_category;
