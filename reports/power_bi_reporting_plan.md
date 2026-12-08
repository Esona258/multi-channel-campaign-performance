# Power BI reporting plan

**Baseline.** Use the approved aggregate files at commit `67989a22fe6d73861864f1da0c5548b10f9b4841`. Build a five-page Import-mode report from a curated set of CSVs. Keep the SQL and reports as the calculation and interpretation references. The report should help stakeholders decide what to investigate, where measurement needs repair, and which comparisons the evidence supports. [Analysis rules](analysis_rules.md) · [Profiling report](data_profiling_report.md) · [Phase 1](phase_01_acquisition_analysis.md) · [Phase 2](phase_02_campaign_effectiveness_analysis.md) · [Phase 3](phase_03_consumer_behaviour_analysis.md) · [Phase 4](phase_04_retention_analysis.md)

## Populations and time

| Population | Window and grain | Approved reference totals |
| --- | --- | --- |
| Historical export | 92 daily tables dated 1 November 2020 through 31 January 2021. Profiling is at event, observed ID or observed session grain, depending on the metric. A session is a distinct usable pseudonymous ID and GA4 session ID pair. | 4,295,584 events, 270,154 observed IDs, 360,129 observed sessions |
| Newly acquired IDs, variable follow-up | One eligible pseudonymous ID per provisional UTC first-touch date. One distinct usable first touch in scope, at or before the earliest usable event. Purchase outcomes use qualifying events from first touch through the available export. | 257,301 acquired IDs, 3,509 observed purchasers, 4,407 purchase events, $274,711 recorded purchase-event USD |
| Comparable newly acquired cohort | Same eligibility rules, with complete elapsed follow-up from first touch inclusive to 14 days later exclusive. Interval must fit in the conservative UTC coverage window from 2 November 2020 inclusive to 31 January 2021 exclusive. | 214,100 acquired IDs, 2,655 observed purchasers, 3,311 purchase events, $213,221 recorded purchase-event USD |

The report may display these populations side by side with their own labels and denominators. Historical property-local time remains unverified. Acquisition-month labels refer to UTC first touch, and the comparable January cohort includes only eligible early acquisitions.

## 1. Executive Overview

**Stakeholders and decisions.** Commercial leadership, e-commerce leadership and analytics. Decide which acquisition, shopping and retention findings warrant investigation and which measurement limitations affect decisions.

| KPI and exact definition | CSV and required columns | Visual |
| --- | --- | --- |
| Newly acquired IDs, one count per eligible first-touch ID. Observed purchaser rate equals eligible IDs with a qualifying purchase divided by all eligible IDs. Recorded USD per acquired ID equals summed usable structured purchase-event USD divided by eligible IDs. | [03a](../data/analysis/03a_acquisition_group_purchase_outcomes.csv), `row_type=reconciliation`, `newly_acquired_ids`, `ids_with_purchase_event`, `recorded_purchase_event_revenue_usd`. These are the variable-follow-up cards. | Three cards with a shared window label |
| Comparable purchaser rate equals `observed_purchasers / acquired_ids` in the complete 14-day cohort. | [03e](../data/analysis/03e_equal_follow_up_purchase_outcomes.csv), `row_type=reconciliation`, `approach=original_full_period`, `cohort_month`, `acquired_ids`, `observed_purchasers`. | Three monthly columns with acquired-ID counts in tooltips |
| Strict session funnel completion among timed product-view sessions. Numerator is sessions with a strictly timed view, cart, checkout and purchase chain. Denominator is sessions with a timed view. | [04a](../data/analysis/04a_ordered_shopping_funnel.csv), `population=all_observed_sessions`, `section=from_timed_view`, `metric=purchase`, `count`, `denominator`. | Card marked “All observed sessions” |
| Subsequent activity rate equals IDs with any observed activity on elapsed days 1–13 divided by all complete 14-day acquired IDs. | [05a](../data/analysis/05a_return_behaviour.csv), `acquisition_month=all_months`, `section=summary`, `metric=any_activity_after_24h`, `metric_count`, `denominator`. | Card marked “Comparable acquired cohort” |

Keep coverage fixed on this page. Navigation can open the relevant detailed page. The purchaser rate is observed, strict funnel completion is session-based, and the three populations overlap. Comparisons between their cards do not establish progression between populations. Revenue is recorded event USD and does not establish net sales or profitability.

