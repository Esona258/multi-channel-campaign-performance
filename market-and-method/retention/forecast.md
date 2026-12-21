# How many extra orders would pay for a reminder?

[Print decision](README.md) · [Historical cohort check](check.py) · [Compare the advertising case](../quote-to-order/README.md)

**The fictional pilot needs 21 additional orders.** Its 500 treated buyers require a separate control group. The workbook uses illustrative currency units (CU). The fictional rand example in the case uses the same numbers. No exchange rate or historical currency conversion is implied. The historical invoice analysis supplies no treatment effect.

| Forecast cell | Excel formula | Interpretation |
|---|---|---|
| C15 | `=C9+C8*C10` | Fixed cost plus the number treated times variable cost per contact |
| C16 | `=C8*C12` | Number treated times absolute lift in purchase probability |
| C17 | `=C16*C13` | Extra orders times contribution per order |
| C18 | `=C17-C15` | Net incremental gain |
| C19 | `=IFERROR(C18/C15,"n.a.")` | Marketing ROI relative to cost |
| C20 | `=IFERROR(ROUNDUP(C15/C13,0),"n.a.")` | First whole order count covering the cost |
| C21 | `=IFERROR(C15/(C8*C13),"n.a.")` | Continuous break-even lift |

For a standalone example set C8 to 500, C9 to 5,000, C10 to 0 and C13 to 240. Total cost is 5,000 CU. Enter C12 as the treated rate minus the control rate. Check that customer counts are positive, both rates lie between zero and one and the contribution is positive before interpreting a threshold.

| Treated vs control | Lift | Extra orders | Net gain |
|---|---:|---:|---:|
| 13% vs 5% | 8 percentage points | 40 | +4,600 CU |
| 8% vs 5% | 3 percentage points | 15 | −1,400 CU |

Twenty orders leave a 200 CU loss. The twenty-first leaves 40 CU. If the entire pool contains only 500 buyers split equally, an eight-point lift produces only 20 extra orders at the same fixed cost. An affordable pilot may still be too small to distinguish a real effect from chance.
