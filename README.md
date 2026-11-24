# Multi-Channel Campaign Performance

An ongoing marketing analytics portfolio project using Google Analytics 4 (GA4) e-commerce data. The project investigates how users first arrived at the Google Merchandise Store and how their subsequent website behaviour and purchasing activity varied by acquisition channel.

## Business and research objectives

- Compare first-user acquisition channels by user volume, website engagement and purchasing activity.
- Examine the customer journey from product views and basket additions through checkout and purchase.
- Assess which product and retention measures the available data can support.

## Dataset and tools

The source is the **Google Merchandise Store GA4 Obfuscated Sample E-commerce dataset** in Google BigQuery (`bigquery-public-data.ga4_obfuscated_sample_ecommerce`). The observation period runs from **1 November 2020 to 31 January 2021**, inclusive.

| Tool | Role |
| --- | --- |
| Google BigQuery | Source of the public GA4 sample and environment for profiling |
| GoogleSQL | Reproducible queries for profiling and planned analysis |
| Power BI | Planned reporting and visualisation |
| GitHub | Version control and project documentation |

## Research methodology

Profiling established the observation window, inventoried event types, verified the historical schema and assessed identifier coverage, acquisition fields, missing values and e-commerce consistency. A pseudonymous user is counted by distinct `user_pseudo_id`, and an observed session by a distinct `user_pseudo_id` and `ga_session_id` pair.

For the next phase, the metric definitions and counting units will be agreed before analysis. Comparisons will be descriptive and will use first-user acquisition as the grouping dimension.

## Completed data profiling

- **Coverage** · 92 consecutive daily tables, 4,295,584 events and 17 event types. Profiling found no missing or mismatched event dates.
- **Users and sessions** · 270,154 pseudonymous users, 360,129 observed sessions and 354,970 session-start events. Every event row had a usable pseudonymous user and session ID pair.
- **Purchases** · 5,692 purchase events. Of these, 450 had null structured revenue and 906 lacked a usable structured transaction ID. There were 326 repeated transaction IDs.
- **Potential duplicate events** · Step 5F returned zero rows under its matching criteria. Other forms of duplication remain possible.

See the [Data Profiling Report](reports/data_profiling_report.md) for detailed findings and links to the supporting GoogleSQL scripts and CSV exports.

The original Step 4C and 5E exports are retained locally and ignored by Git. Their public summaries show acquisition parameter coverage by status and the distribution of purchase-event counts across repeated transaction IDs.

## Data quality and attribution limitations

First-user source, medium and campaign describe original acquisition. Event-level source, medium and campaign parameters appear on roughly one-third of events, and the profiling did not establish a reliable basis for session-level campaign attribution or campaign ROI.

Missing revenue and unusable or repeated transaction IDs affect revenue and unique-order estimates. Empty item arrays and missing quantities limit product reporting. City placeholders occur on 41.80% of event rows, and retention analysis is limited to observed pseudonymous identifiers within the sample window.

## Repository structure

```text
sql/profiling/    12 profiling queries
sql/analysis/     Planned marketing analysis queries
data/profiling/   11 public profiling CSVs, including two summaries
data/analysis/    Planned analysis outputs
reports/          Data Profiling Report
dashboard/        Planned Power BI work
```

## Research Question 1

> Which first-user acquisition channels attracted users, and how did their subsequent website behaviour and purchasing activity differ?

## Current status and next steps

Data profiling is complete. Marketing analysis and the Power BI dashboard are planned. Next, define first-user channel groupings and agree how to count acquired users, sessions, purchasers and purchase events. Then develop the analysis queries, validate the results and prepare the outputs for Power BI.