## 2. Marketing Performance

**Stakeholders and decisions.** Marketing, SEO, paid search, e-commerce and analytics. Identify where observed acquisition and recorded purchase outcomes concentrate, and which comparisons change with the attribution approach.

| KPI and exact definition | CSV and required columns | Visual |
| --- | --- | --- |
| Daily acquired IDs and acquisition share. Count eligible IDs on their one UTC first-touch date. Divide category counts by all eligible IDs on the same selected dates, including unresolved categories. | [02b](../data/analysis/02b_daily_acquisition_trends.csv), `row_type`, `acquisition_date`, `export_coverage_status`, the five acquisition category fields, `newly_acquired_users` for category rows and `daily_total_acquisition` for separate daily-total controls. Reconcile period category counts to [02a](../data/analysis/02a_acquisition_by_source_medium.csv). | Daily trend and ordered source/medium bars |
| Acquired IDs, observed purchasers, purchaser rate, and recorded USD per acquired ID under the selected full-period assignment. The rates are purchaser count or recorded purchase-event USD divided by acquired IDs in the same category and assignment. | [03d](../data/analysis/03d_attribution_sensitivity_analysis.csv), `row_type=category`, `approach`, five category fields, `acquired_ids`, `observed_purchasers`, `purchase_events`, `recorded_purchase_event_revenue_usd`. | Source/medium matrix and selected outcome bars. A comparison matrix may place original and alternative in separate columns with grand totals across approaches disabled. |
| Comparable purchaser rate and USD per eligible ID. Both use the complete 14-day denominator in the selected attribution view. | [03e](../data/analysis/03e_equal_follow_up_purchase_outcomes.csv), `row_type=category`, `cohort_month`, `approach`, five category fields, `acquired_ids`, `observed_purchasers`, `recorded_purchase_event_revenue_usd`. Keep coverage fields on a distinct reconciliation view. | Cohort matrix or monthly small multiples, with sample sizes |

Use a date-range slicer on the acquisition trend only. Use a single-select source/medium attribution approach for each outcome panel, plus a source/medium or attribution-status filter. Apply acquisition month only to the comparable view. An acquisition group means the full status-bearing category, including unknown, conflicting and unobserved pairs. Phase 1 always uses original labels. The original and alternative full-period outcomes have variable follow-up. The comparable view offers original, alternative and early-window labels for the identical 14-day outcome population. A category can contain different IDs under different approaches. These are first-user assignments and do not identify the channel of a later purchase, incremental impact, profitability, ROAS or ROI.

## 3. Customer Journey

**Stakeholders and decisions.** E-commerce, UX, analytics and engineering. Identify observed points of incomplete progression, compare strict and independent participation, and decide where to inspect instrumentation or browsing patterns.

| KPI and exact definition | CSV and required columns | Visual |
| --- | --- | --- |
| Strict funnel stages count sessions that reach each stage in timestamp order within one observed session. Stage-to-stage rate divides each strict stage by the previous strict stage. Completion from view uses the timed-view denominator. Independent stage counts require only that the event appears in the session. | [04a](../data/analysis/04a_ordered_shopping_funnel.csv), `population`, `section` values `ordered_reach`, `stage_progression`, `from_timed_view`, `independent_stage`, `metric`, `count`, `denominator`. | Ordered horizontal bars and a separate independent-participation strip with counts |
| Purchase sessions without a strict sequence divided by all observed purchase sessions. Show the tie-possible subset separately. Incomplete cart and checkout rates divide the relevant no-later-event count by observed cart or checkout sessions, respectively. | 04a `section` values `purchase_path`, `cart_journey`, `checkout_journey`, `timestamp_ties`; use `metric`, `count`, `denominator`. | Purchase-path and incomplete-path bars. Mark overlapping diagnostics. |
| First-24-hour participation equals IDs with at least one selected event divided by all IDs in the segment. Mean page views equals `metric_total / eligible_ids` for `page_view_events`. Full-window means use the same formula with the 14-day segments. | [04c](../data/analysis/04c_purchaser_vs_non_purchaser_behaviour.csv), `section=behaviour`, `behaviour_window`, `acquisition_month`, `segment`, `metric`, `eligible_ids`, `metric_total`, `ids_with_metric`. Use `view_item_events`, `add_to_cart_events`, `begin_checkout_events`, and `page_view_events` for early behaviour. | Grouped participation bars and page-view means. Keep the full-window comparison on a separate panel. |

