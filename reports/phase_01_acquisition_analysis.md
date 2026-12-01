# Phase 1 — Acquisition Analysis

## 1. Business objectives and questions

- Which recorded first-user sources and mediums accounted for the most newly acquired pseudonymous IDs?
- How did acquisition volume, source-medium mix and attribution quality vary by month, date and weekday?
- Which patterns warrant follow-up with business owners, and what evidence would support that work?

## 2. Methodology and metric definitions

The observation window includes daily export tables dated 1 November 2020 through 31 January 2021. Each eligible non-null pseudonymous ID contributes once, on its recorded UTC first-touch date. Eligibility requires one distinct usable first-touch timestamp in the period and a first touch at or before the earliest usable event. The three chronology exceptions remain a separate classification and are excluded from acquisition. The historical GA4 property reporting time zone remains unverified. [Analysis Rules](analysis_rules.md)

**Acquisition volume** counts eligible pseudonymous IDs. **Acquisition share** divides a category count by all eligible IDs in the same period, including those with uncertain attribution. **Average daily acquisition** divides the relevant daily-total counts by the number of dates represented. Monthly volume uses daily-total rows, while monthly mix uses category rows. Monthly shares use summed counts with the monthly acquisition total as the denominator.

**Fully identifiable attribution** requires both source and medium to be consistently recorded and to appear together on at least one event for that ID. **Uncertain attribution** includes all other eligible IDs. The period export contains unknown and conflicting values among these IDs. The source and medium describe recorded first-user acquisition.

**Validation.** The 02b export contains 1,222 data rows, comprising 92 daily-total rows and 1,130 category rows. All 92 dates have observed export rows. Each day's categories sum to its daily total, and all 15 period category counts independently match 02a. The daily totals and the category totals each sum to 257,301. Every reconciliation flag passes and the difference is zero. [02a results](../data/analysis/02a_acquisition_by_source_medium.csv) · [02b results](../data/analysis/02b_daily_acquisition_trends.csv)

## 3. Acquisition performance by source and medium

**Observation.** Google / organic was the largest fully identifiable pair and accounted for 30.26% of all eligible acquisition. Direct / none was second among fully identifiable pairs. Google / CPC accounted for 4.58% of all acquisition.

| Fully identifiable source / medium | Acquired IDs | Share of all acquisition |
| --- | ---: | ---: |
| Google / organic | 77,850 | 30.26% |
| Direct / none | 52,746 | 20.50% |
| Google / CPC | 11,779 | 4.58% |
| shop.googlemerchandisestore.com / referral | 10,973 | 4.26% |
| **Fully identifiable subtotal** | **153,348** | **59.60%** |

The largest uncertain categories were `<Other> / <Other>` with 39,232 IDs, both fields conflicting with 34,772 IDs, and `<Other> / referral` with 20,303 IDs. [02a results](../data/analysis/02a_acquisition_by_source_medium.csv)

## 4. Monthly, daily and day-of-week acquisition trends

**Observation.** December led in both monthly volume and average daily acquisition. January was below December on both measures and remained above November.

| UTC month | Dates | Acquired IDs | Average per day |
| --- | ---: | ---: | ---: |
| November 2020 | 30 | 71,738 | 2,391.27 |
| December 2020 | 31 | 96,758 | 3,121.23 |
| January 2021 | 31 | 88,805 | 2,864.68 |
| **Total** | **92** | **257,301** | **2,796.75** |

The highest date was Tuesday, 8 December 2020, with **5,482 IDs**. Wednesday, 6 January 2021, was second with **4,733 IDs**. Sunday, 8 November 2020, was the lowest with **1,519 IDs**. Tuesday had the highest average and Sunday the lowest.

| UTC weekday | Dates | Average acquired IDs |
| --- | ---: | ---: |
| Monday | 13 | 2,825.15 |
| Tuesday | 13 | 3,265.00 |
| Wednesday | 13 | 3,227.69 |
| Thursday | 13 | 3,001.00 |
| Friday | 13 | 2,785.46 |
| Saturday | 13 | 2,328.46 |
| Sunday | 14 | 2,191.07 |

The weekday averages describe this 92-day window, including its highest-volume dates. [02b results](../data/analysis/02b_daily_acquisition_trends.csv)

## 5. Holiday and seasonal observations

**Observation.** Acquisition on 26 and 27 November was 2,876 and 2,808 IDs, respectively. Christmas Day recorded **2,206 IDs**, below December's daily average of 3,121.23 and close to 24 December (2,241) and 26 December (2,211). New Year's Day recorded 1,914 IDs, below January's daily average of 2,864.68. The period maximum occurred on 8 December. [02b results](../data/analysis/02b_daily_acquisition_trends.csv)

**Interpretation.** The lower counts around 24–26 December and on 1 January identify dates for comparison with operating and promotion calendars. The export covers one holiday period, and the dates use UTC. Establishing a repeatable seasonal pattern would require comparable periods and the relevant reporting time zone.

## 6. Changes in acquisition mix

