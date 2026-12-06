# Analytical reflection journal

This journal records how the questions and interpretations developed across Phases 1 to 4. It draws on the documented analysis and preserves material for the planned Lovable storytelling website. [Phase 1 acquisition analysis](phase_01_acquisition_analysis.md) · [Phase 2 campaign effectiveness analysis](phase_02_campaign_effectiveness_analysis.md) · [Phase 3 consumer behaviour analysis](phase_03_consumer_behaviour_analysis.md) · [Phase 4 retention analysis](phase_04_retention_analysis.md)

## Phase 1 · From acquisition volume to effectiveness

**Finding.** Google / organic accounted for 77,850 of 257,301 newly acquired pseudonymous IDs and led the identifiable groups. December led in acquisition volume, and 103,953 IDs had uncertain attribution.

**Reflection.** Volume describes observed reach. Its value depends on the campaign objective and on whether the acquired audience subsequently engages or purchases. Discovery and sales objectives call for different measures. An effectiveness decision also needs evidence about costs or incremental outcomes where relevant. Understanding the business objective helps frame that decision, while open-ended exploration leaves room for unexpected patterns that the original questions did not anticipate.

## Phase 2 · Attribution changed the channel story

**Finding.** Both first-user fields conflicted for 34,772 IDs. That group represented 13.51% of acquisitions and 67.06% of observed purchasers. For all 37,257 IDs with any conflict, the inconsistency became observable across sessions only. Purchasers also had longer observed follow-up, giving the analysis more opportunities to detect variation.

**Reflection.** Fields intended to describe initial acquisition needed validation across return visits. The unexpected concentration of purchasers in the conflict group made attribution quality central to interpreting channel performance. The origin of the conflicts remains open.

**Finding.** The exploratory method reassigned 25,086 IDs with sufficiently consistent early evidence. Google / organic stayed the largest identifiable group and went from 378 to 1,245 observed purchasers. Google / CPC went from $0.306 to $1.230 in recorded revenue per acquired ID, while the cohort's total purchasers and revenue stayed fixed.

**Reflection.** Apparent channel performance was sensitive to the classification rule. Keeping both views visible provides a basis for asking which comparisons hold across approaches. The exercise measures reassignment of observed outcomes and leaves incremental channel effects unresolved.

## Phase 2 · January and the quality of purchasing evidence

**Finding.** With equal 14-day follow-up, the purchaser rate fell from 1.449% in November and 1.399% in December to 0.610% among eligible January acquisitions. Only the earlier part of January could qualify for complete follow-up.

**Reflection.** The drop persisted after aligning elapsed follow-up. The next question became what could explain the eligible cohort's behaviour. Traffic mix, availability, promotions, checkout and measurement changes remain hypotheses for joint investigation with channel and store owners.

**Finding.** Of 4,407 recorded purchase events, 622 lacked a usable transaction ID and 380 recorded zero USD. There were 250 repeated usable transaction IDs, including cases with conflicting recorded amounts. Keeping one value per eligible transaction reduced recorded revenue within the restricted sensitivity subsets.

**Reflection.** Purchase events and their recorded revenue can guide investigation. Commercial decisions need reconciled orders and amounts, including refunds, cancellations and margins. Finance and order operations hold evidence that the event export cannot supply.

## Consumer motivation and the decisions that follow

**Reflection.** A paid or organic search visit may capture interest a consumer already had. Marketing can also generate interest by introducing a product or a new use. The store data leave prior intent and each channel's role in forming it unresolved. Branded versus non-branded queries, organic position, targeting and prior familiarity are possible explanations to test. External research informs which questions to ask, with its scope and limitations documented in the Phase 2 report.

**Ethical judgement.** Consumer autonomy, dignity and empowerment matter when interpreting and acting on behaviour. Clear information can help people make their own choices and create mutual value when an offer meets a real need.

**Collaboration.** Analytics can trace attribution and check the measurement. Marketing and SEO can supply campaign objectives, targeting and search evidence. Merchandising and E-commerce can explain offers, availability and checkout changes. Finance and Order Operations can reconcile orders and revenue, and CRM can help assess repeat purchasing where appropriate linkage and history exist. Decisions about effectiveness draw on that context, the observed evidence and professional judgement.

## Phase 3 · Following the evidence through the funnel

**Documented discovery.** There were 2,778 complete strict shopping sequences and 4,848 sessions with an observed purchase. Of the 2,070 purchase sessions outside the strict funnel, 56 could complete the sequence if their tied events occurred in the required order.

**Reflection.** A strict funnel answers a question about the order of recorded actions. Purchases outside that sequence and journeys that stop within a session are worth investigating with the teams that own the store and its instrumentation.

**Documented discovery.** Product-view IDs were almost all alphanumeric, while checkout and purchase IDs were entirely numeric. Only four IDs appeared at both view and purchase stages. A restrictive exact-name match recovered 55 strict view-to-purchase session-name combinations, with only 77 purchase item rows eligible. The original screening output also contained 89 invalid stronger-progression flags from floating-point rounding around zero.

**Reflection.** The identifier audit changed the commercial question from which products progress best to whether the same product can be tracked through the store. Catalogue and engineering evidence is needed to establish SKU and variant identity. Reconciled totals and a valid business interpretation require separate checks.

**Documented discovery.** Among IDs without a first-day purchase, 76.38% of subsequent purchasers had viewed a product in the first 24 hours, compared with 19.30% of IDs with no observed purchase in 14 days.

**Reflection.** Separating first-day purchasers made the timing of the comparison clearer. Early browsing can inform questions about product discovery and shopping support. The observed association leaves motivation and the effect of any intervention open.

## Phase 4 · What counts as a return or repeat purchase?

**Documented discovery.** There were 19,084 IDs active on a later UTC date and 13,763 active after the first 24 hours. Of the 33,288 IDs with multiple sessions in 14 days, 24,150 already had multiple sessions within the first 24 hours.

**Reflection.** A calendar-date change, a new session and a return after a full day answer different questions. Keeping those measures separate makes the observed return rate easier to explain and avoids treating an arbitrary time boundary as a change in consumer intent.

**Documented discovery.** There were 409 purchasers with multiple purchase events, 216 with multiple usable transaction IDs and 214 with multiple single-owner IDs. Six transaction IDs had conflicting recorded USD amounts. First purchases late in the window left less time to observe another purchase.

**Reflection.** Repeat activity is sensitive to both the unit being counted and the time left to observe it. Order reconciliation and equally mature follow-up from the first order would be needed to interpret repeat purchasing commercially.

**Documented discovery.** Early-window attribution labels changed for 92.33% of returning IDs and 9.71% of non-returning IDs compared with the original labels.

**Reflection.** Comparing channel rates without checking who moved between groups could mistake a measurement pattern for a difference in consumer behaviour. The attribution methods help show where the interpretation depends on the recorded evidence.