The funnel covers all observed sessions in the export. Its only population selector switches between all observed sessions and the overlapping boundary-excluded sensitivity. Behaviour comparisons use complete follow-up acquired IDs and a separate acquisition-month selector. For the early comparison, display subsequent purchasers versus IDs with no observed purchase, both free of a first-day purchase. Show first-day purchasers separately. Full-window behaviour can include post-purchase activity. Incomplete observed sequences do not establish abandonment, checkout errors or motivation. Tied timestamps do not establish event order. Product identifier evidence belongs on Data Quality. The report should omit product progression rankings.

## 4. Retention & Repeat Purchasing

**Stakeholders and decisions.** Lifecycle, CRM, analytics, finance and order operations. Assess observed short-term return patterns, compare acquisition-group sensitivity, and decide whether order reconciliation is needed before using a repeat-purchasing measure.

| KPI and exact definition | CSV and required columns | Visual |
| --- | --- | --- |
| Daily activity rate equals IDs active on elapsed day d divided by all eligible IDs. Day 0 is activity during the first 24 hours. Cumulative return rate counts IDs once if they first returned on days 1 through d, divided by all eligible IDs. First-return timing distribution uses returning IDs only. Strictly later session rate counts IDs with a distinct session whose earliest in-window event is after the earliest observed session start and at least 24 hours after acquisition, divided by eligible IDs. | [05a](../data/analysis/05a_return_behaviour.csv), `acquisition_month`, `section`, `metric`, `elapsed_day`, `metric_count`, `denominator`, `value`. Use `daily_activity`, `cumulative_return`, `first_return_distribution` and selected `summary` rows. | Separate daily and cumulative lines, later-session card, optional first-return histogram |
| Repeat purchasing measures count purchasers with at least two recorded events, at least two distinct usable structured IDs, or at least two distinct usable IDs after excluding IDs shared across pseudonymous owners. Each share uses all observed purchasers. The conditional time-gap statistic covers eligible purchaser IDs with distinguishable first occurrences and nonoverlapping transaction evidence. | [05b](../data/analysis/05b_repeat_purchasing.csv), `acquisition_month`, `section`, `metric`, `metric_count`, `denominator`, `denominator_basis`, `value`. Use the three `purchasers_with_multiple_*` measures and show timing coverage if displaying a gap. | Three side-by-side rates with counts, monthly comparison and optional timing card |
| Group return rate divides subsequent active IDs by eligible IDs. Group later-session rate uses the same denominator. Group repeat-purchaser rate divides the selected repeat count by group purchasers. | [05c](../data/analysis/05c_retention_by_acquisition_source.csv), `section=acquisition_group`, `acquisition_month`, `approach`, five category fields, `metric`, `metric_count`, `denominator`, `denominator_basis`, `small_acquisition_group`, `small_purchaser_group`. | Matrix with rates and denominators, visible small-group flags |

All measures use the complete 14-day cohort. Provide a single-select cohort month, including the pooled result, plus a group/approach selector for the attribution matrix only. Let users select the full period curve or compare three monthly curves in an explicitly scoped visual. Never add daily activity across days to obtain a unique return count. Activity on a later UTC date is a separate summary measure. Repeat events and transaction IDs describe recorded activity. Purchasers with late first purchases have less time to record another purchase, and an observed single-owner transaction ID cannot verify an order or customer loyalty. Suppress rankings for flagged small groups.

## 5. Data Quality & Reliability

**Stakeholders and decisions.** Analytics, tagging, engineering, catalogue, finance and order operations. Prioritise fixes to attribution, item linkage and transaction recording. Separate arithmetic reconciliation from the validity of the business interpretation.

