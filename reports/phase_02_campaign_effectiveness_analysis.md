# Phase 2 · Campaign Effectiveness Analysis

*Acquisition Channel Effectiveness, Purchase Outcomes and Commercial Implications*

## Executive summary

Google / organic was the largest identifiable acquisition group and contributed the most observed purchasers among identifiable groups under both attribution approaches. Under the original rules it accounted for 77,850 acquired IDs and 378 purchasers. The exploratory allocation raised those figures to 90,232 and 1,245. Google / CPC recorded $1.23 per acquired ID under the exploratory allocation, compared with $1.08 for Google / organic and $1.05 for direct / none. Under the original rules CPC recorded $0.31 per ID, close to direct and the store referral. Recorded revenue per ID measures observed value on this dataset and cannot establish profitability or incremental return.

Attribution quality materially affects the channel comparison. Under the original rules, the 34,772 IDs with both fields conflicting represented 13.51% of acquisitions and 67.06% of purchasers. Separately, the equal 14-day purchaser rate fell from 1.45% in November and 1.40% in December to 0.61% in January. This warrants a joint investigation into measurement, traffic mix and store operations. Reconcile purchase events to orders before using these results commercially.

## Business objectives and analytical questions

- Identify which first-user source-medium groups provided acquisition and purchasing scale and which had higher observed purchaser rates and recorded revenue per ID.
- Establish where source-medium conflicts emerge, how they relate to engagement, and how a conservative alternative assignment changes the channel comparison.
- Compare acquisition cohorts over equal elapsed follow-up and quantify the sensitivity of recorded purchase revenue to transaction quality.
- Identify the evidence required to assess campaign objectives, incremental impact, margin and retention.

## Dataset and approved rules

The Google Merchandise Store GA4 Obfuscated Sample E-commerce export covers daily tables dated 1 November 2020 through 31 January 2021. Phase 2 applies the [approved analysis rules](analysis_rules.md) and the [Phase 1 acquisition baseline](phase_01_acquisition_analysis.md). The population comprises 257,301 newly acquired pseudonymous IDs with one usable UTC first-touch timestamp in scope and first touch no later than the earliest usable event. Three chronology exceptions remain outside the cohort. UTC is provisional because the historical property reporting time zone is unverified.

Original attribution requires a consistent nonblank first-user source and medium and an observed event carrying both values together. Missing, unknown and conflicting values remain visible, and recorded direct traffic retains its own label. Sessions use the observed ID and session ID pair. Purchase events require a usable timestamp at or after first touch. A purchaser is an acquired ID with at least one qualifying purchase event. Purchaser rate divides purchasers by acquired IDs. Revenue per acquired ID divides summed usable structured purchase-event USD by all acquired IDs in that group. Zero revenue is a usable recorded value. One pseudonymous ID can represent a browser or device, and first observed purchasing cannot establish first-ever customer purchasing.

## 03a · Original acquisition groups and purchase outcomes

Of 257,301 acquired IDs, 3,509 recorded a qualifying purchase (1.364%). All 4,407 purchase events for eligible IDs linked at or after first touch with usable timestamps, yielding $274,711 in recorded event revenue ($1.068 per acquired ID). A separate chronology exception had a pre-first-touch purchase event. The original 15 acquisition categories reconcile to the Phase 1 export. Distinct transaction counts at the total level account for IDs appearing in multiple groups.

| Source / medium | Original IDs | Original purchasers | Original purchaser rate | Original USD per ID | Alternative IDs | Alternative purchasers | Alternative purchaser rate | Alternative USD per ID |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Google / organic | 77,850 | 378 | 0.486% | $0.278 | 90,232 | 1,245 | 1.380% | $1.079 |
| Direct / none | 52,746 | 274 | 0.519% | $0.301 | 61,335 | 831 | 1.355% | $1.048 |
| Google / CPC | 11,779 | 61 | 0.518% | $0.306 | 14,093 | 203 | 1.440% | $1.230 |
| Store domain / referral | 10,973 | 51 | 0.465% | $0.319 | 12,774 | 158 | 1.237% | $1.107 |

The store-domain referral warrants a closer look at its landing pages, checkout journeys and potential self-referrals. The separate unknown-source referral group recorded 80 purchasers across 20,303 IDs (0.394%) under both approaches. The source classifications support different follow-up investigations.

## 03b · Attribution conflict and engagement

The engagement analysis compares all IDs, purchasers and non-purchasers within original acquisition groups. It measures events, distinct sessions, active days and observed follow-up. IDs with both source and medium conflicting averaged 43.70 events and 2.95 sessions, versus 10.47 events and 1.03 sessions for Google / organic. Purchasers across the cohort averaged 170.78 events and 3.32 sessions versus 12.76 events and 1.27 sessions for non-purchasers. Median sessions were three and one, respectively. Purchasers had 9.22 days of observed follow-up on average versus 0.84, giving more opportunity to observe both engagement and attribution changes. Purchase activity itself contributes events. These comparisons describe associations across the observation period.

