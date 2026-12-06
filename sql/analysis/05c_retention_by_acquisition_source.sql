-- GoogleSQL. Export the final result as data/analysis/05c_retention_by_acquisition_source.csv.
-- Same 03e labels and cohort, 05a returns and 05b transaction ID rules.
-- All labels are retrospective. Even early_14_day evidence can reflect a return.
-- Changed-label shares by return status are a diagnostic, not a bias correction.
CREATE TEMP FUNCTION field_status(lo STRING, hi STRING) AS (
  CASE WHEN lo IS NULL THEN 'missing' WHEN lo <> hi THEN 'conflicting'
    WHEN lo IN ('<Other>', '(data deleted)') THEN 'unknown' ELSE 'recorded' END
);

CREATE TEMP FUNCTION acquisition_label(
  min_source STRING, max_source STRING, min_medium STRING, max_medium STRING, complete BOOL
) AS (
  STRUCT(
    CASE
      WHEN min_source IS NULL OR min_medium IS NULL
        OR min_source <> max_source OR min_medium <> max_medium THEN 'pair_unresolved'
      WHEN NOT complete THEN 'pair_not_observed'
      ELSE 'pair_observed'
    END AS pair_status,
    field_status(min_source, max_source) AS source_status,
    IF(min_source = max_source
      AND NOT (min_medium IS NOT NULL AND min_medium = max_medium AND NOT complete),
      min_source, NULL) AS first_user_source,
    field_status(min_medium, max_medium) AS medium_status,
    IF(min_medium = max_medium
      AND NOT (min_source IS NOT NULL AND min_source = max_source AND NOT complete),
      min_medium, NULL) AS first_user_medium
  )
);

CREATE TEMP TABLE events AS
SELECT
  user_pseudo_id,
  IF(user_first_touch_timestamp BETWEEN 1 AND 253402300799999999,
    user_first_touch_timestamp, NULL) AS first_touch,
  IF(event_timestamp BETWEEN 1 AND 253402300799999999, event_timestamp, NULL) AS ts,
  -- 03e uses TRIM only to detect blanks and retains the original nonblank value.
  CASE WHEN TRIM(traffic_source.source) <> '' THEN traffic_source.source END AS source,
  CASE WHEN TRIM(traffic_source.medium) <> '' THEN traffic_source.medium END AS medium,
  (SELECT IF(COUNT(DISTINCT p.value.int_value) = 1, MIN(p.value.int_value), NULL)
   FROM UNNEST(event_params) AS p WHERE p.key = 'ga_session_id') AS session_id,
  event_name,
  TRIM(ecommerce.transaction_id) AS transaction_id
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  AND REGEXP_CONTAINS(_TABLE_SUFFIX, r'^[0-9]{8}$')
  AND user_pseudo_id IS NOT NULL;

CREATE TEMP TABLE eligible AS
WITH per_id AS (
  SELECT user_pseudo_id, MIN(first_touch) AS first_touch,
    MAX(first_touch) AS latest_first_touch, MIN(ts) AS earliest_event,
    MIN(source) AS min_source, MAX(source) AS max_source,
    MIN(medium) AS min_medium, MAX(medium) AS max_medium,
    COUNTIF(source IS NOT NULL AND medium IS NOT NULL) > 0 AS complete
  FROM events GROUP BY user_pseudo_id
)
SELECT user_pseudo_id, first_touch,
  FORMAT_DATE('%Y-%m', DATE(TIMESTAMP_MICROS(first_touch), 'UTC')) AS acquisition_month,
  acquisition_label(min_source, max_source, min_medium, max_medium, complete) AS original
FROM per_id
WHERE first_touch = latest_first_touch AND first_touch <= earliest_event
  AND first_touch >= UNIX_MICROS(TIMESTAMP '2020-11-02 00:00:00+00')
  AND first_touch + 1209600000000 <= UNIX_MICROS(TIMESTAMP '2021-01-31 00:00:00+00');

CREATE TEMP TABLE evidence AS
SELECT e.user_pseudo_id, e.ts, e.source, e.medium, e.session_id, e.event_name,
  e.transaction_id, e.ts - c.first_touch AS elapsed_us, scope