| KPI and exact definition | CSV and required columns | Visual |
| --- | --- | --- |
| Export coverage, usable session pairing and first-touch exceptions. Show observed versus expected table dates, event rows without a usable pair, and the separately classified chronology exceptions. | [Profiling date coverage](../data/profiling/01_date_coverage.csv), `daily_table_count`, `calendar_day_count`, `missing_day_count`; [session profiling](../data/profiling/03_pseudonymous_users_and_sessions.csv), `pseudonymous_user_count`, `observed_session_count`, `session_start_event_count`, `events_without_usable_session_pair`; [first-touch anomaly](../data/analysis/01b_first_touch_anomaly_validation.csv), `first_touch_class`, `chronology_exception_ids`. | Coverage cards and rules explanation |
| Original attribution conflict share equals acquired IDs with either status conflicting divided by all originally acquired IDs. Retrospective label-change share equals changed IDs divided by returning or non-returning IDs, separately by approach. | [03c](../data/analysis/03c_attribution_conflict_timing.csv), `row_type=reconciliation`, `conflicting_ids`; 03a reconciliation `newly_acquired_ids`; 05c `section=approach_total` and metrics `label_changed_among_returners`, `label_changed_among_nonreturners` with `metric_count`, `denominator`, `approach`, `acquisition_month`. | Conflict card and grouped diagnostic bars with counts |
| Transaction ID coverage equals events with a usable ID divided by purchase events. Revenue coverage equals events with usable structured USD divided by purchase events. Repeated or shared ID counts are distinct in the selected export scope. | [03f](../data/analysis/03f_transaction_and_revenue_quality.csv), `row_type=reconciliation`, `approach`, `purchase_events`, `usable_transaction_id_events`, `usable_usd_events`, `distinct_usable_transaction_ids`, `repeated_transaction_ids`, `repeated_ids_across_owners`, `zero_usd_events`. For the 14-day coverage card fix `early_14_day`. Any variable-follow-up companion uses only `original_full_period` with a separate title. | Coverage bars and counts by clearly labelled window |
| Item coverage and linkage. Empty-array share is source events without items divided by source events of the same type. Restricted name-match coverage is eligible purchase item rows divided by all recorded purchase item rows. Show item ID format counts by stage and the overlap limit. | [04b](../data/analysis/04b_product_interest_vs_purchasing.csv), `section=coverage`, `event_name`, `metric`, `metric_count`, `denominator` for `events_without_items` and purchase `item_rows`; [04b_01](../data/analysis/04b_01_product_identifier_validation.csv), `section`, `stage`, `category`, `metric_count`. For coverage sum purchase `timed_eligible_item_row` and `untimed_eligible_item_row`, then divide by 04b purchase item rows. For the raw ID overlap use `section=id_overlap` and categories containing both `view_item` and `purchase` as exact tokens. | Stage/format bars and linkage caveat with numerator and denominator |
| Checks passed and failed by export. Count explicit check results at their original validation-row or flag grain. Show the rule, scope, actual and expected counts where supplied. | 04a, 04b, 04b_01, 04c and 05a–05c validation sections, including `group_validation` in 05c. Retain `metric`, `check_passed`, scope keys and actual/expected columns where present. Keep older reconciliation flags separately if displayed. | Audit matrix and export links |

Use local selectors for issue or check type, cohort/approach on the attribution diagnostic, and event stage on item coverage. All-export profiling, cohort transaction quality and item-row coverage have different denominators. A passed check confirms the stated reconciliation only. Disclose the 89 invalid 04b `stronger_progression` flags and exclude them from every visual and measure. Restricted exact-name matching covers 77 of 16,003 purchase item rows and leaves SKU or variant identity unverified. Do not treat 05c label-change rates as a bias correction.

## Import model

Use single-direction one-to-many relationships from dimensions to aggregate tables only where the keys and meaning are shared. Keep unrelated scopes disconnected. Disable automatic relationship detection and avoid fact-to-fact, many-to-many and bidirectional relationships.

