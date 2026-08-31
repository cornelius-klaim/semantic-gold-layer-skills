# Period-over-Period (Time Comparison) in LookML

"This period vs. the one before" is the most-requested pattern in analytics. Model the recurring ones;
route the truly one-off ones to the analyst. From Chapter 14 of the book. **The syntax below is verified
against a live Looker instance** (LookML validator + an executed BigQuery query with correct YoY results).

## Prefer the native `period_over_period` measure (governed, reusable, AI-ready)

Define the comparison once, in the model, and every dashboard and every AI query inherits it:

```lookml
measure: revenue_last_year {
  type: period_over_period
  based_on: total_revenue          # a certified aggregate measure (sum/count/avg/…)
  based_on_time: order_year        # a timeframe from a type: time dimension_group
  period: year                     # year | fiscal_year | quarter | fiscal_quarter | month | week | date
  kind: previous                   # previous (default) | difference | relative_change
  value_format_name: usd
  description: "Prior-year revenue. Certified. Owner: finance-analytics."
}
measure: revenue_yoy_change {
  type: period_over_period
  based_on: total_revenue
  based_on_time: order_year
  period: year
  kind: relative_change            # (this − prior) / prior  → a % change
  value_format_name: percent_1
}
```

- `kind`: `previous` (the prior period's value), `difference` (this − prior), `relative_change` (% change).
- `value_to_date: yes` gives period-to-date comparisons (this quarter *so far* vs. the same span last year).
- **Custom / fiscal calendars:** point `based_on_time` at a `custom_calendar` dimension group and set
  `custom_calendar_period` (instead of `period`) — retail 4-5-4 and fiscal weeks compare correctly,
  honoring `fiscal_month_offset`.

**Know the limits (they cause errors, not graceful fallbacks):**
- Compares to the **immediately prior period only** — *no* N-periods-back, *no* arbitrary windows
  ("this fortnight vs. last fortnight" is out of scope). For those, use the parameter or merge methods.
- The query must include a **real, timestamped** time dimension at or coarser than `period`; abstracted
  timeframes (`month_num`, `day_of_week`) won't work. Include the matching coarser timeframe alongside the
  finer one.
- Cannot be filtered on directly; incompatible with aggregate awareness, totals/row-totals/subtotals,
  cohort and rolling calcs, and use as a custom-field basis. Liquid in its *own* parameters is ignored
  (Liquid in referenced fields runs normally). Needs the new LookML runtime + a supported dialect.
- Show it in a **table** — a trend line with two values at a point misreads.

## When the analyst must choose the window: a parameter + Liquid

The governed answer to "let me pick the lookback" or "compare N periods back." Expose the choice as a
`parameter`; a Liquid-templated measure does the shift, written once:

```lookml
parameter: compare_to {
  type: unquoted
  allowed_value: { label: "vs Prior Month"   value: "1" }
  allowed_value: { label: "vs Prior Quarter" value: "3" }
  allowed_value: { label: "vs Prior Year"    value: "12" }
  default_value: "12"
}
measure: revenue_prior_selected {
  type: sum
  sql: CASE WHEN ${order_raw} < TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL {% parameter compare_to %} MONTH)
            THEN ${quantity} * ${unit_price} * (1 - ${discount_rate}) END ;;
  value_format_name: usd
}
# the date-shift SQL is dialect-specific (TIMESTAMP_SUB shown for BigQuery).
```

## The quick, ungoverned methods (no modeler needed)

- **`offset()` table calculation** — pivot on a period (or sort by time) and pull the value N rows back:
  `offset(${order_items.total_revenue}, 12)` for same-month-last-year at monthly grain. Fast and reachable
  in the Explore, but it operates only on returned rows, can't be filtered on, and hard-wires the offset to
  this query's grain — perfect for a one-off, fragile as a foundation.
- **Two native timeframes side by side** — `month_num` on rows, `year` in the pivot: a period-over-period
  *layout* with no calculation, though a single "% change" number still wants a table calc on top.
- **Merge results across date-shifted queries** — the most flexible of the ad-hoc methods, for genuinely
  arbitrary windows; the most work, and a signal to model it if it recurs.

## Choosing

- **Recurring, fixed comparison?** Native `period_over_period` — define once, govern, expose to AI.
- **User must choose the window / many periods back?** A modeled `parameter` + Liquid shift.
- **Quick one-off?** `offset()` or a two-timeframe pivot.
- **Irregular / arbitrary periods?** Merge date-shifted queries — and graduate it into the model if it recurs.