FROM eligible AS c JOIN events AS e USING (user_pseudo_id)
CROSS JOIN UNNEST(['early', 'full']) AS scope
WHERE (scope = 'early' AND e.ts >= c.first_touch AND e.ts < c.first_touch + 1209600000000)
   OR (scope = 'full' AND (c.original.source_status = 'conflicting'
     OR c.original.medium_status = 'conflicting'));

WITH sessions AS (
  SELECT scope, user_pseudo_id, session_id, MIN(ts) AS start_ts, MIN(elapsed_us) AS start_us,
    MIN(source) AS min_source, MAX(source) AS max_source,
    MIN(medium) AS min_medium, MAX(medium) AS max_medium,
    COUNTIF(source IS NOT NULL AND medium IS NOT NULL) > 0 AS complete
  FROM evidence
  WHERE session_id IS NOT NULL
  GROUP BY scope, user_pseudo_id, session_id
),
session_order AS (
  SELECT *, MIN(start_ts) OVER (PARTITION BY scope, user_pseudo_id) AS earliest_ts
  FROM sessions
),
session_evidence AS (
  SELECT scope, user_pseudo_id,
    COUNTIF(start_ts IS NULL) AS untimed_sessions,
    COUNTIF(start_ts = earliest_ts) AS earliest_count,
    COUNTIF(start_ts = earliest_ts AND complete) AS earliest_complete_count,
    MIN(IF(start_ts = earliest_ts, min_source, NULL)) AS min_source,
    MAX(IF(start_ts = earliest_ts, max_source, NULL)) AS max_source,
    MIN(IF(start_ts = earliest_ts, min_medium, NULL)) AS min_medium,
    MAX(IF(start_ts = earliest_ts, max_medium, NULL)) AS max_medium
  FROM session_order GROUP BY scope, user_pseudo_id
),
full_event_quality AS (
  SELECT user_pseudo_id, MIN(IF(source IS NOT NULL AND medium IS NOT NULL, ts, NULL)) AS pair_ts,
    COUNTIF(ts IS NULL AND (source IS NOT NULL OR medium IS NOT NULL)) > 0 AS untimed_attribution
  FROM evidence WHERE scope = 'full' GROUP BY user_pseudo_id
),
first_full_pair AS (
  SELECT e.user_pseudo_id, MIN(e.source) AS min_source, MAX(e.source) AS max_source,
    MIN(e.medium) AS min_medium, MAX(e.medium) AS max_medium
  FROM evidence AS e JOIN full_event_quality AS q
    ON e.user_pseudo_id = q.user_pseudo_id AND e.ts = q.pair_ts
  WHERE e.scope = 'full' GROUP BY e.user_pseudo_id
),
full_reassignments AS (
  SELECT s.user_pseudo_id, acquisition_label(
    s.min_source, s.max_source, s.min_medium, s.max_medium, TRUE) AS label
  FROM session_evidence AS s
  JOIN full_event_quality AS q USING (user_pseudo_id)
  JOIN first_full_pair AS p USING (user_pseudo_id)
  WHERE s.scope = 'full' AND s.earliest_count > 0 AND s.earliest_count = s.earliest_complete_count
    AND s.untimed_sessions = 0 AND NOT q.untimed_attribution
    AND s.min_source = s.max_source AND s.min_medium = s.max_medium
    AND s.min_source NOT IN ('<Other>', '(data deleted)')
    AND s.min_medium NOT IN ('<Other>', '(data deleted)')
    AND p.min_source = p.max_source AND p.min_medium = p.max_medium
    AND s.min_source = p.min_source AND s.min_medium = p.min_medium
),
return_sessions AS (
  SELECT user_pseudo_id,
    COUNTIF(start_us >= 86400000000 AND start_ts > earliest_ts) > 0 AS has_later_session
  FROM session_order WHERE scope = 'early' GROUP BY user_pseudo_id
),
activity AS (
  SELECT user_pseudo_id, COUNTIF(elapsed_us >= 86400000000) > 0 AS has_return
  FROM evidence WHERE scope = 'early' GROUP BY user_pseudo_id
),
purchases AS (
  SELECT user_pseudo_id,
    IF(LOWER(transaction_id) NOT IN ('', '(not set)', '(unknown)', 'unknown', 'n/a'),
      transaction_id, NULL) AS usable_id
  FROM evidence WHERE scope = 'early' AND event_name = 'purchase'
),
owners AS (
  SELECT usable_id, COUNT(DISTINCT user_pseudo_id) AS owner_count
  FROM purchases WHERE usable_id IS NOT NULL GROUP BY usable_id
),
purchase_outcomes AS (
  SELECT user_pseudo_id, COUNT(*) AS purchase_events,
    COUNT(usable_id) AS usable_id_events,
    COUNT(DISTINCT usable_id) AS distinct_usable_ids,
    COUNT(DISTINCT IF(owner_count = 1, usable_id, NULL)) AS single_owner_ids
  FROM purchases LEFT JOIN owners USING (usable_id) GROUP BY user_pseudo_id
),
labelled AS (
  SELECT
    c.user_pseudo_id, reporting_month AS acquisition_month, a.approach, a.label,
    TO_JSON_STRING(a.label) <> TO_JSON_STRING(c.original) AS label_changed,
    COALESCE(b.has_return, FALSE) AS has_return,
    COALESCE(r.has_later_session, FALSE) AS has_later_session,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    COALESCE(p.usable_id_events, 0) AS usable_id_events,
    COALESCE(p.distinct_usable_ids, 0) AS distinct_usable_ids,
    COALESCE(p.single_owner_ids, 0) AS single_owner_ids
  FROM eligible AS c
  LEFT JOIN full_reassignments AS f USING (user_pseudo_id)
  LEFT JOIN session_evidence AS e ON c.user_pseudo_id = e.user_pseudo_id AND e.scope = 'early'
  LEFT JOIN activity AS b ON c.user_pseudo_id = b.user_pseudo_id
  LEFT JOIN return_sessions AS r ON c.user_pseudo_id = r.user_pseudo_id
  LEFT JOIN purchase_outcomes AS p ON c.user_pseudo_id = p.user_pseudo_id
  CROSS JOIN UNNEST([c.acquisition_month, 'all_months']) AS reporting_month
  CROSS JOIN UNNEST([
    STRUCT('original_full_period' AS approach, c.original AS label),
    ('alternative_full_period', COALESCE(f.label, c.original)),
    ('early_14_day', acquisition_label(e.min_source, e.max_source, e.min_medium, e.max_medium,
      COALESCE(e.earliest_count = e.earliest_complete_count, FALSE)))
  ]) AS a
),
results AS (
  SELECT acquisition_month, approach, label, GROUPING(label) = 1 AS is_total,
    COUNT(*) AS ids, COUNT(DISTINCT user_pseudo_id) AS unique_ids,
    COUNTIF(has_return) AS returns, COUNTIF(has_later_session) AS later_sessions,
    COUNTIF(purchase_events > 0) AS purchasers, SUM(purchase_events) AS purchase_events,
    SUM(usable_id_events) AS usable_id_events,
    COUNTIF(purchase_events >= 2) AS repeat_events,
    COUNTIF(distinct_usable_ids >= 2) AS repeat_usable_ids,
    COUNTIF(single_owner_ids >= 2) AS repeat_single_owner_ids,
    COUNTIF(label_changed) AS changed_ids,
    COUNTIF(label_changed AND has_return) AS changed_returners,
    COUNTIF(label_changed AND NOT has_return) AS changed_nonreturners,
    COUNTIF(has_later_session AND NOT has_return) AS invalid_session_returns
  FROM labelled
  GROUP BY GROUPING SETS ((acquisition_month, approach, label), (acquisition_month, approach))
),
controls AS (
  -- 03e cohort and purchase counts, 05a returns, 05b repeat and coverage counts.
  SELECT * FROM UNNEST([
    STRUCT('2020-11' AS acquisition_month, 69790 AS ids, 1011 AS purchasers,
      1347 AS purchase_events, 5743 AS returns, 5713 AS later_sessions,
      241 AS repeat_events, 72 AS repeat_usable_ids, 71 AS repeat_single_owner_ids,
      1075 AS usable_id_events),
    ('2020-12', 96758, 1354, 1635, 5479, 5444, 143, 125, 124, 1567),
    ('2021-01', 47552, 290, 329, 2541, 2527, 25, 19, 19, 300),
    ('all_months', 214100, 2655, 3311, 13763, 13684, 409, 216, 214, 2942)
  ])
),
validation AS (
  SELECT x.acquisition_month, method AS approach, v.*
  FROM controls AS x
  CROSS JOIN UNNEST(['original_full_period', 'alternative_full_period', 'early_14_day']) AS method
  LEFT JOIN results AS r ON r.acquisition_month = x.acquisition_month AND r.approach = method AND r.is_total
  CROSS JOIN UNNEST([
    STRUCT('eligible_ids_03e' AS metric, r.ids AS metric_count, x.ids AS expected_count),
    ('unique_ids_03e', r.unique_ids, x.ids),
    ('purchasers_03e', r.purchasers, x.purchasers),
    ('purchase_events_03e', r.purchase_events, x.purchase_events),
    ('subsequent_activity_05a', r.returns, x.returns),
    ('strictly_later_sessions_05a', r.later_sessions, x.later_sessions),
    ('repeat_events_05b', r.repeat_events, x.repeat_events),
    ('repeat_usable_ids_05b', r.repeat_usable_ids, x.repeat_usable_ids),
    ('repeat_single_owner_ids_05b', r.repeat_single_owner_ids, x.repeat_single_owner_ids),
    ('usable_id_events_05b', r.usable_id_events, x.usable_id_events),
    ('invalid_session_returns', r.invalid_session_returns, 0),
    ('label_change_partition', r.changed_returners + r.changed_nonreturners, r.changed_ids)
  ]) AS v
),
-- Baseline transcribed from the 145 category rows of the approved 03e CSV.
-- Each packed entry is category_code:eligible_ids:purchasers:purchase_events.
expected_categories AS (
  SELECT * FROM UNNEST([
    STRUCT(0 AS code, 'pair_observed' AS pair_status, 'recorded' AS source_status, '(direct)' AS first_user_source, 'recorded' AS medium_status, '(none)' AS first_user_medium),
    (1, 'pair_observed', 'recorded', 'google', 'recorded', 'cpc'),
    (2, 'pair_observed', 'recorded', 'google', 'recorded', 'organic'),
    (3, 'pair_observed', 'recorded', 'google', 'unknown', '<Other>'),
    (4, 'pair_observed', 'recorded', 'shop.googlemerchandisestore.com', 'recorded', 'referral'),
    (5, 'pair_observed', 'unknown', '(data deleted)', 'unknown', '(data deleted)'),
    (6, 'pair_observed', 'unknown', '<Other>', 'recorded', 'organic'),
    (7, 'pair_observed', 'unknown', '<Other>', 'recorded', 'referral'),
    (8, 'pair_observed', 'unknown', '<Other>', 'unknown', '(data deleted)'),
    (9, 'pair_observed', 'unknown', '<Other>', 'unknown', '<Other>'),
    (10, 'pair_unresolved', 'conflicting', CAST(NULL AS STRING), 'conflicting', CAST(NULL AS STRING)),
    (11, 'pair_unresolved', 'conflicting', CAST(NULL AS STRING), 'recorded', 'organic'),
    (12, 'pair_unresolved', 'conflicting', CAST(NULL AS STRING), 'recorded', 'referral'),
    (13, 'pair_unresolved', 'recorded', 'google', 'conflicting', CAST(NULL AS STRING)),
    (14, 'pair_unresolved', 'unknown', '<Other>', 'conflicting', CAST(NULL AS STRING))
  ])
),
expected_counts AS (
  SELECT * FROM UNNEST([
    STRUCT('2020-11' AS acquisition_month, 'alternative_full_period' AS approach, '0:16561:233:318 1:3842:65:81 2:24550:364:478 4:3438:44:60 5:5:0:0 6:1783:9:9 7:5171:30:36 9:10143:69:88 10:3709:178:255 11:64:3:3 12:155:4:5 14:369:12:14' AS packed),
    ('2020-11', 'early_14_day', '0:16561:233:318 1:3842:65:81 2:24550:364:478 4:3438:44:60 5:26:2:2 6:2263:35:42 7:6471:83:120 9:12639:185:246'),
    ('2020-11', 'original_full_period', '0:13464:85:108 1:2974:20:23 2:19999:119:157 4:2786:14:15 5:5:0:0 6:1783:9:9 7:5171:30:36 9:10143:69:88 10:12558:638:879 11:129:5:6 12:223:6:7 13:186:4:5 14:369:12:14'),
    ('2020-12', 'alternative_full_period', '0:23016:314:383 1:5365:76:89 2:33958:488:599 3:1:0:0 4:4880:62:68 5:8:0:0 6:2652:9:9 7:7744:26:31 8:1:0:0 9:14811:74:77 10:3800:286:359 11:57:2:2 12:143:10:11 14:322:7:7'),
    ('2020-12', 'early_14_day', '0:23016:314:383 1:5365:76:89 2:33958:488:599 3:1:0:0 4:4880:62:68 5:27:2:2 6:3148:43:56 7:9001:122:140 8:1:0:0 9:17361:247:298'),
    ('2020-12', 'original_full_period', '0:20007:113:114 1:4557:25:25 2:29607:153:167 3:1:0:0 4:4234:22:23 5:8:0:0 6:2652:9:9 7:7744:26:31 8:1:0:0 9:14811:74:77 10:12322:905:1160 11:113:3:3 12:201:13:14 13:178:4:5 14:322:7:7'),
    ('2021-01', 'alternative_full_period', '0:11454:74:95 1:2501:17:18 2:16676:104:116 4:2265:12:14 5:12:0:0 6:1418:2:2 7:3888:11:11 9:7485:19:19 10:1605:41:44 11:25:1:1 12:67:1:1 14:156:8:8'),
    ('2021-01', 'early_14_day', '0:11454:74:95 1:2501:17:18 2:16676:104:116 4:2265:12:14 5:17:0:0 6:1596:6:7 7:4438:27:28 8:1:0:0 9:8604:50:51'),
    ('2021-01', 'original_full_period', '0:10155:28:35 1:2186:5:5 2:14856:41:46 4:1994:4:5 5:12:0:0 6:1418:2:2 7:3888:11:11 9:7485:19:19 10:5178:166:192 11:59:3:3 12:86:1:1 13:79:2:2 14:156:8:8'),
    ('all_months', 'alternative_full_period', '0:51031:621:796 1:11708:158:188 2:75184:956:1193 3:1:0:0 4:10583:118:142 5:25:0:0 6:5853:20:20 7:16803:67:78 8:1:0:0 9:32439:162:184 10:9114:505:658 11:146:6:6 12:365:15:17 14:847:27:29'),
    ('all_months', 'early_14_day', '0:51031:621:796 1:11708:158:188 2:75184:956:1193 3:1:0:0 4:10583:118:142 5:70:4:4 6:7007:84:105 7:19910:232:288 8:2:0:0 9:38604:482:595'),
    ('all_months', 'original_full_period', '0:43626:226:257 1:9717:50:53 2:64462:313:370 3:1:0:0 4:9014:40:43 5:25:0:0 6:5853:20:20 7:16803:67:78 8:1:0:0 9:32439:162:184 10:30058:1709:2231 11:301:11:12 12:510:20:22 13:443:10:12 14:847:27:29')
  ])
),
decoded_expected AS (
  SELECT acquisition_month, approach, SPLIT(entry, ':') AS fields
  FROM expected_counts CROSS JOIN UNNEST(SPLIT(packed, ' ')) AS entry
),
expected_groups AS (
  SELECT acquisition_month, approach,
    TO_JSON_STRING(STRUCT(pair_status, source_status, first_user_source,
      medium_status, first_user_medium)) AS label_key,
    CAST(fields[OFFSET(1)] AS INT64) AS ids,
    CAST(fields[OFFSET(2)] AS INT64) AS purchasers,
    CAST(fields[OFFSET(3)] AS INT64) AS purchase_events
  FROM decoded_expected
  JOIN expected_categories ON CAST(fields[OFFSET(0)] AS INT64) = code
),
actual_groups AS (
  SELECT acquisition_month, approach, TO_JSON_STRING(label) AS label_key,
    ids, purchasers, purchase_events
  FROM results WHERE NOT is_total
),
group_validation AS (
  SELECT x.acquisition_month, x.approach, x.label_key, v.*
  FROM expected_groups AS x
  LEFT JOIN actual_groups AS g USING (acquisition_month, approach, label_key)
  CROSS JOIN UNNEST([
    STRUCT('group_eligible_ids_03e' AS metric, g.ids AS metric_count, x.ids AS expected_count),
    ('group_purchasers_03e', g.purchasers, x.purchasers),
    ('group_purchase_events_03e', g.purchase_events, x.purchase_events)
  ]) AS v
),
unexpected_groups AS (
  SELECT x.acquisition_month, x.approach,
    COUNTIF(g.label_key IS NOT NULL AND e.label_key IS NULL) AS metric_count
  FROM expected_counts AS x
  LEFT JOIN actual_groups AS g USING (acquisition_month, approach)
  LEFT JOIN expected_groups AS e
    ON e.acquisition_month = x.acquisition_month AND e.approach = x.approach AND e.label_key = g.label_key
  GROUP BY x.acquisition_month, x.approach
),
metrics AS (
  SELECT IF(is_total, 'approach_total', 'acquisition_group') AS section,
    acquisition_month, approach, label.*,
    IF(is_total, CAST(NULL AS BOOL), ids < 100) AS small_acquisition_group,
    IF(is_total, CAST(NULL AS BOOL), purchasers < 20) AS small_purchaser_group,
    m.*
  FROM results
  CROSS JOIN UNNEST([
    STRUCT('eligible_ids' AS metric, ids AS metric_count, CAST(NULL AS INT64) AS denominator,
      CAST(NULL AS STRING) AS denominator_basis),
    ('subsequent_activity', returns, ids, 'eligible_ids'),
    ('strictly_later_sessions', later_sessions, ids, 'eligible_ids'),
    ('purchasers', purchasers, ids, 'eligible_ids'),
    ('purchase_events', purchase_events, CAST(NULL AS INT64), CAST(NULL AS STRING)),
    ('purchase_events_with_usable_id', usable_id_events, purchase_events, 'purchase_events'),
    ('purchase_events_without_usable_id', purchase_events - usable_id_events, purchase_events, 'purchase_events'),
    ('purchasers_with_multiple_events', repeat_events, purchasers, 'purchasers'),
    ('purchasers_with_multiple_usable_ids', repeat_usable_ids, purchasers, 'purchasers'),
    ('purchasers_with_multiple_single_owner_ids', repeat_single_owner_ids, purchasers, 'purchasers'),
    ('label_changed_from_original', changed_ids, ids, 'eligible_ids'),
    ('label_changed_among_returners', changed_returners, returns, 'ids_with_subsequent_activity'),
    ('label_changed_among_nonreturners', changed_nonreturners, ids - returns, 'ids_without_subsequent_activity')
  ]) AS m
)
SELECT section, acquisition_month, approach, pair_status, source_status, first_user_source,
  medium_status, first_user_medium, small_acquisition_group, small_purchaser_group,
  metric, metric_count, denominator, denominator_basis, SAFE_DIVIDE(metric_count, denominator) AS rate,
  CAST(NULL AS INT64) AS expected_count, CAST(NULL AS BOOL) AS check_passed