| Table or view | Grain and unique key | Relationships and reporting treatment |
| --- | --- | --- |
| AcquisitionDaily | 02b category rows. UTC acquisition date × acquisition category | `DimAcquisitionDate[Date]` and `DimAcquisitionCategory[CategoryKey]` each 1:* to this table. Daily total rows remain in staging for QA. Categories are disjoint within date and dates are disjoint for eligible IDs. |
| MarketingFull and Marketing14 | 03d category rows at approach × acquisition category; 03e category rows at approach × cohort month × acquisition category | Category 1:* to both. A two-row full-period approach dimension filters MarketingFull only. A separate three-row comparable approach dimension filters Marketing14 and RetentionByGroup 1:*. `DimCohort[MonthKey]` relates 1:* to Marketing14. Keep 03a reconciliation and 03e coverage controls in separate fixed-scope views. |
| Funnel | 04a population × section × metric | Keep as a disconnected aggregate table. Use a single-select population control and an ordered stage list on the visual. Include only display sections. |
| Behaviour | 04c behaviour window × cohort month × segment × metric | Cohort 1:*; use local selectors for window and segment, with scoped panels to keep outcome groups separate. |
| ReturnActivity and RepeatPurchasing | 05a cohort month × section × metric × elapsed day (nullable for summaries); 05b cohort month × section × metric | Cohort 1:* to both. Use elapsed day only for the 05a series. Keep day-level and summary rows in separate visuals or views. |
| RetentionByGroup and AttributionDiagnostics | 05c acquisition-group rows at approach × cohort month × category × metric; 05c approach-total rows at approach × cohort month × metric | Cohort and comparable approach 1:* to both; category 1:* to RetentionByGroup only. This keeps the approach-level retrospective diagnostic independent of category selection. |
| Coverage and audit views | Each view preserves its file's grain. 03f reconciliation is one row per approach. 04b/04b_01 coverage uses stage and metric/status. Checks have one row per file and original scope plus check name. | Use small disconnected views with visual-level scope filters. The check table may share a single audit-source dimension for navigation. Avoid a shared category, date or product filter across incompatible profiling and analytical populations. |

The five acquisition category fields are `pair_status`, `source_status`, `first_user_source`, `medium_status`, and `first_user_medium`. Build a dimension from distinct tuples, using a stable surrogate or collision-safe encoded tuple with explicit nulls. Preserve original nonblank values and status fields. Use friendly display labels for unresolved outcomes, while keeping the underlying tuple and recorded direct label intact. The date dimension is for daily acquisition only. The cohort dimension has November, December, January and a separately labelled `all_months` member. Use single-select cohort slicers. For three-month charts filter explicitly to the monthly rows, show months on the axis and disable a misleading grand total. Scope shared slicers and cross-highlighting to intended visuals rather than syncing them report-wide.

## Power Query and measures

1. Use a repository-folder parameter and a file allowlist. Stage approved CSVs individually with headers promoted and explicit types. Preserve UTF-8 labels, text identifiers, nulls and zeros. Parse dates and decimal points using a fixed locale. Avoid folder combines that ingest ignored profiling exports or mix schemas. Disable load for staging and unused audit inputs.
2. Filter each file by `row_type`, `section`, or `summary_type` before loading report tables. In 02b split category and daily totals. In 03d keep transition details in QA or a dedicated diagnostic. In 03e, 04c, 05a, 05b and 05c distinguish pooled rows from monthly rows. In 05c split category results, approach totals and both validation sections. Do not append alternate label approaches as independent cohorts.
3. Validate key uniqueness at each declared grain, allowed row roles, required columns and dimension matching. Map readable segment and metric names in Power Query. Hide raw numeric columns, precomputed rates and repeated denominators from report authors. Expose named measures tied to explicit scope. Where a measure uses an explicit saved proportion, keep 0–1 values as-is and divide fields stored on a 0–100 scale by 100 once before percentage formatting.
4. For additive counts, sum only disjoint category or month rows from the chosen scope and approach. For rates, divide summed numerators by summed valid denominators. In long tables select exactly one metric before summing its `metric_count` and `denominator`. For behaviour averages and participation use `metric_total / eligible_ids` and `ids_with_metric / eligible_ids` at one window and metric. Use exported pooled medians or the one selected cohort median. Keep scoped distinct transaction counts at their own total row, and never sum them across source groups or months. Timing averages use their qualified timing subset. Return blank when there is no eligible denominator or the visual scope is ambiguous.

### DAX measure patterns

The following examples use the model names above. Use explicit measures with analogous scope guards for the remaining page metrics.

