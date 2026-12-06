-- GoogleSQL. Run the script as one job. Its final SELECT is the aggregate export:
-- data/analysis/04b_product_interest_vs_purchasing.csv
-- Full observed population, 20201101–20210131. The participation grain is
-- (user_pseudo_id, ga_session_id, trimmed case-sensitive item_id).
-- Keep event counts at event grain and item quantities at item-occurrence grain.
-- No transaction ID is needed for observed participation. Repeated purchase
-- events remain in event and quantity metrics. Quantities are never imputed.

CREATE TEMP TABLE profiled_events AS
SELECT
  user_pseudo_id,
  ARRAY(
    SELECT DISTINCT p.value.int_value
    FROM UNNEST(event_params) AS p
    WHERE p.key = 'ga_session_id' AND p.value.int_value IS NOT NULL
    LIMIT 2
  ) AS session_ids,
  event_name,
  IF(event_timestamp BETWEEN 1 AND 253402300799999999, event_timestamp, NULL) AS ts,
  ARRAY(
    SELECT AS STRUCT
      CASE
        WHEN item.item_id IS NULL THEN 'missing'
        WHEN TRIM(item.item_id) = '' THEN 'blank'
        WHEN LOWER(TRIM(item.item_id)) IN ('(not set)', '(unknown)', 'unknown', 'n/a')
          THEN 'placeholder'
        ELSE 'usable'
      END AS id_status,
      TRIM(item.item_id) AS item_id,
      IF(COALESCE(LOWER(TRIM(item.item_name)), '') IN
        ('', '(not set)', '(unknown)', 'unknown', 'n/a'),
        NULL, TRIM(item.item_name)) AS item_name,
      item.quantity
    FROM UNNEST(items) AS item
  ) AS item_rows
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
  AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase');

CREATE TEMP TABLE product_events AS
SELECT
  user_pseudo_id,
  session_ids[SAFE_OFFSET(0)] AS ga_session_id,
  event_name,
  ts,
  item.*
FROM profiled_events
CROSS JOIN UNNEST(ARRAY(
  -- One row per source event and usable item ID, even if the array repeats that ID.
  -- Min and max names suffice to detect inconsistent nonblank labels.
  SELECT AS STRUCT
    item_id,
    MIN(item_name) AS min_name,
    MAX(item_name) AS max_name,
    COUNTIF(item_name IS NULL) AS missing_name_rows,
    COUNT(*) AS item_occurrences,
    COUNTIF(quantity IS NULL) AS missing_quantity_rows,
    COUNTIF(quantity <= 0) AS nonpositive_quantity_rows,
    COUNTIF(quantity > 0) AS positive_quantity_rows,
    COALESCE(SUM(IF(quantity > 0, CAST(quantity AS NUMERIC), NULL)), 0)
      AS positive_quantity
  FROM UNNEST(item_rows)
  WHERE id_status = 'usable'
  GROUP BY item_id
)) AS item
WHERE user_pseudo_id IS NOT NULL AND ARRAY_LENGTH(session_ids) = 1;

