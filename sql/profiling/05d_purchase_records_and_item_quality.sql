-- GoogleSQL
WITH event_items AS (
  SELECT
    event_name,
    TRIM(ecommerce.transaction_id) AS transaction_id,
    ecommerce.purchase_revenue AS purchase_revenue,
    ecommerce.total_item_quantity AS reported_total_quantity,
    ARRAY_LENGTH(items) AS item_row_count,
    (
      SELECT AS STRUCT
        COUNTIF(
          COALESCE(LOWER(TRIM(item.item_id)), '') IN (
            '', '(not set)', '(unknown)', 'unknown', 'n/a'
          )
          AND COALESCE(LOWER(TRIM(item.item_name)), '') IN (
            '', '(not set)', '(unknown)', 'unknown', 'n/a'
          )
        ) AS rows_without_product_identifier,
        COUNTIF(item.quantity IS NULL) AS rows_with_null_quantity,
        COUNTIF(item.quantity <= 0) AS rows_with_nonpositive_quantity,
        COUNTIF(item.price IS NULL) AS rows_with_null_price,
        COUNTIF(item.price < 0 OR IS_NAN(item.price) OR IS_INF(item.price))
          AS rows_with_invalid_price,
        COUNTIF(item.price = 0) AS rows_with_zero_price,
        SUM(CAST(item.quantity AS NUMERIC)) AS item_quantity_sum
      FROM UNNEST(items) AS item
    ) AS item_check
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
    AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase')
)
SELECT
  event_name,
  COUNT(*) AS event_count,
  COUNTIF(COALESCE(item_row_count, 0) = 0) AS events_without_items,
  COALESCE(SUM(item_row_count), 0) AS item_rows,
  SUM(item_check.rows_without_product_identifier) AS item_rows_without_id_or_name,
  SUM(item_check.rows_with_null_quantity) AS item_rows_with_null_quantity,
  SUM(item_check.rows_with_nonpositive_quantity) AS item_rows_with_nonpositive_quantity,
  SUM(item_check.rows_with_null_price) AS item_rows_with_null_price,
  SUM(item_check.rows_with_invalid_price) AS item_rows_with_invalid_price,
  SUM(item_check.rows_with_zero_price) AS item_rows_with_zero_price,
  IF(event_name = 'purchase', COUNTIF(transaction_id IS NULL), NULL)
    AS purchases_with_null_transaction_id,
  IF(event_name = 'purchase', COUNTIF(transaction_id = ''), NULL)
    AS purchases_with_blank_transaction_id,
  IF(event_name = 'purchase', COUNTIF(
    LOWER(transaction_id) IN ('(not set)', '(unknown)', 'unknown', 'n/a')
  ), NULL) AS purchases_with_placeholder_transaction_id,
  IF(event_name = 'purchase', COUNTIF(purchase_revenue IS NULL), NULL)
    AS purchases_with_null_revenue,
  IF(event_name = 'purchase', COUNTIF(
    purchase_revenue < 0 OR IS_NAN(purchase_revenue) OR IS_INF(purchase_revenue)
  ), NULL) AS purchases_with_invalid_revenue,
  IF(event_name = 'purchase', COUNTIF(purchase_revenue = 0), NULL)
    AS purchases_with_zero_revenue,
  IF(event_name = 'purchase', COUNTIF(
    reported_total_quantity IS NOT NULL
    AND item_row_count > 0
    AND item_check.rows_with_null_quantity = 0
  ), NULL) AS purchases_with_comparable_item_quantity,
  IF(event_name = 'purchase', COUNTIF(
    reported_total_quantity IS NOT NULL
    AND item_row_count > 0
    AND item_check.rows_with_null_quantity = 0
    AND reported_total_quantity != item_check.item_quantity_sum
  ), NULL) AS purchases_with_quantity_mismatch
FROM event_items
GROUP BY event_name
ORDER BY event_name;
