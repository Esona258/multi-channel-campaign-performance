-- GoogleSQL
WITH purchases AS (
  SELECT
    TRIM(ecommerce.transaction_id) AS transaction_id,
    user_pseudo_id,
    event_date,
    ecommerce.purchase_revenue AS purchase_revenue
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
    AND event_name = 'purchase'
)
SELECT
  transaction_id,
  COUNT(*) AS purchase_event_count,
  COUNT(DISTINCT user_pseudo_id) AS pseudonymous_user_count,
  COUNT(DISTINCT event_date) AS recorded_event_date_count,
  COUNT(DISTINCT IF(
    IS_NAN(purchase_revenue) OR IS_INF(purchase_revenue),
    NULL,
    purchase_revenue
  )) AS distinct_finite_revenue_values
FROM purchases
WHERE transaction_id IS NOT NULL
  AND LOWER(transaction_id) NOT IN (
    '', '(not set)', '(unknown)', 'unknown', 'n/a'
  )
GROUP BY transaction_id
HAVING COUNT(*) > 1
ORDER BY purchase_event_count DESC, transaction_id;