**Observation.** Google / organic and direct / none gained share from November to January. Google / CPC peaked in both volume and share in December. Uncertain attribution fell as a share each month, while its count was highest in December and remained above November in January.

| Source / medium or attribution status | November IDs (share) | December IDs (share) | January IDs (share) |
| --- | ---: | ---: | ---: |
| Google / organic | 20,595 (28.71%) | 29,607 (30.60%) | 27,648 (31.13%) |
| Direct / none | 13,882 (19.35%) | 20,007 (20.68%) | 18,857 (21.23%) |
| Google / CPC | 3,054 (4.26%) | 4,557 (4.71%) | 4,168 (4.69%) |
| shop.googlemerchandisestore.com / referral | 2,872 (4.00%) | 4,234 (4.38%) | 3,867 (4.35%) |
| Uncertain attribution | 31,335 (43.68%) | 38,353 (39.64%) | 34,265 (38.58%) |

The January uncertain share is 38.5845% before rounding, close to the supplied approximation of 38.59%. The November-to-January decline was about 5.10 percentage points. [02b results](../data/analysis/02b_daily_acquisition_trends.csv)

## 7. Attribution quality and limitations

**Observation.** Fully identifiable attribution covered **153,348 IDs (59.60%)**. Uncertain attribution covered **103,953 IDs (40.40%)**, including 66,696 IDs with a co-observed pair containing an unknown value and 37,257 with a conflict in at least one field. No IDs appeared in a missing-field or `pair_not_observed` category. An observed pair can contain an unknown placeholder. [02a results](../data/analysis/02a_acquisition_by_source_medium.csv)

**Limitations.** An ID is a pseudonymous measurement unit, and the available data cannot establish a one-to-one mapping to people. First-user attribution describes the recorded initial acquisition fields. Evaluating later session or purchase attribution requires separate evidence. Observed export rows establish coverage of the date suffixes. Property-local dates and the completeness of tracking remain unverified.

## 8. Business implications

**Interpretation.** Google / organic is the largest identifiable category and provides a starting point for reconciling site traffic with search and landing-page data. The uncertain share limits how much of total acquisition can be assigned to named sources and mediums. December's higher daily average and the two peak dates give operations and marketing teams specific windows to review.

**Recommendation.** Report overall acquisition alongside attribution quality. Keep the uncertain categories visible in stakeholder reporting. Campaign effectiveness, profitability, causal impact and ROI require separate outcome, spend and evaluation evidence.

## 9. Hypotheses requiring further investigation

| Hypothesis | Evidence to check |
| --- | --- |
| A promotion, merchandising change or external referral coincided with the 8 December and 6 January peaks. | Compare release and promotion calendars, landing-page traffic, referrals and documented incidents for surrounding dates. |
| Part of the weekday pattern reflects a small number of peak days or the holiday mix. | Compare weekday medians, compare averages with the peak dates excluded, and repeat across comparable periods. |
| The declining uncertain share reflects changes in traffic composition, tagging or consent behaviour. | Compare status breakdowns by date, landing page, device and consent state against tagging and deployment records. |
| The recorded storefront referral includes traffic that could be clarified with domain and referral configuration. | Review cross-domain settings, referral exclusions and available landing-page or referrer records. |

## 10. Additional data requirements

- Historical GA4 property time zone, tagging and consent change logs, and cross-domain and referral configuration.
- Campaign, promotion, merchandising and deployment calendars with timestamps and owner notes.
- Landing-page and referrer data and, where available, search and paid-platform exports with documented scope and attribution conventions.
- Comparable pre-period, post-period and prior-year exports for weekday and seasonal comparisons.
- Approved spend, conversion, revenue and margin data with appropriate attribution and evaluation design if stakeholders want to assess efficiency or commercial outcomes.

## 11. Recommended stakeholder discussions

| Stakeholders | Discussion |
| --- | --- |
| Analytics and tagging owners | Confirm the historical reporting time zone and review unknown placeholders, conflicting values and storefront referrals. |
| Search, paid media and e-commerce teams | Review the peak dates and holiday calendar and identify dated records that can help explain changes in traffic mix. |
| Reporting and business owners | Agree on the attribution quality measures to publish, how to present uncertainty, and which follow-up questions merit additional data. |

## 12. SQL and CSV references

| Evidence | SQL | Saved results |
| --- | --- | --- |
| First-touch validation | [01 validation SQL](../sql/analysis/01_validate_first_touch_evidence.sql) | [01a results](../data/analysis/01a_first_touch_validation.csv) |
| First-touch chronology exceptions | [01b validation SQL](../sql/analysis/01b_first_touch_anomaly_validation.sql) | [01b results](../data/analysis/01b_first_touch_anomaly_validation.csv) |
| First-user acquisition by source and medium | [02a acquisition SQL](../sql/analysis/02a_acquisition_by_source_medium.sql) | [02a acquisition results](../data/analysis/02a_acquisition_by_source_medium.csv) |
| Daily acquisition trends | [02b daily trends SQL](../sql/analysis/02b_daily_acquisition_trends.sql) | [02b daily trends results](../data/analysis/02b_daily_acquisition_trends.csv) |
