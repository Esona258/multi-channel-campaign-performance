-- BigQuery Standard SQL (GoogleSQL)
-- Descriptive transaction quality by acquisition label. Full-period original/alternative
-- use 03a/03d outcomes. Early attribution uses the exact 03e 14-day cohort and cutoff.
-- Full-period labels are retrospective, with unequal follow-up. UTC remains provisional.
-- Obfuscation and tracking can affect both identifiers and recorded USD amounts.
-- Repeated IDs indicate repeated export purchase events, not confirmed duplicate sales.
-- Category repeat counts flag IDs repeated anywhere in the same approach and are
-- nonadditive across categories. Excess occurrences use the current output row's grain.
-- Sensitivity requires one owner, one identifiable recorded category and a single
-- usable USD value on every event for the transaction. The approved event sum is retained.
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
    TRIM(ecommerce.transaction_id) AS transaction_id,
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
scoped_events AS (
  SELECT
    c.user_pseudo_id, scope, e.usable_event_timestamp, e.source, e.medium, e.event_params,
    -- Keep export rows separate during parameter expansion. This is not a time rank.
    ROW_NUMBER() OVER (PARTITION BY scope, c.user_pseudo_id) AS event_row
  FROM cohort_windows AS c
  JOIN events AS e USING (user_pseudo_id)
  CROSS JOIN UNNEST(['early', 'full']) AS scope
  WHERE (scope = 'early' AND c.window_status = 'included'
    AND e.usable_event_timestamp >= c.earliest_first_touch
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
cohort_labels AS (
  SELECT
    c.user_pseudo_id, c.earliest_first_touch, c.follow_up_end, approach,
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
    END AS category
  FROM cohort_windows AS c
  LEFT JOIN full_reassignments AS r USING (user_pseudo_id)
  LEFT JOIN early_categories AS e USING (user_pseudo_id)
  CROSS JOIN UNNEST(['original_full_period', 'alternative_full_period', 'early_14_day']) AS approach
  WHERE approach <> 'early_14_day' OR c.window_status = 'included'
),
purchase_events AS (
  SELECT user_pseudo_id, usable_event_timestamp, transaction_id, purchase_revenue_usd
  FROM events
  WHERE event_name = 'purchase'
),
purchase_quality AS (
  SELECT
    c.approach, c.category, c.user_pseudo_id,
    CASE
      WHEN p.user_pseudo_id IS NULL THEN 'no_purchase'
      WHEN p.transaction_id IS NULL THEN 'missing'
      WHEN p.transaction_id = '' THEN 'blank'
      WHEN LOWER(p.transaction_id) IN ('(not set)', '(unknown)', 'unknown', 'n/a')
        THEN 'placeholder'
      ELSE 'usable'
    END AS transaction_status,
    CASE WHEN LOWER(p.transaction_id) NOT IN ('', '(not set)', '(unknown)', 'unknown', 'n/a')
      THEN p.transaction_id END AS usable_transaction_id,
    p.purchase_revenue_usd,
    CASE WHEN p.purchase_revenue_usd >= 0
      AND NOT IS_NAN(p.purchase_revenue_usd) AND NOT IS_INF(p.purchase_revenue_usd)
      THEN p.purchase_revenue_usd END AS usable_usd
  FROM cohort_labels AS c
  LEFT JOIN purchase_events AS p
    ON p.user_pseudo_id = c.user_pseudo_id
    AND p.usable_event_timestamp >= c.earliest_first_touch
    AND (c.approach <> 'early_14_day' OR p.usable_event_timestamp < c.follow_up_end)
),
transaction_profile AS (
  SELECT
    approach, usable_transaction_id,
    COUNT(*) AS occurrences,
    COUNT(DISTINCT user_pseudo_id) AS owners,
    COUNT(DISTINCT TO_JSON_STRING(category)) AS categories,
    COUNT(DISTINCT usable_usd) AS usable_value_count,
    COUNT(usable_usd) AS usable_revenue_events,
    COUNTIF(category[OFFSET(0)] = 'pair_observed' AND category[OFFSET(1)] = 'recorded'
      AND category[OFFSET(3)] = 'recorded') = COUNT(*) AS identifiable
  FROM purchase_quality
  WHERE usable_transaction_id IS NOT NULL
  GROUP BY approach, usable_transaction_id
),
annotated AS (
  SELECT
    q.*,
    t.occurrences, t.owners, t.categories, t.usable_value_count, t.usable_revenue_events,
    COALESCE(t.owners = 1 AND t.categories = 1 AND t.identifiable
      AND t.usable_value_count = 1 AND t.usable_revenue_events = t.occurrences, FALSE)
      AS sensitivity_eligible,
    -- Only eligible transactions contribute through this marker. All their rows
    -- have identical usable USD, owner and category, so no conflicting value is picked.
    ROW_NUMBER() OVER (PARTITION BY q.approach, q.usable_transaction_id,
      IF(q.usable_transaction_id IS NULL, q.user_pseudo_id, NULL))
      AS transaction_event_number
  FROM purchase_quality AS q
  LEFT JOIN transaction_profile AS t USING (approach, usable_transaction_id)
),
quality AS (
  SELECT
    IF(GROUPING(category) = 1, 'reconciliation', 'category') AS row_type,
    approach, category,
    COUNT(DISTINCT user_pseudo_id) AS acquired_ids,
    COUNT(DISTINCT IF(transaction_status <> 'no_purchase', user_pseudo_id, NULL))
      AS observed_purchasers,
    COUNTIF(transaction_status <> 'no_purchase') AS purchase_events,
    COUNTIF(transaction_status = 'usable') AS usable_transaction_id_events,
    COUNTIF(transaction_status = 'missing') AS missing_transaction_id_events,
    COUNTIF(transaction_status = 'blank') AS blank_transaction_id_events,
    COUNTIF(transaction_status = 'placeholder') AS placeholder_transaction_id_events,
    COUNT(DISTINCT usable_transaction_id) AS distinct_usable_transaction_ids,
    COUNT(DISTINCT IF(occurrences > 1, usable_transaction_id, NULL)) AS repeated_transaction_ids,
    COUNTIF(transaction_status = 'usable') - COUNT(DISTINCT usable_transaction_id)
      AS excess_purchase_event_occurrences,
    COUNTIF(occurrences > 1) AS purchase_events_with_repeated_usable_id,
    COUNT(DISTINCT IF(owners > 1, usable_transaction_id, NULL)) AS repeated_ids_across_owners,
    COUNT(DISTINCT IF(categories > 1, usable_transaction_id, NULL)) AS repeated_ids_across_categories,
    COUNT(DISTINCT IF(occurrences > 1 AND usable_value_count = 1
      AND usable_revenue_events = occurrences, usable_transaction_id, NULL))
      AS repeated_ids_with_consistent_usable_usd,
    COUNT(DISTINCT IF(occurrences > 1 AND usable_value_count > 1, usable_transaction_id, NULL))
      AS repeated_ids_with_conflicting_usable_usd,
    COUNT(DISTINCT IF(occurrences > 1 AND usable_revenue_events < occurrences,
      usable_transaction_id, NULL)) AS repeated_ids_with_incomplete_usable_usd,
    COUNTIF(transaction_status <> 'no_purchase' AND purchase_revenue_usd IS NULL)
      AS missing_usd_events,
    COUNTIF(purchase_revenue_usd IS NOT NULL AND usable_usd IS NULL) AS invalid_usd_events,
    COUNTIF(usable_usd = 0) AS zero_usd_events,
    COUNT(usable_usd) AS usable_usd_events,
    SUM(usable_usd) AS recorded_purchase_event_revenue_usd,
    SUM(IF(transaction_status IN ('missing', 'blank', 'placeholder'), usable_usd, NULL))
      AS recorded_usd_with_unusable_transaction_id,
    SUM(IF(occurrences > 1, usable_usd, NULL)) AS recorded_usd_with_repeated_transaction_id,
    SUM(IF(usable_transaction_id IS NOT NULL AND NOT sensitivity_eligible, usable_usd, NULL))
      AS recorded_usd_with_ambiguous_usable_transaction_id,
    SUM(IF(sensitivity_eligible, usable_usd, NULL)) AS recorded_usd_eligible_for_sensitivity,
    COUNTIF(sensitivity_eligible AND transaction_event_number = 1) AS sensitivity_transaction_ids,
    SUM(IF(sensitivity_eligible AND transaction_event_number = 1, usable_usd, NULL))
      AS exploratory_one_value_per_transaction_usd
  FROM annotated
  GROUP BY GROUPING SETS ((approach), (approach, category))
),
approved_totals AS (
  SELECT *
  FROM UNNEST(ARRAY<STRUCT<
    approach STRING, acquired_ids INT64, purchasers INT64, purchase_events INT64, revenue_usd INT64
  >>[
    ('original_full_period', 257301, 3509, 4407, 274711),
    ('alternative_full_period', 257301, 3509, 4407, 274711),
    ('early_14_day', 214100, 2655, 3311, 213221)
  ])
)
SELECT
  q.row_type, q.approach,
  q.category[OFFSET(0)] AS pair_status,
  q.category[OFFSET(1)] AS source_status,
  q.category[OFFSET(2)] AS first_user_source,
  q.category[OFFSET(3)] AS medium_status,
  q.category[OFFSET(4)] AS first_user_medium,
  q.* EXCEPT (row_type, approach, category),
  100 * SAFE_DIVIDE(q.usable_transaction_id_events, q.purchase_events) AS usable_transaction_id_pct,
  100 * SAFE_DIVIDE(q.purchase_events_with_repeated_usable_id, q.purchase_events)
    AS purchase_events_with_repeated_usable_id_pct,
  100 * SAFE_DIVIDE(q.usable_usd_events, q.purchase_events) AS usable_usd_pct,
  100 * SAFE_DIVIDE(q.zero_usd_events, q.purchase_events) AS zero_usd_pct,
  q.purchase_events = q.usable_transaction_id_events + q.missing_transaction_id_events
    + q.blank_transaction_id_events + q.placeholder_transaction_id_events AS transaction_counts_reconcile,
  q.purchase_events = q.usable_usd_events + q.missing_usd_events + q.invalid_usd_events
    AND q.zero_usd_events <= q.usable_usd_events AS revenue_counts_reconcile,
  ROUND(COALESCE(q.recorded_purchase_event_revenue_usd, 0), 2) = ROUND(
    COALESCE(q.recorded_usd_with_unusable_transaction_id, 0)
    + COALESCE(q.recorded_usd_with_ambiguous_usable_transaction_id, 0)
    + COALESCE(q.recorded_usd_eligible_for_sensitivity, 0), 2) AS sensitivity_revenue_partition_reconciles,
  IF(q.row_type = 'reconciliation',
    q.acquired_ids = a.acquired_ids AND q.observed_purchasers = a.purchasers
      AND q.purchase_events = a.purchase_events
      AND ROUND(q.recorded_purchase_event_revenue_usd, 2) = a.revenue_usd,
    NULL) AS approved_outcome_totals_reconcile,
  IF(q.row_type = 'reconciliation' AND q.approach <> 'early_14_day',
    q.distinct_usable_transaction_ids = 3529
      AND q.missing_transaction_id_events + q.blank_transaction_id_events
        + q.placeholder_transaction_id_events = 622
      AND q.zero_usd_events = 380 AND q.missing_usd_events = 0 AND q.invalid_usd_events = 0,
    NULL) AS full_period_quality_totals_match_03a
FROM quality AS q
JOIN approved_totals AS a USING (approach)
ORDER BY q.approach, q.row_type, q.purchase_events DESC,
  source_status, first_user_source, medium_status, first_user_medium, pair_status;
