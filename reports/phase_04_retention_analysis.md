# Phase 4 · Retention analysis

Across the comparable cohort, 6.43% of newly acquired pseudonymous IDs had observed activity after the first 24 hours. Repeat purchase events were more common than repeat activity supported by distinct transaction IDs. Acquisition labels changed much more often for returning IDs, which limits how confidently the group rates can be interpreted.

## Cohort and observation window

The analysis uses the 92 daily exports dated 1 November 2020 through 31 January 2021 and the approved comparable cohort of **214,100 newly acquired pseudonymous IDs**. Each eligible ID has one consistent usable first touch at or before its earliest usable event. The 14-day elapsed window starts at first touch and excludes the endpoint. It must fit within the provisional UTC coverage bounds of 2 November 2020 inclusive through 31 January 2021 exclusive. November contributed 69,790 eligible IDs, December 96,758, and January 47,552. January represents eligible early acquisitions. [Analysis rules](analysis_rules.md) · [Phase 4 plan](phase_04_analysis_plan.md) · [Phase 2 equal-follow-up export](../data/analysis/03e_equal_follow_up_purchase_outcomes.csv)

## Step 05a · Observed return behaviour

An elapsed return is recorded activity after the first 24 hours, through elapsed day 13. Daily rates count IDs active on each day. Cumulative rates count each ID once by its first subsequent active day. Both use all eligible IDs, including those with no observed return. A later UTC date is a separate measure because an ID can cross midnight during its first 24 hours. An observed session is a distinct usable pseudonymous ID and session ID pair. A strictly later session needs an observed start on elapsed days 1–13 and a start timestamp later than the earliest observed session.

| 05a measure | IDs |
| --- | ---: |
| Activity after the first 24 hours | 13,763 (6.43%) |
| No observed activity after the first 24 hours | 200,337 (93.57%) |
| Activity on a later UTC date | 19,084 |
| Multiple sessions within 14 days | 33,288 |
| Multiple sessions during the first 24 hours | 24,150 |
| Strictly later session starting on elapsed days 1–13 | 13,684 |
| Active on at least two subsequent elapsed days | 3,806 |

Among IDs with subsequent activity, the approximate median time from first touch to first return was **71.80 hours** and the mean was **103.79 hours**. The subsequent activity rates were **8.23%** for November, **5.66%** for December and **5.34%** for eligible January acquisitions. The export recorded zero untimed events for cohort IDs and zero window events without usable session IDs. [05a aggregate export](../data/analysis/05a_return_behaviour.csv)

## Step 05b · Repeat purchasing

Of 2,655 observed purchasers, 409 recorded multiple purchase events (15.40%), 216 recorded multiple distinct usable transaction IDs (8.14%), and 214 retained multiple IDs after excluding IDs shared across observed pseudonymous owners (8.06%). All three rates use all observed purchasers as their denominator, including those without usable transaction IDs. There were 2,344 purchasers with at least one usable transaction ID and 2,336 with at least one single-owner ID. The restricted repeat-purchasing rates were 7.02% in November, 9.16% in December and 6.55% among eligible January acquisitions.

Of 3,311 purchase events, 369 lacked a usable transaction ID. There were 222 repeated IDs among 2,714 distinct usable IDs, including six IDs shared across pseudonymous owners. Six IDs had conflicting usable USD amounts. The shared-ID and conflicting-amount categories can overlap. [05b aggregate export](../data/analysis/05b_repeat_purchasing.csv)

All 214 purchasers in the single-owner comparison met the timing rules. For the first two retained IDs, the approximate median gap between first occurrences was 0.312054 hours, or about 19 minutes, and the mean was 41.641037 hours. The timing rule requires distinguishable timestamps and no overlap between the first ID's occurrences and the second ID's start.

The single-owner rule checks ownership only within the comparable cohort and observation window. It leaves distinct IDs on the same pseudonymous owner eligible even when recorded USD varies. Conflicting amounts therefore remain a quality warning, and neither a distinct ID nor an ordered timestamp pair can establish a separate completed order. Missing IDs can obscure real repeat activity, and repeated or reissued identifiers can distort event-based counts. The rates describe purchasing recorded in this sample and cannot establish repeat customers or loyalty.