## 03c · When attribution conflicts became observable

The diagnostic orders sessions by their earliest usable event timestamp and tests field variation within and across sessions. The first observable conflict occurs when a second distinct nonblank value becomes visible for either field, measured from first touch. All 37,257 IDs with at least one conflicting field had conflicts observable across sessions only. The mean time to observable conflict was 79.71 hours, with a range from about 0.62 seconds to 2,163.96 hours. The export shows when evidence appeared. The mechanism that produced the change remains unknown.

## 03d · Exploratory alternative attribution

For conflicting IDs, the alternative uses an identifiable first-user pair from the earliest observed session evidence that agrees with the earliest complete timed pair, with verifiable ordering. The SQL requires agreement across tied earliest sessions. The export reported zero tied earliest sessions among conflicting IDs. The method reassigned 25,086 IDs: 12,382 to Google / organic, 8,589 to direct / none, 2,314 to Google / CPC and 1,801 to store-domain referral. The other 12,171 conflicting IDs remained unresolved. Both approaches preserve the same 257,301 IDs, 3,509 purchasers, 4,407 purchase events and $274,711. Reassignment changes which groups receive those outcomes. Session ordering here reconstructs a first-user label from observed evidence and cannot establish the channel of a later purchase.

## 03e · Equal 14-day follow-up

The analysis uses the elapsed interval from first touch inclusive to exactly 14 days later exclusive. It requires the interval to fit within the conservative UTC coverage window from 2 November 2020 inclusive to 31 January 2021 exclusive. The leading buffer excludes 1,948 November IDs. Insufficient follow-up excludes 41,253 January IDs. Acquisition month is the UTC first-touch month, so purchases can occur in a later calendar month.

| Acquisition cohort | Phase 1 IDs | Eligible IDs | Purchasers within 14 days | Purchaser rate | Purchase events | Recorded USD | USD per eligible ID |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| November 2020 | 71,738 | 69,790 | 1,011 | 1.449% | 1,347 | $91,664 | $1.313 |
| December 2020 | 96,758 | 96,758 | 1,354 | 1.399% | 1,635 | $103,945 | $1.074 |
| January 2021 | 88,805 | 47,552 | 290 | 0.610% | 329 | $17,612 | $0.370 |
| **Total** | **257,301** | **214,100** | **2,655** | **1.240%** | **3,311** | **$213,221** | **$0.996** |

The SQL compares original full-period labels, exploratory full-period labels and exploratory labels using only early 14-day evidence. All three share the same outcome totals. For the pooled eligible cohort, the early attribution gives organic 956 purchasers at 1.272% and $1.025 per ID, CPC 158 at 1.349% and $1.229 per ID, direct 621 at 1.217% and $0.952 per ID, and store referral 118 at 1.115% and $0.982 per ID. Under the original full-period labels applied to the same outcomes, organic had 313 purchasers (0.486%), CPC 50 (0.515%), direct 226 (0.518%) and store referral 40 (0.444%).

January was 0.790 percentage points below December and 0.839 below November. Equal elapsed observation reduces exposure-time bias. January still represents the eligible early part of that month and can differ in channel mix, events and trading conditions.

## 03f · Transaction and revenue quality

In the full-period cohort, 3,785 of 4,407 purchase events (85.89%) carried usable structured transaction IDs. The other 622 comprised 13 missing IDs and 609 placeholders. Across approaches there were 3,529 distinct usable IDs, 250 repeated IDs and 256 event occurrences beyond one per usable ID. The 506 events associated with repeated IDs represented 11.48% of purchase events. Eleven repeated IDs crossed pseudonymous owners, and eleven had conflicting USD amounts. All 4,407 events had usable structured USD, including 380 zero-value events (8.62%). This cohort-specific coverage differs from the all-event profiling population. The early 14-day cohort had 2,942 events with usable IDs out of 3,311 (88.86%), 2,714 distinct usable IDs, 222 repeated IDs and 138 zero-value purchase events.

### Restricted transaction-level revenue sensitivity

Within each approach, the sensitivity uses usable transaction IDs with one owner, one identifiable acquisition category and the same usable USD amount on every observed occurrence. It retains one amount per eligible ID and compares it with event revenue on that same subset.

| Approach and outcome window | All recorded USD | USD on unusable IDs | USD on ineligible usable IDs | Eligible event USD | Eligible transaction IDs | One-value USD | Reduction within eligible subset |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Original, full period | $274,711 | $14,735 | $218,591 | $41,385 | 677 | $38,180 | $3,205 (7.74%) |
| Alternative, full period | $274,711 | $14,735 | $78,486 | $181,490 | 2,458 | $170,251 | $11,239 (6.19%) |
| Early attribution, 14 days | $213,221 | $14,083 | $59,162 | $139,976 | 1,897 | $129,692 | $10,284 (7.35%) |

