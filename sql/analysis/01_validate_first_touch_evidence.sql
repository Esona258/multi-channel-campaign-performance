-- BigQuery Standard SQL (GoogleSQL)
-- Daily export table dates select the observation window. First-touch dates
-- use UTC and can cross a boundary differently from GA4 property-local dates.
-- Timestamp fields are Unix microseconds. Use profiling's positive,
-- BigQuery-representable timestamp range for both fields.
WITH events AS (
  SELECT
    user_pseudo_id,
    user_first_touch_timestamp,
    CASE WHEN user_first_touch_timestamp BETWEEN 1 AND 253402300799999999
      THEN user_first_touch_timestamp
    END AS usable_first_touch,
    CASE WHEN event_timestamp BETWEEN 1 AND 253402300799999999
      THEN event_timestamp
    END AS usable_event_timestamp
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
    AND user_pseudo_id IS NOT NULL
),
per_id AS (
  SELECT
    user_pseudo_id,
    COUNTIF(user_first_touch_timestamp IS NULL) > 0 AS has_missing,
    COUNTIF(user_first_touch_timestamp IS NOT NULL AND usable_first_touch IS NULL) > 0
      AS has_unusable,
    COUNT(user_first_touch_timestamp) = 0 AS all_missing,
    MIN(user_first_touch_timestamp) < MAX(user_first_touch_timestamp) AS has_raw_conflict,
    MIN(usable_first_touch) AS earliest_first_touch,
    MAX(usable_first_touch) AS latest_first_touch,
    MIN(usable_event_timestamp) AS earliest_event
  FROM events
  GROUP BY user_pseudo_id
),
classified AS (
  SELECT
    *,
    -- A single distinct usable value can supply a date even when other rows
    -- are missing or unusable. Distinct usable timestamps on one day conflict.
    CASE
      WHEN earliest_first_touch IS NULL THEN 'no_usable_timestamp'
      WHEN earliest_first_touch < latest_first_touch THEN 'conflicting_usable_timestamps'
      WHEN DATE(TIMESTAMP_MICROS(earliest_first_touch), 'UTC') < DATE '2020-11-01'
        THEN 'before'
      WHEN DATE(TIMESTAMP_MICROS(earliest_first_touch), 'UTC') > DATE '2021-01-31'
        THEN 'after'
      ELSE 'within'
    END AS first_touch_class
  FROM per_id
),
counts AS (
  SELECT
    -- The input has exactly one row per distinct non-null pseudonymous ID.
    COUNT(*) AS total_distinct_ids,
    -- These diagnostics can overlap each other and the date classifications.
    COUNTIF(has_missing) AS ids_with_any_missing_first_touch,
    COUNTIF(all_missing) AS ids_with_all_first_touch_values_missing,
    COUNTIF(has_unusable) AS ids_with_any_unusable_first_touch,
    COUNTIF(has_raw_conflict) AS ids_with_conflicting_nonnull_values,
    -- Comparing max to min detects any violating pair across the ID's rows.
    -- Earliest event is used only for chronology.
    COUNTIF(latest_first_touch > earliest_event) AS ids_with_first_touch_after_an_event,
    COUNTIF(earliest_event IS NULL) AS ids_without_usable_event_timestamp,
    COUNTIF(first_touch_class = 'no_usable_timestamp') AS ids_without_usable_first_touch,
    COUNTIF(first_touch_class = 'conflicting_usable_timestamps')
      AS ids_with_conflicting_usable_first_touch,
    COUNTIF(first_touch_class = 'before') AS ids_with_consistent_first_touch_before,
    COUNTIF(first_touch_class = 'within') AS ids_with_consistent_first_touch_within,
    COUNTIF(first_touch_class = 'after') AS ids_with_consistent_first_touch_after
  FROM classified
),
reconciled AS (
  SELECT
    *,
    ids_without_usable_first_touch + ids_with_conflicting_usable_first_touch
      + ids_with_consistent_first_touch_before + ids_with_consistent_first_touch_within
      + ids_with_consistent_first_touch_after AS classified_ids
  FROM counts
)
SELECT
  *,
  total_distinct_ids - classified_ids AS reconciliation_difference,
  total_distinct_ids = classified_ids AS classifications_reconcile
FROM reconciled;
