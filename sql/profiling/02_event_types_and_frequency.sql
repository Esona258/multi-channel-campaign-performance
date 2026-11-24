-- BigQuery Standard SQL (GoogleSQL)
WITH event_counts AS (
  SELECT
    GROUPING(event_name) AS event_name_is_aggregated,
    GROUPING(event_date) AS event_date_is_aggregated,
    event_name,
    event_date,
    COUNT(*) AS event_count,
    COUNTIF(event_date IS NULL) AS missing_event_date_count,
    COUNTIF(
      event_date IS NOT NULL
      AND event_date != _TABLE_SUFFIX
    ) AS date_mismatch_count
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
  GROUP BY GROUPING SETS ((), (event_name), (event_date))
)
SELECT
  CASE
    WHEN event_name_is_aggregated = 0 THEN 'event_type'
    WHEN event_date_is_aggregated = 0 THEN 'event_date'
    ELSE 'overall'
  END AS summary_type,
  event_name,
  event_date,
  event_count,
  SAFE_DIVIDE(
    event_count,
    MAX(IF(
      event_name_is_aggregated = 1 AND event_date_is_aggregated = 1,
      event_count,
      NULL
    )) OVER ()
  ) AS share_of_all_events,
  missing_event_date_count,
  date_mismatch_count
FROM event_counts
ORDER BY
  event_name_is_aggregated + event_date_is_aggregated DESC,
  event_name_is_aggregated,
  IF(event_name_is_aggregated = 0, event_count, NULL) DESC,
  event_name,
  event_date;
