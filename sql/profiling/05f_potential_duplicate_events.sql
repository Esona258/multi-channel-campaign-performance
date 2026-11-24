-- GoogleSQL
WITH repeated_signatures AS (
  SELECT
    event_name,
    COUNT(*) AS events_in_signature
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
    AND user_pseudo_id IS NOT NULL
    AND TRIM(user_pseudo_id) != ''
    AND event_date IS NOT NULL
    AND event_name IS NOT NULL
    AND event_timestamp BETWEEN 1 AND 253402300799999999
  GROUP BY user_pseudo_id, event_date, event_name, event_timestamp
  HAVING COUNT(*) > 1
)
SELECT
  event_name,
  COUNT(*) AS repeated_signature_count,
  SUM(events_in_signature) AS events_in_repeated_signatures,
  SUM(events_in_signature - 1) AS events_beyond_one_per_signature,
  MAX(events_in_signature) AS largest_signature_group
FROM repeated_signatures
GROUP BY event_name
ORDER BY events_beyond_one_per_signature DESC, event_name;