Equal follow-up from acquisition still gives purchasers unequal time to record a second purchase. An ID that first purchases on day 0 can have nearly 14 days remaining. An ID that first purchases on day 13 has less than one day remaining. The reported rates describe repeats observed within the acquisition window. Comparing repeat propensity after purchase would require equally mature cohorts measured from a reconciled first order.

## Step 05c · Retention by acquisition source

Step 05c applies the approved original full-period, alternative full-period and early-window attribution rules to the same 214,100 IDs. Unknown and conflicting groups remain visible. Return rates use all acquired IDs in each group. Repeat-purchasing rates use observed purchasers in that group. The same event, session and single-owner definitions apply under each attribution approach. Across all three approaches, totals reconcile to 13,763 returning IDs, 13,684 IDs with strictly later sessions, 2,655 purchasers and 214 purchasers with multiple single-owner transaction IDs.

| Early-window group | Acquired IDs | Returning IDs | Return rate | Observed purchasers | Purchasers with multiple single-owner IDs |
| --- | ---: | ---: | ---: | ---: | ---: |
| Google Organic | 75,184 | 4,984 | 6.63% | 956 | 70 |
| Direct | 51,031 | 3,305 | 6.48% | 621 | 54 |
| Google CPC | 11,708 | 744 | 6.35% | 158 | 11 |
| Store Referral | 10,583 | 661 | 6.25% | 118 | 9 |

Relative to the original labels, the alternative full-period classification changed for **63.74%** of returning IDs and **6.45%** of non-returning IDs. The early-window classification changed for **92.33%** and **9.71%**, respectively. Active IDs provide more opportunities to observe attribution evidence. Even the early-window labels can use evidence from the same period in which returns are measured. The diagnostic measures a retrospective association and supplies no bias correction or causal channel comparison. The export flags groups with fewer than 100 eligible IDs or 20 purchasers for cautious interpretation. [05c aggregate export](../data/analysis/05c_retention_by_acquisition_source.csv)

## Commercial implications and stakeholder recommendations

| Stakeholders | Recommended use and next evidence |
| --- | --- |
| Analytics and lifecycle teams | Track first-day engagement, subsequent activity and separate-session returns as distinct measures. Use the 14-day results as a descriptive baseline for designing follow-up research, and validate timing in newer, equally mature cohorts. |
| Finance, order operations and engineering | Reconcile transaction IDs and conflicting amounts to order records, including cancellations and refunds. Establish a stable order key and an authorised customer identifier before reporting verified repeat purchasing. |
| Marketing and tagging teams | Review why acquisition labels change more often for returning IDs. Compare the original and exploratory labels with independent campaign and tagging records before making channel investment decisions. |

The historical time zone is unverified, and pseudonymous identifiers can split one person's activity across browsers or devices. A person can return or purchase after the 14-day window. The historical sample cannot establish customer loyalty, causal marketing effectiveness or lifetime value. The deferred academic literature review remains future work.

## Reproducibility and validation

| Step | SQL | Approved aggregate export | Result rows | Passing checks |
| --- | --- | --- | ---: | ---: |
| 05a · Return behaviour | [SQL](../sql/analysis/05a_return_behaviour.sql) | [CSV](../data/analysis/05a_return_behaviour.csv) | 312 | 76 |
| 05b · Repeat purchasing | [SQL](../sql/analysis/05b_repeat_purchasing.sql) | [CSV](../data/analysis/05b_repeat_purchasing.csv) | 164 | 44 |
| 05c · Retention by acquisition source | [SQL](../sql/analysis/05c_retention_by_acquisition_source.sql) | [CSV](../data/analysis/05c_retention_by_acquisition_source.csv) | 2,632 | 591 |

All 145 acquisition-group rows reconcile to the approved 03e CSV for eligible IDs, observed purchasers and purchase events, both pooled and by month. The Phase 4 exports contain aggregate results. [Approved 03e controls](../data/analysis/03e_equal_follow_up_purchase_outcomes.csv)
