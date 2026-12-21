# Market & Method

**Esona Sisulu · Marketing analytics and commercial strategy**

Before recommending more spend, I want to know what happened after the click. Did a quote lead to a profitable order? Did a seller start trading? Four decisions guide this independent portfolio simulation.

| Case | Decision | Evidence |
|---|---|---|
| [Campaign performance](quote-to-order/README.md) | Investigate the quote process before increasing spend | Fictional commercial model and a separate GA4 test |
| [XYZ Print retention](retention/README.md) | Ask business buyers what happened before offering discounts | Historical transaction cohorts and a simulated pilot |
| [Instagram audience insights](instagram/README.md) | Keep the music central and test the story behind a song | Historical paired comparisons |
| [Search strategy](search-test/README.md) | Test whether ads bring in additional active sellers | Proposed controlled experiment |

[Excel pilot economics](retention/forecast.md) · [Sources and terms](sources.md)

[Supporting HubSpot exercise](crm/README.md) · [Campaign model](quote-to-order/model.py) · [Retention SQL](retention/retention.sql) · [Instagram analysis](instagram/audience.py)

A buyer could discover a printer on Instagram by phone and order later through desktop search. Last-click attribution would miss that first contact. The [advertising case](quote-to-order/README.md) asks what extra spend adds. Its 500 submitted quotes are separate from the [reminder pilot](retention/forecast.md), which has 500 treated buyers plus a control group. The [Google Merchandise Store project](https://github.com/Esona258/multi-channel-campaign-performance) uses a separate GA4 dataset.

I made the commercial recommendations and chose which assumptions to challenge. AI assisted with analysis, code, testing and editing. Each case distinguishes observed data from assumptions. The historical sources are credited in their respective cases. No raw datasets or private CRM records are included.
