# Would sellers have found the marketplace without an ad?

A seller searching for a marketplace may see both a sponsored link and an organic result. Paid search gets credit when they click the ad. Would they have signed up and started selling anyway?

## Proposed incrementality test

1. Match markets on prior search demand, seller activation trends and seasonal patterns. Randomly pause paid search in one market per pair. Keep the other running as usual.
2. Give each new seller the same follow-up window to receive a first order. Count each activated seller once across paid and organic search. Also monitor total activation across all channels in case signups move elsewhere.
3. Compare the change from baseline in continuing markets with the change in paused markets. Account for market size and report uncertainty across matched pairs. Check for regional spillover and unrelated promotions.
4. If the extra active sellers attributable to ads are reliably positive, divide incremental spend by that number and compare with expected contribution per seller. If the estimate is close to zero, a cost ratio is unstable. Keep the decision open until the test can distinguish a commercially meaningful change.

This is an original research proposal. No campaign was paused. Olist's [Marketing Funnel](https://www.kaggle.com/datasets/olistbr/marketing-funnel-olist) and [Brazilian E-Commerce](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) provide background for the question. Both datasets carry [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/). This page contains no Olist results or data.

[All decisions](../README.md)
