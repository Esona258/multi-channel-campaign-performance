# Multi-Channel Campaign Performance

A marketing analytics portfolio project using Google Analytics 4 (GA4) e-commerce data. Data discovery, profiling and all four analytical phases are complete. The project examines acquisition, campaign effectiveness, observed shopping behaviour and short-term retention at the Google Merchandise Store.

## Business and research objectives

- Compare recorded first-user sources and mediums by acquisition volume, mix and attribution quality.
- Examine how engagement and purchasing activity vary by first-user acquisition.
- Examine the customer journey from product views and basket additions through checkout and purchase.
- Assess which product and retention measures the available data can support.

## Dataset and tools

The source is the **Google Merchandise Store GA4 Obfuscated Sample E-commerce dataset** in Google BigQuery (`bigquery-public-data.ga4_obfuscated_sample_ecommerce`). The observation period runs from **1 November 2020 to 31 January 2021**, inclusive.

| Tool | Role |
| --- | --- |
| Google BigQuery Sandbox | Query environment for the public GA4 sample |
| GoogleSQL | Reproducible queries for profiling, eligibility validation and acquisition analysis |
| Power BI Desktop | Completed five-page interactive report from approved aggregate CSVs |
| GitHub | Version control and project documentation |

## Completed Power BI report

The report brings the four analytical phases together in five pages:

| Page | Focus |
| --- | --- |
| Executive Overview | Acquisition outcomes, purchaser rates under equal follow-up, and funnel and return context |
| Marketing Performance | Acquisition mix and observed outcomes under different first-user assignments |
| Customer Journey | Strict shopping sequences, independent event participation and early browsing |
| Retention & Repeat Purchasing | Subsequent activity and the sensitivity of repeat rates to the counting rule |
| Data Quality & Reliability | Attribution and item-linkage limitations, export coverage and reconciliation |

Open the [Power BI project](dashboard/pbip/Campaign.pbip) locally in Power BI Desktop. Set `RepositoryPath` to the root of your checkout and refresh from the tracked aggregate CSVs. The isolated, cache-free Desktop test refreshed successfully, displayed the expected figures, returned five `True` rows in `Stage1Checks`, and showed 784 passed and zero failed export checks. The [setup and acceptance guide](dashboard/README.md) records the confirmed and outstanding tests. The [repository audit](dashboard/repository-audit.md) lists the publication files and exclusions.

## Research methodology

Profiling established the observation window, inventoried event types, verified the historical schema and assessed identifier coverage, acquisition fields, missing values and e-commerce consistency. A pseudonymous user is counted by distinct `user_pseudo_id`, and an observed session by a distinct `user_pseudo_id` and `ga_session_id` pair.

Phase 1 assigns each eligible pseudonymous ID to one UTC first-touch date. Eligibility requires a single usable first-touch timestamp in the analysis period and chronology consistent with the earliest usable event. Three chronology exceptions are classified separately and excluded from acquisition counts. Source and medium are checked for consistency across each ID's events. A complete pair must appear together on an observed event. Unknown and conflicting values remain visible. The historical GA4 property reporting time zone remains unverified. See the [Analysis Rules](reports/analysis_rules.md).

## Completed data profiling

- **Coverage** · 92 consecutive daily tables, 4,295,584 events and 17 event types. Profiling found no missing or mismatched event dates.
- **Users and sessions** · 270,154 pseudonymous users, 360,129 observed sessions and 354,970 session-start events. Every event row had a usable pseudonymous user and session ID pair.
- **Purchases** · 5,692 purchase events. Of these, 450 had null structured revenue and 906 lacked a usable structured transaction ID. There were 326 repeated transaction IDs.
- **Potential duplicate events** · Step 5F returned zero rows under its matching criteria. Other forms of duplication remain possible.

See the [Data Profiling Report](reports/data_profiling_report.md) for detailed findings and links to the supporting GoogleSQL scripts and CSV exports.

The original Step 4C and 5E exports are retained locally and ignored by Git. Their public summaries show acquisition parameter coverage by status and the distribution of purchase-event counts across repeated transaction IDs.

## Completed Phase 1 acquisition analysis

- **Volume** · 257,301 newly acquired IDs across 92 dates. November recorded 71,738, December 96,758 and January 88,805.
- **Recorded acquisition** · Google / organic accounted for 77,850 IDs, direct / none for 52,746 and Google / CPC for 11,779.
- **Daily trends** · Acquisition peaked on 8 December 2020 at 5,482 IDs, followed by 6 January 2021 at 4,733. Tuesday had the highest average and Sunday the lowest.
- **Attribution quality** · 153,348 IDs had a fully identifiable source-medium pair and 103,953 had uncertain attribution. The uncertain share fell from 43.68% in November to 38.58% in January.

The daily results reconcile to the source-medium totals. Acquisition volume describes observed first-touch activity. Campaign effectiveness, profitability and ROI require additional evidence. See the [Phase 1 Acquisition Analysis](reports/phase_01_acquisition_analysis.md).

## Completed Phase 2 campaign effectiveness analysis

**Status** · Complete. The extended academic literature review is deferred until after project completion.

