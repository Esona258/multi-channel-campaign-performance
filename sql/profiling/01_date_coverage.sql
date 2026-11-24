-- BigQuery Standard SQL (GoogleSQL)
WITH daily_tables AS (
  SELECT
    SAFE.PARSE_DATE('%Y%m%d', SUBSTR(table_name, 8)) AS table_date
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.INFORMATION_SCHEMA.TABLES`
  WHERE table_type = 'BASE TABLE'
    AND REGEXP_CONTAINS(table_name, r'^events_[0-9]{8}$')
),
coverage AS (
  SELECT
    MIN(table_date) AS first_table_date,
    MAX(table_date) AS last_table_date,
    COUNT(table_date) AS daily_table_count
  FROM daily_tables
)
SELECT
  first_table_date,
  last_table_date,
  daily_table_count,
  DATE_DIFF(last_table_date, first_table_date, DAY) + 1 AS calendar_day_count,
  DATE_DIFF(last_table_date, first_table_date, DAY) + 1
    - daily_table_count AS missing_day_count,
  ARRAY(
    SELECT calendar_date
    FROM UNNEST(
      GENERATE_DATE_ARRAY(first_table_date, last_table_date)
    ) AS calendar_date
    WHERE NOT EXISTS (
      SELECT 1
      FROM daily_tables
      WHERE table_date = calendar_date
    )
    ORDER BY calendar_date
  ) AS missing_dates
FROM coverage;