```dax
Acquired IDs 14d :=
IF(
    HASONEVALUE(DimApproach14[Approach]) && HASONEVALUE(DimCohort[MonthKey]),
    SUM(Marketing14[acquired_ids])
)

Observed Purchasers 14d :=
IF(
    HASONEVALUE(DimApproach14[Approach]) && HASONEVALUE(DimCohort[MonthKey]),
    SUM(Marketing14[observed_purchasers])
)

Observed Purchaser Rate 14d :=
DIVIDE([Observed Purchasers 14d], [Acquired IDs 14d])

Recorded USD per Acquired ID 14d :=
DIVIDE(SUM(Marketing14[recorded_purchase_event_revenue_usd]), [Acquired IDs 14d])

Acquisition Share :=
DIVIDE(
    SUM(AcquisitionDaily[newly_acquired_users]),
    CALCULATE(
        SUM(AcquisitionDaily[newly_acquired_users]),
        REMOVEFILTERS(DimAcquisitionCategory)
    )
)

Return Rate by Acquisition Group :=
IF(
    HASONEVALUE(DimApproach14[Approach]) && HASONEVALUE(DimCohort[MonthKey]),
    CALCULATE(
        DIVIDE(SUM(RetentionByGroup[metric_count]), SUM(RetentionByGroup[denominator])),
        RetentionByGroup[metric] = "subsequent_activity"
    )
)
```

Create parallel measures for the selected full-period acquired IDs, purchasers and recorded USD per ID; strict funnel stage counts, stage progression and completion; behaviour participation and mean per ID; daily activity, cumulative returns, later sessions and repeat-purchaser rates; transaction and item coverage; retrospective label changes; and validation check counts. For daily and cumulative curves require one elapsed day per point and one cohort per series. For product linkage diagnostics and other fixed-scope counts spanning multiple CSVs use separate scoped measures, then divide them. A zero result with a valid denominator remains zero.

## Coverage review and build boundaries

The first build should use the tables referenced on the pages. The review also covered 01a first-touch validation, 03b attribution and engagement, and the profiling exports for event inventory, acquisition paths and fields, parameter and schema coverage, item quantity and repeated transaction IDs. Keep these available as supporting QA and methodological evidence. The tracked SQL also includes the exact-signature duplicate check, whose result does not rule out other duplication. The ignored raw profiling outputs and any event-level or identifier-level tables are outside the reporting model.

| Reporting request | Evidence needed before adding it |
| --- | --- |
| Budget, spend, CAC, ROAS, ROI, contribution or causal channel lift | Campaign exposure, spend, reconciled orders, margins and a suitable comparison or experiment. First-user source/medium is the supported attribution detail. |
| Verified orders, net revenue, refunds, unique customers, loyalty, churn or lifetime value | Order and refund records, authorised durable customer identity, and longer follow-up. Distinct transaction IDs and pseudonymous IDs are separate observed units. The 14-day window is equal from acquisition. Remaining time after first purchase varies. |
| SKU conversion, product rankings, revenue by product or exact variant journeys | A validated product and variant crosswalk, reliable item payloads and reconciled order lines. The limited exact-name sensitivity cannot support rankings. |
| Landing-page, device, geography or campaign drill-downs linked to funnel, conversion or retention | Approved joint aggregates at each intended grain. Existing marginal profiling summaries cannot provide joint breakdowns. |
| Session-path drill-through, journey attribution, cross-device linking, or realised effects of abandonment interventions | Event detail and an approved design. Aggregate session counts do not expose the paths of individual sessions or confirm abandonment. |
| Arbitrary date slicing, longer retention curves or pooled medians computed from subgroup summaries | Compatible daily or longer-window aggregates and the appropriate pooled statistics. A cohort-month filter cannot stand in for a purchase-date filter. |

## Build acceptance checks

- Match approval baselines before formatting. Confirm 257,301 acquired IDs in the full-period view, 214,100 IDs and 2,655 purchasers for each comparable attribution approach, 2,778 strict completions, 13,763 subsequent returns, and 214 purchasers with multiple single-owner transaction IDs.
- Confirm original and exploratory views never multiply totals. Verify that 05a has 76, 05b has 44, and 05c has 591 passing checks using the appropriate validation sections. Test monthly and pooled views against the exports independently.
- Exercise every slicer and check inactive interactions. A date restriction in acquisition must leave the full-export funnel unchanged. A channel selection must leave pooled repeat timing unchanged. Countercheck zero and empty selections.
- Reconcile cards and tooltips to the named files, scope, grain and denominator. Keep a source and scope note on each visual panel. Use descriptive titles, accessible colours and visible group sizes where rates are compared.

Power Query and DAX meet the proposed reporting needs. This plan requires no Python, new SQL, or BigQuery execution.