- **Purchase outcomes** · Across 257,301 newly acquired IDs, 3,509 purchased (1.364%), generating 4,407 recorded purchase events and $274,711 in structured event revenue.
- **Channel scale and value** · Google / organic led identifiable groups in acquisition and purchasers under both attribution approaches. Under the exploratory full-period assignment, Google / CPC recorded $1.23 per acquired ID versus $1.08 for Google / organic. Under original attribution the figures were $0.31 and $0.28. Recorded revenue per acquired ID cannot establish profitability.
- **Attribution quality** · All 37,257 IDs with at least one conflicting field had conflicts observable across sessions only. The exploratory method reassigned 25,086 IDs where earliest-session and earliest complete timed first-user evidence agreed.
- **Equal follow-up** · The elapsed 14-day purchaser rate was 1.449% for November, 1.399% for December and 0.610% for the eligible part of January. UTC coverage buffers and complete follow-up criteria excluded 43,201 IDs.
- **Order quality** · Of 4,407 purchase events, 622 lacked a usable transaction ID. The remaining events contained 3,529 distinct usable IDs, including 250 repeated IDs. The restricted revenue sensitivity uses a subset and requires order-system reconciliation for commercial use.

Phase 2 applies the Phase 1 eligibility rules, retains original and exploratory attribution side by side, and compares purchases within equal elapsed follow-up. The obfuscated sample, provisional UTC boundaries, attribution ambiguity and unavailable cost, margin and order evidence limit commercial interpretation. The [Phase 2 report](reports/phase_02_campaign_effectiveness_analysis.md) links every SQL and CSV pair and covers the commercial research, stakeholder requirements and 30/60/90-day roadmap.

- **03a** · [SQL](sql/analysis/03a_acquisition_group_purchase_outcomes.sql) · [aggregate CSV](data/analysis/03a_acquisition_group_purchase_outcomes.csv)
- **03b** · [SQL](sql/analysis/03b_attribution_conflict_and_engagement.sql) · [aggregate CSV](data/analysis/03b_attribution_conflict_and_engagement.csv)
- **03c** · [SQL](sql/analysis/03c_attribution_conflict_timing.sql) · [aggregate CSV](data/analysis/03c_attribution_conflict_timing.csv)
- **03d** · [SQL](sql/analysis/03d_attribution_sensitivity_analysis.sql) · [aggregate CSV](data/analysis/03d_attribution_sensitivity_analysis.csv)
- **03e** · [SQL](sql/analysis/03e_equal_follow_up_purchase_outcomes.sql) · [aggregate CSV](data/analysis/03e_equal_follow_up_purchase_outcomes.csv)
- **03f** · [SQL](sql/analysis/03f_transaction_and_revenue_quality.sql) · [aggregate CSV](data/analysis/03f_transaction_and_revenue_quality.csv)
- **Historical schema precheck** · [SQL](sql/profiling/05a_verify_historical_schema.sql) · [aggregate CSV](data/profiling/05a_verify_historical_schema.csv)
- [Analytical reflection journal for Phases 1–4](reports/analytical_reflection_journal.md)

## Completed Phase 3 consumer behaviour analysis

**Status** · Complete.

- **Shopping funnel** · Among 360,129 observed sessions, 77,020 had a timed product view and 2,778 completed the strict ordered funnel. Of 4,848 purchase sessions, 2,070 lacked a complete strict sequence.
- **Product identifiers** · Only four IDs appeared at both view and purchase stages. The restricted exact-name sensitivity covered 77 of 16,003 purchase item rows. The evidence does not support product-level progression rankings.
- **Early browsing** · Among IDs without a first-day purchase, 76.38% of subsequent purchasers viewed a product during the first 24 hours, compared with 19.30% of IDs without a purchase in the 14-day window.

The [Phase 3 report](reports/phase_03_consumer_behaviour_analysis.md) links the four SQL and CSV pairs and describes the methods, findings, limitations and cross-functional recommendations.

## Data quality and attribution limitations

First-user source, medium and campaign describe original acquisition. Event-level source, medium and campaign parameters appear on roughly one-third of events, and the profiling did not establish a reliable basis for session-level campaign attribution or campaign ROI.

Missing revenue and unusable or repeated transaction IDs affect revenue and unique-order estimates. Empty item arrays and missing quantities limit product reporting. City placeholders occur on 41.80% of event rows, and retention analysis is limited to observed pseudonymous identifiers within the sample window.

## Repository structure

```text
sql/profiling/    12 profiling queries
sql/analysis/     First-touch validation and Phase 1–4 analysis queries
data/profiling/   11 public profiling CSVs, including two summaries
data/analysis/    Aggregate validation, acquisition, purchase, behaviour and retention CSVs
dashboard/pbip/   Editable Power BI project with report and semantic model definitions
dashboard/measures/   DAX Query View checks and measure dependency inventory
reports/          Profiling, rules, Phase 1–4 reports and analytical reflection journal
```

## Research Question 1

> Which first-user acquisition channels attracted users, and how did their subsequent website behaviour and purchasing activity differ?

## Completed Phase 4 retention analysis

**Status** · Complete.

- **Observed returns** · 13,763 of 214,100 eligible IDs had activity after the first 24 hours (6.43%). A strictly later session was observed for 13,684 IDs.
- **Repeat purchasing** · Of 2,655 purchasers, 409 had multiple purchase events and 214 had multiple distinct single-owner transaction IDs. These are recorded signals within the 14-day window.
- **Acquisition attribution** · Label changes were much more common among returning IDs across both exploratory approaches, limiting comparisons of retention by acquisition group.

The [Phase 4 report](reports/phase_04_retention_analysis.md) links all three SQL/CSV pairs and explains the observation window, attribution sensitivity, and transaction-quality limits.

## Future work

The extended academic literature review remains deferred.
