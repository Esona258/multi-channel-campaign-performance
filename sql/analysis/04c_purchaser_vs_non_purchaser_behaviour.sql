-- GoogleSQL. Export the final SELECT to data/analysis/04c_purchaser_vs_non_purchaser_behaviour.csv.
-- Same eligibility and UTC coverage bounds as Phase 2 Step 03e.
-- Both windows include first touch and exclude their endpoint. Purchases at
-- exactly 24 hours can only count towards the subsequent outcome.
-- Engagement is the count of user_engagement events. These comparisons are descriptive.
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

WITH first_touches AS (
  SELECT user_pseudo_id, MIN(first_touch) AS first_touch,
    MAX(first_touch) AS latest_first_touch, MIN(ts) AS earliest_event,
    COUNTIF(ts IS NULL) AS untimed_export_events,
    COUNTIF(ts IS NULL AND event_name = 'purchase') AS untimed_export_purchases
  FROM events
  GROUP BY user_pseudo_id
),
eligible AS (
  SELECT *,
    FORMAT_DATE('%Y-%m', DATE(TIMESTAMP_MICROS(first_touch), 'UTC')) AS acquisition_month,
    first_touch + 86400000000 AS end_24h,
    first_touch + 1209600000000 AS end_14d
  FROM first_touches
  WHERE first_touch = latest_first_touch AND first_touch <= earliest_event
    AND first_touch >= UNIX_MICROS(TIMESTAMP '2020-11-02 00:00:00+00')
    AND first_touch + 1209600000000 <= UNIX_MICROS(TIMESTAMP '2021-01-31 00:00:00+00')
),
windows AS (
  SELECT e.*, w.*
  FROM eligible AS e
  CROSS JOIN UNNEST([
    STRUCT('first_24h' AS behaviour_window, end_24h AS window_end),
    ('full_14d', end_14d)
  ]) AS w
),
per_id_window AS (
  SELECT
    w.user_pseudo_id, w.acquisition_month, w.behaviour_window,
    COUNT(e.ts) AS event_rows,
    COUNT(DISTINCT e.session_id) AS sessions,
    COUNT(DISTINCT DATE(TIMESTAMP_MICROS(e.ts), 'UTC')) AS active_utc_dates,
    COUNTIF(e.ts IS NOT NULL AND e.session_id IS NULL) AS events_without_usable_session,
    COUNTIF(e.event_name = 'page_view') AS page_views,
    COUNTIF(e.event_name = 'scroll') AS scrolls,
    COUNTIF(e.event_name = 'view_search_results') AS search_result_views,
    COUNTIF(e.event_name = 'user_engagement') AS engagement_events,
    COUNTIF(e.event_name = 'view_item') AS product_views,
    COUNTIF(e.event_name = 'add_to_cart') AS cart_events,
    COUNTIF(e.event_name = 'begin_checkout') AS checkout_events,
    COUNTIF(e.event_name = 'purchase') AS purchases
  FROM windows AS w
  LEFT JOIN events AS e
    ON e.user_pseudo_id = w.user_pseudo_id AND e.ts >= w.first_touch AND e.ts < w.window_end
  GROUP BY w.user_pseudo_id, w.acquisition_month, w.behaviour_window
),
outcomes AS (
  SELECT
    *,
    MAX(IF(behaviour_window = 'first_24h', purchases, 0)) OVER (PARTITION BY user_pseudo_id)
      AS first_24h_purchases,
    MAX(IF(behaviour_window = 'full_14d', purchases, 0)) OVER (PARTITION BY user_pseudo_id)
      AS full_14d_purchases
  FROM per_id_window
),
segments AS (
  SELECT *,
    CASE
      WHEN behaviour_window = 'full_14d' THEN
        IF(full_14d_purchases > 0, 'observed_purchaser', 'no_observed_purchase')
      WHEN first_24h_purchases > 0 THEN 'first_day_purchaser_separate'
      WHEN full_14d_purchases > 0 THEN 'later_purchase_no_first_day_purchase'
      ELSE 'no_purchase_no_first_day_purchase'
    END AS segment
  FROM outcomes
),
behaviour AS (
  SELECT
    behaviour_window,
    CASE WHEN GROUPING(segments.acquisition_month) = 1 THEN 'all_months'
      ELSE segments.acquisition_month END AS acquisition_month,
    segment,
    m.metric,
    COUNT(*) AS eligible_ids,
    SUM(m.amount) AS metric_total,
    COUNTIF(m.amount > 0) AS ids_with_metric,
    SAFE_DIVIDE(SUM(m.amount), COUNT(*)) AS mean_per_id,
    APPROX_QUANTILES(m.amount, 2)[OFFSET(1)] AS approximate_median_per_id,
    SAFE_DIVIDE(COUNTIF(m.amount > 0), COUNT(*)) AS share_of_ids_with_metric
  FROM segments
  CROSS JOIN UNNEST([
    STRUCT('observed_event_rows' AS metric, event_rows AS amount),
    ('observed_sessions', sessions),
    ('active_utc_dates', active_utc_dates),
    ('events_without_usable_session', events_without_usable_session),
    ('page_view_events', page_views),
    ('scroll_events', scrolls),
    ('search_result_view_events', search_result_views),
    ('user_engagement_events', engagement_events),
    ('view_item_events', product_views),
    ('add_to_cart_events', cart_events),
    ('begin_checkout_events', checkout_events),
    ('purchase_events', purchases)
  ]) AS m
  GROUP BY GROUPING SETS (
    (behaviour_window, segments.acquisition_month, segment, m.metric),
    (behaviour_window, segment, m.metric)
  )
),
cohort_checks AS (
  SELECT
    CASE WHEN GROUPING(segments.acquisition_month) = 1 THEN 'all_months'
      ELSE segments.acquisition_month END AS acquisition_month,
    COUNTIF(behaviour_window = 'full_14d') AS ids,
    COUNTIF(behaviour_window = 'first_24h') AS early_ids,
    COUNTIF(behaviour_window = 'full_14d' AND full_14d_purchases > 0) AS purchasers,
    SUM(IF(behaviour_window = 'full_14d', purchases, 0)) AS purchase_events,
    COUNTIF(segment = 'first_day_purchaser_separate') AS first_day_purchasers,
    COUNTIF(segment = 'later_purchase_no_first_day_purchase') AS later_purchasers,
    COUNTIF(segment = 'no_purchase_no_first_day_purchase') AS early_comparison_nonpurchasers,
    COUNTIF(first_24h_purchases > full_14d_purchases) AS impossible_purchase_counts
  FROM segments
  GROUP BY GROUPING SETS ((segments.acquisition_month), ())
),
controls AS (
  SELECT *
  FROM UNNEST([
    STRUCT('2020-11' AS acquisition_month, 69790 AS ids, 1011 AS purchasers, 1347 AS events),
    ('2020-12', 96758, 1354, 1635),
    ('2021-01', 47552, 290, 329),
    ('all_months', 214100, 2655, 3311)
  ])
),
validation AS (
  SELECT expected.acquisition_month, v.*
  FROM controls AS expected LEFT JOIN cohort_checks AS actual USING (acquisition_month)
  CROSS JOIN UNNEST([
    STRUCT('phase_2_eligible_ids' AS metric, COALESCE(actual.ids, 0) AS actual_count,
      expected.ids AS expected_count),
    ('phase_2_observed_purchasers', COALESCE(actual.purchasers, 0), expected.purchasers),
    ('phase_2_purchase_events', COALESCE(actual.purchase_events, 0), expected.events),
    ('first_day_window_ids', COALESCE(actual.early_ids, 0), expected.ids),
    ('first_day_plus_later_purchasers',
      COALESCE(actual.first_day_purchasers + actual.later_purchasers, 0), expected.purchasers),
    ('first_day_segment_partition',
      COALESCE(actual.first_day_purchasers + actual.later_purchasers
        + actual.early_comparison_nonpurchasers, 0), expected.ids),
    ('early_purchase_counts_exceeding_full', COALESCE(actual.impossible_purchase_counts, -1), 0)
  ]) AS v
),
coverage AS (
  SELECT
    CASE WHEN GROUPING(eligible.acquisition_month) = 1 THEN 'all_months'
      ELSE eligible.acquisition_month END AS acquisition_month,
    COUNT(*) AS eligible_ids,
    SUM(untimed_export_events) AS untimed_export_events,
    SUM(untimed_export_purchases) AS untimed_export_purchases
  FROM eligible
  GROUP BY GROUPING SETS ((eligible.acquisition_month), ())
)
SELECT
  'behaviour' AS section, behaviour_window, acquisition_month, segment, metric,
  eligible_ids, metric_total, ids_with_metric, mean_per_id, approximate_median_per_id,
  share_of_ids_with_metric, CAST(NULL AS INT64) AS expected_count,
  CAST(NULL AS BOOL) AS check_passed
FROM behaviour
UNION ALL
SELECT 'coverage', 'source_export', acquisition_month, 'eligible_cohort', m.metric,
  eligible_ids, m.metric_total, CAST(NULL AS INT64), CAST(NULL AS FLOAT64),
  CAST(NULL AS INT64), CAST(NULL AS FLOAT64), CAST(NULL AS INT64), CAST(NULL AS BOOL)
FROM coverage
CROSS JOIN UNNEST([
  STRUCT('untimed_events_unassignable_to_window' AS metric, untimed_export_events AS metric_total),
  ('untimed_purchase_events_unassignable_to_window', untimed_export_purchases)
]) AS m
UNION ALL
SELECT 'validation', CAST(NULL AS STRING), acquisition_month, 'eligible_cohort', metric,
  CAST(NULL AS INT64), actual_count, CAST(NULL AS INT64), CAST(NULL AS FLOAT64),
  CAST(NULL AS INT64), CAST(NULL AS FLOAT64), expected_count, actual_count = expected_count
FROM validation
ORDER BY section, behaviour_window, acquisition_month, segment, metric;
