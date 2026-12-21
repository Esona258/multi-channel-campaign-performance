# Evidence and method

[Return to the case](README.md) · [Commercial model](model.py) · [Offline print studio](XYZ-Print.html)

## Three different questions

| Evidence | What it establishes | What remains unknown |
|---|---|---|
| Fictional budget scenario | The order volume needed to cover campaign costs | Actual demand, incremental sales and profitability |
| Offline rehearsal | Six simulated visits generated 12 events, two submitted quotes and two orders worth R1,001 combined | How customers behave in the market |
| Live GA4 instrumentation test | A simulated order and its preceding steps reached DebugView | A representative conversion rate or causal impact of Instagram |

These are independent checks. The commercial model uses no GA4 revenue, private customer data or historical retailer records.

## Did the right order reach GA4?

On 20 December 2026, the private XYZ Print test recorded two page views, one session start and one each of the quote start, quote submission and purchase events. The second simulated visit contained the full sequence. The purchase carried the Instagram test label and campaign reorder_a. A test label verifies the tracking setup. It cannot establish that an ad caused an order.

The purchase contained ten A3 posters at R24 each plus R75.50 setup. The item total matched the purchase value of R315.50 in ZAR. The private closed funnel used page_view, quote_start, quote_submit and purchase in that order, allowing intervening events. The processed 19–20 December 2026 closed funnel subsequently showed one desktop test user at each of the four steps. This confirms the instrumentation for one journey. It cannot estimate customer conversion.

A submitted request does not show whether staff sent a quotation. In a real deployment I would record the time the quote was issued, the customer's response and final fulfilment, using a permitted quote reference. Otherwise, a delay in preparing quotes could look like customer abandonment.

### Repeat the offline check

Open XYZ-Print.html in a browser. Open the campaign test desk, start an Instagram visit, select 10 A3 posters, submit the quote and confirm once. Expect R315.50. Start an email visit and stop after submitting a quote. There should still be only one order. The first automatic page view counts as a separate visit. Export before refreshing. The public demo sends nothing to Google.

The local demo counts one simulated attempt per visit and uses a 30-minute window from quote start. GA4 user counts and local attempts are different measures. The commercial case uses 500 submitted quotes as its denominator and has no assumed 30-minute limit.

## How the investment decision works

The model assumes one possible order per quote, a constant product mix and a contribution margin after variable fulfilment costs. Divide media spend plus process costs by contribution per order and round up. At 20% margin the break-even return on ad spend is 5× before process costs. With indivisible orders, 63 orders generate R50,400 in sales, equivalent to 5.04×. Adding R1,000 in process costs raises the threshold to 69 orders.

The scenario is optimistic because it credits every order to advertising. If only 40 of the 50 orders were incremental, their R6,400 contribution would leave a R3,600 gap. That is a sensitivity example. A controlled comparison would be needed to estimate the actual effect.

## My role and tools

I questioned the budget increase, prioritised quote conversion and identified seasonality, geography and differences between business and occasional buyers as factors to investigate. I performed the browser order test. AI helped build the demo, configure GA4, inspect DebugView, write and test the model, and prepare the report. The customer interviews and experiments are proposals. No live advertising or outreach took place.

[All Market & Method decisions](../README.md)