WITH stage_inventory AS (
  SELECT *
  FROM UNNEST([
    STRUCT('view_item' AS event_name, 386068 AS expected_events, 144192 AS expected_empty,
      2748246 AS expected_items, 9 AS expected_without_id_or_name),
    ('add_to_cart', 58543, 0, 667426, 144),
    ('begin_checkout', 38757, 6766, 77980, 1933),
    ('purchase', 5692, 2, 16003, 448)
  ])
),
event_item_counts AS (
  SELECT
    event_name,
    user_pseudo_id IS NOT NULL AND ARRAY_LENGTH(session_ids) = 1 AS usable_session,
    ts IS NOT NULL AS timed,
    ARRAY_LENGTH(item_rows) AS item_count,
    (SELECT AS STRUCT
      COUNTIF(id_status = 'missing') AS missing_ids,
      COUNTIF(id_status = 'blank') AS blank_ids,
      COUNTIF(id_status = 'placeholder') AS placeholder_ids,
      COUNTIF(id_status = 'usable') AS usable_ids,
      COUNTIF(id_status <> 'usable' AND item_name IS NULL) AS without_id_or_name,
      COUNT(DISTINCT IF(id_status = 'usable', item_id, NULL)) AS distinct_usable_ids
     FROM UNNEST(item_rows)
    ) AS q
  FROM profiled_events
),
stage_coverage AS (
  SELECT
    event_name,
    COUNT(*) AS source_events,
    COUNTIF(NOT usable_session) AS events_without_usable_session,
    COUNTIF(NOT timed) AS untimed_events,
    COUNTIF(item_count = 0) AS empty_events,
    COUNTIF(item_count > 1) AS events_with_multiple_item_rows,
    COUNTIF(q.distinct_usable_ids > 1) AS events_with_multiple_usable_ids,
    COUNTIF(q.usable_ids > q.distinct_usable_ids) AS events_with_repeated_usable_ids,
    COUNTIF(item_count > 0 AND q.usable_ids = 0) AS nonempty_events_without_usable_id,
    COUNTIF(q.usable_ids > 0) AS events_with_usable_id,
    SUM(item_count) AS item_rows,
    SUM(q.missing_ids) AS missing_id_rows,
    SUM(q.blank_ids) AS blank_id_rows,
    SUM(q.placeholder_ids) AS placeholder_id_rows,
    SUM(q.usable_ids) AS usable_id_rows,
    SUM(q.without_id_or_name) AS without_id_or_name_rows,
    SUM(IF(usable_session, q.distinct_usable_ids, 0)) AS eligible_event_product_pairs,
    SUM(IF(usable_session, q.usable_ids, 0)) AS eligible_usable_item_rows
  FROM event_item_counts
  GROUP BY event_name
),
product_stage_totals AS (
  SELECT event_name, COUNT(*) AS event_product_pairs, SUM(item_occurrences) AS item_occurrences
  FROM product_events
  GROUP BY event_name
),
product_sessions AS (
  SELECT
    item_id,
    user_pseudo_id,
    ga_session_id,
    MIN(min_name) AS min_name,
    MAX(max_name) AS max_name,
    SUM(missing_name_rows) AS missing_name_rows,
    SUM(item_occurrences) AS item_occurrences,
    COUNTIF(event_name = 'view_item') AS view_events,
    COUNTIF(event_name = 'add_to_cart') AS cart_events,
    COUNTIF(event_name = 'begin_checkout') AS checkout_events,
    COUNTIF(event_name = 'purchase') AS purchase_events,
    SUM(IF(event_name = 'purchase', item_occurrences, 0)) AS purchase_item_rows,
    SUM(IF(event_name = 'purchase', missing_quantity_rows, 0)) AS missing_purchase_quantity_rows,
    SUM(IF(event_name = 'purchase', nonpositive_quantity_rows, 0))
      AS nonpositive_purchase_quantity_rows,
    SUM(IF(event_name = 'purchase', positive_quantity_rows, 0)) AS positive_purchase_quantity_rows,
    SUM(IF(event_name = 'purchase', positive_quantity, 0)) AS recorded_purchase_quantity,
    LOGICAL_OR(ts IS NULL) AS has_untimed_event,
    MIN(IF(event_name = 'view_item', ts, NULL)) AS first_view,
    MAX(IF(event_name = 'purchase', ts, NULL)) AS last_purchase,
    ARRAY_AGG(IF(ts IS NOT NULL, STRUCT(event_name, ts), NULL) IGNORE NULLS) AS timed_events
  FROM product_events
  GROUP BY item_id, user_pseudo_id, ga_session_id
),
cart_steps AS (
  SELECT
    *,
    -- Choose the earliest qualifying endpoint at each step to allow repeated events.
    (SELECT AS STRUCT
      MIN(IF(e.ts > first_view, e.ts, NULL)) AS strict_ts,
      MIN(IF(e.ts >= first_view, e.ts, NULL)) AS possible_ts
     FROM UNNEST(timed_events) AS e WHERE e.event_name = 'add_to_cart') AS ordered_cart,
    EXISTS (
      SELECT 1 FROM UNNEST(timed_events) AS e
      GROUP BY e.ts HAVING COUNT(DISTINCT e.event_name) > 1
    ) AS has_cross_stage_tie
  FROM product_sessions
),
checkout_steps AS (
  SELECT
    * EXCEPT(timed_events),
    (SELECT AS STRUCT
      MIN(IF(e.ts > ordered_cart.strict_ts, e.ts, NULL)) AS strict_ts,
      MIN(IF(e.ts >= ordered_cart.possible_ts, e.ts, NULL)) AS possible_ts
     FROM UNNEST(timed_events) AS e WHERE e.event_name = 'begin_checkout') AS ordered_checkout
  FROM cart_steps
),
product_counts AS (
  SELECT
    item_id,
    IF(MIN(min_name) = MAX(max_name), MIN(min_name), NULL) AS item_name,
    CASE
      WHEN MIN(min_name) IS NULL THEN 'no_usable_name'
      WHEN MIN(min_name) <> MAX(max_name) THEN 'conflicting_names'
      ELSE 'consistent_name'
    END AS name_status,
    COUNT(*) AS product_sessions,
    SUM(item_occurrences) AS item_occurrences,
    SUM(missing_name_rows) AS missing_name_rows,
    SUM(view_events) AS view_events,
    SUM(cart_events) AS cart_events,
    SUM(checkout_events) AS checkout_events,
    SUM(purchase_events) AS purchase_events,
    COUNTIF(view_events > 0) AS view_sessions,
    COUNTIF(cart_events > 0) AS cart_sessions,
    COUNTIF(checkout_events > 0) AS checkout_sessions,
    COUNTIF(purchase_events > 0) AS purchase_sessions,
    COUNTIF(purchase_events > 0 AND view_events = 0) AS purchase_sessions_without_view,
    COUNTIF(first_view IS NOT NULL) AS timed_view_sessions,
    COUNTIF(last_purchase > first_view) AS strict_view_to_purchase_sessions,
    COUNTIF(last_purchase = first_view) AS tie_possible_view_to_purchase_sessions,
    COUNTIF(ordered_cart.strict_ts IS NOT NULL) AS strict_cart_sessions,
    COUNTIF(ordered_checkout.strict_ts IS NOT NULL) AS strict_checkout_sessions,
    COUNTIF(last_purchase > ordered_checkout.strict_ts) AS strict_full_chain_sessions,
    COUNTIF(ordered_cart.possible_ts IS NOT NULL AND ordered_cart.strict_ts IS NULL)
      AS tie_possible_cart_sessions,
    COUNTIF(ordered_checkout.possible_ts IS NOT NULL AND ordered_checkout.strict_ts IS NULL)
      AS tie_possible_checkout_sessions,
    COUNTIF(last_purchase >= ordered_checkout.possible_ts
      AND NOT COALESCE(last_purchase > ordered_checkout.strict_ts, FALSE))
      AS tie_possible_full_chain_sessions,
    COUNTIF(has_cross_stage_tie) AS cross_stage_tie_sessions,
    COUNTIF(has_untimed_event) AS sessions_with_untimed_item_events,
    SUM(purchase_item_rows) AS purchase_item_rows,
    SUM(missing_purchase_quantity_rows) AS missing_purchase_quantity_rows,
    SUM(nonpositive_purchase_quantity_rows) AS nonpositive_purchase_quantity_rows,
    SUM(positive_purchase_quantity_rows) AS positive_purchase_quantity_rows,
    SUM(recorded_purchase_quantity) AS recorded_purchase_quantity
  FROM checkout_steps
  GROUP BY item_id
),
-- Exploratory comparison only. Use at least 100 timed viewing sessions.
-- Rank interest by all observed viewing sessions among eligible products.
-- Wilson bounds are screening aids, not independent-user confidence claims.
rank_input AS (
  SELECT
    item_id,
    timed_view_sessions AS n,
    SAFE_DIVIDE(strict_view_to_purchase_sessions, timed_view_sessions) AS p,
    SAFE_DIVIDE(SUM(strict_view_to_purchase_sessions) OVER (), SUM(timed_view_sessions) OVER ())
      AS pooled_rate,
    PERCENT_RANK() OVER (ORDER BY view_sessions DESC) AS interest_rank_fraction
  FROM product_counts
  WHERE timed_view_sessions >= 100
),
rank_bounds AS (
  SELECT
    *,
    (p + 3.8416 / (2 * n)) / (1 + 3.8416 / n) AS midpoint,
    1.96 * SQRT((p * (1 - p) + 3.8416 / (4 * n)) / n) / (1 + 3.8416 / n) AS half_width
  FROM rank_input
),
product_metrics AS (
  SELECT
    'product' AS section,
    CAST(NULL AS STRING) AS event_name,
    products.item_id,
    products.item_name,
    name_status,
    CASE
      WHEN ranks.item_id IS NULL THEN 'below_minimum_sample'
      WHEN interest_rank_fraction <= 0.25 AND midpoint + half_width < pooled_rate
        THEN 'high_interest_lower_progression'
      WHEN midpoint - half_width > pooled_rate THEN 'stronger_progression'
      ELSE 'within_screening_range'
    END AS progression_screen,
    metric.*
  FROM product_counts AS products
  LEFT JOIN rank_bounds AS ranks USING (item_id)
  CROSS JOIN UNNEST([
    STRUCT('product_sessions' AS metric, CAST(product_sessions AS NUMERIC) AS metric_count,
      CAST(NULL AS INT64) AS denominator, CAST(NULL AS STRING) AS denominator_basis,
      CAST(NULL AS FLOAT64) AS statistic),
    ('item_rows_without_usable_name', missing_name_rows, item_occurrences, 'usable_id_item_rows', NULL),
    ('view_event_product_pairs', view_events, NULL, NULL, NULL),
    ('cart_event_product_pairs', cart_events, NULL, NULL, NULL),
    ('checkout_event_product_pairs', checkout_events, NULL, NULL, NULL),
    ('purchase_event_product_pairs', purchase_events, NULL, NULL, NULL),
    ('independent_view_sessions', view_sessions, product_sessions, 'product_sessions', NULL),
    ('independent_cart_sessions', cart_sessions, product_sessions, 'product_sessions', NULL),
    ('independent_checkout_sessions', checkout_sessions, product_sessions, 'product_sessions', NULL),
    ('independent_purchase_sessions', purchase_sessions, product_sessions, 'product_sessions', NULL),
    ('purchase_sessions_without_view', purchase_sessions_without_view, purchase_sessions, 'purchase_sessions', NULL),
    ('timed_view_sessions', timed_view_sessions, view_sessions, 'view_sessions', NULL),
    ('strict_view_to_purchase', strict_view_to_purchase_sessions, timed_view_sessions, 'timed_view_sessions', NULL),
    ('tie_possible_view_to_purchase', tie_possible_view_to_purchase_sessions, timed_view_sessions, 'timed_view_sessions', NULL),
    ('strict_view_to_cart', strict_cart_sessions, timed_view_sessions, 'timed_view_sessions', NULL),
    ('strict_cart_to_checkout', strict_checkout_sessions, strict_cart_sessions, 'strict_cart_sessions', NULL),
    ('strict_checkout_to_purchase', strict_full_chain_sessions, strict_checkout_sessions, 'strict_checkout_sessions', NULL),
    ('strict_full_chain', strict_full_chain_sessions, timed_view_sessions, 'timed_view_sessions', NULL),
    ('tie_possible_cart', tie_possible_cart_sessions, timed_view_sessions, 'timed_view_sessions', NULL),
    ('tie_possible_checkout', tie_possible_checkout_sessions, timed_view_sessions, 'timed_view_sessions', NULL),
    ('tie_possible_full_chain', tie_possible_full_chain_sessions, timed_view_sessions, 'timed_view_sessions', NULL),
    ('cross_stage_timestamp_tie', cross_stage_tie_sessions, product_sessions, 'product_sessions', NULL),
    ('untimed_product_event_present', sessions_with_untimed_item_events, product_sessions, 'product_sessions', NULL),
    ('purchase_item_rows', purchase_item_rows, NULL, NULL, NULL),
    ('purchase_item_rows_missing_quantity', missing_purchase_quantity_rows, purchase_item_rows, 'purchase_item_rows', NULL),
    ('purchase_item_rows_nonpositive_quantity', nonpositive_purchase_quantity_rows, purchase_item_rows, 'purchase_item_rows', NULL),
    ('purchase_item_rows_positive_quantity', positive_purchase_quantity_rows, purchase_item_rows, 'purchase_item_rows', NULL),
    ('recorded_positive_purchase_quantity', IF(positive_purchase_quantity_rows > 0, recorded_purchase_quantity, NULL), NULL, NULL, NULL),
    ('pooled_progression_rate', NULL, n, 'timed_view_sessions_for_product', pooled_rate),
    ('view_interest_percent_rank_desc', NULL, n, 'timed_view_sessions_for_product', interest_rank_fraction),
    ('progression_screen_lower_bound', NULL, n, 'timed_view_sessions_for_product', GREATEST(0, midpoint - half_width)),
    ('progression_screen_upper_bound', NULL, n, 'timed_view_sessions_for_product', LEAST(1, midpoint + half_width))
  ]) AS metric
),
coverage_metrics AS (
  SELECT
    'coverage' AS section,
    event_name,
    CAST(NULL AS STRING) AS item_id,
    CAST(NULL AS STRING) AS item_name,
    CAST(NULL AS STRING) AS name_status,
    CAST(NULL AS STRING) AS progression_screen,
    metric.*
  FROM stage_coverage
  CROSS JOIN UNNEST([
    STRUCT('source_events' AS metric, CAST(source_events AS NUMERIC) AS metric_count,
      CAST(NULL AS INT64) AS denominator, CAST(NULL AS STRING) AS denominator_basis,
      CAST(NULL AS FLOAT64) AS statistic),
    ('events_without_usable_session', events_without_usable_session, source_events, 'source_events', NULL),
    ('untimed_events', untimed_events, source_events, 'source_events', NULL),
    ('events_without_items', empty_events, source_events, 'source_events', NULL),
    ('events_with_multiple_item_rows', events_with_multiple_item_rows, source_events, 'source_events', NULL),
    ('events_with_multiple_usable_ids', events_with_multiple_usable_ids, source_events, 'source_events', NULL),
    ('events_with_repeated_usable_ids', events_with_repeated_usable_ids, source_events, 'source_events', NULL),
    ('nonempty_events_without_usable_id', nonempty_events_without_usable_id, source_events - empty_events, 'nonempty_events', NULL),
    ('events_with_usable_id', events_with_usable_id, source_events, 'source_events', NULL),
    ('item_rows', item_rows, NULL, NULL, NULL),
    ('item_rows_missing_id', missing_id_rows, item_rows, 'item_rows', NULL),
    ('item_rows_blank_id', blank_id_rows, item_rows, 'item_rows', NULL),
    ('item_rows_placeholder_id', placeholder_id_rows, item_rows, 'item_rows', NULL),
    ('item_rows_usable_id', usable_id_rows, item_rows, 'item_rows', NULL),
    ('item_rows_without_usable_id_or_name', without_id_or_name_rows, item_rows, 'item_rows', NULL),
    ('eligible_event_product_pairs', eligible_event_product_pairs, NULL, NULL, NULL),
    ('eligible_usable_item_rows', eligible_usable_item_rows, usable_id_rows, 'usable_id_item_rows', NULL)
  ]) AS metric
),
product_rollup AS (
  SELECT
    COALESCE(SUM(view_events), 0) AS views,
    COALESCE(SUM(cart_events), 0) AS carts,
    COALESCE(SUM(checkout_events), 0) AS checkouts,
    COALESCE(SUM(purchase_events), 0) AS purchases,
    COUNTIF(NOT (
      product_sessions >= view_sessions AND view_sessions >= timed_view_sessions
      AND timed_view_sessions >= strict_cart_sessions
      AND strict_cart_sessions >= strict_checkout_sessions
      AND strict_checkout_sessions >= strict_full_chain_sessions
      AND cart_sessions >= strict_cart_sessions + tie_possible_cart_sessions
      AND checkout_sessions >= strict_checkout_sessions + tie_possible_checkout_sessions
      AND purchase_sessions >= strict_view_to_purchase_sessions + tie_possible_view_to_purchase_sessions
      AND purchase_sessions >= strict_full_chain_sessions + tie_possible_full_chain_sessions
      AND timed_view_sessions >= strict_view_to_purchase_sessions + tie_possible_view_to_purchase_sessions
      AND strict_view_to_purchase_sessions >= strict_full_chain_sessions
    )) AS progression_check_failures,
    COUNTIF(purchase_item_rows <> missing_purchase_quantity_rows
      + nonpositive_purchase_quantity_rows + positive_purchase_quantity_rows) AS quantity_check_failures
  FROM product_counts
),
validation AS (
  SELECT event_name, check_row.*
  FROM stage_inventory AS expected
  LEFT JOIN stage_coverage AS actual USING (event_name)
  LEFT JOIN product_stage_totals AS flattened USING (event_name)
  CROSS JOIN product_rollup AS totals
  CROSS JOIN UNNEST([
    STRUCT('profiled_event_and_item_counts' AS metric, COALESCE(
      source_events = expected_events AND empty_events = expected_empty
      AND item_rows = expected_items AND without_id_or_name_rows = expected_without_id_or_name,
      FALSE) AS check_passed),
    ('item_id_status_partition', COALESCE(
      missing_id_rows + blank_id_rows + placeholder_id_rows + usable_id_rows = item_rows, FALSE)),
    ('event_item_presence_partition', COALESCE(
      empty_events + nonempty_events_without_usable_id + events_with_usable_id = source_events, FALSE)),
    ('flattened_pairs_and_item_rows_reconcile', COALESCE(
      eligible_event_product_pairs = COALESCE(flattened.event_product_pairs, 0)
      AND eligible_usable_item_rows = COALESCE(flattened.item_occurrences, 0), FALSE)),
    ('product_event_counts_reconcile', COALESCE(flattened.event_product_pairs, 0) = CASE expected.event_name
      WHEN 'view_item' THEN totals.views
      WHEN 'add_to_cart' THEN totals.carts
      WHEN 'begin_checkout' THEN totals.checkouts
      WHEN 'purchase' THEN totals.purchases
    END)
  ]) AS check_row
  UNION ALL
  SELECT NULL, 'product_progression_bounds', progression_check_failures = 0 FROM product_rollup
  UNION ALL
  SELECT NULL, 'purchase_quantity_row_partition', quantity_check_failures = 0 FROM product_rollup
),
metrics AS (
  SELECT * FROM product_metrics
  UNION ALL
  SELECT * FROM coverage_metrics
)
SELECT
  section, event_name, item_id, item_name, name_status, progression_screen,
  metric, metric_count, denominator, denominator_basis,
  SAFE_DIVIDE(CAST(metric_count AS FLOAT64), denominator) AS rate,
  statistic, CAST(NULL AS BOOL) AS check_passed
FROM metrics
UNION ALL
SELECT 'validation', event_name, NULL, NULL, NULL, NULL,
  metric, NULL, NULL, NULL, NULL, NULL, check_passed
FROM validation
ORDER BY section, event_name, item_id, metric;
