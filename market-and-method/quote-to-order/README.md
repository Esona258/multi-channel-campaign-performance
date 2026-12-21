# When 4× ROAS still leaves a R2,000 shortfall

**Esona Sisulu · Market & Method · Marketing analytics & commercial strategy**  
Independent portfolio simulation for a fictional print business in South Africa.

**Would I increase the advertising budget? I’d hold it steady while I investigate what happens after someone requests a quote.** The campaign looks strong if I stop at revenue. Once I account for what it costs to fulfil the orders, the business is R2,000 short of covering the ads.

[Read the one-page brief](Quote-to-Order.pdf) · [Try the calculator](Calculator.html) · [Check the evidence](Method.md) · [View the code](model.py)

Download the HTML files and open them in a browser. Both work offline. In the calculator, select **Try break-even** and compare the result with the original 50 orders.

## What changed my mind

My first instinct was to increase spend. For every R1 spent on ads, the campaign was credited with R4 in sales. Then I asked what the business was trying to achieve and how much of each sale was left to pay for advertising.

| Fictional campaign | Calculation | Result |
|---|---|---:|
| Quote-to-order conversion | 50 completed orders ÷ 500 submitted quotes | 10% |
| Attributed revenue | 50 orders × R800 average order value | R40,000 |
| Return on ad spend (ROAS) | R40,000 ÷ R10,000 | 4× |
| Contribution before ads | R40,000 × 20% contribution margin | R8,000 |
| Contribution after ads | R8,000 − R10,000 | **−R2,000** |

Fulfilling an average order leaves R160 after variable costs. Advertising costs R200 per attributed order. That R40 gap explains the shortfall. Cost per order alone cannot tell me the cost of acquiring a new customer.

## How much would need to change?

With 500 quotes, the same R10,000 spend and no added process costs, the smallest whole number of orders that covers the ads is **63**. That means converting 12.6% of quotes, up 2.6 percentage points. Even then, only R80 remains before fixed costs.

| Scenario | Orders | Conversion | Contribution after ads |
|---|---:|---:|---:|
| Current assumptions | 50 | 10.0% | −R2,000 |
| Just below break-even | 62 | 12.4% | −R80 |
| First whole order above break-even | 63 | 12.6% | +R80 |
| Stronger conversion | 75 | 15.0% | +R2,000 |

At R800 per order, a fall in margin to 15% would push the threshold to 84 orders. I’d check the actual product mix and fulfilment costs with finance before setting a target. The model assumes every attributed order counts toward ad recovery. Some might have happened anyway.

## Why I would start with the quote

A business ordering branded materials might be waiting for internal approval. Someone printing for a graduation might have needed delivery by Friday. Both look like an unconverted quote. A blanket discount could miss both problems.

1. **Ask customers first.** Prioritise business buyers. Ask what happened after the quote, whether they still needed the job and what affected their choice. Include buyers who completed their orders.
2. **Check the pattern.** Link quotes to completed orders using a permitted order reference. Give every quote the same follow-up time. Compare turnaround, product, region and season. Keep unresolved quotes separate from confirmed losses.
3. **Test one change.** If interviews point to unclear delivery times, randomly assign eligible buyers to the standard quote or one with a confirmed delivery date. Compare completed orders and contribution per assigned buyer after implementation costs. Check cancellations and late deliveries.
4. **Decide on media separately.** Test extra spend against a comparable holdout. Expand only if incremental contribution covers the added costs with sufficient confidence. A better quote process alone cannot prove the ads drove extra sales.

## What I tested in Google Analytics 4

I placed a test order on a private demo. [Try the offline version](XYZ-Print.html). GA4 DebugView showed the same simulated visit moving through all four events.

**Viewed the studio → Started a quote → Submitted the quote → Completed an order**

| Event | What I checked |
|---|---|
| `page_view` | The test visit opened the print studio |
| `quote_start` | The visitor began a quote |
| `quote_submit` | The visitor submitted the quote |
| `purchase` | 10 A3 posters × R24 plus R75.50 setup matched the R315.50 event value in ZAR |

The test used a simulated Instagram campaign label. DebugView showed two page views and one session start. Counting the views as two customers would overstate the evidence. The processed 19–20 December 2026 closed funnel subsequently showed one desktop test user at each of the four steps. This confirms the instrumentation for one journey. It cannot estimate customer conversion. This check supports event tracking only. The 500 quotes and 50 orders above are separate scenario inputs. No live ads ran, no customers were interviewed and no sales uplift is claimed.

## How to reproduce the analysis

Run `python model.py` with Python 3 to reproduce the four scenarios and check the thresholds. Change the margin or add a fixed intervention cost to test the recommendation. The model requires no packages, account or external data. This case is separate from the Google Merchandise Store analysis.

[All Market & Method decisions](../README.md)
