-- GoogleSQL. Export the final result as data/analysis/04b_01_product_identifier_validation.csv.
-- Step 04b remains unchanged. Its 89 stronger_progression flags are invalid:
-- rounding can make the Wilson lower bound slightly positive when the pooled
-- rate and all observed same-ID progression rates are zero. Exclude those flags
-- from recommendations. This diagnostic does not use or recalculate that screen.
-- Exact means trimmed and case-sensitive. A name match is an exploratory proxy.
-- Even a unique observed mapping cannot establish SKU or variant equivalence.
CREATE TEMP TABLE observations AS
SELECT
  e.user_pseudo_id,
  e.session_id,
  e.event_name AS stage,
  e.ts,
  item_offset,
  IF(COALESCE(LOWER(TRIM(item.item_id)), '') IN
    ('', '(not set)', '(unknown)', 'unknown', 'n/a'), NULL, TRIM(item.item_id)) AS item_id,
  IF(COALESCE(LOWER(TRIM(item.item_name)), '') IN
    ('', '(not set)', '(unknown)', 'unknown', 'n/a'), NULL, TRIM(item.item_name)) AS item_name
FROM (
  SELECT
    user_pseudo_id,
    (SELECT IF(COUNT(DISTINCT p.value.int_value) = 1, MIN(p.value.int_value), NULL)
     FROM UNNEST(event_params) AS p WHERE p.key = 'ga_session_id') AS session_id,
    event_name,
    IF(event_timestamp BETWEEN 1 AND 253402300799999999, event_timestamp, NULL) AS ts,
    items
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
    AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase')
) AS e
LEFT JOIN UNNEST(e.items) AS item WITH OFFSET AS item_offset ON TRUE;

