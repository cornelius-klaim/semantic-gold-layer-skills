---
name: lookml-semantic-gold-layer
description: "Build, model, and review LookML and Looker semantic models the way *The Semantic Gold Layer* (Cornelius van Heerden) teaches — as a governed, grain-correct, AI-ready semantic layer, correct by construction. Use whenever the task involves writing or reviewing LookML (views, dimensions, measures, explores, joins, derived tables / PDTs, datagroups, access filters, Liquid), turning a business question or a refined/warehouse schema into a Looker model, defining or certifying a metric, diagnosing double-counting / fan-out / wrong totals, or making a Looker model safe for conversational AI or agents. ALSO use when pointed at a data warehouse or an unfamiliar schema to discover and research it first: introspect the tables, identify the source system (SAP, Salesforce, GA4, NetSuite, etc.) and the industry, research the standard data model / joins / KPIs online (e.g. recognize SAP and build to its documented header-item model and best practices), ask the user when the data isn't self-explanatory, and then generate industry-appropriate certified metrics and a standard dashboard set. Triggers include: 'build LookML', 'write a LookML view/explore/measure', 'model this in Looker', 'design a semantic model / semantic layer', 'my numbers are double-counting', 'fix fan-out', 'certify this metric', 'review my LookML', 'ground an AI on Looker', 'point this at my warehouse / BigQuery / Snowflake', 'what metrics should this data have', 'build dashboards for this dataset/industry', 'model this SAP/Salesforce/GA4 data'."
---

# Building the Semantic Gold Layer in LookML

This skill applies the method from the book **The Semantic Gold Layer** to produce LookML that is
*correct by construction*: the numbers survive joins, every business concept is defined exactly once,
access fails closed, and a human **or a machine** can navigate the model by meaning. You are not just
emitting syntactically valid LookML — you are building a governed layer of meaning that will be trusted
by dashboards, APIs, and AI agents alike.

Work from the business question down to the code. Every chapter of the book opens at the altitude of
*what to build and why*, then descends into the working LookML; do the same here.

## The prime directive — the three-question gate

Before any LookML change is "done," it must pass all three. These defend against the two failures that
destroy trust fastest — a **wrong** number and a **leaked** number:

1. **Singular** — Is this concept defined exactly once, and referenced everywhere else?
2. **Grain-correct** — Are the primary keys and relationships right, so the numbers survive joins?
3. **Secure** — Does access fail *closed*, in the model, for every consumer including the AI?

If a change fails any of these, fix it before shipping. The full acceptance criteria are the **eight
properties** (`references/eight-properties.md`) and the **review checklist**
(`references/review-checklist.md`).

## STOP — ask before you design (mandatory 5-question gate)

**Before you design the model or write a single line of LookML, you MUST ask the user at least five
clarifying questions and wait for the answers.** Do not run discovery and then silently build in one shot.
Even when you *could* infer a plausible model from the schema, the whole point of this layer is that it
encodes the *business's* meaning — and intent, ownership, and policy cannot be read out of column names.
Barreling ahead unprompted produces a confident, wrong, ungoverned model; the user should feel in control,
not handed a fait accompli.

Ask at least five, adapted to what discovery (Phase 0) surfaced — use `AskUserQuestion` or a short numbered
list so they can answer fast:

1. **Industry & purpose** — what does this business/team do, and what decisions should this model drive?
2. **Grain** — what does one row of `<the main fact table>` represent? Is there a column unique per row?
3. **The money/measure column** — which column is the metric that matters? Gross, net of discounts, net of
   tax? Which statuses count (e.g. exclude cancelled/returned)? Any currency conversion?
4. **Time anchor** — which timestamp drives trends: created, ordered, shipped, posted?
5. **Audiences & security** — who consumes this, and what must each *not* see (row-level by region/tenant,
   column-level for PII/financials)? You won't invent the rule, but you must know it exists (see the scope
   note below).
6. **(add when relevant)** join cardinality you couldn't verify, certification owner, fiscal-calendar quirks.

The **only** times you may skip the gate: the user has already answered these earlier in the conversation,
or they explicitly say "use your best judgment / just draft it." Even then, **state the assumptions you're
making and flag them for review** — never present guesses as settled fact. Present the questions, wait,
*then* design. (Full question bank: `references/discovery-and-research.md`.)

## Where the model sits (do not skip this)

