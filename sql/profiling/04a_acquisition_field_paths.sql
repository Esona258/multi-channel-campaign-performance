-- BigQuery Standard SQL (GoogleSQL)
SELECT
  field_path,
  data_type,
  COUNT(DISTINCT table_name) AS daily_tables_with_field
FROM
  `bigquery-public-data.ga4_obfuscated_sample_ecommerce.INFORMATION_SCHEMA.COLUMN_FIELD_PATHS`
WHERE table_name BETWEEN 'events_20201101' AND 'events_20210131'
  AND REGEXP_CONTAINS(table_name, r'^events_[0-9]{8}$')
  AND column_name IN (
    'traffic_source',
    'event_params',
    'collected_traffic_source',
    'session_traffic_source_last_click'
  )
GROUP BY field_path, data_type
ORDER BY field_path, data_type;
