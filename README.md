# Multi-Channel Campaign Performance

A marketing analytics portfolio project using Google Analytics 4 (GA4) e-commerce data. Data discovery, profiling and Phase 1 acquisition analysis are complete. The project examines how observed users first arrived at the Google Merchandise Store and how their subsequent website behaviour and purchasing activity varied by first-user acquisition.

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
| Power BI | Planned reporting and visualisation |
| GitHub | Version control and project documentation |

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

## Data quality and attribution limitations

First-user source, medium and campaign describe original acquisition. Event-level source, medium and campaign parameters appear on roughly one-third of events, and the profiling did not establish a reliable basis for session-level campaign attribution or campaign ROI.

Missing revenue and unusable or repeated transaction IDs affect revenue and unique-order estimates. Empty item arrays and missing quantities limit product reporting. City placeholders occur on 41.80% of event rows, and retention analysis is limited to observed pseudonymous identifiers within the sample window.

## Repository structure

```text
sql/profiling/    12 profiling queries
sql/analysis/     First-touch validation and Phase 1 acquisition queries
data/profiling/   11 public profiling CSVs, including two summaries
data/analysis/    Aggregate validation and acquisition CSVs
reports/          Data Profiling Report, Analysis Rules and Phase 1 report
```

## Research Question 1

> Which first-user acquisition channels attracted users, and how did their subsequent website behaviour and purchasing activity differ?

## Remaining analytical work

- Compare engagement and purchasing activity by first-user acquisition, and examine the product-view-to-purchase funnel.
- Determine which product and retention measures the available observations support.
- Prepare validated findings for the planned Power BI dashboard and document the evidence required for commercial evaluation.