Attribution affects which transactions satisfy the identifiable-category rule, so the two full-period sensitivity totals represent different subsets. Repeated-ID event revenue ($34,460 full period) overlaps the partition in the table. Finance reconciliation is required to establish orders, refunds and net sales.

## Analytical reflections

**Exploration and business objectives.** The attribution inconsistencies and January purchaser-rate decline show what independent exploratory analysis can surface before results are evaluated against campaign objectives. Objectives guide the choice of success measures and decisions. Data-informed decision-making combines analytical evidence with those objectives, contextual knowledge about campaigns and store operations, and professional judgement about uncertainty and trade-offs.

**Demand and consumer motivation.** Existing demand arises from interest or intent already present when a consumer encounters a channel. Marketing-generated demand can arise when marketing introduces a product or gives someone a new reason to consider it. Paid and organic search can both capture existing demand. The recorded first-user source and medium indicate an observed acquisition route. The data leave the origin of consumer demand and the incremental effect of marketing unresolved.

**Untested hypotheses.** Branded versus non-branded queries may reflect different levels of prior intent. Organic ranking may affect whether a consumer clicks an ad or an unpaid result. Keyword targeting may change who sees paid results, and prior consumer familiarity may influence both search behaviour and purchasing. These are possible explanations for observed channel differences. Evaluating them would require query, ranking and campaign evidence, a defensible measure of familiarity and, for incremental effects, a suitable comparison or experiment.

**Ethical judgement and collaboration.** Respect for consumer autonomy and dignity means making offers intelligible and allowing people to decide freely. Marketing can empower consumers through useful information and create mutual value by helping them find products that meet their needs. These are ethical principles for interpreting and applying the analysis. Investigating unanswered questions requires collaboration across Analytics, Marketing, Finance, Order Operations, Merchandising, E-commerce and CRM, whose records and operational knowledge can clarify the possible explanations.

## External research and commercial interpretation

The sources below provide context for interpreting the store's aggregate findings and designing follow-up work. The extended academic literature review is deferred until after project completion.