Model over the **Refined Zone** ("Silver") at its **lowest logical grain** — atomic, transaction-level
rows. **Never model over pre-aggregated physical "gold" tables.** That is the *Golden Layer Trap*: a
gold table has already summed away the detail, so you cannot drill below its grain, cannot combine it
with facts at other grains, and — when an AI asks "why did revenue drop?" — there is nothing to drill
into, so it hallucinates a plausible wrong answer. Looker generates SQL against data *at rest* and
computes on demand; that is the whole point. Define meaning once; let the layer compute every slice.

## Phase 0 — Discover & research (when the source or domain isn't fully known)

If you are pointed at a **data warehouse or an unfamiliar schema** — "model this BigQuery," a raw
connection, a dump of tables — do **not** jump to LookML. First run the discovery playbook in
`references/discovery-and-research.md`. In four moves:

1. **Introspect** — enumerate datasets/tables/columns, then profile the fact tables for grain, primary
   keys, join cardinality, measure/dimension columns, and the time spine (cheap `INFORMATION_SCHEMA` +
   `APPROX_COUNT_DISTINCT`/`LIMIT` queries).
2. **Identify** — recognize the **source system** from naming signatures (SAP `VBAK`/`MANDT`, Salesforce
   `Opportunity`/`IsDeleted`, GA4 `event_params`, commerce `orders`/`order_items`, …) and the **industry**
   from the entities.
3. **ASK (mandatory)** — before designing, run the **5-question gate above**: put ≥5 clarifying questions
   to the user and wait for answers. This is not optional and not conditional on confidence.
4. **Research** — look up the source system's documented model, canonical joins, and gotchas, and the
   **industry's standard KPIs with exact definitions** (e.g. SAP header-item split on `VBELN`, filter
   `MANDT`; retail GMV/AOV/repeat-rate/cohort retention). Put the sourced definition in each measure's
   `description` — that is the certification.
5. **Confirm** — present a **Discovery Brief** (source system, industry, grain map, join graph, metric
   catalog with sourced definitions, an industry-standard dashboard set, and every assumption) and get
   sign-off **before** building.

Never go straight from a column name to a measure, and never skip the ASK step. A guessed grain, an
unverified join, or an unasked question is the wrong-number risk this whole method exists to prevent. The
answered questions + Discovery Brief are the input to the build below.

## Workflow: business question → governed model

1. **Anchor on the question and the atomic tables.** Name the specific business question the model must
   answer, and the refined tables (at lowest grain) that hold the facts. *(If you ran Phase 0, this is
   your Discovery Brief.)*
2. **One view per table. Declare `primary_key` on every view.** This is required for join correctness
   *and* for symmetric aggregates to work. A view without a primary key is a latent double-counting bug.
3. **Grain and measures — go deep, not shallow.** Identify each fact's grain. Define each measure **once,
   at its true grain**. Build combined metrics (AOV, margin %, conversion) with `type: number` **over
   existing measures** — never re-`SUM` a raw column that another measure already sums, and never put an
   aggregate measure inside another aggregate.
   **Aim for a rich set — at least ~10 certified measures per fact table wherever the grain supports it.**
   A fact with a price and a status alone yields far more than "revenue": work through the families —
   **sums** (gross, net-of-filter), **counts** (`count`) and **distinct counts** (`count_distinct` of each
   key entity: orders, customers, products), **averages** (AOV, avg line value), **ratios/rates** built by
   reference (margin %, return rate, conversion, repeat rate), **filtered variants** (net vs gross, by
   status), and **period-over-period** (see `references/period-over-period.md`). Don't ship a fact with one
   or two measures — that's an under-modeled layer. The only reason to fall short of ~10 is a genuinely thin
   table (a bridge or a small dimension) where more would be contrived; say so when you stop short.
   **Enrich the DIMENSIONS too — add at least ~10 useful dimensions per fact beyond the raw columns.** A
   raw table is a starting point, not the model. Derive the dimensions people actually slice by: **time
   parts** (a `dimension_group` yields date/week/month/quarter/year/day_of_week/hour_of_day from one
   timestamp), **tiers/buckets** (`type: tier` on price/age/duration), **flags** (`type: yesno` for
   is_returned / is_weekend / is_high_value), **parsed/derived** fields (extract a code, `CONCAT` a label,
   `CASE` a segment), **duration** dimensions (`type: duration` between two timestamps), and **geo**
   (`type: location` from lat/long). Give the model a rich, business-legible slicing surface — not just the
   columns that happened to be in the table.
