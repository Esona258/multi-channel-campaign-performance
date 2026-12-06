-- BigQuery Standard SQL (GoogleSQL)
-- Sensitivity analysis only. The 02a classification remains approved.
-- Later acquisitions have less follow-up through the last export. Comparisons
-- are descriptive and do not establish causal effects or equal-follow-up rates.
-- The sample is obfuscated. Earliest observed attribution is not verified original acquisition.
-- 03a purchase events are retained at event grain, including repeated transaction IDs.
-- Transaction IDs can be missing or repeated. Recorded USD event values are not verified sales.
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
conflicting_ids AS (
  SELECT *
  FROM category_input
  WHERE source_status = 'conflicting' OR medium_status = 'conflicting'
),
numbered_conflict_events AS (
  SELECT
    e.user_pseudo_id, e.usable_event_timestamp, e.source, e.medium, e.event_params,
    -- This number keeps export rows separate during parameter expansion.
    -- It is never used to order attribution evidence.
    ROW_NUMBER() OVER (PARTITION BY e.user_pseudo_id) AS event_row
  FROM events AS e
  JOIN conflicting_ids USING (user_pseudo_id)
),
conflict_events AS (
  SELECT
    e.user_pseudo_id, e.usable_event_timestamp, e.source, e.medium,
    IF(COUNT(DISTINCT param.value.int_value) = 1, MIN(param.value.int_value), NULL)
      AS ga_session_id
  FROM numbered_conflict_events AS e
  LEFT JOIN UNNEST(e.event_params) AS param ON param.key = 'ga_session_id'
  GROUP BY e.user_pseudo_id, e.event_row, e.usable_event_timestamp, e.source, e.medium
),
sessions AS (
  SELECT
    user_pseudo_id, ga_session_id,
    MIN(usable_event_timestamp) AS session_start,
    MIN(source) AS min_source, MAX(source) AS max_source,
    MIN(medium) AS min_medium, MAX(medium) AS max_medium,
    COUNTIF(source IS NOT NULL AND medium IS NOT NULL) > 0 AS has_complete_pair
  FROM conflict_events
  WHERE ga_session_id IS NOT NULL
  GROUP BY user_pseudo_id, ga_session_id
),
session_order AS (
  SELECT
    *,
    session_start = MIN(session_start) OVER (PARTITION BY user_pseudo_id) AS is_earliest
  FROM sessions
),
session_evidence AS (
  SELECT
    user_pseudo_id,
    COUNTIF(session_start IS NULL) AS untimed_sessions,
    COUNTIF(is_earliest) AS earliest_session_count,
    COUNTIF(is_earliest AND has_complete_pair) AS earliest_sessions_with_complete_pair,
    MIN(IF(is_earliest, min_source, NULL)) AS earliest_min_source,
    MAX(IF(is_earliest, max_source, NULL)) AS earliest_max_source,
    MIN(IF(is_earliest, min_medium, NULL)) AS earliest_min_medium,
    MAX(IF(is_earliest, max_medium, NULL)) AS earliest_max_medium
  FROM session_order
  GROUP BY user_pseudo_id
),
event_quality AS (
  SELECT
    user_pseudo_id,
    MIN(IF(source IS NOT NULL AND medium IS NOT NULL, usable_event_timestamp, NULL))
      AS first_complete_timestamp,
    COUNTIF(usable_event_timestamp IS NULL AND (source IS NOT NULL OR medium IS NOT NULL)) > 0
      AS has_untimed_attribution
  FROM conflict_events
  GROUP BY user_pseudo_id
),
first_pair_evidence AS (
  SELECT
    e.user_pseudo_id,
    MIN(e.source) AS min_source, MAX(e.source) AS max_source,
    MIN(e.medium) AS min_medium, MAX(e.medium) AS max_medium
  FROM conflict_events AS e
  JOIN event_quality AS q
    ON e.user_pseudo_id = q.user_pseudo_id
    AND e.usable_event_timestamp = q.first_complete_timestamp
  -- Include partial rows at the same timestamp when testing for tied conflicts.
  GROUP BY e.user_pseudo_id
),
earliest_evidence AS (
  SELECT
    c.user_pseudo_id,
    s.earliest_min_source AS session_source,
    s.earliest_min_medium AS session_medium,
    p.min_source AS complete_source,
    p.min_medium AS complete_medium,
    CASE
      WHEN COALESCE(s.earliest_session_count, 0) = 0 THEN 'missing'
      WHEN s.earliest_min_source < s.earliest_max_source
        OR s.earliest_min_medium < s.earliest_max_medium THEN 'conflicting'
      WHEN s.earliest_sessions_with_complete_pair < s.earliest_session_count THEN 'missing'
      WHEN s.earliest_min_source IN ('<Other>', '(data deleted)')
        OR s.earliest_min_medium IN ('<Other>', '(data deleted)') THEN 'unknown'
      ELSE 'recorded'
    END AS session_status,
    CASE
      WHEN q.first_complete_timestamp IS NULL THEN 'missing'
      WHEN p.min_source < p.max_source OR p.min_medium < p.max_medium THEN 'conflicting'
      WHEN p.min_source IN ('<Other>', '(data deleted)')
        OR p.min_medium IN ('<Other>', '(data deleted)') THEN 'unknown'
      ELSE 'recorded'
    END AS complete_status,
    q.has_untimed_attribution OR COALESCE(s.untimed_sessions, 0) > 0 AS ordering_unverifiable
  FROM conflicting_ids AS c
  LEFT JOIN session_evidence AS s USING (user_pseudo_id)
  JOIN event_quality AS q USING (user_pseudo_id)
  LEFT JOIN first_pair_evidence AS p USING (user_pseudo_id)
),
decisions AS (
  SELECT
    *,
    CASE
      WHEN session_status <> 'recorded' THEN CONCAT('earliest_session_', session_status)
      WHEN complete_status = 'missing' THEN 'earliest_complete_pair_missing'
      WHEN complete_status = 'conflicting' THEN 'earliest_complete_pair_conflicting'
      WHEN session_source IS DISTINCT FROM complete_source
        OR session_medium IS DISTINCT FROM complete_medium THEN 'pair_disagreement'
      WHEN ordering_unverifiable THEN 'ordering_unverifiable'
      ELSE 'reassigned'
    END AS decision
  FROM earliest_evidence
),
purchases_per_id AS (
  SELECT
    c.user_pseudo_id,
    COUNT(*) AS purchase_events,
    SUM(CASE WHEN e.purchase_revenue_usd >= 0
      AND NOT IS_NAN(e.purchase_revenue_usd) AND NOT IS_INF(e.purchase_revenue_usd)
      THEN e.purchase_revenue_usd END) AS recorded_purchase_event_revenue_usd
  FROM category_input AS c
  JOIN events AS e USING (user_pseudo_id)
  WHERE e.event_name = 'purchase' AND e.usable_event_timestamp >= c.earliest_first_touch
  GROUP BY c.user_pseudo_id
),
classified_outcomes AS (
  SELECT
    COALESCE(d.decision, 'non_conflicting_unchanged') AS decision,
    STRUCT(c.pair_status, c.source_status, c.first_user_source,
      c.medium_status, c.first_user_medium) AS original_category,
    IF(d.decision = 'reassigned',
      STRUCT('pair_observed' AS pair_status, 'recorded' AS source_status,
        d.session_source AS first_user_source, 'recorded' AS medium_status,
        d.session_medium AS first_user_medium),
      STRUCT(c.pair_status, c.source_status, c.first_user_source,
        c.medium_status, c.first_user_medium)) AS alternative_category,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    p.recorded_purchase_event_revenue_usd
  FROM category_input AS c
  LEFT JOIN decisions AS d USING (user_pseudo_id)
  LEFT JOIN purchases_per_id AS p USING (user_pseudo_id)
),
comparison_input AS (
  SELECT
    approach,
    IF(approach = 'original', original_category, alternative_category) AS category,
    IF(approach = 'transition', original_category, NULL) AS origin,
    IF(approach = 'original', NULL, decision) AS decision_reason,
    purchase_events,
    recorded_purchase_event_revenue_usd
  FROM classified_outcomes
  CROSS JOIN UNNEST(['original', 'alternative', 'transition']) AS approach
),
aggregated AS (
  SELECT
    CASE
      WHEN GROUPING(category) = 1 THEN 'reconciliation'
      WHEN approach = 'transition' THEN 'transition'
      ELSE 'category'
    END AS row_type,
    approach, category, origin,
    decision_reason AS transition_reason,
    COUNT(*) AS acquired_ids,
    COUNTIF(purchase_events > 0) AS observed_purchasers,
    SUM(purchase_events) AS purchase_events,
    SUM(recorded_purchase_event_revenue_usd) AS recorded_purchase_event_revenue_usd,
    COUNTIF(decision_reason = 'reassigned') AS reassigned_ids
  FROM comparison_input
  GROUP BY GROUPING SETS (
    (approach),
    (approach, category, origin),
    (approach, category, origin, decision_reason)
  )
  -- Category totals pool decisions. Transition totals retain each decision.
  HAVING (GROUPING(category) = 1 AND approach <> 'transition')
    OR (GROUPING(category) = 0 AND approach = 'transition' AND GROUPING(decision_reason) = 0)
    OR (GROUPING(category) = 0 AND approach <> 'transition' AND GROUPING(decision_reason) = 1)
),
approved_original AS (
  -- Category keys and acquisition counts match 02a. Purchase measures are from 03a.
  SELECT *
  FROM UNNEST(ARRAY<STRUCT<
    pair_status STRING, source_status STRING, first_user_source STRING,
    medium_status STRING, first_user_medium STRING, acquired_ids INT64,
    observed_purchasers INT64, purchase_events INT64, recorded_revenue_usd FLOAT64
  >>[
    ('pair_observed', 'recorded', 'google', 'recorded', 'organic', 77850, 378, 437, 21667.0),
    ('pair_observed', 'recorded', '(direct)', 'recorded', '(none)', 52746, 274, 308, 15893.0),
    ('pair_observed', 'unknown', '<Other>', 'unknown', '<Other>', 39232, 198, 222, 11533.0),
    ('pair_unresolved', 'conflicting', NULL, 'conflicting', NULL, 34772, 2353, 3104, 205510.0),
    ('pair_observed', 'unknown', '<Other>', 'recorded', 'referral', 20303, 80, 92, 5851.0),
    ('pair_observed', 'recorded', 'google', 'recorded', 'cpc', 11779, 61, 64, 3603.0),
    ('pair_observed', 'recorded', 'shop.googlemerchandisestore.com', 'recorded', 'referral', 10973, 51, 55, 3501.0),
    ('pair_observed', 'unknown', '<Other>', 'recorded', 'organic', 7127, 23, 23, 1294.0),
    ('pair_unresolved', 'unknown', '<Other>', 'conflicting', NULL, 1003, 33, 38, 1982.0),
    ('pair_unresolved', 'conflicting', NULL, 'recorded', 'referral', 597, 27, 30, 1693.0),
    ('pair_unresolved', 'recorded', 'google', 'conflicting', NULL, 521, 13, 15, 933.0),
    ('pair_unresolved', 'conflicting', NULL, 'recorded', 'organic', 364, 18, 19, 1251.0),
    ('pair_observed', 'unknown', '(data deleted)', 'unknown', '(data deleted)', 32, 0, 0, NULL),
    ('pair_observed', 'recorded', 'google', 'unknown', '<Other>', 1, 0, 0, NULL),
    ('pair_observed', 'unknown', '<Other>', 'unknown', '(data deleted)', 1, 0, 0, NULL)
  ])
),
observed_original AS (
  SELECT
    category[OFFSET(0)] AS pair_status,
    category[OFFSET(1)] AS source_status,
    category[OFFSET(2)] AS first_user_source,
    category[OFFSET(3)] AS medium_status,
    category[OFFSET(4)] AS first_user_medium,
    acquired_ids, observed_purchasers, purchase_events,
    ROUND(recorded_purchase_event_revenue_usd, 2) AS recorded_revenue_usd
  FROM aggregated
  WHERE row_type = 'category' AND approach = 'original'
),
original_mismatches AS (
  (SELECT * FROM observed_original EXCEPT DISTINCT SELECT * FROM approved_original)
  UNION ALL
  (SELECT * FROM approved_original EXCEPT DISTINCT SELECT * FROM observed_original)
),
original_check AS (
  SELECT COUNT(*) AS mismatch_count
  FROM original_mismatches
),
evidence_audit AS (
  SELECT
    COUNT(*) AS diagnostic_conflicting_ids,
    COUNTIF(session_status = 'recorded') AS identifiable_earliest_session_ids,
    COUNTIF(decision = 'reassigned') AS agreement_reassignments,
    COUNTIF(decision = 'pair_disagreement') AS discrepant_pair_ids,
    COUNTIF(decision IN ('earliest_complete_pair_missing', 'earliest_complete_pair_conflicting'))
      AS identifiable_session_ids_without_comparable_complete_pair,
    COUNTIF(decision = 'ordering_unverifiable') AS ordering_unverifiable_ids,
    COUNTIF(decision <> 'reassigned') AS unresolved_conflicting_ids,
    COUNTIF(complete_status = 'recorded') AS earliest_complete_recorded_ids,
    COUNTIF(complete_status = 'recorded' AND complete_source = 'google'
      AND complete_medium = 'organic') AS earliest_complete_google_organic_ids,
    COUNTIF(complete_status = 'recorded' AND complete_source = '(direct)'
      AND complete_medium = '(none)') AS earliest_complete_direct_none_ids,
    COUNTIF(complete_status = 'recorded' AND complete_source = 'google'
      AND complete_medium = 'cpc') AS earliest_complete_google_cpc_ids,
    COUNTIF(complete_status = 'recorded' AND complete_source = 'shop.googlemerchandisestore.com'
      AND complete_medium = 'referral') AS earliest_complete_store_referral_ids
  FROM decisions
)
SELECT
  a.row_type, a.approach,
  -- Array coercion can omit nested STRUCT field names. Unpack in declared order.
  a.category[OFFSET(0)] AS pair_status,
  a.category[OFFSET(1)] AS source_status,
  a.category[OFFSET(2)] AS first_user_source,
  a.category[OFFSET(3)] AS medium_status,
  a.category[OFFSET(4)] AS first_user_medium,
  a.origin[OFFSET(0)] AS original_pair_status,
  a.origin[OFFSET(1)] AS original_source_status,
  a.origin[OFFSET(2)] AS original_first_user_source,
  a.origin[OFFSET(3)] AS original_medium_status,
  a.origin[OFFSET(4)] AS original_first_user_medium,
  a.transition_reason,
  a.acquired_ids, a.observed_purchasers,
  100 * SAFE_DIVIDE(a.observed_purchasers, a.acquired_ids) AS observed_purchaser_rate_pct,
  a.purchase_events, a.recorded_purchase_event_revenue_usd,
  SAFE_DIVIDE(a.recorded_purchase_event_revenue_usd, a.acquired_ids) AS recorded_usd_per_acquired_id,
  SAFE_DIVIDE(a.recorded_purchase_event_revenue_usd, a.observed_purchasers)
    AS recorded_usd_per_observed_purchaser,
  a.reassigned_ids,
  IF(a.row_type = 'reconciliation',
    a.acquired_ids = 257301 AND a.observed_purchasers = 3509 AND a.purchase_events = 4407
      AND ROUND(a.recorded_purchase_event_revenue_usd, 2) = 274711,
    NULL) AS approach_totals_reconcile,
  IF(a.row_type = 'reconciliation' AND a.approach = 'original',
    original_check.mismatch_count = 0, NULL) AS original_categories_match_02a_and_03a,
  evidence.* EXCEPT (approach),
  IF(a.row_type = 'reconciliation' AND a.approach = 'alternative',
    diagnostic_conflicting_ids = 37257 AND identifiable_earliest_session_ids = 25086
      AND earliest_complete_recorded_ids = 25086
      AND earliest_complete_google_organic_ids = 12382
      AND earliest_complete_direct_none_ids = 8589
      AND earliest_complete_google_cpc_ids = 2314
      AND earliest_complete_store_referral_ids = 1801
      AND identifiable_earliest_session_ids = agreement_reassignments + discrepant_pair_ids
        + identifiable_session_ids_without_comparable_complete_pair + ordering_unverifiable_ids
      AND a.reassigned_ids = agreement_reassignments
      AND unresolved_conflicting_ids = diagnostic_conflicting_ids - agreement_reassignments,
    NULL) AS alternative_evidence_reconciles_to_03c
FROM aggregated AS a
CROSS JOIN original_check
LEFT JOIN (SELECT 'alternative' AS approach, evidence_audit.* FROM evidence_audit) AS evidence
  ON a.row_type = 'reconciliation' AND a.approach = evidence.approach
ORDER BY a.row_type, a.approach, a.acquired_ids DESC,
  first_user_source, first_user_medium, source_status, medium_status,
  original_first_user_source, original_first_user_medium, original_source_status,
  original_medium_status, a.transition_reason;
