-- BigQuery Standard SQL (GoogleSQL)
-- Phase 2: descriptive engagement by Phase 1 first-user attribution.
-- Eligibility and attribution use the entire 92-day window, as in 02a.
-- More observed events can give an ID more opportunities to show a conflict.
-- Associations with engagement or purchase status do not establish causality.
-- Activity and purchasing are observed through the last export, with unequal follow-up.
-- Active days use UTC dates of usable event timestamps. Follow-up is elapsed
-- days from UTC first touch to the last usable event timestamp, including fractions.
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
    CASE WHEN TRIM(traffic_source.medium) <> '' THEN traffic_source.medium END AS medium,
    event_name,
    ARRAY(
      SELECT DISTINCT param.value.int_value
      FROM UNNEST(event_params) AS param
      WHERE param.key = 'ga_session_id' AND param.value.int_value IS NOT NULL
      LIMIT 2
    ) AS session_ids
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
    earliest_first_touch,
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
    earliest_first_touch,
    pair_status,
    source_status,
    IF(pair_status = 'pair_not_observed', NULL, first_user_source) AS first_user_source,
    medium_status,
    IF(pair_status = 'pair_not_observed', NULL, first_user_medium) AS first_user_medium
  FROM eligible
),
engagement_per_id AS (
  SELECT
    cohort.user_pseudo_id,
    COUNT(*) AS observed_events,
    -- At ID grain, distinct usable session IDs count distinct (ID, session ID) pairs.
    -- As in profiling step 03, use exactly one distinct non-null integer per event.
    COUNT(DISTINCT IF(ARRAY_LENGTH(event.session_ids) = 1,
      event.session_ids[SAFE_OFFSET(0)], NULL)) AS observed_sessions,
    COUNT(DISTINCT DATE(TIMESTAMP_MICROS(event.usable_event_timestamp), 'UTC')) AS active_days,
    (MAX(event.usable_event_timestamp) - cohort.earliest_first_touch) / 86400000000.0
      AS observed_follow_up_days,
    COUNTIF(event.event_name = 'purchase'
      AND event.usable_event_timestamp >= cohort.earliest_first_touch) > 0 AS is_purchaser
  FROM category_input AS cohort
  JOIN events AS event USING (user_pseudo_id)
  GROUP BY cohort.user_pseudo_id, cohort.earliest_first_touch
),
metric_inputs AS (
  SELECT
    row_type,
    IF(row_type = 'category', cohort.pair_status, NULL) AS pair_status,
    IF(row_type = 'category', cohort.source_status, NULL) AS source_status,
    IF(row_type = 'category', cohort.first_user_source, NULL) AS first_user_source,
    IF(row_type = 'category', cohort.medium_status, NULL) AS medium_status,
    IF(row_type = 'category', cohort.first_user_medium, NULL) AS first_user_medium,
    segment,
    engagement.* EXCEPT (user_pseudo_id)
  FROM engagement_per_id AS engagement
  JOIN category_input AS cohort USING (user_pseudo_id)
  -- Each ID contributes once to the all-ID segment and once to its purchase segment
  -- at each output level. Aggregate segments separately.
  CROSS JOIN UNNEST(['category', 'reconciliation']) AS row_type
  CROSS JOIN UNNEST(['all_ids', IF(is_purchaser, 'purchasers', 'non_purchasers')]) AS segment
),
with_medians AS (
  SELECT
    *,
    PERCENTILE_CONT(observed_events, 0.5) OVER segment_window AS median_events_per_id,
    PERCENTILE_CONT(observed_sessions, 0.5) OVER segment_window AS median_sessions_per_id,
    PERCENTILE_CONT(active_days, 0.5) OVER segment_window AS median_active_days_per_id
  FROM metric_inputs
  WINDOW segment_window AS (
    PARTITION BY row_type, pair_status, source_status, first_user_source,
      medium_status, first_user_medium, segment
  )
),
segment_metrics AS (
  SELECT
    row_type, pair_status, source_status, first_user_source, medium_status, first_user_medium,
    segment,
    COUNT(*) AS acquired_ids,
    COUNTIF(is_purchaser) AS observed_purchasers,
    SUM(observed_events) AS total_observed_events,
    SUM(observed_sessions) AS distinct_observed_sessions,
    AVG(observed_events) AS avg_events_per_id,
    MAX(median_events_per_id) AS median_events_per_id,
    AVG(observed_sessions) AS avg_sessions_per_id,
    MAX(median_sessions_per_id) AS median_sessions_per_id,
    AVG(active_days) AS avg_active_days_per_id,
    MAX(median_active_days_per_id) AS median_active_days_per_id,
    100 * SAFE_DIVIDE(COUNTIF(observed_sessions > 1), COUNT(*)) AS multiple_sessions_pct,
    AVG(observed_follow_up_days) AS avg_observed_follow_up_days
  FROM with_medians
  GROUP BY
    row_type, pair_status, source_status, first_user_source, medium_status, first_user_medium, segment
),
metrics AS (
  SELECT *
  FROM segment_metrics
  PIVOT (
    MAX(acquired_ids) AS acquired_ids,
    MAX(observed_purchasers) AS observed_purchasers,
    MAX(total_observed_events) AS total_observed_events,
    MAX(distinct_observed_sessions) AS distinct_observed_sessions,
    MAX(avg_events_per_id) AS avg_events_per_id,
    MAX(median_events_per_id) AS median_events_per_id,
    MAX(avg_sessions_per_id) AS avg_sessions_per_id,
    MAX(median_sessions_per_id) AS median_sessions_per_id,
    MAX(avg_active_days_per_id) AS avg_active_days_per_id,
    MAX(median_active_days_per_id) AS median_active_days_per_id,
    MAX(multiple_sessions_pct) AS multiple_sessions_pct,
    MAX(avg_observed_follow_up_days) AS avg_observed_follow_up_days
    FOR segment IN ('all_ids' AS all_ids, 'purchasers' AS purchasers, 'non_purchasers' AS non_purchasers)
  )
),
-- Acquisition counts from approved 02a and purchaser counts from verified 03a.
approved_categories AS (
  SELECT *
  FROM UNNEST(ARRAY<STRUCT<
    pair_status STRING, source_status STRING, first_user_source STRING,
    medium_status STRING, first_user_medium STRING, acquired_ids INT64, purchaser_ids INT64
  >>[
    ('pair_observed', 'recorded', 'google', 'recorded', 'organic', 77850, 378),
    ('pair_observed', 'recorded', '(direct)', 'recorded', '(none)', 52746, 274),
    ('pair_observed', 'unknown', '<Other>', 'unknown', '<Other>', 39232, 198),
    ('pair_unresolved', 'conflicting', NULL, 'conflicting', NULL, 34772, 2353),
    ('pair_observed', 'unknown', '<Other>', 'recorded', 'referral', 20303, 80),
    ('pair_observed', 'recorded', 'google', 'recorded', 'cpc', 11779, 61),
    ('pair_observed', 'recorded', 'shop.googlemerchandisestore.com', 'recorded', 'referral', 10973, 51),
    ('pair_observed', 'unknown', '<Other>', 'recorded', 'organic', 7127, 23),
    ('pair_unresolved', 'unknown', '<Other>', 'conflicting', NULL, 1003, 33),
    ('pair_unresolved', 'conflicting', NULL, 'recorded', 'referral', 597, 27),
    ('pair_unresolved', 'recorded', 'google', 'conflicting', NULL, 521, 13),
    ('pair_unresolved', 'conflicting', NULL, 'recorded', 'organic', 364, 18),
    ('pair_observed', 'unknown', '(data deleted)', 'unknown', '(data deleted)', 32, 0),
    ('pair_observed', 'recorded', 'google', 'unknown', '<Other>', 1, 0),
    ('pair_observed', 'unknown', '<Other>', 'unknown', '(data deleted)', 1, 0)
  ])
),
observed_categories AS (
  SELECT
    TO_JSON_STRING(STRUCT(pair_status, source_status, first_user_source,
      medium_status, first_user_medium)) AS category_key,
    acquired_ids_all_ids AS acquired_ids,
    observed_purchasers_all_ids AS purchaser_ids
  FROM metrics
  WHERE row_type = 'category'
),
expected_categories AS (
  SELECT
    TO_JSON_STRING(STRUCT(pair_status, source_status, first_user_source,
      medium_status, first_user_medium)) AS category_key,
    acquired_ids,
    purchaser_ids
  FROM approved_categories
),
reconciliation AS (
  SELECT
    'reconciliation' AS row_type,
    257301 AS expected_acquired_ids,
    3509 AS expected_observed_purchasers,
    COUNT(observed.category_key) AS observed_category_count,
    COUNTIF(observed.acquired_ids IS DISTINCT FROM expected.acquired_ids)
      AS acquisition_category_mismatches,
    COUNTIF(observed.purchaser_ids IS DISTINCT FROM expected.purchaser_ids)
      AS purchaser_category_mismatches
  FROM observed_categories AS observed
  FULL OUTER JOIN expected_categories AS expected USING (category_key)
)
SELECT
  row_type,
  metrics.* EXCEPT (
    row_type, acquired_ids_all_ids, acquired_ids_purchasers, acquired_ids_non_purchasers,
    observed_purchasers_all_ids, observed_purchasers_purchasers, observed_purchasers_non_purchasers
  ),
  COALESCE(acquired_ids_all_ids, 0) AS newly_acquired_ids,
  COALESCE(acquired_ids_purchasers, 0) AS purchaser_segment_ids,
  COALESCE(acquired_ids_non_purchasers, 0) AS non_purchaser_segment_ids,
  COALESCE(observed_purchasers_all_ids, 0) AS observed_purchaser_count,
  100 * SAFE_DIVIDE(observed_purchasers_all_ids, acquired_ids_all_ids) AS observed_purchaser_rate_pct,
  reconciliation.* EXCEPT (row_type),
  IF(row_type = 'reconciliation',
    COALESCE(acquired_ids_all_ids, 0) = expected_acquired_ids
      AND observed_category_count = 15 AND acquisition_category_mismatches = 0,
    NULL) AS acquisition_counts_match_02a,
  IF(row_type = 'reconciliation',
    COALESCE(observed_purchasers_all_ids, 0) = expected_observed_purchasers
      AND observed_category_count = 15 AND purchaser_category_mismatches = 0,
    NULL) AS purchaser_counts_match_03a
FROM metrics
FULL OUTER JOIN reconciliation USING (row_type)
ORDER BY row_type, newly_acquired_ids DESC, pair_status, source_status, first_user_source,
  medium_status, first_user_medium;
