# Phase 3 · Consumer Behaviour Analysis

The Google Merchandise Store sample records substantially different browsing patterns for IDs that later purchased. It also shows why session and product funnels need separate measures. Purchases can occur without a complete observed session sequence, and changing item identifiers prevent dependable product-level progression comparisons.

## Scope and methodology

The analysis uses the 92 daily exports dated 1 November 2020 through 31 January 2021. Step 04a uses all observed sessions, defined by a usable pseudonymous ID and GA4 session ID pair. Steps 04b and 04b_01 add an item ID or a restricted exact-name match to that pair. Step 04c uses the Phase 2 newly acquired cohort with complete 14-day elapsed follow-up, within provisional UTC coverage from 2 November 2020 inclusive to 31 January 2021 exclusive. UTC acquisition dates and eligibility rules remain unchanged. [Phase 3 plan](phase_03_analysis_plan.md) · [Analysis rules](analysis_rules.md) · [Phase 2 analysis](phase_02_campaign_effectiveness_analysis.md)

## Step 04a · Ordered shopping funnel

The strict session funnel requires successively later timestamps for `view_item`, `add_to_cart`, `begin_checkout` and `purchase` within one session. A later repetition can satisfy a stage. Records with tied timestamps can indicate a possible sequence and are counted separately. Item arrays are outside this event-level definition.

| Ordered stage | Sessions | Share of prior ordered stage |
| --- | ---: | ---: |
| Timed product view | 77,020 | — |
| Add to cart | 14,380 | 18.67% |
| Begin checkout | 5,187 | 36.07% |
| Purchase | 2,778 | 53.56% |

The analysis found 360,129 observed sessions. Of the 4,848 sessions with a purchase event, 2,070 had no complete strict sequence, including 56 where timestamps allowed a possible complete sequence. The separate incomplete-path diagnostics found 9,767 cart sessions without a later checkout or purchase and 6,261 checkout sessions without a later purchase. These describe the observed session. Later sessions and activity outside the export could change the interpretation. Excluding sessions observed on either boundary date changed each stage progression rate by less than 0.15 percentage points. [04a export](../data/analysis/04a_ordered_shopping_funnel.csv)

## Step 04b · Product interest and purchasing

The original product-session export contains 1,392 usable IDs, including 426 viewed and 809 purchased. Only four IDs appear at both stages anywhere in the observation period. The export records 14,072 purchase product-session combinations and zero same-ID view-to-purchase sequences, including tie-possible sequences. Of the product IDs, 1,386 had consistent exact names and six had conflicting names. The 89 `stronger_progression` flags are invalid because floating-point rounding can leave a slightly positive screening lower bound when the observed and pooled rates are both zero. Exclude these flags from recommendations. [Original 04b export](../data/analysis/04b_product_interest_vs_purchasing.csv)

| Stage | Alphanumeric IDs | Numeric IDs |
| --- | ---: | ---: |
| Product view | 421 | 5 |
| Add to cart | 410 | 395 |
| Checkout | 0 | 796 |
| Purchase | 0 | 809 |

There were 416 exact names associated with multiple IDs across stages. For example, Google Heathered Pom Beanie appeared as `GGOEGAED134810` in 9,440 viewing sessions and as `9196652` in 177 purchase sessions. The changing identifier formats and overlapping labels limit cross-stage linkage. A shared name does not establish that two IDs represent the same SKU or variant. [Identifier validation export](../data/analysis/04b_01_product_identifier_validation.csv)

Thirteen names met the restrictive exploratory matching rules. They covered 4,491 timed viewing session-name combinations and only 77 of 16,003 purchase item rows (0.48%). The eligible subset yielded 55 strict view-to-purchase combinations, including 12 strict complete chains, with 12 additional complete chains possible under timestamp ties. These counts describe the restricted subset. The inconsistent identifiers and limited name coverage prevent reliable product-level progression rankings or recommendations. Step 04b is closed. [Identifier validation export](../data/analysis/04b_01_product_identifier_validation.csv)

## Step 04c · Purchaser versus non-purchaser behaviour

