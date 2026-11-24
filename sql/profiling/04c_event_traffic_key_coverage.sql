-- BigQuery Standard SQL (GoogleSQL)
WITH candidates AS (
  SELECT field_name
  FROM UNNEST([
    'source', 'medium', 'campaign', 'term', 'content',
    'gclid', 'dclid', 'srsltid'
  ]) AS field_name
),
event_traffic AS (
  SELECT
    ARRAY(
      SELECT AS STRUCT
        param.key AS field_name,
        COUNT(DISTINCT param.value.string_value) AS distinct_string_count,
        MAX(param.value.string_value) AS string_value
      FROM UNNEST(event_params) AS param
      WHERE param.key IN (SELECT field_name FROM candidates)
      GROUP BY param.key
    ) AS traffic_fields
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
),
classified AS (
  SELECT
    candidate.field_name,
    CASE
      WHEN traffic.field_name IS NULL THEN 'key_absent'
      WHEN traffic.distinct_string_count = 0 THEN 'no_string_value'
      WHEN traffic.distinct_string_count > 1 THEN 'conflicting_strings'
      WHEN TRIM(traffic.string_value) = '' THEN 'blank'
      ELSE 'populated'
    END AS value_status,
    CASE
      WHEN traffic.distinct_string_count = 1
        AND candidate.field_name NOT IN ('gclid', 'dclid', 'srsltid')
      THEN traffic.string_value
    END AS field_value
  FROM event_traffic AS event
  CROSS JOIN candidates AS candidate
  LEFT JOIN UNNEST(event.traffic_fields) AS traffic
    ON traffic.field_name = candidate.field_name
)
SELECT
  field_name,
  value_status,
  field_value,
  COUNT(*) AS event_count,
  SAFE_DIVIDE(
    COUNT(*),
    SUM(COUNT(*)) OVER (PARTITION BY field_name)
  ) AS share_of_events
FROM classified
GROUP BY field_name, value_status, field_value
ORDER BY field_name, value_status = 'key_absent' DESC, event_count DESC, field_value;
