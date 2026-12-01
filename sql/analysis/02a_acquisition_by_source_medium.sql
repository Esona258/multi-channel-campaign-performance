-- BigQuery Standard SQL (GoogleSQL)
-- Phase 1 acquisition by recorded first-user source and medium.
-- Daily export suffixes select observed events. First-touch dates use UTC.
WITH events AS (
  SELECT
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
    AND user_pseudo_id IS NOT NULL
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
    pair_status,
    source_status,
    IF(pair_status = 'pair_not_observed', NULL, first_user_source) AS first_user_source,
    medium_status,
    IF(pair_status = 'pair_not_observed', NULL, first_user_medium) AS first_user_medium
  FROM eligible
),
grouped AS (
  SELECT
    pair_status,
    source_status,
    first_user_source,
    medium_status,
    first_user_medium,
    COUNT(DISTINCT user_pseudo_id) AS newly_acquired_users
  FROM category_input
  GROUP BY pair_status, source_status, first_user_source, medium_status, first_user_medium
),
reconciliation AS (
  SELECT
    (SELECT COUNT(*) FROM eligible) AS eligible_users,
    (SELECT COALESCE(SUM(newly_acquired_users), 0) FROM grouped) AS grouped_users,
    257301 AS expected_eligible_users
)
SELECT
  'category' AS row_type,
  grouped.*,
  100 * SAFE_DIVIDE(newly_acquired_users, eligible_users) AS acquisition_share_pct,
  RANK() OVER (ORDER BY newly_acquired_users DESC) AS acquisition_rank,
  CAST(NULL AS INT64) AS eligible_users,
  CAST(NULL AS INT64) AS grouped_users,
  CAST(NULL AS INT64) AS expected_eligible_users,
  CAST(NULL AS INT64) AS reconciliation_difference,
  CAST(NULL AS BOOL) AS counts_reconcile
FROM grouped
CROSS JOIN reconciliation
UNION ALL
SELECT
  'reconciliation' AS row_type,
  CAST(NULL AS STRING) AS pair_status,
  CAST(NULL AS STRING) AS source_status,
  CAST(NULL AS STRING) AS first_user_source,
  CAST(NULL AS STRING) AS medium_status,
  CAST(NULL AS STRING) AS first_user_medium,
  CAST(NULL AS INT64) AS newly_acquired_users,
  CAST(NULL AS FLOAT64) AS acquisition_share_pct,
  CAST(NULL AS INT64) AS acquisition_rank,
  eligible_users,
  grouped_users,
  expected_eligible_users,
  grouped_users - expected_eligible_users AS reconciliation_difference,
  grouped_users = eligible_users AND eligible_users = expected_eligible_users
    AS counts_reconcile
FROM reconciliation
ORDER BY row_type, newly_acquired_users DESC, pair_status, source_status, first_user_source,
  medium_status, first_user_medium;
