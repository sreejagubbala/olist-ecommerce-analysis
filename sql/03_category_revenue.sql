-- ============================================================
-- 03_category_revenue.sql - Revenue by product category
--
-- Category names: use the English name when it exists.
-- Some categories have no translation. Use the Portuguese name.
-- Some products have no category. Use 'unknown'.
--
-- revenue_share_pct uses SUM() OVER (): total across all rows.
-- ============================================================

WITH delivered_items AS (
    SELECT o.order_id,
           oi.product_id,
           oi.price + oi.freight_value AS item_revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
category_revenue AS (
    SELECT COALESCE(ct.product_category_name_english,
                    p.product_category_name,
                    'unknown')                      AS category,
           COUNT(DISTINCT d.order_id)               AS orders,
           COUNT(*)                                 AS items_sold,
           SUM(d.item_revenue)                      AS revenue
    FROM delivered_items d
    -- LEFT JOIN: keep the revenue even if a product row is missing.
    LEFT JOIN products p ON p.product_id = d.product_id
    LEFT JOIN category_translation ct
           ON ct.product_category_name = p.product_category_name
    GROUP BY 1
)
SELECT category,
       orders,
       items_sold,
       ROUND(revenue, 2)                                         AS revenue,
       ROUND(100.0 * revenue / SUM(revenue) OVER (), 2)          AS revenue_share_pct,
       ROUND(revenue / orders, 2)                                AS revenue_per_order
FROM category_revenue
ORDER BY revenue DESC;