FROM metrics
UNION ALL
SELECT 'validation', acquisition_month, approach, CAST(NULL AS STRING), CAST(NULL AS STRING),
  CAST(NULL AS STRING), CAST(NULL AS STRING), CAST(NULL AS STRING),
  CAST(NULL AS BOOL), CAST(NULL AS BOOL), metric, metric_count,
  CAST(NULL AS INT64), CAST(NULL AS STRING), CAST(NULL AS FLOAT64), expected_count,
  COALESCE(metric_count = expected_count, FALSE)
FROM validation
UNION ALL
SELECT 'group_validation', acquisition_month, approach,
  JSON_VALUE(label_key, '$.pair_status'), JSON_VALUE(label_key, '$.source_status'),
  JSON_VALUE(label_key, '$.first_user_source'), JSON_VALUE(label_key, '$.medium_status'),
  JSON_VALUE(label_key, '$.first_user_medium'), CAST(NULL AS BOOL), CAST(NULL AS BOOL),
  metric, metric_count, CAST(NULL AS INT64), CAST(NULL AS STRING), CAST(NULL AS FLOAT64),
  expected_count, COALESCE(metric_count = expected_count, FALSE)
FROM group_validation
UNION ALL
SELECT 'validation', acquisition_month, approach, CAST(NULL AS STRING), CAST(NULL AS STRING),
  CAST(NULL AS STRING), CAST(NULL AS STRING), CAST(NULL AS STRING),
  CAST(NULL AS BOOL), CAST(NULL AS BOOL), 'unexpected_acquisition_groups_03e', metric_count,
  CAST(NULL AS INT64), CAST(NULL AS STRING), CAST(NULL AS FLOAT64), 0, metric_count = 0
FROM unexpected_groups
ORDER BY acquisition_month, approach, section, pair_status, first_user_source, first_user_medium, metric;