4. **Joins and fan-out.** Every join declares a `relationship`, and it must match the *real* cardinality
   — verify it, don't guess. `one_to_many` / `many_to_many` means **fan-out**, where a naive `SUM`
   double-counts; Looker's **symmetric aggregates** keep it correct *if* every view has a primary key.
   A wrong `relationship` silently multiplies numbers. (See `references/anti-patterns.md`.)
5. **Discoverable — and ORGANIZED INTO GROUPS.** Give every exposed field a human `label` and a
   plain-language `description` (the AI's dictionary and the analyst's tooltip). `hidden: yes` on plumbing
   (surrogate keys, helper dimensions). **Put every measure and every dimension into a `group_label`** so a
   fact with 20+ fields reads as a few tidy folders in the field picker, not a flat wall — e.g. measures
   grouped `Revenue` / `Volume` / `Returns` / `Rates`, dimensions grouped `Dates` / `Product` / `Customer`
   / `Flags`. Keeping it grouped is what keeps a rich model *simple to navigate*. (Do this polish in the
   `presentation` layer where possible.) Expose the business's vocabulary and only that — not a haystack of
   raw columns.
6. **Secure in the model.** Enforce row-level access with `access_filter` (preferred, per-user) or a
   `sql_always_where` that **fails closed** — an empty/missing user attribute must yield *no rows*, never
   all rows. Object-level with `access_grant` + `required_access_grants`. Every downstream consumer
   (dashboard, API, embed, AI agent) inherits this automatically; that is why it must live in the model.
7. **Small — the PowerPoint Slide Rule.** Hold each model/explore to ~3–5 core concepts. If it grows,
   split it into composable models sharing bases (`extends` / refinements), one project per *domain*
   (not per report). Shared concepts come from a central hub, never a copy.
8. **Shippable — the MVDP.** A complete, correct **Minimum Viable Data Product** that answers a specific
   current question and ships in weeks. Certify each metric: put its **owner and certification status in
   the `description`**.
9. **Testable.** The model passes LookML validation; key metrics have **data tests** asserting known-good
   values against ground truth; validation and tests run in CI on every PR. "The dashboards still render"
   is *not* evidence of definitional correctness.

## Producing the LookML

- Use `references/lookml-reference.md` for exact syntax (project files, dimensions, dimension_groups,
  measures, explores/joins, derived tables & PDTs, datagroups, aggregate awareness, Liquid, reuse,
  governance, LookML dashboards).
- Prefer **native derived tables** (`explore_source` built from certified measures) over hand-written
  SQL PDTs — it keeps the model DRY and inherits the certified definitions.
- Every measure carries: `type`, `sql` (or `type: number` composition), `value_format_name`, `label`,
  `description`. Every view: a `primary_key`. Every join: `relationship` + `sql_on`.
- Reach for materialization (PDTs, `datagroup`, `aggregate_table`) only for performance, tied to the
  upstream ETL via `sql_trigger` — never as a way to bake business logic into physical tables.

## AI-readiness (when the model will be queried by conversational AI or agents)

Build it as the **Business engine** surface: it answers **only modeled fields** and **refuses**
out-of-model questions rather than papering over the gap with free-form SQL. Descriptions are the
grounding dictionary; grain-correctness is the guard against confident-wrong numbers; fail-closed
security is inherited by the agent. If a question isn't answerable from the model, the honest,
trustworthy response is "that isn't modeled yet" plus a promotion path — not a hallucinated number.

## Scope, security, and the mandatory review (read before you claim "done")

What this skill produces from discovery is a **high-level skeleton** — a correct-by-construction *starting*
model: grain, verified joins, certified metric *definitions*, the layered structure, and a dashboard
scaffold. It is deliberately **not** a finished, production-ready layer, because some things **cannot be
inferred from a warehouse**:

- **Security & access is an organizational policy decision, not a property of the data.** Who may see which
  rows/columns — regional row-level filters, PII/financial column gates, tenant isolation — cannot be
  derived by introspection. So **do not invent access rules.** Where security clearly *should* exist (a PII
  column, a tenant/region key, revenue/margin), **scaffold a fail-closed placeholder and flag it** (an
  `access_filter` / `access_grant` stub with a `# TODO: confirm policy with the data owner` — empty/missing
  attribute ⇒ no rows, never all rows), rather than guessing the actual policy.
- **Business nuance** — which status counts as revenue, fiscal-calendar quirks, certification ownership,
  edge-case definitions — comes from the *owner*, not the schema. Use the question bank; don't assume.

**After the first pass, offer a secondary pass — don't silently ship the skeleton as if it were governed.**
Once the model validates, explicitly ask the user something like: *"This is a high-level skeleton. Want me
to do a second pass for security & governance — add fail-closed `access_filter`/`access_grant`,
certification owners, and `test:` data tests — and to confirm the business-nuance assumptions with an
owner?"*

