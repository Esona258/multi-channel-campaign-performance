-- GoogleSQL
WITH daily_tables AS (
  SELECT table_name
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.INFORMATION_SCHEMA.TABLES`
  WHERE table_type = 'BASE TABLE'
    AND table_name BETWEEN 'events_20201101' AND 'events_20210131'
    AND REGEXP_CONTAINS(table_name, r'^events_[0-9]{8}$')
),
expected AS (
  SELECT field_path, 'STRING' AS expected_type
  FROM UNNEST([
    'event_date', 'event_name', 'user_pseudo_id', 'user_id',
    'device.category', 'device.operating_system',
    'geo.country', 'geo.region', 'geo.city',
    'event_params.key', 'event_params.value.string_value',
    'ecommerce.transaction_id', 'items.item_id', 'items.item_name'
  ]) AS field_path

  UNION ALL

  SELECT field_path, 'INT64'
  FROM UNNEST([
    'event_timestamp', 'event_params.value.int_value',
    'ecommerce.total_item_quantity', 'items.quantity'
  ]) AS field_path

  UNION ALL

  SELECT field_path, 'FLOAT64'
  FROM UNNEST([
    'event_params.value.float_value', 'event_params.value.double_value',
    'ecommerce.purchase_revenue', 'items.price'
  ]) AS field_path
),
observed AS (
  SELECT c.column_name AS field_path, c.data_type, c.table_name
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.INFORMATION_SCHEMA.COLUMNS` AS c
  JOIN daily_tables USING (table_name)
  WHERE c.column_name IN (
    'event_date', 'event_name', 'event_timestamp', 'user_pseudo_id', 'user_id'
  )

  UNION ALL

  SELECT f.field_path, f.data_type, f.table_name
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.INFORMATION_SCHEMA.COLUMN_FIELD_PATHS` AS f
  JOIN daily_tables USING (table_name)
  WHERE f.column_name IN ('device', 'geo', 'event_params', 'ecommerce', 'items')
)
SELECT
  expected.field_path,
  expected.expected_type,
  observed.data_type AS observed_type,
  COUNT(DISTINCT observed.table_name) AS daily_tables_with_type
FROM expected
LEFT JOIN observed USING (field_path)
GROUP BY expected.field_path, expected.expected_type, observed.data_type
ORDER BY expected.field_path, observed_type;
