-- BigQuery Standard SQL (GoogleSQL)
-- Match 01_validate_first_touch_evidence.sql. First-touch dates use provisional UTC.
-- The sample's historical GA4 reporting time zone is unverified (see analysis_rules.md).
WITH events AS (
  SELECT
    user_pseudo_id,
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
    MIN(usable_first_touch) AS earliest_first_touch,
    MAX(usable_first_touch) AS latest_first_touch,
    MIN(usable_event_timestamp) AS earliest_event
  FROM events
  GROUP BY user_pseudo_id
),
classified AS (
  SELECT
    CASE
      WHEN earliest_first_touch IS NULL THEN 'no_usable_timestamp'
      WHEN earliest_first_touch < latest_first_touch THEN 'conflicting_usable_timestamps'
      WHEN DATE(TIMESTAMP_MICROS(earliest_first_touch), 'UTC') < DATE '2020-11-01'
        THEN 'before'
      WHEN DATE(TIMESTAMP_MICROS(earliest_first_touch), 'UTC') > DATE '2021-01-31'
        THEN 'after'
      ELSE 'within'
    END AS first_touch_class,
    -- A positive gap detects any violating pair across the ID's observed rows.
    CASE WHEN latest_first_touch > earliest_event
      THEN latest_first_touch - earliest_event
    END AS exception_gap_micros
  FROM per_id
)
SELECT
  classes.first_touch_class,
  COUNT(classified.first_touch_class) AS classified_ids,
  COUNT(exception_gap_micros) AS chronology_exception_ids,
  MIN(exception_gap_micros) AS min_gap_micros,
  MAX(exception_gap_micros) AS max_gap_micros,
  AVG(CAST(exception_gap_micros AS NUMERIC)) AS avg_gap_micros
FROM (
  SELECT first_touch_class, class_order
  FROM UNNEST([
    'before', 'within', 'after', 'no_usable_timestamp', 'conflicting_usable_timestamps'
  ]) AS first_touch_class WITH OFFSET AS class_order
) AS classes
-- Keep zero-count classes in the output.
LEFT JOIN classified ON classes.first_touch_class = classified.first_touch_class
GROUP BY classes.first_touch_class, classes.class_order
ORDER BY classes.class_order;