**Human review is mandatory. End every run with this disclaimer:** *This is a machine-generated starting
point. Every model, metric definition, join, and (especially) access rule must be reviewed by qualified
people — a domain owner for the business logic and a LookML/security reviewer for governance — before it is
trusted or deployed to production. The skill accelerates the first draft; it does not replace the steward.*

## Document as you build — required deliverables (narrate + architecture + HTML)

Do **not** work silently and present only the finished model. As you go, produce and **keep updating** three
artifacts in the working/project root — they are part of "done," not an afterthought:

1. **`BUILD-LOG.md` — a running narration written as you work.** After each meaningful step, append *what you
   did and why*. Real entries, not a summary: *"Discovered `order_items` at line grain (`id` unique over
   181k rows) → chose it as the fact. Net revenue excludes Cancelled/Returned per standard retail practice.
   Added `count_distinct(order_id)` for orders because line-count ≠ order-count (fan-out risk)."* Capture:
   the ≥5 questions asked + answers, the Discovery Brief, every measure and its justification, each join +
   the verified cardinality, and every assumption + flagged security `TODO`. A reviewer should be able to
   reconstruct your reasoning from this file alone. Writing it only at the end defeats its purpose.

2. **`ARCHITECTURE.md` — the full architecture writeup.** How everything fits together: the layers
   (Landing → Refined → **Semantic Gold Layer** → consumers), the mesh (thin hub + per-domain spokes), each
   domain's grain / primary keys / certified measures (aim ≥10) / explores, the join graphs, the
   dashboard-and-folder structure, where caching/datagroups sit, and where the governance/security stubs
   live (flagged for the owner). This is the durable map of the estate.

3. **`architecture.html` — a self-contained, COMPREHENSIVE visual architecture page.** Inline CSS/JS,
   **no external dependencies** (works offline / as an Artifact). This is **not** a high-level overview —
   it must be a detailed, exhaustive reference that documents **everything that was actually built** and
   **how it all conceptually connects**, so a reviewer never has to open the LookML to understand the estate.
   It MUST include, with real content (not placeholders):
   - **The data-flow layers** (Landing → Refined → Semantic Gold Layer → consumers) and the **mesh + hub**.
   - **Every project**, and for each one its **full folder/file tree** — every `manifest`, `model`,
     `views/base`, `views/logic`, `views/presentation`, `explore`, and `dashboard` file by name.
   - **Every view**, with its grain, primary key, and its **dimensions and all certified measures**
     (measure name + one-line definition) — the complete field inventory, not a count.
   - **Every explore**, with its base view and **each join drawn as a diagram**: the joined view, the
     `relationship` (many_to_one / one_to_many / …), and the `sql_on` key, so fan-out is visible.
   - **Every dashboard**, its tabs, and which explore/fields each tile is built on.
   - **Clickable links to the live instance for EVERY dashboard and EVERY explore** (always include these):
     dashboards as `<looker-host>/dashboards/<id>` and explores as `<looker-host>/explore/<model>/<explore>`.
     A reader should be able to jump straight from the doc to the running object. (Also surface these links
     in `ARCHITECTURE.md` / `BUILD-LOG.md` where the dashboards and explores are listed.)
   - **The conformed-dimension wiring**: which spokes import the hub and on which key (draw the hub→spoke
     edges), plus the join graph per domain.
   - **Comprehensive prose explanation** alongside the diagrams — the reasoning, the grain decisions, the
     correctness/security notes — not just boxes.
   - **A "logic in brief" summary at the TOP** of the page — distil the key reasoning from `BUILD-LOG.md`
     (grain decisions, the correctness moves like weighting/fan-out/cleaning, the hub/define-once approach,
     the fail-closed security stance) so a reader gets the *why* before the detail — and **link to
     `BUILD-LOG.md`** for the full narrated record.
   Use collapsible sections, tables, and inline SVG/CSS diagrams to keep this navigable despite the volume.
   Legible and theme-aware; follow the `artifact-design` / `dataviz` guidance. Err toward **too much
   detail**: if in doubt whether to include a file, view, measure, or join, include it.

Keep all three current throughout the build; the log especially is worthless if back-filled at the end.

## Before you finish — self-review

