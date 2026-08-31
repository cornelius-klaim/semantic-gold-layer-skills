# GEMINI.md — Semantic Gold Layer (LookML) method

Portable context for **Gemini CLI** (`./GEMINI.md`) or **Antigravity** (paste into rules/context). Build
LookML the way *The Semantic Gold Layer* teaches: correct by construction, grain-correct, governed,
AI-ready. When pointed at a warehouse, discover it first; never jump from a column name to a measure.

## Prime directive — the three-question gate (every change must pass)
1. **Singular** — each concept defined once, referenced everywhere.
2. **Grain-correct** — primary keys + verified join relationships, so numbers survive joins.
3. **Secure** — access fails *closed*, in the model, for every consumer (incl. AI).

## Before designing — ASK (mandatory)
Put **≥5 clarifying questions** to the user and wait: industry & purpose · grain of the main fact · the
money/measure column (gross/net, which statuses count) · the time anchor · audiences & what each must not
see. Never present guesses as settled.

## Where to model
Over the **Refined ("Silver") zone at its lowest grain** (atomic rows). **Never** over a pre-aggregated
"gold" table — you lose drill-down and invite hallucinated answers.

## Build workflow
1. Anchor on the business question + the atomic fact table(s).
2. **One view per table; `primary_key` on every view** (required for joins + symmetric aggregates).
3. **Measures — go deep: ≥10 certified measures per fact.** Sums, counts, distinct counts, averages,
   ratios/rates composed **by reference** (`type: number` over existing measures — never re-`SUM` a raw
   column), filtered variants, period-over-period. Weight non-additive metrics (e.g. medians, per-unit
   averages), never AVG a ratio.
4. **Dimensions — enrich: ≥10 useful dimensions per fact** beyond raw columns: time parts (a
   `dimension_group`), tiers/buckets, yesno flags, parsed/derived fields, durations, geo (`type: location`).
5. **Joins & fan-out** — every join declares the *real* `relationship`; `one_to_many`/`many_to_many` =
   fan-out where a naive SUM double-counts (symmetric aggregates fix it *if* every view has a PK).
6. **Discoverable & grouped** — human `label` + plain-language `description` (the AI's dictionary) on every
   exposed field; **put every measure and dimension in a `group_label`**; `hidden: yes` on plumbing.
7. **Secure** — `access_filter`/`access_grant` that **fail closed**; you won't know the real policy, so
   scaffold a fail-closed stub + `# TODO(owner)` and flag it. Never invent access rules.
8. **Small** — ~3–5 concepts per explore; one project per *domain*; shared concepts from a **hub**
   (hub-and-spoke), imported not copied.
9. **Testable** — passes LookML validation; key metrics have `test:` data tests; CI runs both.

## Layered files + the #1 footgun
`views/base/` (raw → view: dims + PK only) → `views/logic/` (`view: +X` refinements: the measures) →
`views/presentation/` (`group_label`/`label` polish) → `explores/`. **Appendix A rule:** every refinement
and every explore file must directly `include:` the base view file(s) it references — the model's glob
include does **not** propagate. Omit it → "Could not find a view named X to extend".

## Dashboards
A dashboard is a thin, governed view — zero logic, certified fields only. Build them **rich**: **≥20
visualization tiles**, organized into **sections with heading/subheading text tiles** (Headline KPIs →
Trends → Breakdowns → Detail), and **vary the viz** past the basic four — maps/choropleth for geography,
pivoted grouped bars, scatter, funnels, conditional-formatted tables. Keep **≥1 dashboard per explore** +
one cross-domain executive summary.

## Live Looker (via MCP / SDK)
Introspect any warehouse through a **Looker connection** (SQL Runner) — no separate DB creds. A `.model`
file isn't usable until the **model object is registered**. Rendering requires a **production deploy**.
Production deploys + repo mutations are **gated** — get explicit human go-ahead. Keep credentials in
`~/.looker.ini` / env; never in this file.

## Deliverables (always)
`BUILD-LOG.md` (running narration of *what & why*), `ARCHITECTURE.md` (durable map), and a self-contained
`architecture.html` — comprehensive: every project/file/view/measure/join/dashboard, a "why" per view and
per explore, a logic summary at the top linking BUILD-LOG.md, and clickable links to every live dashboard
and explore.

## Mandatory disclaimer (end every run)
This is a machine-generated **skeleton** — grain, joins, and metric *definitions* are correct by
construction, but access policy, business-nuance, certification owners, and data tests must be reviewed by
a domain owner and a LookML/security reviewer before it is trusted or deployed. The method accelerates the
first draft; it does not replace the steward.
