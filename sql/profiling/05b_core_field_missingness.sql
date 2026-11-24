-- GoogleSQL
WITH events AS (
  SELECT
    user_pseudo_id,
    user_id,
    event_timestamp,
    device.category AS device_category,
    device.operating_system AS operating_system,
    geo.country AS country,
    geo.region AS region,
    geo.city AS city
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
),
classified AS (
  SELECT
    field.field_name,
    CASE
      WHEN field.field_value IS NULL THEN 'null'
      WHEN TRIM(field.field_value) = '' THEN 'blank'
      WHEN LOWER(TRIM(field.field_value)) IN ('(not set)', '(unknown)', 'unknown', 'n/a')
        THEN 'placeholder'
      ELSE 'populated'
    END AS value_status
  FROM events
  CROSS JOIN UNNEST([
    STRUCT('user_pseudo_id' AS field_name, user_pseudo_id AS field_value),
    STRUCT('user_id' AS field_name, user_id AS field_value),
    STRUCT('device.category' AS field_name, device_category AS field_value),
    STRUCT('device.operating_system' AS field_name, operating_system AS field_value),
    STRUCT('geo.country' AS field_name, country AS field_value),
    STRUCT('geo.region' AS field_name, region AS field_value),
    STRUCT('geo.city' AS field_name, city AS field_value)
  ]) AS field

  UNION ALL

  SELECT
    'event_timestamp' AS field_name,
    CASE
      WHEN event_timestamp IS NULL THEN 'null'
      WHEN event_timestamp <= 0
        OR event_timestamp > 253402300799999999 THEN 'invalid'
      ELSE 'populated'
    END AS value_status
  FROM events
)
SELECT
  field_name,
  value_status,
  COUNT(*) AS event_count,
  SAFE_DIVIDE(COUNT(*), SUM(COUNT(*)) OVER (PARTITION BY field_name))
    AS share_of_events
FROM classified
GROUP BY field_name, value_status
ORDER BY field_name, value_status;