Step 04c reconciled the **214,100 eligible acquired IDs**, **2,655 observed purchasers** and **3,311 purchase events** to Phase 2. The remaining 211,445 IDs had no observed purchase in 14 days. Of the purchasers, 1,986 purchased during the first 24 hours and 669 first purchased during the remainder of the window. The eligible cohort had zero untimed source events or purchases.

| Full 14-day mean per ID | Purchasers | IDs with no observed purchase |
| --- | ---: | ---: |
| Events | 158.03 | 12.62 |
| Observed sessions | 2.78 | 1.24 |
| Page views | 45.74 | 3.94 |
| Product view events | 20.30 | 1.02 |
| Engagement events | 42.60 | 3.10 |

These full-window measures include activity after purchase. To compare behaviour before the observed outcome, the early analysis excludes first-day purchasers from both comparison groups. It compares the first 24 hours of the 669 subsequent purchasers with the same elapsed period for the 211,445 IDs that did not purchase in 14 days. Participation means at least one recorded event in the category. Averages and shares use all IDs in each segment, including zero activity.

| First-24-hour measure | Subsequent purchasers | IDs with no observed purchase |
| --- | ---: | ---: |
| Product view participation | 76.38% | 19.30% |
| Basket addition participation | 29.30% | 3.19% |
| Checkout participation | 13.15% | 1.86% |
| Page views per ID | 16.49 | 3.60 |

The early differences establish an association within the observed cohort. Their use in prediction or targeting would require independent validation and an appropriate evaluation design. Engagement counts measure recorded `user_engagement` events. [04c export](../data/analysis/04c_purchaser_vs_non_purchaser_behaviour.csv)

## Commercial implications and cross-functional recommendations

| Teams | Recommended action and evidence |
| --- | --- |
| Analytics, tagging and E-commerce | Review the larger recorded gaps after product view and checkout. Check event order, instrumentation, and checkout or payment logs before attributing the gaps to friction. Keep independent purchase sessions visible alongside the strict funnel. |
| Merchandising, catalogue and engineering | Trace the item IDs sent by product pages, basket, checkout and order systems. Validate any crosswalk against a variant-level catalogue and sample orders before using product progression for assortment or promotion decisions. |
| UX, CRM and Marketing | Use the early browsing differences to frame research on product discovery and basket support. Test any intervention with an appropriate comparison and evaluate outcomes in a separate cohort before using these signals in activation. |
| Finance and order operations | Reconcile purchase events with orders, cancellations and refunds before estimating lost orders, sales or contribution from incomplete sessions. |

## Limitations and reproducibility

The historical property time zone is unverified. Pseudonymous IDs may represent devices or browsers, and session boundaries and the finite export can obscure prior and later activity. January's equal-follow-up results describe only eligible early acquisitions. Event timestamps leave some ordering unresolved, and item arrays may describe several products. The name-based sensitivity covers a small and potentially unrepresentative subset. None of these exports establishes consumer intent, confirmed abandonment, incremental impact, or first-ever purchasing.

| Step | Reproducible query | Approved aggregate export | Data rows | Passing checks |
| --- | --- | --- | ---: | ---: |
| 04a · Ordered shopping funnel | [SQL](../sql/analysis/04a_ordered_shopping_funnel.sql) | [CSV](../data/analysis/04a_ordered_shopping_funnel.csv) | 120 | 18 |
| 04b · Product interest and purchasing | [SQL](../sql/analysis/04b_product_interest_vs_purchasing.sql) | [CSV](../data/analysis/04b_product_interest_vs_purchasing.csv) | 44,634 | 22 |
| 04b_01 · Product identifier validation | [SQL](../sql/analysis/04b_01_product_identifier_validation.sql) | [CSV](../data/analysis/04b_01_product_identifier_validation.csv) | 3,394 | 5 |
| 04c · Purchaser behaviour | [SQL](../sql/analysis/04c_purchaser_vs_non_purchaser_behaviour.sql) | [CSV](../data/analysis/04c_purchaser_vs_non_purchaser_behaviour.csv) | 276 | 28 |

The saved CSVs contain aggregate results. Step 04b's validation checks reconcile counts and quantities. They leave the numerical screening defect described above unresolved. Step 04c uses explicit grouping labels so each pooled `all_months` result joins to its Phase 2 control. The approved Step 04c export contains 240 behaviour, eight coverage and 28 validation rows.
