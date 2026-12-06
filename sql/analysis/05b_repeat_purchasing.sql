-- GoogleSQL. Export the final SELECT to data/analysis/05b_repeat_purchasing.csv.
-- Same 14-day elapsed cohort as 03e, 04c and 05a. Purchases are recorded events.
-- Transaction sensitivity retains one ID per owner and excludes IDs shared
-- across observed pseudonymous owners anywhere in the comparable cohort.
-- Timing uses the first two retained transaction IDs by first occurrence.
-- Report a gap only if both first-occurrence timestamps are unique for that owner
-- and every occurrence of the first ID precedes the second ID's first occurrence.
CREATE TEMP TABLE events AS
SELECT
  user_pseudo_id,
  IF(user_first_touch_timestamp BETWEEN 1 AND 253402300799999999,
    user_first_touch_timestamp, NULL) AS first_touch,
  IF(event_timestamp BETWEEN 1 AND 253402300799999999, event_timestamp, NULL) AS ts,
  event_name,
  TRIM(ecommerce.transaction_id) AS transaction_id,
  ecommerce.purchase_revenue_in_usd AS recorded_usd
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
  AND user_pseudo_id IS NOT NULL;

CREATE TEMP TABLE eligible AS
WITH first_touches AS (
  SELECT user_pseudo_id, MIN(first_touch) AS first_touch,
    MAX(first_touch) AS latest_first_touch, MIN(ts) AS earliest_event,
    COUNTIF(event_name = 'purchase' AND ts IS NULL) AS untimed_source_purchase_events
  FROM events
  GROUP BY user_pseudo_id
)
SELECT user_pseudo_id, first_touch, untimed_source_purchase_events,
  FORMAT_DATE('%Y-%m', DATE(TIMESTAMP_MICROS(first_touch), 'UTC')) AS acquisition_month
FROM first_touches
WHERE first_touch = latest_first_touch AND first_touch <= earliest_event
  AND first_touch >= UNIX_MICROS(TIMESTAMP '2020-11-02 00:00:00+00')
  AND first_touch + 1209600000000 <= UNIX_MICROS(TIMESTAMP '2021-01-31 00:00:00+00');

CREATE TEMP TABLE purchases AS
SELECT
  c.user_pseudo_id, c.acquisition_month, e.ts, e.ts - c.first_touch AS elapsed_us,
  CASE
    WHEN e.transaction_id IS NULL THEN 'missing'
    WHEN e.transaction_id = '' THEN 'blank'
    WHEN LOWER(e.transaction_id) IN ('(not set)', '(unknown)', 'unknown', 'n/a') THEN 'placeholder'
    ELSE 'usable'
  END AS transaction_status,
  IF(LOWER(e.transaction_id) NOT IN ('', '(not set)', '(unknown)', 'unknown', 'n/a'),
    e.transaction_id, NULL) AS usable_transaction_id,
  IF(e.recorded_usd >= 0 AND NOT IS_NAN(e.recorded_usd) AND NOT IS_INF(e.recorded_usd),
    e.recorded_usd, NULL) AS usable_usd
FROM eligible AS c
JOIN events AS e USING (user_pseudo_id)
WHERE e.event_name = 'purchase'
  AND e.ts >= c.first_touch AND e.ts < c.first_touch + 1209600000000;