Run the change against `references/review-checklist.md`. **Must** items are blocking; if any fails, the
change is not done. Note any **Should** items you consciously skipped and why (security/access is expected
to be a flagged TODO, not invented — see the scope note above). Then restate how the change passes the
three-question gate, being explicit that **Secure** is *scaffolded-and-flagged* pending the owner's policy,
not silently assumed.

## Building dashboards

A LookML dashboard is a **thin, governed view onto the layer — zero business logic**. Every tile
references certified model fields and never redefines them; row-level security flows through from the
explore automatically.

**Make dashboards rich, not a stub — the minimum bar for every dashboard you build:**
- **At least 20 visualization tiles.** A handful of single-value tiles is not a dashboard. Work the model:
  a row of **headline KPI tiles** (single_value), a **Trends over time** band (line/area by
  month/week/day-of-week/hour-of-day), a **Breakdowns** band (bar/column/pie by each meaningful
  dimension, with a few secondary-measure and pivoted variants), and at least one **detail table**.
- **Organize with headings and subheadings.** Use **text tiles** (a heading + subheading) as full-width
  section dividers so the dashboard reads top-to-bottom — an executive band, then trends, then
  breakdowns, then detail. Never a wall of undifferentiated tiles.
- **Vary the visualization types — and reach past the basic four.** A wall of bars/lines/pies/single-values
  is monotonous. Use the richer types where they fit the question: **`looker_map`/`looker_geo_choropleth`**
  for anything with geography (state/region/lat-long), **`looker_grid` with conditional formatting / data
  bars** for detail tables, **pivoted grouped/stacked bars & areas** (a `pivots:` dimension) for two-way
  comparisons, **`looker_scatter`** for two-measure relationships (e.g. price vs. margin), **funnel** for
  ordered step counts (page→cart→checkout→purchase), **single_value with a sparkline/comparison**, plus
  **heatmaps** (dimension × time in a grid). At least a few tiles on every dashboard should be one of these
  "interesting" types, not the basic four — matched to the question, never decoration.
- Every tile still reads **only certified fields**; set `value_format` and sensible `sorts`/`limit` so it
  renders correctly without post-editing. Keep ≥1 dashboard per explore + the cross-domain summary
  (which itself should be rich: a KPI **and** a trend/breakdown per domain, ≥20 tiles).

When building or reviewing a `*.dashboard.lookml`, load
`references/dashboards.md` — it covers the file shape, filters + `listen`, element/visualization types,
layout methods, **tabs** (`tabs:` + a `tab_name:` on every element; requires `layout: newspaper`),
readability/design principles, and **theming** (there is **no `theme:` LookML param** — style is a
centrally-managed theme via Admin/Theme API, incl. the Internal Dashboard Theming preview; never invent
LookML for branding).

## Reference material (read on demand)

**Discovery (when pointed at an unknown warehouse/schema — do this first)**
- `references/discovery-and-research.md` — introspect a warehouse, identify the source system + industry,
  research the standard model/joins/KPIs (SAP, Salesforce, GA4, retail, healthcare, …), the question bank
  for when data isn't self-explanatory, and the **Discovery Brief** template.
- `references/live-looker-checklist.md` — **operational preflight for driving a real Looker instance via
  the SDK/API**: introspect via SQL Runner; the two collisions that 404 you (project-global view names;
  a `.model.lkml` file needs a registered model object via `create_lookml_model`); keep includes simple
  (self-contained model file resolves); **rendering requires a production deploy** (dev-only → "Model Not
  Found"); the non-destructive deploy→render→restore pattern; BigQuery reserved-word aliases. Read this
  before building/validating/rendering headlessly so you don't get stuck.

**Method & criteria**
- `references/eight-properties.md` — the eight acceptance criteria (from Chapter 8).
- `references/review-checklist.md` — the Must/Should review checklist (Appendix B).
- `references/anti-patterns.md` — the traps this method exists to prevent, with the fix for each.

**How to write each artifact**
- `references/view-best-practices.md` — naming, grain, hiding, `synonyms`/descriptions, over-modeling.
- `references/model-best-practices.md` — project structure, explores, joins/fan-out, governance, reuse.
- `references/dashboards.md` — LookML dashboards, including tabs and modern features.
- `references/period-over-period.md` — time comparison: the native `period_over_period` measure, a
  parameter+Liquid dynamic lookback, and the `offset()`/pivot/merge methods (syntax verified live).
- `references/lookml-reference.md` — condensed LookML syntax (Appendix A).

**Starting points**
- `templates/order_items.view.lkml` and `templates/northwind.model.lkml` — annotated files that already
  embody the rules; copy and adapt rather than starting from a blank file.