WITH stage_ids AS (
  SELECT DISTINCT stage, item_id
  FROM observations
  WHERE user_pseudo_id IS NOT NULL AND session_id IS NOT NULL AND item_id IS NOT NULL
),
ids AS (
  SELECT
    item_id,
    CASE
      WHEN REGEXP_CONTAINS(item_id, r'^[0-9]+$') THEN 'digits_only'
      WHEN REGEXP_CONTAINS(item_id, r'^[A-Za-z]+$') THEN 'letters_only'
      WHEN REGEXP_CONTAINS(item_id, r'^[A-Za-z0-9]+$') THEN 'letters_and_digits'
      ELSE 'other_format'
    END AS id_format,
    LOGICAL_OR(stage = 'view_item') AS has_view,
    LOGICAL_OR(stage = 'purchase') AS has_purchase,
    STRING_AGG(stage, '|' ORDER BY stage) AS stage_pattern
  FROM stage_ids
  GROUP BY item_id
),
named_stage_ids AS (
  SELECT stage, item_id, item_name, COUNT(*) AS named_product_sessions
  FROM (
    SELECT DISTINCT stage, item_id, item_name, user_pseudo_id, session_id
    FROM observations
    WHERE user_pseudo_id IS NOT NULL AND session_id IS NOT NULL
      AND item_id IS NOT NULL AND item_name IS NOT NULL
  )
  GROUP BY stage, item_id, item_name
),
id_name_counts AS (
  SELECT item_id, COUNT(DISTINCT item_name) AS name_count
  FROM named_stage_ids
  GROUP BY item_id
),
name_stage AS (
  SELECT
    stage, item_name, COUNT(*) AS ids_at_stage,
    IF(COUNT(*) = 1, MIN(m.item_id), NULL) AS sole_stage_id,
    LOGICAL_OR(name_count > 1) AS has_conflicting_id
  FROM named_stage_ids AS m
  JOIN id_name_counts USING (item_id)
  GROUP BY stage, item_name
),
names AS (
  SELECT
    item_name,
    COUNTIF(stage = 'view_item') > 0 AS has_view,
    COUNTIF(stage = 'purchase') > 0 AS has_purchase,
    MAX(IF(stage = 'view_item', sole_stage_id, NULL)) AS view_id,
    MAX(IF(stage = 'purchase', sole_stage_id, NULL)) AS purchase_id,
    LOGICAL_OR(ids_at_stage > 1) AS multiple_ids_at_stage,
    LOGICAL_OR(has_conflicting_id) AS conflicting_id_name,
    COUNT(*) AS stages_present
  FROM name_stage
  GROUP BY item_name
),
classified_names AS (
  SELECT *,
    CASE
      WHEN multiple_ids_at_stage THEN 'multiple_ids_at_a_stage'
      WHEN conflicting_id_name THEN 'id_has_multiple_exact_names'
      WHEN stages_present < 2 THEN 'one_stage_only'
      WHEN NOT (has_view AND has_purchase) THEN 'missing_view_or_purchase_stage'
      ELSE 'eligible_cross_stage_name'
    END AS name_status
  FROM names
),
classified_rows AS (
  SELECT
    o.*,
    n.name_status,
    CASE
      WHEN item_offset IS NULL THEN 'empty_item_array'
      WHEN user_pseudo_id IS NULL OR session_id IS NULL THEN 'unusable_session'
      WHEN item_id IS NULL THEN 'unusable_item_id'
      WHEN o.item_name IS NULL THEN 'unusable_name'
      WHEN n.name_status <> 'eligible_cross_stage_name' THEN n.name_status
      WHEN ts IS NULL THEN 'untimed_eligible_item_row'
      ELSE 'timed_eligible_item_row'
    END AS coverage_status
  FROM observations AS o
  LEFT JOIN classified_names AS n ON o.item_name = n.item_name
),
name_sessions AS (
  SELECT
    user_pseudo_id, session_id, item_name,
    MIN(IF(stage = 'view_item', ts, NULL)) AS first_view,
    MAX(IF(stage = 'purchase', ts, NULL)) AS last_purchase,
    ARRAY_AGG(STRUCT(stage, ts)) AS stage_events
  FROM classified_rows
  WHERE coverage_status = 'timed_eligible_item_row'
  GROUP BY user_pseudo_id, session_id, item_name
),
cart_steps AS (
  SELECT *,
    (SELECT AS STRUCT MIN(IF(e.ts > first_view, e.ts, NULL)) AS strict_ts,
      MIN(IF(e.ts >= first_view, e.ts, NULL)) AS possible_ts
     FROM UNNEST(stage_events) AS e WHERE e.stage = 'add_to_cart') AS cart
  FROM name_sessions
),
checkout_steps AS (
  SELECT * EXCEPT(stage_events),
    (SELECT AS STRUCT MIN(IF(e.ts > cart.strict_ts, e.ts, NULL)) AS strict_ts,
      MIN(IF(e.ts >= cart.possible_ts, e.ts, NULL)) AS possible_ts
     FROM UNNEST(stage_events) AS e WHERE e.stage = 'begin_checkout') AS checkout
  FROM cart_steps
),
progression AS (
  SELECT
    item_name,
    COUNTIF(first_view IS NOT NULL) AS timed_view_sessions,
    COUNTIF(last_purchase > first_view) AS strict_direct,
    COUNTIF(last_purchase = first_view) AS tie_only_direct,
    COUNTIF(last_purchase > checkout.strict_ts) AS strict_full,
    COUNTIF(last_purchase >= checkout.possible_ts
      AND NOT COALESCE(last_purchase > checkout.strict_ts, FALSE)) AS tie_only_full
  FROM checkout_steps
  GROUP BY GROUPING SETS ((item_name), ())
),
baseline AS (
  SELECT COUNT(*) AS ids, COUNTIF(has_view) AS view_ids, COUNTIF(has_purchase) AS purchase_ids,
    COUNTIF(has_view AND has_purchase) AS overlapping_ids,
    COUNTIF(name_count = 1) AS consistent_names, COUNTIF(name_count > 1) AS conflicting_names
  FROM ids LEFT JOIN id_name_counts USING (item_id)
),
output AS (
  SELECT 'id_format' AS section, s.stage, i.id_format AS category,
    CAST(NULL AS STRING) AS item_name, CAST(NULL AS STRING) AS item_id,
    COUNT(*) AS metric_count, CAST(NULL AS INT64) AS denominator,
    CAST(NULL AS BOOL) AS check_passed
  FROM stage_ids AS s JOIN ids AS i USING (item_id)
  GROUP BY s.stage, i.id_format
  UNION ALL
  SELECT 'id_overlap', CAST(NULL AS STRING), stage_pattern, CAST(NULL AS STRING), CAST(NULL AS STRING), COUNT(*), CAST(NULL AS INT64), CAST(NULL AS BOOL)
  FROM ids GROUP BY stage_pattern
  UNION ALL
  SELECT 'name_stage_mapping', m.stage, n.name_status, m.item_name, m.item_id,
    m.named_product_sessions, CAST(NULL AS INT64), CAST(NULL AS BOOL)
  FROM named_stage_ids AS m JOIN classified_names AS n USING (item_name)
  UNION ALL
  SELECT 'name_overlap', CAST(NULL AS STRING), 'multiple_distinct_ids_across_stages', item_name, CAST(NULL AS STRING),
    COUNT(DISTINCT item_id), CAST(NULL AS INT64), CAST(NULL AS BOOL)
  FROM named_stage_ids GROUP BY item_name
  HAVING COUNT(DISTINCT stage) > 1 AND COUNT(DISTINCT item_id) > 1
  UNION ALL
  SELECT 'name_overlap', CAST(NULL AS STRING), 'eligible_view_and_purchase_different_ids', item_name, CAST(NULL AS STRING),
    1, CAST(NULL AS INT64), CAST(NULL AS BOOL)
  FROM classified_names
  WHERE name_status = 'eligible_cross_stage_name' AND has_view AND has_purchase
    AND view_id <> purchase_id
  UNION ALL
  SELECT 'coverage', stage, 'source_events', CAST(NULL AS STRING), CAST(NULL AS STRING),
    COUNTIF(item_offset IS NULL OR item_offset = 0), CAST(NULL AS INT64), CAST(NULL AS BOOL)
  FROM observations GROUP BY stage
  UNION ALL
  SELECT 'coverage', stage, coverage_status, CAST(NULL AS STRING), CAST(NULL AS STRING), COUNT(*), CAST(NULL AS INT64), CAST(NULL AS BOOL)
  FROM classified_rows GROUP BY stage, coverage_status
  UNION ALL
  SELECT 'exploratory_name_progression', CAST(NULL AS STRING), metric.category, p.item_name, CAST(NULL AS STRING),
    metric.metric_count, p.timed_view_sessions, CAST(NULL AS BOOL)
  FROM progression AS p
  CROSS JOIN UNNEST([
    STRUCT('timed_view_name_sessions' AS category, timed_view_sessions AS metric_count),
    ('strict_view_to_purchase', strict_direct),
    ('tie_only_view_to_purchase', tie_only_direct),
    ('strict_full_chain', strict_full),
    ('tie_only_full_chain', tie_only_full)
  ]) AS metric
  UNION ALL
  SELECT 'validation', CAST(NULL AS STRING), 'published_04b_id_and_name_counts', CAST(NULL AS STRING), CAST(NULL AS STRING), CAST(NULL AS INT64), CAST(NULL AS INT64),
    ids = 1392 AND view_ids = 426 AND purchase_ids = 809 AND overlapping_ids = 4
    AND consistent_names = 1386 AND conflicting_names = 6
  FROM baseline
  UNION ALL
  SELECT 'validation', CAST(NULL AS STRING), 'published_04b_purchase_product_sessions', CAST(NULL AS STRING), CAST(NULL AS STRING), CAST(NULL AS INT64), CAST(NULL AS INT64),
    COUNT(*) = 14072
  FROM (
    SELECT DISTINCT user_pseudo_id, session_id, item_id
    FROM observations
    WHERE stage = 'purchase' AND user_pseudo_id IS NOT NULL
      AND session_id IS NOT NULL AND item_id IS NOT NULL
  )
  UNION ALL
  SELECT 'validation', CAST(NULL AS STRING), 'coverage_partition', CAST(NULL AS STRING), CAST(NULL AS STRING), CAST(NULL AS INT64), CAST(NULL AS INT64),
    COUNT(*) = (SELECT COUNT(*) FROM observations)
    AND COUNTIF(coverage_status IS NULL) = 0
    AND COUNTIF(item_offset IS NULL OR item_offset = 0) = 489060
    AND COUNTIF(item_offset IS NOT NULL) = 3509655
  FROM classified_rows
  UNION ALL
  SELECT 'validation', CAST(NULL AS STRING), 'eligible_names_have_unique_stage_ids', CAST(NULL AS STRING), CAST(NULL AS STRING), CAST(NULL AS INT64), CAST(NULL AS INT64),
    COUNTIF(ids_at_stage <> 1 OR has_conflicting_id) = 0
  FROM name_stage JOIN classified_names USING (item_name)
  WHERE name_status = 'eligible_cross_stage_name'
  UNION ALL
  SELECT 'validation', CAST(NULL AS STRING), 'exploratory_progression_bounds', CAST(NULL AS STRING), CAST(NULL AS STRING), CAST(NULL AS INT64), CAST(NULL AS INT64),
    COUNTIF(strict_direct + tie_only_direct > timed_view_sessions
      OR strict_full > strict_direct
      OR strict_full + tie_only_full > strict_direct + tie_only_direct) = 0
  FROM progression
)
SELECT *, SAFE_DIVIDE(metric_count, denominator) AS rate
FROM output
ORDER BY section, stage, category, item_name, item_id;
