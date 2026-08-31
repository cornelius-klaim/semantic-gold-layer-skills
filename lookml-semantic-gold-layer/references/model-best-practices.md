# Best Practices for Writing Models and Explores

The model file wires a connection to explores; explores are the **question surface** the business (and
the AI) actually queries. From Chapters 12 and 20 of the book.

## Project structure — one thing per file
- `views/*.view.lkml` (one entity each), `explores/*.explore.lkml`, `dashboards/*.dashboard.lookml`,
  one `*.model.lkml` with the `connection` and `include`s, and a root `manifest.lkml`.
- **One project per *domain*** (Sales, Marketing, Finance) — **not one per report**. A concept more than
  one domain shares comes from a central **hub** project (hub-and-spoke), imported, never copied.

## Model file
- One `connection`; `include` the views/explores.
- Define shared configuration **once**: `week_start_day`, `fiscal_month_offset`, constants — so the fiscal
  calendar and connection name never scatter (Singular).
- Define `datagroup`s here and reference them from explores.

## Layered file structure & the cross-file `include` rule (get this wrong and nothing compiles)

As a project grows past its first MVDP, split each entity across the **layered folders** from Chapter 17
(separation of concerns made physical):
- `views/base/` — raw table → view: **dimensions + `primary_key` only**, no business logic.
- `views/logic/` — **refinements** adding certified measures (`view: +order_items { measure: … }`).
- `views/presentation/` — refinements adjusting `label` / `group_label` / `hidden`.
- `explores/` — base explores (`extension: required`) + the concrete explores.

**★ The rule that actually makes layered LookML compile — never skip it:** a **refinement file**
(`view: +X`) and any **explore file** must **`include:` the base view file(s) they reference, directly, at
the top of the file.** The model's glob `include: "/views/**/*.view.lkml"` is **NOT** enough — Looker
resolves each file against *its own* explicit includes, not the model's. Omit it and you get the
misleading, hours-eating error **"Could not find a view named X to extend, possible missing include in view
file"** and **"Explore name must match a view name"** — even though the view file plainly exists. The error
text literally names the fix ("possible missing include"). Always:
```lookml
# views/logic/order_items.logic.view.lkml
include: "/views/base/order_items.view.lkml"    # REQUIRED, even though the model already includes it
include: "/views/base/product.view.lkml"        # and any OTHER view this refinement references (e.g. ${product.cost})
view: +order_items { measure: total_revenue { … } }
```
```lookml
# explores/sales.explore.lkml
include: "/views/base/order_items.view.lkml"
include: "/views/base/product.view.lkml"
include: "/views/logic/order_items.logic.view.lkml"
explore: order_items { join: product { … } }
```
This is Appendix A's "a refinement must include the view it refines" rule, applied across the whole layered
structure. When a project mysteriously "can't find a view" that obviously exists, **check for this missing
`include` first** — it is almost never the folder name, the subfolders, or the model.

## Explores — scope to a focused neighborhood (the PowerPoint Slide Rule)
- An explore exposes **~3–5 core concepts**, not every joined table. If it sprawls, split it.
- Curate what's visible: `fields: [ALL_FIELDS*, -noise.*]`, `view_label` so joined views read as business
  nouns ("Customer", "Product"), `group_label` to organize, and `hidden: yes` on plumbing.
- Give the explore a `label` and `description` in business language.

## Joins and fan-out (the correctness core)
- **Every join declares a `relationship`, and it must match the real cardinality — verify it, don't
  default to `many_to_one`.** A wrong relationship silently multiplies numbers.
- `type: left_outer` is the usual default; `sql_on` states the key equality.
- `one_to_many` / `many_to_many` = **fan-out**; Looker's **symmetric aggregates** keep sums correct *if
  every view has a `primary_key`*. This is how you solve the order-grain-fee-summed-across-lines trap.
- Restrict a join's exposed fields with `fields:` when you only need a few columns from it.

## Governance in the explore
- **Row-level security with `access_filter`** (preferred, per-user) or a `sql_always_where` that **fails
  closed** (empty user attribute ⇒ `1=0` ⇒ no rows, never all rows). Every consumer — dashboard, API,
  embed, AI agent — inherits it automatically, which is the whole reason it lives here.
- Object-level with `access_grant` + `required_access_grants` on sensitive fields.
- Add a sane `always_filter` (e.g. a default date window) so an unbounded scan can't happen by accident.

## DRY and reuse
- Prefer **native derived tables** (`explore_source` built from certified measures) over hand-written SQL
  PDTs — they inherit the certified definitions instead of re-implementing them.
- Factor shared join graphs with `extends` (a base explore with `extension: required`); refine views in
  place with `+view_name { … }`.

## Performance — materialize only for speed, never for logic
- Tie caching to the upstream ETL: `datagroup { sql_trigger: SELECT MAX(loaded_at) … }`, and
  `persist_with:` on the explore. Cache is never staler than the data.
- Reach for PDTs / `aggregate_table` (aggregate awareness) **only** when on-demand compute genuinely hurts
  — and never to bake business logic into a physical table (that's the Golden Layer Trap in miniature).

## Judgment calls
- **Derived table vs. view:** model over the refined table by default; use a derived table only when the
  concept truly needs a query (a rollup, a reshaped grain) that the base table can't express.
- **Parameter / Liquid:** use sparingly, for genuine structural switches (a grain toggle) or templated
  filters — not to smuggle logic that belongs in a certified field.

## Don't over-model (anti-scope)
- Model the questions asked **repeatedly**; route genuinely ad-hoc, one-off analysis to the Builder's
  Engine and an analyst, not the governed layer. It is better for the layer to **legibly decline** a
  question it was never modeled for than to grow a field for every passing curiosity.
- Don't model presentation (colors, layout) — that's consumption, not meaning.

## Testable / CI
- The model passes LookML validation; key metrics have `test:` data tests asserting known-good values;
  validation and tests run in CI on every PR. "The dashboards still render" is not proof of correctness.
