-- BigQuery Standard SQL (GoogleSQL)
-- Phase 1 daily acquisition trends. Acquisition dates use recorded UTC first touch.
-- Export suffixes select the observation window and indicate observed export rows.
-- Sum category counts for mix. Sum daily_total counts for volume.
-- For weekly/monthly shares, divide summed category counts by summed daily totals.
-- Use export_coverage_status to identify gaps before interpreting period trends.
WITH events AS (
  SELECT
    PARSE_DATE('%Y%m%d', _TABLE_SUFFIX) AS export_date,
    user_pseudo_id,
    CASE WHEN user_first_touch_timestamp BETWEEN 1 AND 253402300799999999
      THEN user_first_touch_timestamp
    END AS usable_first_touch,
    CASE WHEN event_timestamp BETWEEN 1 AND 253402300799999999
      THEN event_timestamp
    END AS usable_event_timestamp,
    CASE WHEN TRIM(traffic_source.source) <> '' THEN traffic_source.source END AS source,
    CASE WHEN TRIM(traffic_source.medium) <> '' THEN traffic_source.medium END AS medium
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
),
per_id AS (
  SELECT
    user_pseudo_id,
    MIN(usable_first_touch) AS earliest_first_touch,
    MAX(usable_first_touch) AS latest_first_touch,
    MIN(usable_event_timestamp) AS earliest_event,
    MIN(source) AS min_source,
    MAX(source) AS max_source,
    MIN(medium) AS min_medium,
    MAX(medium) AS max_medium,
    COUNTIF(source IS NOT NULL AND medium IS NOT NULL) > 0 AS has_complete_pair
  FROM events
  WHERE user_pseudo_id IS NOT NULL
  GROUP BY user_pseudo_id
),
classified AS (
  SELECT
    *,
    CASE
      WHEN latest_first_touch > earliest_event THEN 'chronology_exception'
      WHEN earliest_first_touch IS NULL OR earliest_first_touch < latest_first_touch
        THEN 'unknown_first_touch'
      WHEN DATE(TIMESTAMP_MICROS(earliest_first_touch), 'UTC') < DATE '2020-11-01'
        THEN 'previously_acquired'
      WHEN DATE(TIMESTAMP_MICROS(earliest_first_touch), 'UTC') > DATE '2021-01-31'
        THEN 'after_period'
      WHEN earliest_event IS NULL THEN 'chronology_unverifiable'
      ELSE 'newly_acquired'
    END AS acquisition_class
  FROM per_id
),
eligible AS (
  SELECT
    user_pseudo_id,
    DATE(TIMESTAMP_MICROS(earliest_first_touch), 'UTC') AS acquisition_date,
    CASE
      WHEN min_source IS NULL THEN 'missing'
      WHEN min_source <> max_source THEN 'conflicting'
      WHEN min_source IN ('<Other>', '(data deleted)') THEN 'unknown'
      ELSE 'recorded'
    END AS source_status,
    CASE WHEN min_source = max_source THEN min_source END AS first_user_source,
    CASE
      WHEN min_medium IS NULL THEN 'missing'
      WHEN min_medium <> max_medium THEN 'conflicting'
      WHEN min_medium IN ('<Other>', '(data deleted)') THEN 'unknown'
      ELSE 'recorded'
    END AS medium_status,
    CASE WHEN min_medium = max_medium THEN min_medium END AS first_user_medium,
    CASE
      -- With one distinct nonblank value per field, any complete event
      -- contains exactly those two values.
      WHEN min_source = max_source AND min_medium = max_medium THEN
        IF(has_complete_pair, 'pair_observed', 'pair_not_observed')
      ELSE 'pair_unresolved'
    END AS pair_status
  FROM classified
  WHERE acquisition_class = 'newly_acquired'
),
category_input AS (
  SELECT
    user_pseudo_id,
    acquisition_date,
    pair_status,
    source_status,
    IF(pair_status = 'pair_not_observed', NULL, first_user_source) AS first_user_source,
    medium_status,
    IF(pair_status = 'pair_not_observed', NULL, first_user_medium) AS first_user_medium
  FROM eligible
),
calendar AS (
  SELECT acquisition_date
  FROM UNNEST(GENERATE_DATE_ARRAY(DATE '2020-11-01', DATE '2021-01-31')) AS acquisition_date
),
export_coverage AS (
  SELECT DISTINCT export_date
  FROM events
),
daily AS (
  SELECT
    acquisition_date,
    IF(GROUPING(pair_status) = 1, 'daily_total', 'category') AS row_type,
    pair_status,
    source_status,
    first_user_source,
    medium_status,
    first_user_medium,
    COUNT(*) AS newly_acquired_users
  FROM category_input
  GROUP BY GROUPING SETS (
    (acquisition_date),
    (acquisition_date, pair_status, source_status, first_user_source, medium_status, first_user_medium)
  )
),
period_categories AS (
  SELECT
    pair_status, source_status, first_user_source, medium_status, first_user_medium,
    SUM(newly_acquired_users) AS newly_acquired_users
  FROM daily
  WHERE row_type = 'category'
  GROUP BY pair_status, source_status, first_user_source, medium_status, first_user_medium
),
-- Frozen category counts verified against the saved 02a CSV.
approved_02a AS (
  SELECT *
  FROM UNNEST(ARRAY<STRUCT<
    pair_status STRING, source_status STRING, first_user_source STRING,
    medium_status STRING, first_user_medium STRING, newly_acquired_users INT64
  >>[
    ('pair_observed', 'recorded', 'google', 'recorded', 'organic', 77850),
    ('pair_observed', 'recorded', '(direct)', 'recorded', '(none)', 52746),
    ('pair_observed', 'unknown', '<Other>', 'unknown', '<Other>', 39232),
    ('pair_unresolved', 'conflicting', NULL, 'conflicting', NULL, 34772),
    ('pair_observed', 'unknown', '<Other>', 'recorded', 'referral', 20303),
    ('pair_observed', 'recorded', 'google', 'recorded', 'cpc', 11779),
    ('pair_observed', 'recorded', 'shop.googlemerchandisestore.com', 'recorded', 'referral', 10973),
    ('pair_observed', 'unknown', '<Other>', 'recorded', 'organic', 7127),
    ('pair_unresolved', 'unknown', '<Other>', 'conflicting', NULL, 1003),
    ('pair_unresolved', 'conflicting', NULL, 'recorded', 'referral', 597),
    ('pair_unresolved', 'recorded', 'google', 'conflicting', NULL, 521),
    ('pair_unresolved', 'conflicting', NULL, 'recorded', 'organic', 364),
    ('pair_observed', 'unknown', '(data deleted)', 'unknown', '(data deleted)', 32),
    ('pair_observed', 'recorded', 'google', 'unknown', '<Other>', 1),
    ('pair_observed', 'unknown', '<Other>', 'unknown', '(data deleted)', 1)
  ])
),
category_mismatches AS (
  (SELECT * FROM period_categories EXCEPT DISTINCT SELECT * FROM approved_02a)
  UNION ALL
  (SELECT * FROM approved_02a EXCEPT DISTINCT SELECT * FROM period_categories)
),
reconciliation AS (
  SELECT
    (SELECT COUNT(DISTINCT user_pseudo_id) FROM category_input) AS period_distinct_users,
    COALESCE(SUM(IF(row_type = 'daily_total', newly_acquired_users, 0)), 0) AS period_daily_users,
    COALESCE(SUM(IF(row_type = 'category', newly_acquired_users, 0)), 0) AS period_category_users,
    257301 AS expected_period_users,
    NOT EXISTS (SELECT 1 FROM category_mismatches) AS categories_match_02a
  FROM daily
),
date_rows AS (
  SELECT
    calendar.acquisition_date,
    COALESCE(daily.row_type, 'daily_total') AS row_type,
    IF(export_coverage.export_date IS NULL, 'no_export_rows_observed', 'export_rows_observed')
      AS export_coverage_status,
    daily.pair_status,
    daily.source_status,
    daily.first_user_source,
    daily.medium_status,
    CASE
      WHEN daily.newly_acquired_users IS NOT NULL THEN daily.newly_acquired_users
      WHEN export_coverage.export_date IS NOT NULL THEN 0
    END AS newly_acquired_users
  FROM calendar
  LEFT JOIN daily USING (acquisition_date)
  LEFT JOIN export_coverage ON calendar.acquisition_date = export_coverage.export_date
),
with_daily_total AS (
  SELECT
    *,
    MAX(IF(row_type = 'daily_total', newly_acquired_users, NULL))
      OVER (PARTITION BY acquisition_date) AS daily_total_acquisition
  FROM date_rows
)
SELECT
  with_daily_total.*,
  IF(row_type = 'category', 100 * SAFE_DIVIDE(newly_acquired_users, daily_total_acquisition), NULL)
    AS daily_acquisition_share_pct,
  reconciliation.*,
  period_daily_users - expected_period_users AS reconciliation_difference,
  period_daily_users = expected_period_users
    AND period_daily_users = period_distinct_users
    AND period_daily_users = period_category_users
    AND categories_match_02a AS counts_reconcile
FROM with_daily_total
CROSS JOIN reconciliation
ORDER BY acquisition_date, row_type DESC, newly_acquired_users DESC,
  pair_status, source_status, first_user_source, medium_status, first_user_medium;
