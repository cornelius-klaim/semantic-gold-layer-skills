# Best Practices for Writing Views

A view encodes one entity's meaning as dimensions and measures. From Chapters 11 and 20 of the book.

## Structure
- **One view = one table (or derived table) = one file:** `order_items.view.lkml`. Don't put two entities
  in one view.
- Point `sql_table_name` at the **Refined Zone at its lowest grain** — never a pre-aggregated gold table.
- Keep dimensions, then dimension groups, then measures, in a predictable order so the file scans.

## Naming (names are the interface — for analysts *and* the AI)
- **`snake_case`** for all object names (views, fields, explores). Reserve human capitalization for `label`.
- **Views** are named for the entity: `order_items`, `customers`, `products`.
- **Measures** are named for the *business concept*, not the SQL: `total_revenue`, `average_order_value`,
  `order_count` — not `sum_sale_price` or `m_rev`. Pick one kind-convention (`total_`, `average_`,
  `count_`/`_count`, `pct_`/`_rate`) and apply it everywhere.
- **Never expose a raw source column name.** If the column is `cust_ltv_v2`, the dimension is
  `lifetime_value` with a clear label. The warehouse's naming is the warehouse's problem.
- **`dimension_group` is named for the event, not the timeframe:** `created`, `shipped` — Looker appends
  the timeframe (`created_date`, `created_month`). Naming it `created_date` yields `created_date_date`.
- **`yesno` fields are phrased as a question:** `is_returned`, labeled "Was the item returned?" — never
  put "Yes/No" in the label.
- The single test for a name: *could a stakeholder who has never seen the model guess what it means?*

## Grain-correctness (non-negotiable)
- **Every view declares a `primary_key`.** It is required for correct joins and for symmetric aggregates.
  A view without one is a latent double-counting bug. If no single column is unique, make a surrogate key
  (`CONCAT`/hash of the key columns) and `hidden: yes` it.
- Define each measure **once, at its true grain**. Use `count_distinct` (not `count`) where a fan-out join
  would otherwise inflate the count.

## Dimensions
- Set the right `type` (`string`, `number`, `yesno`, `tier`, `date`/`time` via `dimension_group`, …).
- Put money/percent formatting on the field with `value_format_name` (`usd`, `percent_1`, …), not in the
  consumer.
- Use `dimension_group { type: duration }` for elapsed-time between two timestamps rather than hand SQL.
- **Enrich beyond the raw columns — aim for ~10+ useful dimensions per fact.** A raw table is a starting
  point, not the model. Derive what people actually slice by: **time parts** (one `dimension_group` gives
  date/week/month/quarter/year/day_of_week/hour_of_day), **tiers/buckets** (`type: tier` on
  price/age/duration), **flags** (`type: yesno` — is_returned, is_weekend, is_high_value), **parsed/derived**
  (extract a code with `SUBSTR`/`REGEXP`, `CONCAT` a display label, `CASE` a segment), and **geo**
  (`type: location` from lat/long). A rich, legible slicing surface is what makes the layer answer real
  questions.

## Grouping (keep a rich model simple to navigate)
- **Put every dimension AND every measure in a `group_label`.** A fact with 20+ fields should read as a few
  tidy folders in the field picker, not a flat wall — dimensions grouped `Dates` / `Product` / `Customer` /
  `Flags`, measures grouped `Revenue` / `Volume` / `Returns` / `Rates`. Grouping is what keeps a deep model
  approachable; do this polish in the `presentation` layer where possible.

## Measures
- Compose combined metrics with `type: number` **over existing measures** (`${total_revenue} /
  NULLIF(${order_count},0)`). Aggregate-type measures (`sum`, `count`, …) may **not** reference other
  measures — and you must never re-write a `SUM()` that another measure already owns (breaks Singular and
  can bypass symmetric aggregation).
- Put the definition, the **owner, and the certification status in the `description`** of every certified
  measure ("Net revenue…, shipped/delivered only. Owner: finance-analytics. Status: certified.").

## The discipline of hiding
- `hidden: yes` on surrogate keys, foreign keys, and helper dimensions. The explore should expose the
  business's vocabulary and **only** that — not every raw column.

## Model for the AI as you write (costs nothing, high leverage)
- A thorough plain-language **`description`** on every exposed field is the AI's dictionary.
- Add **`synonyms`** for alternate terms a user might say — `synonyms: ["revenue", "sales", "top line"]`.
  Invisible in the Explore UI, but surfaced through the API and used by Conversational Analytics to map
  natural language onto the right field.

## Don't over-model
- A measure exists to answer a **real, recurring** question. Don't add speculative fields ("might want
  margin-per-square-foot someday") — an empty field is one more thing to name, describe, test, and
  disambiguate. Add it via the promotion loop when the question actually arrives.
