-- BigQuery Standard SQL (GoogleSQL)
WITH first_user_traffic AS (
  SELECT
    traffic_source.source AS first_user_source,
    traffic_source.medium AS first_user_medium,
    traffic_source.name AS first_user_campaign
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
),
field_counts AS (
  SELECT
    traffic.field_name,
    traffic.field_value,
    COUNT(*) AS event_count
  FROM first_user_traffic
  CROSS JOIN UNNEST([
    STRUCT('source' AS field_name, first_user_source AS field_value),
    STRUCT('medium' AS field_name, first_user_medium AS field_value),
    STRUCT('campaign' AS field_name, first_user_campaign AS field_value)
  ]) AS traffic
  GROUP BY traffic.field_name, traffic.field_value
)
SELECT
  field_name,
  field_value,
  CASE
    WHEN field_value IS NULL THEN 'null'
    WHEN TRIM(field_value) = '' THEN 'blank'
    ELSE 'populated'
  END AS value_status,
  event_count,
  SAFE_DIVIDE(
    event_count,
    SUM(event_count) OVER (PARTITION BY field_name)
  ) AS share_of_events
FROM field_counts
ORDER BY field_name, event_count DESC, field_value;
