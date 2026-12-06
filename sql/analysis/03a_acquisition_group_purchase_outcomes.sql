-- BigQuery Standard SQL (GoogleSQL)
-- Phase 2: observed purchase events by Phase 1 first-user acquisition category.
-- Acquisition eligibility and category definitions come from 02a.
-- UTC first-touch dates and literal daily suffixes use the same inclusive window.
-- Descriptive observation-window comparison. Later acquisitions have less
-- follow-up time before the last export. Rates do not use equal follow-up.
-- Purchaser rate is the percentage of acquired IDs with at least one included event.
-- Purchase-event intensity is included events divided by acquired IDs.
-- First-user attribution describes acquisition. Purchases may be repeat purchases.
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
    ecommerce.purchase_revenue_in_usd AS purchase_revenue_usd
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
purchase_events AS (
  SELECT
    user_pseudo_id,
    usable_event_timestamp,
    -- Structured IDs follow the 05d/05e trim and placeholder rules.
    CASE WHEN LOWER(transaction_id) NOT IN ('', '(not set)', '(unknown)', 'unknown', 'n/a')
      THEN transaction_id
    END AS usable_transaction_id,
    purchase_revenue_usd
  FROM events
  WHERE event_name = 'purchase'
),
linked AS (
  SELECT
    cohort.user_pseudo_id,
    cohort.pair_status,
    cohort.source_status,
    cohort.first_user_source,
    cohort.medium_status,
    cohort.first_user_medium,
    CASE
      WHEN purchase.user_pseudo_id IS NULL THEN 'no_purchase_event'
      WHEN purchase.usable_event_timestamp IS NULL THEN 'unusable_timestamp'
      WHEN purchase.usable_event_timestamp < cohort.earliest_first_touch THEN 'pre_first_touch'
      ELSE 'included'
    END AS purchase_status,
    purchase.usable_transaction_id,
    purchase.purchase_revenue_usd,
    -- Keep zero. Flag null, negative and nonfinite values separately per 05d.
    CASE WHEN purchase.purchase_revenue_usd >= 0
      AND NOT IS_NAN(purchase.purchase_revenue_usd) AND NOT IS_INF(purchase.purchase_revenue_usd)
      THEN purchase.purchase_revenue_usd
    END AS usable_purchase_revenue_usd
  FROM category_input AS cohort
  -- A purchase export row can match only one eligible ID row. No arrays are expanded.
  LEFT JOIN purchase_events AS purchase USING (user_pseudo_id)
),
outcomes AS (
  SELECT
    IF(GROUPING(pair_status) = 1, 'reconciliation', 'category') AS row_type,
    pair_status,
    source_status,
    first_user_source,
    medium_status,
    first_user_medium,
    COUNT(DISTINCT user_pseudo_id) AS newly_acquired_ids,
    COUNT(DISTINCT IF(purchase_status = 'included', user_pseudo_id, NULL))
      AS ids_with_purchase_event,
    COUNTIF(purchase_status = 'included') AS purchase_event_count,
    COUNTIF(purchase_status != 'no_purchase_event') AS linked_purchase_event_count,
    COUNTIF(purchase_status = 'pre_first_touch') AS excluded_pre_first_touch_purchase_events,
    COUNTIF(purchase_status = 'unusable_timestamp') AS excluded_unusable_timestamp_purchase_events,
    COUNTIF(purchase_status = 'included' AND usable_transaction_id IS NULL)
      AS purchase_events_missing_usable_transaction_id,
    COUNTIF(purchase_status = 'included' AND usable_transaction_id IS NOT NULL)
      AS purchase_events_with_usable_transaction_id,
    COUNT(DISTINCT IF(purchase_status = 'included', usable_transaction_id, NULL))
      AS distinct_usable_transaction_ids,
    COUNTIF(purchase_status = 'included' AND purchase_revenue_usd IS NULL)
      AS purchase_events_missing_structured_usd_revenue,
    COUNTIF(purchase_status = 'included' AND purchase_revenue_usd IS NOT NULL
      AND usable_purchase_revenue_usd IS NULL) AS purchase_events_with_invalid_structured_usd_revenue,
    COUNTIF(purchase_status = 'included' AND usable_purchase_revenue_usd IS NOT NULL)
      AS purchase_events_with_usable_structured_usd_revenue,
    -- Zero is a subset of usable revenue.
    COUNTIF(purchase_status = 'included' AND usable_purchase_revenue_usd = 0)
      AS purchase_events_with_zero_structured_usd_revenue,
    -- Sum usable recorded purchase-event USD values only. No imputation or
    -- transaction deduplication. The result is a sum of event values.
    SUM(IF(purchase_status = 'included', usable_purchase_revenue_usd, NULL))
      AS recorded_purchase_event_revenue_usd
  FROM linked
  GROUP BY GROUPING SETS (
    (pair_status, source_status, first_user_source, medium_status, first_user_medium),
    ()
  )
),
chronology_audit AS (
  SELECT
    COUNT(*) AS chronology_exception_ids,
    (
      SELECT COUNT(*)
      FROM purchase_events AS purchase
      JOIN classified AS id USING (user_pseudo_id)
      WHERE id.acquisition_class = 'chronology_exception'
        AND purchase.usable_event_timestamp < id.latest_first_touch
    ) AS pre_first_touch_purchase_events_for_chronology_exceptions
  FROM classified
  WHERE acquisition_class = 'chronology_exception'
),
-- Frozen category counts verified against the saved 02a CSV.
approved_02a AS (
  SELECT *
  FROM UNNEST(ARRAY<STRUCT<
    pair_status STRING, source_status STRING, first_user_source STRING,
    medium_status STRING, first_user_medium STRING, newly_acquired_ids INT64
  >>[
    ('pair_observed', 'recorded', 'google', 'recorded', 'organic', 77850),
    ('pair_observed', 'recorded', '(direct)', 'recorded', '(none)', 52746),
    ('pair_observed', 'unknown', '<Other>', 'unknown', '<Other>', 39232),
    ('pair_unresolved', 'conflicting', NULL, 'conflicting', NULL, 34772),
    ('pair_observed', 'unknown', '<Other>', 'recorded', 'referral', 20303),
    ('pair_observed', 'recorded', 'google', 'recorded', 'cpc', 11779),
    ('pair_observed', 'recorded', 'shop.googlemerchandisestore.com', 'recorded', 'referral', 10973),
    ('pair_observed', 'unknown', '<Other>', 'recorded', 'organic', 7127),
    ('pair_unresolved', 'unknown', '<Other>', 'conflicting', NULL, 1003),
    ('pair_unresolved', 'conflicting', NULL, 'recorded', 'referral', 597),
    ('pair_unresolved', 'recorded', 'google', 'conflicting', NULL, 521),
    ('pair_unresolved', 'conflicting', NULL, 'recorded', 'organic', 364),
    ('pair_observed', 'unknown', '(data deleted)', 'unknown', '(data deleted)', 32),
    ('pair_observed', 'recorded', 'google', 'unknown', '<Other>', 1),
    ('pair_observed', 'unknown', '<Other>', 'unknown', '(data deleted)', 1)
  ])
),
observed_categories AS (
  SELECT
    pair_status, source_status, first_user_source, medium_status, first_user_medium,
    newly_acquired_ids
  FROM outcomes
  WHERE row_type = 'category'
),
category_mismatches AS (
  (SELECT * FROM observed_categories EXCEPT DISTINCT SELECT * FROM approved_02a)
  UNION ALL
  (SELECT * FROM approved_02a EXCEPT DISTINCT SELECT * FROM observed_categories)
),
checks AS (
  SELECT
    (SELECT COUNT(*) FROM category_input) AS eligible_id_rows,
    COALESCE(SUM(newly_acquired_ids), 0) AS category_acquired_ids,
    COALESCE(SUM(purchase_event_count), 0) AS category_purchase_events,
    COALESCE(SUM(ids_with_purchase_event), 0) AS category_purchaser_ids,
    257301 AS expected_acquired_ids,
    COUNT(*) AS observed_acquisition_categories,
    NOT EXISTS (SELECT 1 FROM category_mismatches) AS categories_match_02a
  FROM outcomes
  WHERE row_type = 'category'
)
SELECT
  outcomes.*,
  100 * SAFE_DIVIDE(ids_with_purchase_event, newly_acquired_ids) AS observed_purchaser_rate_pct,
  SAFE_DIVIDE(purchase_event_count, newly_acquired_ids) AS purchase_events_per_acquired_id,
  CASE
    WHEN purchase_event_count = 0 THEN 'no_purchase_events'
    WHEN purchase_events_with_usable_structured_usd_revenue < purchase_event_count THEN 'incomplete'
    ELSE 'complete'
  END AS structured_usd_revenue_coverage,
  linked_purchase_event_count = purchase_event_count + excluded_pre_first_touch_purchase_events
    + excluded_unusable_timestamp_purchase_events AS purchase_event_counts_reconcile,
  purchase_event_count = purchase_events_missing_usable_transaction_id
    + purchase_events_with_usable_transaction_id AS transaction_id_counts_reconcile,
  purchase_event_count = purchase_events_missing_structured_usd_revenue
    + purchase_events_with_invalid_structured_usd_revenue
    + purchase_events_with_usable_structured_usd_revenue
    AND purchase_events_with_zero_structured_usd_revenue <= purchase_events_with_usable_structured_usd_revenue
    AS usd_revenue_counts_reconcile,
  IF(row_type = 'reconciliation', expected_acquired_ids, NULL) AS expected_acquired_ids,
  IF(row_type = 'reconciliation', newly_acquired_ids - expected_acquired_ids, NULL)
    AS acquisition_reconciliation_difference,
  IF(row_type = 'reconciliation',
    newly_acquired_ids = expected_acquired_ids
      AND newly_acquired_ids = eligible_id_rows
      AND newly_acquired_ids = category_acquired_ids
      AND observed_acquisition_categories = 15
      AND categories_match_02a,
    NULL) AS acquisition_counts_reconcile,
  IF(row_type = 'reconciliation', observed_acquisition_categories, NULL)
    AS observed_acquisition_categories,
  IF(row_type = 'reconciliation', categories_match_02a AND observed_acquisition_categories = 15, NULL)
    AS acquisition_category_counts_match_02a,
  IF(row_type = 'reconciliation',
    purchase_event_count = category_purchase_events
      AND ids_with_purchase_event = category_purchaser_ids
      AND excluded_pre_first_touch_purchase_events = 0,
    NULL) AS category_purchase_counts_reconcile,
  IF(row_type = 'reconciliation', chronology_exception_ids, NULL) AS chronology_exception_ids,
  IF(row_type = 'reconciliation', chronology_exception_ids = 3, NULL)
    AS chronology_exception_count_matches_02a,
  IF(row_type = 'reconciliation', pre_first_touch_purchase_events_for_chronology_exceptions, NULL)
    AS pre_first_touch_purchase_events_for_chronology_exceptions
FROM outcomes
CROSS JOIN checks
CROSS JOIN chronology_audit
ORDER BY row_type, newly_acquired_ids DESC, pair_status, source_status, first_user_source,
  medium_status, first_user_medium;
