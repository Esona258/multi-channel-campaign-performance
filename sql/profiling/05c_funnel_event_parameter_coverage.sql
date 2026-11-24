-- GoogleSQL
WITH funnel_events AS (
  SELECT
    event_name,
    ARRAY(
      SELECT AS STRUCT
        param.key AS field_name,
        COUNT(DISTINCT NULLIF(TRIM(param.value.string_value), ''))
          AS nonblank_string_count,
        COUNT(DISTINCT IF(
          LOWER(TRIM(param.value.string_value)) NOT IN (
            '', '(not set)', '(unknown)', 'unknown', 'n/a'
          ),
          TRIM(param.value.string_value),
          NULL
        )) AS usable_string_count,
        COUNT(DISTINCT COALESCE(
          param.value.double_value,
          param.value.float_value,
          CAST(param.value.int_value AS FLOAT64)
        )) AS numeric_value_count
      FROM UNNEST(event_params) AS param
      WHERE param.key IN ('currency', 'value', 'transaction_id')
      GROUP BY param.key
    ) AS parameter_profile
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
    AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase')
),
classified AS (
  SELECT
    event_name,
    field_name,
    CASE
      WHEN param.field_name IS NULL THEN 'key_absent'
      WHEN field_name = 'value' AND param.numeric_value_count = 0
        THEN 'no_numeric_value'
      WHEN field_name = 'value' AND param.numeric_value_count > 1
        THEN 'conflicting_numeric_values'
      WHEN field_name = 'value' THEN 'populated'
      WHEN param.nonblank_string_count = 0 THEN 'no_nonblank_string'
      WHEN param.usable_string_count = 0 THEN 'placeholder_only'
      WHEN param.usable_string_count > 1 THEN 'conflicting_strings'
      ELSE 'populated'
    END AS value_status
  FROM funnel_events AS event
  CROSS JOIN UNNEST(
    IF(event_name = 'purchase',
      ['currency', 'value', 'transaction_id'],
      ['currency', 'value'])
  ) AS field_name
  LEFT JOIN UNNEST(event.parameter_profile) AS param
    ON param.field_name = field_name
)
SELECT
  event_name,
  field_name,
  value_status,
  COUNT(*) AS event_count,
  SAFE_DIVIDE(
    COUNT(*),
    SUM(COUNT(*)) OVER (PARTITION BY event_name, field_name)
  ) AS share_of_event_type
FROM classified
GROUP BY event_name, field_name, value_status
ORDER BY event_name, field_name, value_status;
