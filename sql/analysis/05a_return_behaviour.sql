-- GoogleSQL. Export the final SELECT to data/analysis/05a_return_behaviour.csv.
-- Day 0 is the first 24 elapsed hours. Days 1–13 exclude day 0.
-- A later UTC date may occur during day 0. All measures are observational.
CREATE TEMP TABLE events AS
SELECT
  user_pseudo_id,
  IF(user_first_touch_timestamp BETWEEN 1 AND 253402300799999999,
    user_first_touch_timestamp, NULL) AS first_touch,
  IF(event_timestamp BETWEEN 1 AND 253402300799999999, event_timestamp, NULL) AS ts,
  event_name,
  (SELECT IF(COUNT(DISTINCT p.value.int_value) = 1, MIN(p.value.int_value), NULL)
   FROM UNNEST(event_params) AS p WHERE p.key = 'ga_session_id') AS session_id
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
  AND user_pseudo_id IS NOT NULL;

CREATE TEMP TABLE eligible AS
WITH first_touches AS (
  SELECT user_pseudo_id, MIN(first_touch) AS first_touch,
    MAX(first_touch) AS latest_first_touch, MIN(ts) AS earliest_event,
    COUNTIF(ts IS NULL) AS untimed_export_events
  FROM events
  GROUP BY user_pseudo_id
)
SELECT user_pseudo_id, first_touch, untimed_export_events,
  DATE(TIMESTAMP_MICROS(first_touch), 'UTC') AS first_touch_date,
  FORMAT_DATE('%Y-%m', DATE(TIMESTAMP_MICROS(first_touch), 'UTC')) AS acquisition_month
FROM first_touches
WHERE first_touch = latest_first_touch AND first_touch <= earliest_event
  AND first_touch >= UNIX_MICROS(TIMESTAMP '2020-11-02 00:00:00+00')
  AND first_touch + 1209600000000 <= UNIX_MICROS(TIMESTAMP '2021-01-31 00:00:00+00');

CREATE TEMP TABLE timed_cohort_events AS
SELECT
  c.user_pseudo_id, e.session_id, e.event_name,
  e.ts - c.first_touch AS elapsed_us,
  DIV(e.ts - c.first_touch, 86400000000) AS elapsed_day,
  DATE_DIFF(DATE(TIMESTAMP_MICROS(e.ts), 'UTC'), c.first_touch_date, DAY) AS utc_day
FROM eligible AS c
JOIN events AS e USING (user_pseudo_id)
WHERE e.ts >= c.first_touch AND e.ts < c.first_touch + 1209600000000;

