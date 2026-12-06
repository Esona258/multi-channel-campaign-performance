-- BigQuery Standard SQL (GoogleSQL)
-- Equal 14-day elapsed follow-up. This is a descriptive sensitivity analysis.
-- Coverage is provisionally bounded in UTC by [2020-11-02, 2021-01-31).
-- With the historical reporting zone unverified, reserve one export date at
-- each edge for potential local-date offsets. This does not establish perfect coverage.
-- Purchase timestamps must fall in [first touch, first touch + 14 elapsed days).
-- Original and alternative full-period labels are retrospective and can use later events.
-- Early labels use only the earliest observed session evidence inside the 14-day window.
-- The sample is obfuscated. Observed attribution is not verified original acquisition.
-- Recorded USD event values can include repeated transaction IDs and are not verified sales.
-- Unusable purchase timestamps are excluded. Unusable USD values remain missing.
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
    ecommerce.purchase_revenue_in_usd AS purchase_revenue_usd,
    event_params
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
cohort_windows AS (
  SELECT
    *,
    FORMAT_DATE('%Y-%m', DATE(TIMESTAMP_MICROS(earliest_first_touch), 'UTC')) AS acquisition_month,
    earliest_first_touch + 1209600000000 AS follow_up_end,
    CASE
      WHEN earliest_first_touch < UNIX_MICROS(TIMESTAMP '2020-11-02 00:00:00+00')
        THEN 'leading_utc_buffer'
      WHEN earliest_first_touch + 1209600000000 > UNIX_MICROS(TIMESTAMP '2021-01-31 00:00:00+00')
        THEN 'insufficient_follow_up'
      ELSE 'included'
    END AS window_status
  FROM category_input
),
included AS (
  SELECT * FROM cohort_windows WHERE window_status = 'included'
),
scoped_events AS (
  SELECT
    c.user_pseudo_id, scope, e.usable_event_timestamp, e.source, e.medium, e.event_params,
    -- Keep export rows separate during parameter expansion. This is not a time rank.
    ROW_NUMBER() OVER (PARTITION BY scope, c.user_pseudo_id) AS event_row
  FROM included AS c
  JOIN events AS e USING (user_pseudo_id)
  CROSS JOIN UNNEST(['early', 'full']) AS scope
  WHERE (scope = 'early' AND e.usable_event_timestamp >= c.earliest_first_touch
    AND e.usable_event_timestamp < c.follow_up_end)
    OR (scope = 'full' AND (c.source_status = 'conflicting' OR c.medium_status = 'conflicting'))
),
session_events AS (
  SELECT
    e.scope, e.user_pseudo_id, e.usable_event_timestamp, e.source, e.medium,
    IF(COUNT(DISTINCT param.value.int_value) = 1, MIN(param.value.int_value), NULL)
      AS ga_session_id
  FROM scoped_events AS e
  LEFT JOIN UNNEST(e.event_params) AS param ON param.key = 'ga_session_id'
  GROUP BY e.scope, e.user_pseudo_id, e.event_row, e.usable_event_timestamp, e.source, e.medium
),
sessions AS (
  SELECT
    scope, user_pseudo_id, ga_session_id,
    MIN(usable_event_timestamp) AS session_start,
    MIN(source) AS min_source, MAX(source) AS max_source,
    MIN(medium) AS min_medium, MAX(medium) AS max_medium,
    COUNTIF(source IS NOT NULL AND medium IS NOT NULL) > 0 AS has_complete_pair
  FROM session_events
  WHERE ga_session_id IS NOT NULL
  GROUP BY scope, user_pseudo_id, ga_session_id
),
session_order AS (
  SELECT
    *,
    session_start = MIN(session_start) OVER (PARTITION BY scope, user_pseudo_id) AS is_earliest
  FROM sessions
),
session_evidence AS (
  SELECT
    scope, user_pseudo_id,
    COUNTIF(session_start IS NULL) AS untimed_sessions,
    COUNTIF(is_earliest) AS earliest_session_count,
    COUNTIF(is_earliest AND has_complete_pair) AS sessions_with_complete_pair,
    MIN(IF(is_earliest, min_source, NULL)) AS min_source,
    MAX(IF(is_earliest, max_source, NULL)) AS max_source,
    MIN(IF(is_earliest, min_medium, NULL)) AS min_medium,
    MAX(IF(is_earliest, max_medium, NULL)) AS max_medium
  FROM session_order
  GROUP BY scope, user_pseudo_id
),
full_event_quality AS (
  SELECT
    user_pseudo_id,
    MIN(IF(source IS NOT NULL AND medium IS NOT NULL, usable_event_timestamp, NULL))
      AS first_complete_timestamp,
    COUNTIF(usable_event_timestamp IS NULL AND (source IS NOT NULL OR medium IS NOT NULL)) > 0
      AS has_untimed_attribution
  FROM session_events
  WHERE scope = 'full'
  GROUP BY user_pseudo_id
),
full_first_pair AS (
  SELECT
    e.user_pseudo_id,
    MIN(e.source) AS min_source, MAX(e.source) AS max_source,
    MIN(e.medium) AS min_medium, MAX(e.medium) AS max_medium
  FROM session_events AS e
  JOIN full_event_quality AS q
    ON e.user_pseudo_id = q.user_pseudo_id
    AND e.usable_event_timestamp = q.first_complete_timestamp
  WHERE e.scope = 'full'
  GROUP BY e.user_pseudo_id
),
full_reassignments AS (
  -- Same 03d decision: the earliest sessions must agree, contain the pair,
  -- and concur with the earliest timed complete pair, including tied partial rows.
  SELECT s.user_pseudo_id, s.min_source AS source, s.min_medium AS medium
  FROM session_evidence AS s
  JOIN full_event_quality AS q USING (user_pseudo_id)
  JOIN full_first_pair AS p USING (user_pseudo_id)
  WHERE s.scope = 'full'
    AND s.earliest_session_count > 0
    AND s.earliest_session_count = s.sessions_with_complete_pair
    AND s.untimed_sessions = 0 AND NOT q.has_untimed_attribution
    AND s.min_source = s.max_source AND s.min_medium = s.max_medium
    AND s.min_source NOT IN ('<Other>', '(data deleted)')
    AND s.min_medium NOT IN ('<Other>', '(data deleted)')
    AND p.min_source = p.max_source AND p.min_medium = p.max_medium
    AND s.min_source = p.min_source AND s.min_medium = p.min_medium
),
early_categories AS (
  -- Applied to every included ID, without using its full-period conflict status.
  -- For tied earliest sessions, require a complete pair in every tied session.
  SELECT
    user_pseudo_id,
    CASE
      WHEN min_source IS NULL OR min_medium IS NULL
        OR min_source <> max_source OR min_medium <> max_medium THEN 'pair_unresolved'
      WHEN sessions_with_complete_pair < earliest_session_count THEN 'pair_not_observed'
      ELSE 'pair_observed'
    END AS pair_status,
    CASE
      WHEN min_source IS NULL THEN 'missing'
      WHEN min_source <> max_source THEN 'conflicting'
      WHEN min_source IN ('<Other>', '(data deleted)') THEN 'unknown'
      ELSE 'recorded'
    END AS source_status,
    IF(min_source = max_source, min_source, NULL) AS source,
    CASE
      WHEN min_medium IS NULL THEN 'missing'
      WHEN min_medium <> max_medium THEN 'conflicting'
      WHEN min_medium IN ('<Other>', '(data deleted)') THEN 'unknown'
      ELSE 'recorded'
    END AS medium_status,
    IF(min_medium = max_medium, min_medium, NULL) AS medium
  FROM session_evidence
  WHERE scope = 'early'
),
purchases_per_id AS (
  SELECT
    c.user_pseudo_id,
    COUNT(*) AS purchase_events,
    SUM(CASE WHEN e.purchase_revenue_usd >= 0
      AND NOT IS_NAN(e.purchase_revenue_usd) AND NOT IS_INF(e.purchase_revenue_usd)
      THEN e.purchase_revenue_usd END) AS recorded_purchase_event_revenue_usd
  FROM included AS c
  JOIN events AS e USING (user_pseudo_id)
  WHERE e.event_name = 'purchase'
    AND e.usable_event_timestamp >= c.earliest_first_touch
    AND e.usable_event_timestamp < c.follow_up_end
  GROUP BY c.user_pseudo_id
),
outcomes_by_approach AS (
  SELECT
    c.user_pseudo_id,
    c.acquisition_month,
    approach,
    CASE
      WHEN approach = 'early_14_day' THEN STRUCT(
        COALESCE(e.pair_status, 'pair_unresolved') AS pair_status,
        COALESCE(e.source_status, 'missing') AS source_status,
        IF(e.pair_status = 'pair_not_observed', NULL, e.source) AS first_user_source,
        COALESCE(e.medium_status, 'missing') AS medium_status,
        IF(e.pair_status = 'pair_not_observed', NULL, e.medium) AS first_user_medium)
      WHEN approach = 'alternative_full_period' AND r.user_pseudo_id IS NOT NULL THEN STRUCT(
        'pair_observed' AS pair_status, 'recorded' AS source_status,
        r.source AS first_user_source, 'recorded' AS medium_status, r.medium AS first_user_medium)
      ELSE STRUCT(c.pair_status, c.source_status, c.first_user_source,
        c.medium_status, c.first_user_medium)
    END AS category,
    p.purchase_events,
    p.recorded_purchase_event_revenue_usd
  FROM included AS c
  LEFT JOIN full_reassignments AS r USING (user_pseudo_id)
  LEFT JOIN early_categories AS e USING (user_pseudo_id)
  LEFT JOIN purchases_per_id AS p USING (user_pseudo_id)
  CROSS JOIN UNNEST(['original_full_period', 'alternative_full_period', 'early_14_day']) AS approach
),
aggregated AS (
  SELECT
    IF(GROUPING(category) = 1, 'reconciliation', 'category') AS row_type,
    COALESCE(acquisition_month, 'all_months') AS cohort_month,
    approach,
    category,
    COUNT(*) AS acquired_ids,
    COUNT(DISTINCT user_pseudo_id) AS distinct_acquired_ids,
    COUNTIF(purchase_events > 0) AS observed_purchasers,
    COALESCE(SUM(purchase_events), 0) AS purchase_events,
    SUM(recorded_purchase_event_revenue_usd) AS recorded_purchase_event_revenue_usd
  FROM outcomes_by_approach
  GROUP BY GROUPING SETS (
    (approach), (approach, acquisition_month),
    (approach, category), (approach, acquisition_month, category)
  )
),
reference AS (
  -- Establish coverage and outcome totals independently of all attribution labels.
  SELECT
    COALESCE(c.acquisition_month, 'all_months') AS cohort_month,
    COUNT(*) AS phase_1_acquired_ids,
    COUNTIF(c.window_status = 'included') AS included_acquired_ids,
    COUNTIF(c.window_status <> 'included') AS excluded_acquired_ids,
    COUNTIF(c.window_status = 'leading_utc_buffer') AS excluded_leading_utc_buffer_ids,
    COUNTIF(c.window_status = 'insufficient_follow_up') AS excluded_insufficient_follow_up_ids,
    COUNTIF(p.purchase_events > 0) AS expected_14_day_purchasers,
    COALESCE(SUM(p.purchase_events), 0) AS expected_14_day_purchase_events,
    SUM(p.recorded_purchase_event_revenue_usd) AS expected_14_day_recorded_usd
  FROM cohort_windows AS c
  LEFT JOIN purchases_per_id AS p USING (user_pseudo_id)
  GROUP BY GROUPING SETS ((), (c.acquisition_month))
),
approach_audit AS (
  SELECT
    a.cohort_month,
    COUNT(*) = 3 AND COUNT(DISTINCT a.approach) = 3 AND LOGICAL_AND(
      a.acquired_ids = r.included_acquired_ids
      AND a.distinct_acquired_ids = r.included_acquired_ids
      AND a.observed_purchasers = r.expected_14_day_purchasers
      AND a.purchase_events = r.expected_14_day_purchase_events
      AND (ROUND(a.recorded_purchase_event_revenue_usd, 2)
        IS NOT DISTINCT FROM ROUND(r.expected_14_day_recorded_usd, 2))
    ) AS all_approaches_reconcile
  FROM aggregated AS a
  JOIN reference AS r USING (cohort_month)
  WHERE a.row_type = 'reconciliation'
  GROUP BY a.cohort_month
)
SELECT
  a.row_type, r.cohort_month, a.approach,
  a.category[OFFSET(0)] AS pair_status,
  a.category[OFFSET(1)] AS source_status,
  a.category[OFFSET(2)] AS first_user_source,
  a.category[OFFSET(3)] AS medium_status,
  a.category[OFFSET(4)] AS first_user_medium,
  COALESCE(a.acquired_ids, 0) AS acquired_ids,
  COALESCE(a.observed_purchasers, 0) AS observed_purchasers,
  100 * SAFE_DIVIDE(a.observed_purchasers, a.acquired_ids) AS observed_14_day_purchaser_rate_pct,
  COALESCE(a.purchase_events, 0) AS purchase_events,
  a.recorded_purchase_event_revenue_usd,
  SAFE_DIVIDE(a.recorded_purchase_event_revenue_usd, a.acquired_ids) AS recorded_usd_per_acquired_id,
  SAFE_DIVIDE(a.recorded_purchase_event_revenue_usd, a.observed_purchasers)
    AS recorded_usd_per_observed_purchaser,
  r.* EXCEPT (cohort_month),
  r.phase_1_acquired_ids = r.included_acquired_ids + r.excluded_acquired_ids
    AND r.excluded_acquired_ids = r.excluded_leading_utc_buffer_ids
      + r.excluded_insufficient_follow_up_ids
    AND (r.cohort_month <> 'all_months' OR r.phase_1_acquired_ids = 257301)
    AS coverage_counts_reconcile,
  IF(a.row_type = 'reconciliation', COALESCE(audit.all_approaches_reconcile, FALSE), NULL)
    AS all_approaches_reconcile
FROM reference AS r
JOIN aggregated AS a ON r.cohort_month = a.cohort_month
LEFT JOIN approach_audit AS audit ON r.cohort_month = audit.cohort_month
ORDER BY r.cohort_month, a.approach, a.row_type, acquired_ids DESC,
  source_status, first_user_source, medium_status, first_user_medium, pair_status;
