-- BigQuery Standard SQL (GoogleSQL)
WITH event_identifiers AS (
  SELECT
    user_pseudo_id,
    event_name,
    ARRAY(
      SELECT DISTINCT param.value.int_value
      FROM UNNEST(event_params) AS param
      WHERE param.key = 'ga_session_id'
        AND param.value.int_value IS NOT NULL
      LIMIT 2
    ) AS session_ids
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
),
identifier_counts AS (
  SELECT
    user_pseudo_id,
    IF(
      ARRAY_LENGTH(session_ids) = 1,
      session_ids[SAFE_OFFSET(0)],
      NULL
    ) AS ga_session_id,
    COUNT(*) AS event_count,
    COUNTIF(event_name = 'session_start') AS session_start_event_count,
    COUNTIF(ARRAY_LENGTH(session_ids) = 0) AS missing_session_id_event_count,
    COUNTIF(ARRAY_LENGTH(session_ids) > 1) AS conflicting_session_id_event_count
  FROM event_identifiers
  GROUP BY user_pseudo_id, ga_session_id
)
SELECT
  COUNT(DISTINCT user_pseudo_id) AS pseudonymous_user_count,
  COUNTIF(
    user_pseudo_id IS NOT NULL AND ga_session_id IS NOT NULL
  ) AS observed_session_count,
  COALESCE(SUM(session_start_event_count), 0) AS session_start_event_count,
  COALESCE(SUM(IF(user_pseudo_id IS NULL, event_count, 0)), 0)
    AS missing_user_id_event_count,
  COALESCE(SUM(missing_session_id_event_count), 0)
    AS missing_session_id_event_count,
  COALESCE(SUM(conflicting_session_id_event_count), 0)
    AS conflicting_session_id_event_count,
  COALESCE(SUM(IF(
    user_pseudo_id IS NULL OR ga_session_id IS NULL,
    event_count,
    0
  )), 0) AS events_without_usable_session_pair
FROM identifier_counts;