WITH activity AS (
  SELECT
    user_pseudo_id,
    COUNT(*) AS event_rows,
    COUNTIF(elapsed_day = 0) AS first_day_events,
    COUNTIF(session_id IS NULL) AS events_without_session,
    COUNTIF(event_name = 'purchase') AS purchase_events,
    COUNTIF(event_name = 'purchase' AND elapsed_day = 0) AS first_day_purchase_events,
    COUNT(DISTINCT utc_day) AS active_utc_dates,
    COUNT(DISTINCT elapsed_day) AS active_elapsed_days,
    COUNT(DISTINCT IF(elapsed_day >= 1, elapsed_day, NULL)) AS subsequent_active_days,
    COUNTIF(utc_day > 0) > 0 AS has_later_utc_activity,
    COUNTIF(utc_day > 0 AND elapsed_day = 0) > 0 AS crossed_utc_date_in_first_day,
    MIN(IF(elapsed_day >= 1, elapsed_us, NULL)) AS first_return_us,
    ARRAY_AGG(DISTINCT elapsed_day) AS active_days
  FROM timed_cohort_events
  GROUP BY user_pseudo_id
),
session_starts AS (
  SELECT user_pseudo_id, session_id, MIN(elapsed_us) AS start_us
  FROM timed_cohort_events
  WHERE session_id IS NOT NULL
  GROUP BY user_pseudo_id, session_id
),
session_activity AS (
  SELECT
    user_pseudo_id, COUNT(*) AS sessions,
    COUNTIF(start_us < 86400000000) AS first_day_sessions,
    COUNTIF(start_us >= 86400000000 AND start_us > earliest_start_us) AS later_return_sessions
  FROM (
    SELECT *, MIN(start_us) OVER (PARTITION BY user_pseudo_id) AS earliest_start_us
    FROM session_starts
  )
  GROUP BY user_pseudo_id
),
id_metrics AS (
  SELECT
    reporting_month AS acquisition_month,
    c.untimed_export_events,
    COALESCE(a.event_rows, 0) AS event_rows,
    COALESCE(a.first_day_events, 0) AS first_day_events,
    COALESCE(a.events_without_session, 0) AS events_without_session,
    COALESCE(a.purchase_events, 0) AS purchase_events,
    COALESCE(a.first_day_purchase_events, 0) AS first_day_purchase_events,
    COALESCE(a.active_utc_dates, 0) AS active_utc_dates,
    COALESCE(a.active_elapsed_days, 0) AS active_elapsed_days,
    COALESCE(a.subsequent_active_days, 0) AS subsequent_active_days,
    COALESCE(a.has_later_utc_activity, FALSE) AS has_later_utc_activity,
    COALESCE(a.crossed_utc_date_in_first_day, FALSE) AS crossed_utc_date_in_first_day,
    a.first_return_us,
    DIV(a.first_return_us, 86400000000) AS first_return_day,
    IFNULL(a.active_days, ARRAY<INT64>[]) AS active_days,
    COALESCE(s.sessions, 0) AS sessions,
    COALESCE(s.first_day_sessions, 0) AS first_day_sessions,
    COALESCE(s.later_return_sessions, 0) AS later_return_sessions
  FROM eligible AS c
  LEFT JOIN activity AS a USING (user_pseudo_id)
  LEFT JOIN session_activity AS s USING (user_pseudo_id)
  CROSS JOIN UNNEST([c.acquisition_month, 'all_months']) AS reporting_month
),
cohort AS (
  SELECT
    acquisition_month,
    COUNT(*) AS ids,
    COUNTIF(first_day_events > 0) AS first_day_active_ids,
    COUNTIF(first_return_us IS NOT NULL) AS returning_ids,
    COUNTIF(first_return_us IS NULL) AS no_return_ids,
    COUNTIF(has_later_utc_activity) AS later_utc_ids,
    COUNTIF(crossed_utc_date_in_first_day) AS first_day_utc_crossings,
    COUNTIF(first_return_us IS NOT NULL AND NOT has_later_utc_activity) AS inconsistent_utc_returns,
    COUNTIF(first_day_sessions >= 2) AS first_day_repeat_session_ids,
    COUNTIF(sessions >= 2) AS repeat_session_ids,
    COUNTIF(later_return_sessions > 0) AS later_return_session_ids,
    COUNTIF(later_return_sessions > 0 AND (sessions < 2 OR first_return_us IS NULL))
      AS inconsistent_session_returns,
    COUNTIF(subsequent_active_days >= 2) AS multi_return_day_ids,
    COUNTIF(event_rows = 0) AS ids_without_timed_activity,
    COUNTIF(purchase_events > 0) AS purchasers,
    COUNTIF(first_day_purchase_events > 0) AS first_day_purchasers,
    SUM(purchase_events) AS purchase_events,
    SUM(event_rows) AS event_rows,
    SUM(first_day_events) AS first_day_events,
    SUM(sessions) AS sessions,
    SUM(first_day_sessions) AS first_day_sessions,
    SUM(later_return_sessions) AS later_return_sessions,
    SUM(active_utc_dates) AS active_utc_dates,
    SUM(active_elapsed_days) AS active_elapsed_days,
    SUM(subsequent_active_days) AS subsequent_active_days,
    SUM(first_return_us) AS sum_first_return_us,
    APPROX_QUANTILES(first_return_us, 2)[SAFE_OFFSET(1)] AS median_first_return_us,
    SUM(untimed_export_events) AS untimed_export_events,
    SUM(events_without_session) AS events_without_session
  FROM id_metrics
  GROUP BY acquisition_month
),
daily AS (
  SELECT
    acquisition_month, day,
    COUNTIF(day IN UNNEST(active_days)) AS active_ids,
    COUNTIF(first_return_day = day) AS first_returns
  FROM id_metrics
  CROSS JOIN UNNEST(GENERATE_ARRAY(0, 13)) AS day
  GROUP BY acquisition_month, day
),
daily_totals AS (
  SELECT *,
    SUM(first_returns) OVER (PARTITION BY acquisition_month ORDER BY day
      ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cumulative_returns
  FROM daily
),
daily_checks AS (
  SELECT d.acquisition_month,
    COUNTIF(active_ids > ids OR cumulative_returns > ids OR first_returns > active_ids)
      AS out_of_bounds_days,
    SUM(first_returns) AS first_return_buckets,
    MAX(IF(day = 13, cumulative_returns, NULL)) AS final_cumulative_returns,
    MAX(IF(day = 0, active_ids, NULL)) AS day_zero_active_ids,
    SUM(active_ids) AS active_id_days
  FROM daily_totals AS d JOIN cohort USING (acquisition_month)
  GROUP BY d.acquisition_month
),
controls AS (
  -- Cohort and purchase controls from 03e and 04c. Activity controls from 04c.
  SELECT * FROM UNNEST([
    STRUCT('2020-11' AS acquisition_month, 69790 AS ids, 1011 AS purchasers,
      1347 AS purchase_events, 759 AS first_day_purchasers, 1074056 AS first_day_events,
      1212780 AS event_rows, 81981 AS first_day_sessions, 92256 AS sessions,
      80659 AS active_utc_dates),
    ('2020-12', 96758, 1354, 1635, 1002, 1181699, 1344618, 109630, 119220, 107148),
    ('2021-01', 47552, 290, 329, 225, 476529, 529649, 52926, 57408, 52362),
    ('all_months', 214100, 2655, 3311, 1986, 2732284, 3087047, 244537, 268884, 240169)
  ])
),
validation AS (
  SELECT x.acquisition_month, check_row.*
  FROM controls AS x
  LEFT JOIN cohort AS c USING (acquisition_month)
  LEFT JOIN daily_checks AS d USING (acquisition_month)
  CROSS JOIN UNNEST([
    STRUCT('phase_2_eligible_ids' AS metric, c.ids AS metric_count, x.ids AS expected_count),
    ('phase_2_purchasers', c.purchasers, x.purchasers),
    ('phase_2_purchase_events', c.purchase_events, x.purchase_events),
    ('phase_3_first_day_purchasers', c.first_day_purchasers, x.first_day_purchasers),
    ('phase_3_first_day_events', c.first_day_events, x.first_day_events),
    ('phase_3_full_window_events', c.event_rows, x.event_rows),
    ('phase_3_first_day_observed_sessions', c.first_day_sessions, x.first_day_sessions),
    ('phase_3_full_window_observed_sessions', c.sessions, x.sessions),
    ('phase_3_full_window_active_utc_dates', c.active_utc_dates, x.active_utc_dates),
    ('phase_3_untimed_source_events', c.untimed_export_events, 0),
    ('phase_3_window_events_without_usable_session', c.events_without_session, 0),
    ('return_partition', c.returning_ids + c.no_return_ids, x.ids),
    ('first_return_buckets', d.first_return_buckets, c.returning_ids),
    ('cumulative_return_at_day_13', d.final_cumulative_returns, c.returning_ids),
    ('day_0_activity', d.day_zero_active_ids, c.first_day_active_ids),
    ('daily_active_ids_sum_to_active_elapsed_days', d.active_id_days, c.active_elapsed_days),
    ('out_of_bounds_daily_counts', d.out_of_bounds_days, 0),
    ('inconsistent_later_return_session_counts', c.inconsistent_session_returns, 0),
    ('elapsed_returns_without_later_utc_activity', c.inconsistent_utc_returns, 0)
  ]) AS check_row
),
metrics AS (
  SELECT c.acquisition_month, m.*
  FROM cohort AS c
  CROSS JOIN UNNEST([
    STRUCT('summary' AS section, 'eligible_ids' AS metric, ids AS metric_count,
      CAST(NULL AS INT64) AS denominator, CAST(NULL AS FLOAT64) AS value),
    ('summary', 'first_24h_active_ids', first_day_active_ids, ids, SAFE_DIVIDE(first_day_active_ids, ids)),
    ('summary', 'any_activity_after_24h', returning_ids, ids, SAFE_DIVIDE(returning_ids, ids)),
    ('summary', 'no_activity_after_24h', no_return_ids, ids, SAFE_DIVIDE(no_return_ids, ids)),
    ('summary', 'activity_on_later_utc_date', later_utc_ids, ids, SAFE_DIVIDE(later_utc_ids, ids)),
    ('summary', 'later_utc_date_activity_within_first_24h', first_day_utc_crossings, ids,
      SAFE_DIVIDE(first_day_utc_crossings, ids)),
    ('summary', 'two_or_more_sessions_within_first_24h', first_day_repeat_session_ids, ids,
      SAFE_DIVIDE(first_day_repeat_session_ids, ids)),
    ('summary', 'two_or_more_sessions_within_14d', repeat_session_ids, ids, SAFE_DIVIDE(repeat_session_ids, ids)),
    ('summary', 'strictly_later_session_starting_on_days_1_to_13', later_return_session_ids, ids,
      SAFE_DIVIDE(later_return_session_ids, ids)),
    ('summary', 'active_on_two_or_more_subsequent_elapsed_days', multi_return_day_ids, ids,
      SAFE_DIVIDE(multi_return_day_ids, ids)),
    ('summary', 'mean_later_return_sessions_per_id', later_return_sessions, ids,
      SAFE_DIVIDE(later_return_sessions, ids)),
    ('summary', 'mean_active_elapsed_days_per_id', active_elapsed_days, ids, SAFE_DIVIDE(active_elapsed_days, ids)),
    ('summary', 'mean_active_utc_dates_per_id', active_utc_dates, ids, SAFE_DIVIDE(active_utc_dates, ids)),
    ('summary', 'mean_subsequent_active_days_per_id', subsequent_active_days, ids,
      SAFE_DIVIDE(subsequent_active_days, ids)),
    ('summary', 'mean_hours_to_first_subsequent_activity', CAST(NULL AS INT64), returning_ids,
      SAFE_DIVIDE(SAFE_DIVIDE(sum_first_return_us, returning_ids), 3600000000)),
    ('summary', 'approx_median_hours_to_first_subsequent_activity', CAST(NULL AS INT64), returning_ids,
      SAFE_DIVIDE(median_first_return_us, 3600000000)),
    ('coverage', 'ids_without_timed_window_activity', ids_without_timed_activity, ids,
      SAFE_DIVIDE(ids_without_timed_activity, ids)),
    ('coverage', 'untimed_source_events_unassignable_to_window', untimed_export_events,
      CAST(NULL AS INT64), CAST(NULL AS FLOAT64)),
    ('coverage', 'window_events_without_usable_session', events_without_session, event_rows,
      SAFE_DIVIDE(events_without_session, event_rows))
  ]) AS m
)
SELECT section, acquisition_month, metric, CAST(NULL AS INT64) AS elapsed_day,
  metric_count, denominator, value, CAST(NULL AS INT64) AS expected_count,
  CAST(NULL AS BOOL) AS check_passed
FROM metrics
UNION ALL
SELECT 'daily_activity', acquisition_month,
  IF(day = 0, 'first_24h_activity', 'activity_on_elapsed_day'), day,
  active_ids, ids, SAFE_DIVIDE(active_ids, ids), CAST(NULL AS INT64), CAST(NULL AS BOOL)
FROM daily_totals JOIN cohort USING (acquisition_month)
UNION ALL
SELECT 'cumulative_return', acquisition_month, 'any_subsequent_activity_through_day', day,
  cumulative_returns, ids, SAFE_DIVIDE(cumulative_returns, ids), CAST(NULL AS INT64), CAST(NULL AS BOOL)
FROM daily_totals JOIN cohort USING (acquisition_month)
WHERE day >= 1
UNION ALL
SELECT 'first_return_distribution', acquisition_month, 'first_subsequent_activity_on_day', day,
  first_returns, returning_ids, SAFE_DIVIDE(first_returns, returning_ids),
  CAST(NULL AS INT64), CAST(NULL AS BOOL)
FROM daily_totals JOIN cohort USING (acquisition_month)
WHERE day >= 1
UNION ALL
SELECT 'validation', acquisition_month, metric, CAST(NULL AS INT64),
  metric_count, CAST(NULL AS INT64), CAST(NULL AS FLOAT64), expected_count,
  COALESCE(metric_count = expected_count, FALSE)
FROM validation
ORDER BY acquisition_month, section, elapsed_day, metric;