WITH transaction_profile AS (
  SELECT usable_transaction_id,
    COUNT(*) AS occurrences,
    COUNT(DISTINCT user_pseudo_id) AS owners,
    COUNT(DISTINCT usable_usd) AS distinct_usable_amounts
  FROM purchases
  WHERE usable_transaction_id IS NOT NULL
  GROUP BY usable_transaction_id
),
owner_transactions AS (
  SELECT p.user_pseudo_id, p.usable_transaction_id,
    MIN(p.ts) AS first_ts, MAX(p.ts) AS last_ts
  FROM purchases AS p
  JOIN transaction_profile AS t USING (usable_transaction_id)
  WHERE t.owners = 1
  GROUP BY p.user_pseudo_id, p.usable_transaction_id
),
ranked_transactions AS (
  SELECT *,
    DENSE_RANK() OVER (PARTITION BY user_pseudo_id ORDER BY first_ts) AS start_rank,
    COUNT(*) OVER (PARTITION BY user_pseudo_id, first_ts) AS ids_at_start
  FROM owner_transactions
),
timing AS (
  SELECT user_pseudo_id, COUNT(*) AS owner_only_ids,
    IF(COUNTIF(start_rank = 1 AND ids_at_start = 1) = 1
      AND COUNTIF(start_rank = 2 AND ids_at_start = 1) = 1
      AND MAX(IF(start_rank = 1, last_ts, NULL)) < MIN(IF(start_rank = 2, first_ts, NULL)),
      MIN(IF(start_rank = 2, first_ts, NULL)) - MIN(IF(start_rank = 1, first_ts, NULL)),
      NULL) AS reliable_gap_us
  FROM ranked_transactions
  GROUP BY user_pseudo_id
),
purchase_by_id AS (
  SELECT user_pseudo_id,
    COUNT(*) AS purchase_events,
    COUNTIF(elapsed_us < 86400000000) AS first_day_events,
    COUNTIF(elapsed_us >= 86400000000) AS subsequent_events,
    COUNT(DISTINCT ts) AS distinct_purchase_timestamps,
    COUNT(DISTINCT usable_transaction_id) AS distinct_usable_ids
  FROM purchases
  GROUP BY user_pseudo_id
),
cohort AS (
  SELECT reporting_month AS acquisition_month,
    COUNT(*) AS eligible_ids,
    COUNTIF(p.purchase_events > 0) AS purchasers,
    COUNTIF(p.first_day_events > 0) AS first_day_purchasers,
    COUNTIF(p.first_day_events = 0 AND p.subsequent_events > 0) AS subsequent_only_purchasers,
    COUNTIF(p.purchase_events >= 2) AS multiple_events,
    COUNTIF(p.first_day_events >= 2) AS multiple_first_day_events,
    COUNTIF(p.first_day_events > 0 AND p.subsequent_events > 0) AS day_zero_and_subsequent,
    COUNTIF(p.subsequent_events >= 2 AND p.first_day_events = 0) AS multiple_events_subsequent_only,
    COUNTIF(p.purchase_events > p.distinct_purchase_timestamps) AS purchasers_with_timestamp_ties,
    COUNTIF(p.purchase_events >= 2 AND p.distinct_purchase_timestamps = 1) AS repeat_events_tied_only,
    COUNTIF(p.distinct_usable_ids >= 1) AS purchasers_with_usable_id,
    COUNTIF(p.distinct_usable_ids >= 2) AS multiple_usable_ids,
    COUNTIF(t.owner_only_ids >= 1) AS purchasers_with_owner_only_id,
    COUNTIF(t.owner_only_ids >= 2) AS multiple_owner_only_ids,
    COUNT(t.reliable_gap_us) AS purchasers_with_reliable_gap,
    SUM(t.reliable_gap_us) AS total_gap_us,
    APPROX_QUANTILES(t.reliable_gap_us, 2 IGNORE NULLS)[SAFE_OFFSET(1)] AS median_gap_us,
    COUNTIF(t.reliable_gap_us IS NOT NULL AND (t.owner_only_ids < 2 OR t.reliable_gap_us <= 0))
      AS invalid_gap_ids,
    SUM(c.untimed_source_purchase_events) AS untimed_source_purchase_events
  FROM eligible AS c
  LEFT JOIN purchase_by_id AS p USING (user_pseudo_id)
  LEFT JOIN timing AS t USING (user_pseudo_id)
  CROSS JOIN UNNEST([c.acquisition_month, 'all_months']) AS reporting_month
  GROUP BY reporting_month
),
quality AS (
  SELECT reporting_month AS acquisition_month,
    COUNT(*) AS purchase_events,
    COUNTIF(transaction_status = 'usable') AS usable_events,
    COUNTIF(transaction_status = 'missing') AS missing_events,
    COUNTIF(transaction_status = 'blank') AS blank_events,
    COUNTIF(transaction_status = 'placeholder') AS placeholder_events,
    COUNT(DISTINCT p.usable_transaction_id) AS distinct_ids,
    COUNT(DISTINCT IF(t.occurrences > 1, p.usable_transaction_id, NULL)) AS repeated_ids,
    COUNTIF(t.occurrences > 1) AS events_on_repeated_ids,
    COUNT(DISTINCT IF(t.owners > 1, p.usable_transaction_id, NULL)) AS shared_ids,
    COUNTIF(t.owners > 1) AS events_on_shared_ids,
    COUNT(DISTINCT IF(t.distinct_usable_amounts > 1, p.usable_transaction_id, NULL)) AS conflicting_usd_ids
  FROM purchases AS p
  LEFT JOIN transaction_profile AS t USING (usable_transaction_id)
  CROSS JOIN UNNEST([p.acquisition_month, 'all_months']) AS reporting_month
  GROUP BY reporting_month
),
controls AS (
  SELECT * FROM UNNEST([
    STRUCT('2020-11' AS acquisition_month, 69790 AS ids, 1011 AS purchasers,
      1347 AS purchase_events, 759 AS first_day_purchasers),
    ('2020-12', 96758, 1354, 1635, 1002),
    ('2021-01', 47552, 290, 329, 225),
    ('all_months', 214100, 2655, 3311, 1986)
  ])
),
validation AS (
  SELECT x.acquisition_month, v.*
  FROM controls AS x
  LEFT JOIN cohort AS c USING (acquisition_month)
  LEFT JOIN quality AS q USING (acquisition_month)
  CROSS JOIN UNNEST([
    STRUCT('eligible_ids_03e' AS metric, c.eligible_ids AS metric_count, x.ids AS expected_count),
    ('purchasers_03e', c.purchasers, x.purchasers),
    ('purchase_events_03e', q.purchase_events, x.purchase_events),
    ('first_day_purchasers_04c', c.first_day_purchasers, x.first_day_purchasers),
    ('untimed_source_purchases_04c', c.untimed_source_purchase_events, 0),
    ('purchase_timing_partition', c.first_day_purchasers + c.subsequent_only_purchasers, x.purchasers),
    ('transaction_status_partition', q.usable_events + q.missing_events + q.blank_events
      + q.placeholder_events, x.purchase_events),
    ('repeat_counts_ordered',
      IF(c.multiple_events >= c.multiple_usable_ids
        AND c.multiple_usable_ids >= c.multiple_owner_only_ids
        AND c.multiple_owner_only_ids >= c.purchasers_with_reliable_gap, 1, 0), 1),
    ('invalid_timing_gaps', c.invalid_gap_ids, 0)
  ]) AS v
  UNION ALL
  SELECT q.acquisition_month, v.*
  FROM quality AS q
  CROSS JOIN UNNEST([
    STRUCT('usable_events_03f' AS metric, q.usable_events AS metric_count, 2942 AS expected_count),
    ('missing_events_03f', q.missing_events, 4),
    ('blank_events_03f', q.blank_events, 0),
    ('placeholder_events_03f', q.placeholder_events, 365),
    ('distinct_usable_ids_03f', q.distinct_ids, 2714),
    ('repeated_ids_03f', q.repeated_ids, 222),
    ('shared_ids_03f', q.shared_ids, 6),
    ('conflicting_usd_ids_03f', q.conflicting_usd_ids, 6)
  ]) AS v
  WHERE q.acquisition_month = 'all_months'
),
metrics AS (
  SELECT c.acquisition_month, m.*
  FROM cohort AS c JOIN quality AS q USING (acquisition_month)
  CROSS JOIN UNNEST([
    STRUCT('cohort' AS section, 'eligible_ids' AS metric, c.eligible_ids AS metric_count,
      CAST(NULL AS INT64) AS denominator, CAST(NULL AS STRING) AS denominator_basis),
    ('cohort', 'observed_purchasers', c.purchasers, c.eligible_ids, 'eligible_ids'),
    ('cohort', 'first_day_purchasers', c.first_day_purchasers, c.purchasers, 'observed_purchasers'),
    ('cohort', 'subsequent_only_purchasers', c.subsequent_only_purchasers, c.purchasers, 'observed_purchasers'),
    ('events', 'purchase_events', q.purchase_events, CAST(NULL AS INT64), CAST(NULL AS STRING)),
    ('events', 'purchasers_with_multiple_events', c.multiple_events, c.purchasers, 'observed_purchasers'),
    ('events', 'purchasers_with_multiple_first_day_events', c.multiple_first_day_events, c.purchasers, 'observed_purchasers'),
    ('events', 'first_day_purchasers_with_subsequent_event', c.day_zero_and_subsequent,
      c.first_day_purchasers, 'first_day_purchasers'),
    ('events', 'subsequent_only_purchasers_with_multiple_events', c.multiple_events_subsequent_only,
      c.subsequent_only_purchasers, 'subsequent_only_purchasers'),
    ('events', 'purchasers_with_purchase_timestamp_ties', c.purchasers_with_timestamp_ties,
      c.purchasers, 'observed_purchasers'),
    ('events', 'purchasers_with_multiple_events_at_a_single_timestamp', c.repeat_events_tied_only,
      c.purchasers, 'observed_purchasers'),
    ('transaction_quality', 'usable_id_events', q.usable_events, q.purchase_events, 'purchase_events'),
    ('transaction_quality', 'missing_id_events', q.missing_events, q.purchase_events, 'purchase_events'),
    ('transaction_quality', 'blank_id_events', q.blank_events, q.purchase_events, 'purchase_events'),
    ('transaction_quality', 'placeholder_id_events', q.placeholder_events, q.purchase_events, 'purchase_events'),
    ('transaction_quality', 'distinct_usable_ids', q.distinct_ids, CAST(NULL AS INT64), CAST(NULL AS STRING)),
    ('transaction_quality', 'repeated_ids', q.repeated_ids, q.distinct_ids, 'distinct_usable_ids'),
    ('transaction_quality', 'events_on_repeated_ids', q.events_on_repeated_ids, q.purchase_events, 'purchase_events'),
    ('transaction_quality', 'shared_ids', q.shared_ids, q.distinct_ids, 'distinct_usable_ids'),
    ('transaction_quality', 'events_on_shared_ids', q.events_on_shared_ids, q.purchase_events, 'purchase_events'),
    ('transaction_quality', 'ids_with_conflicting_usable_usd', q.conflicting_usd_ids, q.distinct_ids, 'distinct_usable_ids'),
    ('transaction_quality', 'untimed_source_purchase_events', c.untimed_source_purchase_events,
      CAST(NULL AS INT64), CAST(NULL AS STRING)),
    ('transaction_repeat', 'purchasers_with_any_usable_id', c.purchasers_with_usable_id, c.purchasers, 'observed_purchasers'),
    ('transaction_repeat', 'purchasers_with_multiple_usable_ids', c.multiple_usable_ids, c.purchasers, 'observed_purchasers'),
    ('restricted_repeat', 'purchasers_with_any_single_owner_id', c.purchasers_with_owner_only_id,
      c.purchasers, 'observed_purchasers'),
    ('restricted_repeat', 'purchasers_with_multiple_single_owner_ids', c.multiple_owner_only_ids,
      c.purchasers, 'observed_purchasers'),
    ('timing', 'purchasers_with_reliable_gap', c.purchasers_with_reliable_gap,
      c.multiple_owner_only_ids, 'purchasers_with_multiple_single_owner_ids'),
    ('timing', 'purchasers_excluded_from_gap', c.multiple_owner_only_ids - c.purchasers_with_reliable_gap,
      c.multiple_owner_only_ids, 'purchasers_with_multiple_single_owner_ids')
  ]) AS m
)
SELECT section, acquisition_month, metric, metric_count, denominator, denominator_basis,
  SAFE_DIVIDE(metric_count, denominator) AS value,
  CAST(NULL AS INT64) AS expected_count, CAST(NULL AS BOOL) AS check_passed
FROM metrics
UNION ALL
SELECT 'timing', acquisition_month, m.metric, CAST(NULL AS INT64), purchasers_with_reliable_gap,
  'purchasers_with_reliable_gap', m.value, CAST(NULL AS INT64), CAST(NULL AS BOOL)
FROM cohort
CROSS JOIN UNNEST([
  STRUCT('mean_gap_hours_first_two_single_owner_ids' AS metric,
    SAFE_DIVIDE(SAFE_DIVIDE(total_gap_us, purchasers_with_reliable_gap), 3600000000) AS value),
  ('approx_median_gap_hours_first_two_single_owner_ids', SAFE_DIVIDE(median_gap_us, 3600000000))
]) AS m
UNION ALL
SELECT 'validation', acquisition_month, metric, metric_count, CAST(NULL AS INT64),
  CAST(NULL AS STRING), CAST(NULL AS FLOAT64), expected_count,
  COALESCE(metric_count = expected_count, FALSE)
FROM validation
ORDER BY acquisition_month, section, metric;
