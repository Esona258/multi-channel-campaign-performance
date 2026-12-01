# Analysis Rules

1. **Users and acquisition dates.** Count distinct non-null `user_pseudo_id` values as observed users, not verified individuals. Use a first-touch date only when the ID has exactly one distinct usable first-touch timestamp across its observed events. Usable timestamps are positive Unix microseconds within BigQuery's supported range. Classify an ID as newly acquired when this date falls within the analysis period in UTC and its first touch is no later than its earliest usable event timestamp. Earlier first touches indicate previously acquired users. Retain unknown first touches and chronology exceptions separately.
2. **Sessions.** Count distinct usable combinations of `user_pseudo_id` and `ga_session_id`. Do not substitute session_start event counts for observed sessions.
3. **Acquisition attribution.** Use first-user source, medium and campaign to describe initial acquisition. Do not interpret these as the source of a later session or purchase.
4. **Missing and placeholder values.** Distinguish missing, unknown, placeholder and genuine zero values. Do not classify missing acquisition as direct traffic or missing revenue as zero.
5. **Events and funnels.** Distinguish event counts from user and session counts. Ordered session funnels must use events occurring in the specified sequence within the same session. Association does not establish causation.
6. **Purchases and revenue.** Report purchase events, distinct usable transaction IDs and recorded purchase revenue separately. Do not silently remove repeated transaction IDs or records with missing revenue. Distinguish first observed purchases from verified first-ever purchases.
7. **Product analysis.** Analyse item-level behaviour where usable item information exists. Preserve the correct analytical grain when expanding item arrays.
8. **Time and comparisons.** Use UTC provisionally for first-touch dates. Document the distinction between UTC and GA4 property-local reporting dates. Use consistent metric definitions and equal follow-up opportunities for retention comparisons. Treat holiday patterns as descriptive rather than causal.
9. **Data preservation.** Preserve raw data. Document all exclusions, transformations and deduplication decisions, their rationale and their effect on record counts.
10. **Claims and publication.** Distinguish findings, hypotheses and recommendations. Do not claim ROI, campaign causality, verified first-ever purchases or unique real customers without sufficient evidence. Publish approved aggregate results and protect raw identifiers.

Every published metric must have a definition, date range, counting grain, relevant exclusions and a reference to its SQL.

## Outstanding decisions

- Historical GA4 property reporting time zone.
- Treatment of repeated transaction IDs and missing purchase revenue.
- Retention window and eligibility criteria.

## First-touch validation evidence

[01a_first_touch_validation.csv](../data/analysis/01a_first_touch_validation.csv) is the saved result of [01_validate_first_touch_evidence.sql](../sql/analysis/01_validate_first_touch_evidence.sql). It covers daily export tables from 1 November 2020 through 31 January 2021, inclusive, at one row per distinct non-null pseudonymous ID before aggregation. It reports 270,154 IDs, including 257,304 with a consistent first touch within the UTC date window, 8,417 before it, and 4,433 without a usable first touch. No IDs had conflicting usable first touches. Three had a usable recorded first touch later than a usable event timestamp. The classification counts reconcile exactly.

[01b_first_touch_anomaly_validation.sql](../sql/analysis/01b_first_touch_anomaly_validation.sql) reports the count of affected IDs by their existing first-touch classification. For affected IDs, it reports the minimum, maximum and mean positive difference in microseconds between the latest usable first touch and earliest usable event. It uses the same date range, ID grain and positive, BigQuery-representable timestamp bounds as the baseline query. The earliest event is used solely to check chronology. The query leaves affected IDs in their existing classifications.

UTC remains provisional. GA4 records `event_date` in the registered reporting time zone, while the export timestamps are in Unix microseconds. The public sample documentation and available repository metadata do not identify the historical reporting time zone for this export, and Google documents that the sample differs from the live Demo Account. A UTC versus property-local comparison requires evidence of the source property's reporting time zone for the sample period. [GA4 export schema](https://support.google.com/analytics/answer/7029846?hl=en) · [Public sample documentation](https://developers.google.com/analytics/bigquery/web-ecommerce-demo-dataset) · [GA4 property time zone metadata](https://developers.google.com/analytics/devguides/config/admin/v1/rest/v1alpha/properties)

## Phase 1 acquisition eligibility decision

The [saved 01b validation results](../data/analysis/01b_first_touch_anomaly_validation.csv) place all three chronology exceptions in the original within-period classification. Their first touches follow their earliest usable events by a minimum of approximately 4.99 hours, an average of 9.24 hours and a maximum of 11.74 hours.

Exclude these three IDs from newly acquired user calculations and retain them as a separate chronology exception classification. Preserve their underlying records as recorded. Use UTC for first-touch dates while the historical GA4 property reporting time zone remains unverified.

| Classification | Expected distinct IDs |
| --- | ---: |
| Newly acquired | 257,301 |
| Previously acquired | 8,417 |
| Unknown first touch | 4,433 |
| Chronology exceptions | 3 |
| **Total** | **270,154** |

[First-user acquisition by source and medium](../sql/analysis/02a_acquisition_by_source_medium.sql) uses the recorded first-user fields reviewed in [Step 04b](../data/profiling/04b_first_user_acquisition.csv). For each field, a single distinct nonblank value can supply attribution when other events have missing values. Multiple distinct nonblank values produce a conflict for that field. Whitespace-only values count as missing. Preserve `<Other>` and `(data deleted)` as recorded values with unknown status, and preserve `(direct)` and `(none)` as recorded values.

When an ID has exactly one distinct nonblank source and one distinct nonblank medium, report the pair only if both values appeared together on at least one observed event for that ID. Otherwise, assign `pair_not_observed`, suppress both displayed values, and retain each field's status. If either field is missing or conflicting, assign `pair_unresolved` and retain any individually consistent value. All eligible IDs contribute to the acquisition denominator. The separate reconciliation row shows expected, eligible and grouped counts even when the eligible population is empty. Acquisition shares and ranks apply only to category rows.
