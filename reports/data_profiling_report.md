# Multi-Channel Campaign Performance

**Data Profiling Report \| Google Analytics 4 (GA4)**

Dataset: Google Merchandise Store — GA4 Obfuscated Sample E-commerce

Observation period: 1 November 2020 – 31 January 2021

Purpose: Evaluate the dataset's completeness, consistency and suitability for analysing marketing acquisition, customer behaviour, conversion, product performance and retention.

## 1. Executive summary

Our initial data profiling is complete. We examined the dataset's date coverage, event types, user and session identifiers, marketing attribution fields, missing values and e-commerce data quality.

The findings suggest that the dataset is suitable for exploratory marketing and customer-behaviour analysis, but certain limitations must be addressed before calculating revenue, unique orders or campaign performance.

- **Total events** — 4,295,584
- **Pseudonymous users** — 270,154
- **Observed sessions** — 360,129
- **Purchase events** — 5,692

The most important finding is that every event row has a usable pseudonymous user ID and session ID pair, but marketing attribution and transaction data require more careful treatment.

## 2. Summary of profiling findings

| Step | Area investigated | Main finding | Supporting files |
| --- | --- | --- | --- |
| 1 | Date coverage | 92 consecutive daily tables, no missing dates | [1 SQL](../sql/profiling/01_date_coverage.sql) · [1 CSV](../data/profiling/01_date_coverage.csv) |
| 2 | Event inventory | 17 event types, no missing or mismatched event dates | [2 SQL](../sql/profiling/02_event_types_and_frequency.sql) · [2 CSV](../data/profiling/02_event_types_and_frequency.csv) |
| 3 | Users and sessions | Complete usable session identifiers; 5,159 more observed sessions than session-start events | [3 SQL](../sql/profiling/03_pseudonymous_users_and_sessions.sql) · [3 CSV](../data/profiling/03_pseudonymous_users_and_sessions.csv) |
| 4 | Marketing acquisition | First-user acquisition available; event-level attribution incomplete | [4A SQL](../sql/profiling/04a_acquisition_field_paths.sql) · [4A CSV](../data/profiling/04a_acquisition_field_paths.csv) · [4B SQL](../sql/profiling/04b_first_user_acquisition.sql) · [4B CSV](../data/profiling/04b_first_user_acquisition.csv) · [4C SQL](../sql/profiling/04c_event_traffic_key_coverage.sql) · [4C summary CSV](../data/profiling/04c_event_traffic_key_coverage_summary.csv) |
| 5A–5B | Schema and missingness | All 22 checked fields present; substantial missing city detail | [5A SQL](../sql/profiling/05a_verify_historical_schema.sql) · [5A CSV](../data/profiling/05a_verify_historical_schema.csv) · [5B SQL](../sql/profiling/05b_core_field_missingness.sql) · [5B CSV](../data/profiling/05b_core_field_missingness.csv) |
| 5C–5D | E-commerce quality | Purchase revenue and transaction identifiers incomplete | [5C SQL](../sql/profiling/05c_funnel_event_parameter_coverage.sql) · [5C CSV](../data/profiling/05c_funnel_event_parameter_coverage.csv) · [5D SQL](../sql/profiling/05d_purchase_records_and_item_quality.sql) · [5D CSV](../data/profiling/05d_purchase_records_and_item_quality.csv) |
| 5E | Repeated transactions | 326 transaction IDs repeated | [5E SQL](../sql/profiling/05e_repeated_purchase_transaction_ids.sql) · [5E summary CSV](../data/profiling/05e_repeated_purchase_transaction_ids_summary.csv) |
| 5F | Potential event duplicates | No matching duplicate signatures returned | [5F SQL](../sql/profiling/05f_potential_duplicate_events.sql) |

The original Step 4C and 5E exports are retained locally and ignored by Git. The public summaries aggregate Step 4C by parameter and status, including absent keys, and Step 5E by purchase-event count, with raw parameter values and individual transaction IDs omitted.

## 3. Key data-quality limitations

- **Marketing attribution:** Event-level source, medium and campaign parameters occur on approximately one-third of events. We cannot assume that missing parameters mean unattributed sessions, or use first-user attribution as though it were session attribution.
- **Geographic segmentation:** 41.80% of event rows have placeholder city information. Country-level analysis is better supported, although geographic coverage should also be evaluated at the user or session level.
- **Purchase reporting:** Of 5,692 purchase events, 450 have null structured revenue and 906 lack usable structured transaction identifiers. These records must not silently be treated as zero-value orders or discarded.
- **Product analysis:** Product arrays are available, but 144,192 view_item events contain no item rows. Missing quantities also affect a substantial proportion of product-view and add-to-cart item rows.
- **Duplicates:** We identified 326 repeated transaction IDs. Step 5F returned no repeated signatures under its exact matching criteria. Neither result proves whether individual purchase events are genuine duplicates.

## 4. Which analyses can we pursue?

| Proposed analysis | Readiness | Conditions |
| --- | --- | --- |
| Website engagement trends | Good | Define event- and session-based metrics |
| First-user acquisition | Good | Count distinct users rather than weighting by events |
| Device performance | Good | Establish consistent conversion denominators |
| Country-level behaviour | Good | Account for unknown geographic values |
| Customer journey and conversion | Needs preparation | Define session-level funnels and event ordering |
| Campaign comparison | Needs preparation | Establish defensible attribution rules |
| Revenue and order performance | Needs preparation | Resolve missing revenue and repeated transaction IDs |
| Retention | Good for exploration | Use pseudonymous identifiers and defined cohorts |

## 5. Research conclusions

The dataset offers a useful foundation for analysing digital marketing and e-commerce behaviour. Its strengths include consistent daily coverage, complete pseudonymous user identifiers and a range of recorded customer interactions.

However, we should not begin by calculating campaign ROI, customer acquisition cost or advertising effectiveness. The data profiling has not established reliable advertising spend, campaign exposure or causal attribution.

Instead, our analysis should begin with descriptive questions about where users were originally acquired, how they engaged with the website and how their observed behaviour related to purchasing.

## 6. Next phase: Marketing performance analysis

I recommend beginning with Research Question 1: Which first-user acquisition channels attracted users, and how did their subsequent website behaviour and purchasing activity differ?

This builds directly on our profiling results and gives us a useful starting point for Power BI.

Our next task is to define the metrics and analysis methodology before asking Codex to generate the SQL. In particular, we'll establish how to count acquired users, sessions, purchasers and purchase events without confusing these different measures.

We now have a documented foundation for the actual research, rather than simply producing a dashboard from unexamined data.