- **Academic field experiments.** Blake, Nosko and Tadelis found that conventional observational estimates could overstate paid-search effectiveness at eBay. Effects varied by keyword and customer frequency. The experiment motivates separating branded queries and customer segments in a local test. Its results come from a specific advertiser and market. [NBER working paper](https://www.nber.org/papers/w20171) · [Working paper PDF](https://www.nber.org/system/files/working_papers/w20171/w20171.pdf)
- **Industry research.** Chan et al. (2011), in Google-led advertising pause studies, estimated that approximately 89% of paid search clicks were incremental site visits. The estimate concerns traffic and depends on participating advertisers, the study design and organic substitution. Incremental purchases, contribution and profit require separate outcomes. This result can coexist with lower incremental sales returns in the eBay experiments. [Google Research publication](https://research.google/pubs/incremental-clicks-the-impact-of-search-advertising/)
- **Academic synthesis.** Lemon and Verhoef (2016) describe journeys spanning several touchpoints and channels. That framework supports investigating discovery and return visits together. It provides no store-specific allocation of conversion credit. [Journal of Marketing article](https://doi.org/10.1509/jm.15.0420)
- **Official analytics documentation.** Google Analytics distinguishes user, session and event scopes and describes first-user values as stable on return visits. Across-session variation in the export therefore warrants an instrumentation and data-lineage audit. Current documentation describes intended semantics. Historical export and obfuscation effects remain possible. [Google Analytics scope documentation](https://support.google.com/analytics/answer/11080067?hl=en)
- **Government statistics.** The US Census Bureau's advance release of 17 February 2021 reported seasonally adjusted January retail and food services sales up 5.3% month-on-month, retail trade up 5.1% month-on-month and nonstore retailers up 28.7% year-on-year. These national advance estimates challenge a blanket post-holiday spending explanation. Their sales measures, population and comparisons differ from the store's cohort purchaser rates, and they cannot explain its decline. [January 2021 advance release](https://www2.census.gov/retail/releases/historical/marts/adv2101.pdf)
- **Official advertising documentation.** Google Ads describes Conversion Lift using treatment and control groups to estimate incremental conversions. Applicability depends on account eligibility, conversion volume, reliable order measurement and experiment design. The documentation describes a tool and supplies no lift estimate for this dataset. [Google Ads Conversion Lift](https://support.google.com/google-ads/answer/12003020?hl=en)

## Business recommendations and stakeholder information

| Owner | Recommended action | Information required |
| --- | --- | --- |
| Analytics and marketing operations | Audit first-user stability and campaign tagging, including redirects, UTMs, cross-domain linking and referral exclusions. | Tagging standards, deployment history, consent configuration, property time zone, and representative landing-page and session traces. |
| Finance and order operations | Reconcile events and repeated or unusable IDs to order records. Validate zero values, refunds and net revenue. | Order status, unique order keys, currency, discounts, tax, shipping, refunds, cancellations and contribution margins. |
| Marketing, merchandising and e-commerce | Investigate January by acquisition mix and landing page. Check funnel steps, availability, promotions, checkout failures and tracking changes. | Campaign calendar, inventory and pricing history, channel mix, device and landing-page metrics, checkout logs and release dates. |
| Paid search | Evaluate spend, contribution margins and incrementality. Define a powered holdout with purchase and contribution outcomes, including brand and non-brand segments where feasible. | Spend, keyword and campaign mappings, eligible geographies or audiences, historical order volume and experiment access. |
| SEO and referral owners | Continue investigating organic acquisition scale and buying behaviour by landing page. Trace store-domain referral paths to establish whether they represent returning traffic, internal navigation or tagging issues. | Search Console, landing-page taxonomy, referral domains, checkout redirects and referral settings. |
| CRM and campaign owners | Measure longer-term repeat purchasing with equally mature cohorts. Set campaign-specific objectives and KPIs, such as qualified acquisition for discovery and incremental purchases or contribution for sales. | Privacy-approved customer linkage, longer order history, campaign objectives, budget and cost definitions, and agreed KPI denominators. |

## Proposed 30/60/90-day roadmap

| Timing | Work and deliverable |
| --- | --- |
| Days 1–30 | Analytics and marketing operations audit tagging and reproduce baseline checks. Finance maps event-to-order matching and quantifies coverage. Stakeholders agree campaign objectives and measurement definitions. |
| Days 31–60 | Finance delivers reconciled order, revenue and margin measures. Marketing, merchandising and e-commerce review January by week, category, landing page and funnel stage. SEO and referral owners validate channel classifications. |
| Days 61–90 | Paid search finalises a powered lift design with decision thresholds and a rollout plan, and launches if measurement and eligibility checks pass. CRM establishes mature retention cohorts. Reporting owners document KPI sign-off and monitoring. |

## Limitations and future research

This short, obfuscated observation window limits external validity, longitudinal customer identification and full-month January comparisons. Full-period labels use evidence from after acquisition and can depend on follow-up and engagement. Even early labels can use evidence after a purchase within the 14-day window. Aggregate exports support arithmetic reconciliation, while event-level reproduction needs the source data and SQL. The analysis does not identify incremental orders, campaign-level ROI, contribution or causal effects. Phase 3 remains pending and can investigate ordered session funnels, product behaviour and longer-term retention as coverage permits.

## References and reproducibility

The commercial references are linked with their interpretations above. The tracked historical schema precheck confirms the listed paths and types across all 92 daily tables. Its saved field inventory includes structured transaction ID and native purchase revenue, while the Phase 2 exports provide the structured USD coverage observed for the analysed cohort. The local aggregate exports are authoritative for numerical findings. Ratios and totals were recalculated from their counts and USD fields and checked across the saved analytical steps. The qualitative CPC claim depends on the attribution approach and comparator.

| Step | SQL | Aggregate CSV |
| --- | --- | --- |
| 03a · Purchase outcomes | [SQL](../sql/analysis/03a_acquisition_group_purchase_outcomes.sql) | [CSV](../data/analysis/03a_acquisition_group_purchase_outcomes.csv) |
| 03b · Engagement | [SQL](../sql/analysis/03b_attribution_conflict_and_engagement.sql) | [CSV](../data/analysis/03b_attribution_conflict_and_engagement.csv) |
| 03c · Conflict timing | [SQL](../sql/analysis/03c_attribution_conflict_timing.sql) | [CSV](../data/analysis/03c_attribution_conflict_timing.csv) |
| 03d · Attribution sensitivity | [SQL](../sql/analysis/03d_attribution_sensitivity_analysis.sql) | [CSV](../data/analysis/03d_attribution_sensitivity_analysis.csv) |
| 03e · Equal follow-up | [SQL](../sql/analysis/03e_equal_follow_up_purchase_outcomes.sql) | [CSV](../data/analysis/03e_equal_follow_up_purchase_outcomes.csv) |
| 03f · Revenue quality | [SQL](../sql/analysis/03f_transaction_and_revenue_quality.sql) | [CSV](../data/analysis/03f_transaction_and_revenue_quality.csv) |
| Phase 1 acquisition baseline | [SQL](../sql/analysis/02a_acquisition_by_source_medium.sql) | [CSV](../data/analysis/02a_acquisition_by_source_medium.csv) |
| Historical schema precheck | [SQL](../sql/profiling/05a_verify_historical_schema.sql) | [CSV](../data/profiling/05a_verify_historical_schema.csv) |
