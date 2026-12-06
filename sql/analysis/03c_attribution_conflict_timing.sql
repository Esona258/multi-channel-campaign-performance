-- BigQuery Standard SQL (GoogleSQL)
-- Exploratory diagnostic. The approved 02a attribution does not change.
-- The sample is obfuscated. Earliest observed evidence may differ from original acquisition.
-- UTC timestamps order observed evidence. Untimed rows cannot establish ordering.
-- Session comparisons use events with one usable session ID per profiling step 03.
-- Conflicts use all distinct nonblank values, including recorded unknown placeholders.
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
conflicting_ids AS (
  SELECT *
  FROM category_input
  WHERE source_status = 'conflicting' OR medium_status = 'conflicting'
),
conflict_events AS (
  SELECT
    e.user_pseudo_id, e.usable_event_timestamp, e.source, e.medium,
    IF(ARRAY_LENGTH(e.session_ids) = 1, e.session_ids[SAFE_OFFSET(0)], NULL) AS ga_session_id
  FROM events AS e
  JOIN conflicting_ids USING (user_pseudo_id)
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
    COUNTIF(min_source < max_source OR min_medium < max_medium) > 0 AS within_session,
    -- Two value-bearing sessions plus variation in the same field imply
    -- at least one differing cross-session event pair.
    (COUNT(min_source) > 1 AND MIN(min_source) < MAX(max_source))
      OR (COUNT(min_medium) > 1 AND MIN(min_medium) < MAX(max_medium)) AS across_sessions,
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
    COUNTIF(ga_session_id IS NULL AND (source IS NOT NULL OR medium IS NOT NULL)) > 0
      AS has_attribution_without_session,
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
first_seen_values AS (
  SELECT
    user_pseudo_id, field.name AS field_name, field.value AS field_value,
    MIN(usable_event_timestamp) AS first_seen
  FROM conflict_events
  CROSS JOIN UNNEST([
    STRUCT('source' AS name, source AS value),
    STRUCT('medium' AS name, medium AS value)
  ]) AS field
  WHERE field.value IS NOT NULL AND usable_event_timestamp IS NOT NULL
  GROUP BY user_pseudo_id, field_name, field_value
),
field_conflict_times AS (
  SELECT
    user_pseudo_id, field_name,
    -- The second distinct value establishes a conflict. Equal timestamps are retained.
    ARRAY_AGG(first_seen ORDER BY first_seen LIMIT 2)[SAFE_OFFSET(1)] AS first_conflict
  FROM first_seen_values
  GROUP BY user_pseudo_id, field_name
),
conflict_times AS (
  SELECT user_pseudo_id, MIN(first_conflict) AS first_conflict
  FROM field_conflict_times
  GROUP BY user_pseudo_id
),
diagnostics AS (
  SELECT
    c.pair_status, c.source_status, c.first_user_source, c.medium_status, c.first_user_medium,
    CASE
      WHEN s.within_session AND s.across_sessions THEN 'within_and_across'
      WHEN s.within_session THEN 'within_only_observed'
      WHEN s.across_sessions THEN 'across_only_observed'
      ELSE 'not_locatable_in_usable_sessions'
    END AS conflict_location,
    CASE
      WHEN COALESCE(s.earliest_session_count, 0) = 0 THEN 'no_timed_session'
      WHEN s.earliest_session_count = 1 THEN 'single'
      ELSE 'tied'
    END AS earliest_session_order,
    CASE
      WHEN COALESCE(s.earliest_session_count, 0) = 0 THEN 'missing'
      WHEN s.earliest_min_source < s.earliest_max_source
        OR s.earliest_min_medium < s.earliest_max_medium THEN 'conflicting'
      -- For ties, require every earliest session to contain the same complete pair.
      WHEN s.earliest_sessions_with_complete_pair < s.earliest_session_count THEN 'missing'
      WHEN s.earliest_min_source IN ('<Other>', '(data deleted)')
        OR s.earliest_min_medium IN ('<Other>', '(data deleted)') THEN 'unknown'
      ELSE 'recorded'
    END AS earliest_session_pair_status,
    CASE
      WHEN q.first_complete_timestamp IS NULL THEN 'missing'
      WHEN p.min_source < p.max_source OR p.min_medium < p.max_medium THEN 'conflicting'
      WHEN p.min_source IN ('<Other>', '(data deleted)')
        OR p.min_medium IN ('<Other>', '(data deleted)') THEN 'unknown'
      ELSE 'recorded'
    END AS earliest_complete_pair_status,
    IF(p.min_source = p.max_source AND p.min_medium = p.max_medium, p.min_source, NULL)
      AS earliest_complete_pair_source,
    IF(p.min_source = p.max_source AND p.min_medium = p.max_medium, p.min_medium, NULL)
      AS earliest_complete_pair_medium,
    q.has_attribution_without_session,
    q.has_untimed_attribution,
    COALESCE(s.untimed_sessions, 0) > 0 AS has_untimed_session,
    (t.first_conflict - c.earliest_first_touch) / 3600000000.0 AS hours_to_observable_conflict
  FROM conflicting_ids AS c
  LEFT JOIN session_evidence AS s USING (user_pseudo_id)
  JOIN event_quality AS q USING (user_pseudo_id)
  LEFT JOIN first_pair_evidence AS p USING (user_pseudo_id)
  LEFT JOIN conflict_times AS t USING (user_pseudo_id)
)
SELECT
  CASE
    WHEN GROUPING(source_status) = 1 THEN 'reconciliation'
    WHEN GROUPING(conflict_location) = 1 THEN 'category'
    ELSE 'diagnostic_breakdown'
  END AS row_type,
  pair_status, source_status, first_user_source, medium_status, first_user_medium,
  conflict_location, earliest_session_order, earliest_session_pair_status,
  earliest_complete_pair_status, earliest_complete_pair_source, earliest_complete_pair_medium,
  COUNT(*) AS conflicting_ids,
  COUNTIF(conflict_location = 'within_and_across') AS ids_within_and_across,
  COUNTIF(conflict_location = 'within_only_observed') AS ids_within_only_observed,
  COUNTIF(conflict_location = 'across_only_observed') AS ids_across_only_observed,
  COUNTIF(conflict_location = 'not_locatable_in_usable_sessions') AS ids_not_locatable_in_sessions,
  COUNTIF(earliest_session_pair_status = 'recorded') AS ids_with_identifiable_earliest_session_pair,
  COUNTIF(earliest_session_order = 'tied') AS ids_with_tied_earliest_sessions,
  COUNTIF(has_attribution_without_session) AS ids_with_attribution_without_session,
  COUNTIF(has_untimed_attribution) AS ids_with_untimed_attribution,
  COUNTIF(has_untimed_session) AS ids_with_untimed_sessions,
  COUNT(hours_to_observable_conflict) AS ids_with_timed_conflict,
  COUNTIF(hours_to_observable_conflict IS NULL) AS ids_without_timed_conflict,
  MIN(hours_to_observable_conflict) AS min_hours_to_observable_conflict,
  AVG(hours_to_observable_conflict) AS avg_hours_to_observable_conflict,
  MAX(hours_to_observable_conflict) AS max_hours_to_observable_conflict,
  IF(GROUPING(source_status) = 1, 37257, NULL) AS expected_conflicting_ids,
  IF(GROUPING(source_status) = 1, COUNT(*) - 37257, NULL) AS reconciliation_difference,
  IF(GROUPING(source_status) = 1, COUNT(*) = 37257, NULL) AS counts_reconcile
FROM diagnostics
GROUP BY GROUPING SETS (
  (),
  (pair_status, source_status, first_user_source, medium_status, first_user_medium),
  (pair_status, source_status, first_user_source, medium_status, first_user_medium,
    conflict_location, earliest_session_order, earliest_session_pair_status,
    earliest_complete_pair_status, earliest_complete_pair_source, earliest_complete_pair_medium)
)
ORDER BY row_type, conflicting_ids DESC, source_status, first_user_source, medium_status,
  first_user_medium, conflict_location, earliest_session_order, earliest_session_pair_status,
  earliest_complete_pair_status, earliest_complete_pair_source, earliest_complete_pair_medium;
