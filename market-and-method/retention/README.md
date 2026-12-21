# XYZ Print | Who had a reason to come back?

A couple ordering wedding invitations and a shop ordering product labels can both appear as one-time customers. Only the shop might need a regular supplier. I would find out when each buyer next needed printing before offering a discount.

## Two ways to count a repeat purchase

The records run from 2 May 2024 to 31 October 2025. The final eligible first purchase was 2 August 2025. Of 2,194 customer codes, 418 had less than 90 days of follow-up. The first recorded purchase may be a returning customer’s first appearance in the available data.

| Rule | Codes out of 1,776 | Rate |
|---|---:|---:|
| Another purchase on a later date, days 1–90 | 509 | 28.66% |
| Another invoice, including day zero | 540 | 30.41% |

The extra 31 codes had a second invoice that day and no later purchase in the window. A split bill could explain some of these. I use 28.66% for repeat buying. Neither rule establishes why buyers stayed away.

The Indonesian file contains 8,808 lines and 5,547 distinct invoices. A customer code may be shared. An apparent return can reflect another buyer on the same account.

## What I would test

Ask business buyers who regularly replenish printed materials how they arranged their next job. If repeating specifications was a problem, randomly offer half an editable saved quote at current prices. Keep the other half on the usual process. Compare later orders over the same 90 days.

In a **fictional pilot**, 65 versus 25 repeat buyers across two groups of 500 imply 40 extra orders if each buyer reorders once. At R240 contribution each, less R5,000 in implementation costs, that leaves R4,600 (92% ROI). It takes 21 extra orders to cover costs. Check payment delays and staff costs before expanding. No interviews or pilot were conducted.

I would also ask occasional buyers about geography, seasonal timing, digital alternatives, competitors, proof approval and delivery. Businesses, schools, individuals and public bodies are possible interview groups. The records do not establish these segments. Compare frequency, acquisition costs, service effort, contribution, profit and cash collection. Check payment terms, credit limits and overdue balances before considering conditional discounts.

[Inspect the Excel formulas and downside case](forecast.md). A smaller response can turn the same proposal into a loss.

## Reproduce

From this folder, run `python check.py` for synthetic boundary tests and `python check.py "path/to/source.csv"` for the frozen source. The [Python check](check.py) validates invoice ownership and dates. The [SQLite query](retention.sql) collapses invoice lines and counts each customer code once. The boundary cases and the original CSV both reproduced the expected counts. An independent grouping by code and distinct purchase date confirmed the result.

Erna Erviana (2026), [XYZ Print transaction history](https://zenodo.org/records/20790646), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Transactions grouped into first-observed purchase cohorts. Use the dates in the records rather than the filename.

[All decisions](../README.md)
