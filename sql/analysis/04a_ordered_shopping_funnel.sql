-- GoogleSQL. Planned aggregate export: data/analysis/04a_ordered_shopping_funnel.csv
-- Population: all observed usable (user_pseudo_id, ga_session_id) pairs.
-- No acquisition eligibility filter, item-array requirement, or transaction deduplication.
-- A strict chain uses increasing timestamps. An equal-timestamp chain is only
-- a bound on what might have happened, because no secondary order is verified.
-- Boundary sensitivity omits sessions observed on either edge export-table date.
-- Missing progression describes the observed session, not consumer abandonment.
WITH source_events AS (
  SELECT
    user_pseudo_id,
    ARRAY(
      SELECT DISTINCT p.value.int_value
      FROM UNNEST(event_params) AS p
      WHERE p.key = 'ga_session_id' AND p.value.int_value IS NOT NULL
      LIMIT 2
    ) AS session_ids,
    IF(event_timestamp BETWEEN 1 AND 253402300799999999, event_timestamp, NULL)
      AS usable_ts,
    _TABLE_SUFFIX IN ('20201101', '20210131') AS edge_table,
    CASE event_name
      WHEN 'view_item' THEN 1
      WHEN 'add_to_cart' THEN 2
      WHEN 'begin_checkout' THEN 3
      WHEN 'purchase' THEN 4
      WHEN 'add_shipping_info' THEN 5
      WHEN 'add_payment_info' THEN 6
    END AS stage
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
),
keyed_events AS (
  SELECT
    -- Roll unusable pairs into one internal bucket for event coverage checks.
    IF(ARRAY_LENGTH(session_ids) = 1, user_pseudo_id, NULL) AS observed_id,
    IF(user_pseudo_id IS NOT NULL AND ARRAY_LENGTH(session_ids) = 1,
      session_ids[SAFE_OFFSET(0)], NULL) AS ga_session_id,
    usable_ts,
    edge_table,
    stage
  FROM source_events
),
session_events AS (
  SELECT
    observed_id,
    ga_session_id,
    observed_id IS NOT NULL AS usable_pair,
    LOGICAL_OR(edge_table) AS edge_session,
    COUNT(*) AS event_rows,
    COUNTIF(stage = 1) AS view_events,
    COUNTIF(stage = 2) AS cart_events,
    COUNTIF(stage = 3) AS checkout_events,
    COUNTIF(stage = 4) AS purchase_events,
    COUNTIF(stage = 5) AS shipping_events,
    COUNTIF(stage = 6) AS payment_events,
    COUNTIF(stage BETWEEN 1 AND 4 AND usable_ts IS NULL) AS untimed_core_events,
    MIN(IF(stage = 1, usable_ts, NULL)) AS first_view,
    MIN(IF(stage = 2, usable_ts, NULL)) AS first_cart,
    MIN(IF(stage = 3, usable_ts, NULL)) AS first_checkout,
    MAX(IF(stage = 3, usable_ts, NULL)) AS last_checkout,
    MAX(IF(stage = 4, usable_ts, NULL)) AS last_purchase,
    ARRAY_AGG(
      IF(observed_id IS NOT NULL AND stage BETWEEN 1 AND 4 AND usable_ts IS NOT NULL,
        STRUCT(stage AS stage, usable_ts AS ts), NULL) IGNORE NULLS
    ) AS timed_core
  FROM keyed_events
  GROUP BY observed_id, ga_session_id
),
cart_steps AS (
  SELECT
    *,
    -- The earliest qualifying endpoint leaves the most room for later steps.
    (SELECT AS STRUCT
      MIN(IF(e.ts > first_view, e.ts, NULL)) AS strict_ts,
      MIN(IF(e.ts >= first_view, e.ts, NULL)) AS possible_ts
      FROM UNNEST(timed_core) AS e WHERE e.stage = 2
    ) AS ordered_cart,
    EXISTS (
      SELECT 1 FROM UNNEST(timed_core) AS e
      GROUP BY e.ts HAVING COUNT(DISTINCT e.stage) > 1
    ) AS has_cross_stage_tie
  FROM session_events
),
checkout_steps AS (
  SELECT
    *,
    (SELECT AS STRUCT
      MIN(IF(e.ts > ordered_cart.strict_ts, e.ts, NULL)) AS strict_ts,
      MIN(IF(e.ts >= ordered_cart.possible_ts, e.ts, NULL)) AS possible_ts
      FROM UNNEST(timed_core) AS e WHERE e.stage = 3
    ) AS ordered_checkout
  FROM cart_steps
),
session_paths AS (
  SELECT
    * EXCEPT(timed_core),
    CASE
      WHEN last_purchase > ordered_checkout.strict_ts THEN 4
      WHEN ordered_checkout.strict_ts IS NOT NULL THEN 3
      WHEN ordered_cart.strict_ts IS NOT NULL THEN 2
      WHEN first_view IS NOT NULL THEN 1
      ELSE 0
    END AS strict_depth,
    CASE
      WHEN last_purchase >= ordered_checkout.possible_ts THEN 4
      WHEN ordered_checkout.possible_ts IS NOT NULL THEN 3
      WHEN ordered_cart.possible_ts IS NOT NULL THEN 2
      WHEN first_view IS NOT NULL THEN 1
      ELSE 0
    END AS possible_depth,
    CASE
      WHEN cart_events = 0 THEN NULL
      WHEN last_checkout > first_cart OR last_purchase > first_cart THEN 'later_stage_observed'
      WHEN untimed_core_events > 0 THEN 'untimed_core_event_present'
      WHEN last_checkout = first_cart OR last_purchase = first_cart THEN 'timestamp_tie'
      ELSE 'no_later_stage_observed'
    END AS cart_outcome,
    CASE
      WHEN checkout_events = 0 THEN NULL
      WHEN last_purchase > first_checkout THEN 'later_stage_observed'
      WHEN untimed_core_events > 0 THEN 'untimed_core_event_present'
      WHEN last_purchase = first_checkout THEN 'timestamp_tie'
      ELSE 'no_later_stage_observed'
    END AS checkout_outcome
  FROM checkout_steps
),
scoped_paths AS (
  SELECT population, paths.*
  FROM session_paths AS paths
  CROSS JOIN UNNEST(IF(usable_pair AND NOT edge_session,
    ['all_observed_sessions', 'excluding_boundary_sessions'],
    ['all_observed_sessions'])) AS population
),
scope_totals AS (
  SELECT
    population,
    COUNTIF(usable_pair) AS sessions,
    COUNT(DISTINCT observed_id) AS observed_ids,
    COUNTIF(usable_pair AND edge_session) AS boundary_sessions,
    COUNTIF(usable_pair AND has_cross_stage_tie) AS cross_stage_tie_sessions,
    COUNTIF(usable_pair AND possible_depth > strict_depth) AS tie_changes_depth_sessions,
    COUNTIF(usable_pair AND untimed_core_events > 0) AS untimed_core_sessions,
    COUNTIF(usable_pair AND purchase_events > 0 AND strict_depth < 4) AS purchases_without_strict_chain,
    COUNTIF(usable_pair AND possible_depth = 4 AND strict_depth < 4) AS tie_possible_completions,
    COALESCE(SUM(event_rows), 0) AS event_rows,
    COALESCE(SUM(IF(usable_pair, 0, event_rows)), 0) AS excluded_event_rows,
    COALESCE(SUM(untimed_core_events), 0) AS untimed_core_event_rows,
    STRUCT(
      COALESCE(SUM(view_events), 0) AS views,
      COALESCE(SUM(cart_events), 0) AS carts,
      COALESCE(SUM(checkout_events), 0) AS checkouts,
      COALESCE(SUM(purchase_events), 0) AS purchases,
      COALESCE(SUM(shipping_events), 0) AS shipping,
      COALESCE(SUM(payment_events), 0) AS payment
    ) AS stage_events,
    STRUCT(
      COUNTIF(usable_pair AND view_events > 0) AS views,
      COUNTIF(usable_pair AND cart_events > 0) AS carts,
      COUNTIF(usable_pair AND checkout_events > 0) AS checkouts,
      COUNTIF(usable_pair AND purchase_events > 0) AS purchases,
      COUNTIF(usable_pair AND shipping_events > 0) AS shipping,
      COUNTIF(usable_pair AND payment_events > 0) AS payment,
      COUNTIF(usable_pair AND strict_depth >= 1) AS ordered_views,
      COUNTIF(usable_pair AND strict_depth >= 2) AS ordered_carts,
      COUNTIF(usable_pair AND strict_depth >= 3) AS ordered_checkouts,
      COUNTIF(usable_pair AND strict_depth = 4) AS ordered_purchases,
      COUNTIF(usable_pair AND possible_depth >= 2 AND strict_depth < 2) AS tie_carts,
      COUNTIF(usable_pair AND possible_depth >= 3 AND strict_depth < 3) AS tie_checkouts,
      COUNTIF(usable_pair AND strict_depth = 0) AS no_timed_view,
      COUNTIF(usable_pair AND strict_depth = 1) AS deepest_view,
      COUNTIF(usable_pair AND strict_depth = 2) AS deepest_cart,
      COUNTIF(usable_pair AND strict_depth = 3) AS deepest_checkout,
      COUNTIF(usable_pair AND cart_outcome = 'later_stage_observed') AS cart_later,
      COUNTIF(usable_pair AND cart_outcome = 'untimed_core_event_present') AS cart_untimed,
      COUNTIF(usable_pair AND cart_outcome = 'timestamp_tie') AS cart_tie,
      COUNTIF(usable_pair AND cart_outcome = 'no_later_stage_observed') AS cart_incomplete,
      COUNTIF(usable_pair AND checkout_outcome = 'later_stage_observed') AS checkout_later,
      COUNTIF(usable_pair AND checkout_outcome = 'untimed_core_event_present') AS checkout_untimed,
      COUNTIF(usable_pair AND checkout_outcome = 'timestamp_tie') AS checkout_tie,
      COUNTIF(usable_pair AND checkout_outcome = 'no_later_stage_observed') AS checkout_incomplete
    ) AS c
  FROM UNNEST(['all_observed_sessions', 'excluding_boundary_sessions']) AS population
  LEFT JOIN scoped_paths USING (population)
  GROUP BY population
),
counts AS (
  SELECT
    *,
    MAX(IF(population = 'all_observed_sessions', sessions - boundary_sessions, NULL)) OVER ()
      = MAX(IF(population = 'excluding_boundary_sessions', sessions, NULL)) OVER ()
      AS boundary_session_partition
  FROM scope_totals
),
metric_rows AS (
  SELECT population, metric.*
  FROM counts
  CROSS JOIN UNNEST([
    STRUCT('population' AS section, 'observed_sessions' AS metric, sessions AS count,
      CAST(NULL AS INT64) AS denominator, CAST(NULL AS STRING) AS denominator_basis),
    ('population', 'distinct_observed_pseudonymous_ids', observed_ids, NULL, NULL),
    ('population', 'event_rows_before_session_key_exclusion', event_rows, NULL, NULL),
    ('population', 'event_rows_without_usable_session_pair', excluded_event_rows, event_rows, 'event_rows'),
    ('population', 'boundary_sessions', boundary_sessions, sessions, 'all_sessions_in_scope'),
    ('coverage', 'view_item_events', stage_events.views, NULL, NULL),
    ('coverage', 'add_to_cart_events', stage_events.carts, NULL, NULL),
    ('coverage', 'begin_checkout_events', stage_events.checkouts, NULL, NULL),
    ('coverage', 'purchase_events', stage_events.purchases, NULL, NULL),
    ('coverage', 'add_shipping_info_events', stage_events.shipping, NULL, NULL),
    ('coverage', 'add_payment_info_events', stage_events.payment, NULL, NULL),
    ('coverage', 'untimed_core_event_rows', untimed_core_event_rows, NULL, NULL),
    ('coverage', 'sessions_with_untimed_core_events', untimed_core_sessions, sessions, 'all_sessions_in_scope'),
    ('independent_stage', 'view_item', c.views, sessions, 'all_sessions_in_scope'),
    ('independent_stage', 'add_to_cart', c.carts, sessions, 'all_sessions_in_scope'),
    ('independent_stage', 'begin_checkout', c.checkouts, sessions, 'all_sessions_in_scope'),
    ('independent_stage', 'purchase', c.purchases, sessions, 'all_sessions_in_scope'),
    ('checkout_diagnostic', 'add_shipping_info_present', c.shipping, sessions, 'all_sessions_in_scope'),
    ('checkout_diagnostic', 'add_payment_info_present', c.payment, sessions, 'all_sessions_in_scope'),
    ('ordered_reach', 'view_item', c.ordered_views, sessions, 'all_sessions_in_scope'),
    ('ordered_reach', 'add_to_cart', c.ordered_carts, sessions, 'all_sessions_in_scope'),
    ('ordered_reach', 'begin_checkout', c.ordered_checkouts, sessions, 'all_sessions_in_scope'),
    ('ordered_reach', 'purchase', c.ordered_purchases, sessions, 'all_sessions_in_scope'),
    ('from_timed_view', 'view_item', c.ordered_views, c.ordered_views, 'timed_view_sessions'),
    ('from_timed_view', 'add_to_cart', c.ordered_carts, c.ordered_views, 'timed_view_sessions'),
    ('from_timed_view', 'begin_checkout', c.ordered_checkouts, c.ordered_views, 'timed_view_sessions'),
    ('from_timed_view', 'purchase', c.ordered_purchases, c.ordered_views, 'timed_view_sessions'),
    ('stage_progression', 'view_to_cart', c.ordered_carts, c.ordered_views, 'ordered_view_sessions'),
    ('stage_progression', 'cart_to_checkout', c.ordered_checkouts, c.ordered_carts, 'ordered_cart_sessions'),
    ('stage_progression', 'checkout_to_purchase', c.ordered_purchases, c.ordered_checkouts, 'ordered_checkout_sessions'),
    ('deepest_strict_stage', 'no_timed_view', c.no_timed_view, sessions, 'all_sessions_in_scope'),
    ('deepest_strict_stage', 'view', c.deepest_view, sessions, 'all_sessions_in_scope'),
    ('deepest_strict_stage', 'cart', c.deepest_cart, sessions, 'all_sessions_in_scope'),
    ('deepest_strict_stage', 'checkout', c.deepest_checkout, sessions, 'all_sessions_in_scope'),
    ('deepest_strict_stage', 'purchase', c.ordered_purchases, sessions, 'all_sessions_in_scope'),
    ('purchase_path', 'with_strict_complete_chain', c.ordered_purchases, c.purchases, 'purchase_sessions'),
    ('purchase_path', 'without_strict_complete_chain', purchases_without_strict_chain, c.purchases, 'purchase_sessions'),
    ('purchase_path', 'tie_possible_complete_chain', tie_possible_completions, c.purchases, 'purchase_sessions'),
    ('purchase_path', 'without_complete_timed_chain_even_allowing_ties',
      purchases_without_strict_chain - tie_possible_completions, c.purchases, 'purchase_sessions'),
    ('timestamp_ties', 'cross_stage_tie', cross_stage_tie_sessions, sessions, 'all_sessions_in_scope'),
    ('timestamp_ties', 'tie_can_change_deepest_stage', tie_changes_depth_sessions, sessions, 'all_sessions_in_scope'),
    ('timestamp_ties', 'cart_reachable_only_allowing_ties', c.tie_carts, sessions, 'all_sessions_in_scope'),
    ('timestamp_ties', 'checkout_reachable_only_allowing_ties', c.tie_checkouts, sessions, 'all_sessions_in_scope'),
    ('cart_journey', 'later_checkout_or_purchase_observed', c.cart_later, c.carts, 'cart_sessions'),
    ('cart_journey', 'timestamp_tie', c.cart_tie, c.carts, 'cart_sessions'),
    ('cart_journey', 'untimed_core_event_present', c.cart_untimed, c.carts, 'cart_sessions'),
    ('cart_journey', 'no_later_checkout_or_purchase_observed', c.cart_incomplete, c.carts, 'cart_sessions'),
    ('checkout_journey', 'later_purchase_observed', c.checkout_later, c.checkouts, 'checkout_sessions'),
    ('checkout_journey', 'timestamp_tie', c.checkout_tie, c.checkouts, 'checkout_sessions'),
    ('checkout_journey', 'untimed_core_event_present', c.checkout_untimed, c.checkouts, 'checkout_sessions'),
    ('checkout_journey', 'no_later_purchase_observed', c.checkout_incomplete, c.checkouts, 'checkout_sessions')
  ]) AS metric
),
validation_rows AS (
  SELECT population, validation.*
  FROM counts
  CROSS JOIN UNNEST([
    STRUCT('ordered_stage_counts_monotonic' AS metric,
      sessions >= c.ordered_views AND c.ordered_views >= c.ordered_carts
      AND c.ordered_carts >= c.ordered_checkouts AND c.ordered_checkouts >= c.ordered_purchases AS check_passed),
    ('ordered_counts_within_independent_counts',
      c.ordered_views <= c.views AND c.ordered_carts <= c.carts
      AND c.ordered_checkouts <= c.checkouts AND c.ordered_purchases <= c.purchases),
    ('deepest_stage_partition',
      c.no_timed_view + c.deepest_view + c.deepest_cart + c.deepest_checkout + c.ordered_purchases = sessions),
    ('purchase_session_partition', c.ordered_purchases + purchases_without_strict_chain = c.purchases
      AND tie_possible_completions <= purchases_without_strict_chain),
    ('cart_journey_partition', c.cart_later + c.cart_untimed + c.cart_tie + c.cart_incomplete = c.carts),
    ('checkout_journey_partition',
      c.checkout_later + c.checkout_untimed + c.checkout_tie + c.checkout_incomplete = c.checkouts),
    ('depth_changing_ties_have_cross_stage_ties', tie_changes_depth_sessions <= cross_stage_tie_sessions),
    ('boundary_session_partition', boundary_session_partition),
    ('published_profile_population_totals',
      IF(population = 'all_observed_sessions',
        sessions = 360129 AND observed_ids = 270154 AND event_rows = 4295584
        AND excluded_event_rows = 0 AND untimed_core_event_rows = 0, NULL)),
    ('published_profile_event_counts',
      IF(population = 'all_observed_sessions',
        stage_events.views = 386068 AND stage_events.carts = 58543
        AND stage_events.checkouts = 38757 AND stage_events.purchases = 5692
        AND stage_events.shipping = 19722 AND stage_events.payment = 13899, NULL))
  ]) AS validation
  WHERE validation.check_passed IS NOT NULL
)
SELECT
  population, section, metric, count, denominator, denominator_basis,
  SAFE_DIVIDE(count, denominator) AS rate, CAST(NULL AS BOOL) AS check_passed
FROM metric_rows
UNION ALL
SELECT population, 'validation', metric, NULL, NULL, NULL, NULL, check_passed
FROM validation_rows
ORDER BY population, section, metric;
