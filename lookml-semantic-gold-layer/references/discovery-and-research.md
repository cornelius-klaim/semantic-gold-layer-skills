# Discovery & Research — from an unknown warehouse to a grounded model

Run this **before** writing any LookML whenever you are pointed at a data source you do not already
fully understand — "here's our BigQuery," "model this warehouse," a raw schema, or a connection with no
explanation. The goal is to arrive at a **Discovery Brief** (end of this doc) that names the source
system, the industry, the grain of every table, the join graph, and an industry-appropriate set of
certified metrics and dashboards — *with definitions grounded in authoritative sources, not guessed.*

The rule of the whole method still holds: **be correct by construction.** A metric invented from a column
name, or a join guessed from a naming coincidence, is exactly the wrong-number risk this book exists to
prevent. Discovery is how you earn the right to define things once and have them be right.

## Phase 0 in four moves

1. **Introspect** the warehouse (technical discovery — what is physically there).
2. **Identify** the source system and industry (semantic discovery — what it *means*).
3. **Research** the standard model, joins, and KPIs for that system/industry (ground the definitions).
4. **Confirm** the plan with the user, surfacing every assumption, *then* build.

Never skip straight from column names to measures. Columns lie (an `amount` may be gross, net, or tax-
inclusive; a `status` may or may not gate revenue). Discovery is what turns a plausible guess into a
sourced, certified definition.

---

## Move 1 — Introspect the warehouse (technical)

Enumerate, then profile. Do the cheap metadata queries first, then targeted profiling on the tables that
look like facts.

**Enumerate** (BigQuery shown; every warehouse has an equivalent `INFORMATION_SCHEMA`):
```sql
-- datasets/schemas, tables, and row counts
SELECT table_schema, table_name, row_count, size_bytes
FROM `project`.`dataset`.__TABLES__;                      -- BigQuery per-dataset
-- columns + types for a table
SELECT column_name, data_type, is_nullable
FROM `project`.`dataset`.INFORMATION_SCHEMA.COLUMNS
WHERE table_name = 'orders' ORDER BY ordinal_position;
```
(Snowflake/Redshift/Postgres: `INFORMATION_SCHEMA.TABLES` / `.COLUMNS`; Databricks: `SHOW TABLES` +
`DESCRIBE`. The shape is the same.)

**Profile** each candidate table — keep it cheap (`APPROX_COUNT_DISTINCT`, `LIMIT`, `TABLESAMPLE`):
- **Grain** — what does one row represent? Confirm by finding the column set that is unique
  (`COUNT(*)` vs `COUNT(DISTINCT keyset)`). State it in a sentence: "one row = one order line."
- **Primary key** — the unique column(s). A table with no unique key is a latent double-counting bug;
  flag it.
- **Foreign keys / join paths** — `*_id` / `*_key` columns whose values match another table's PK. Verify
  cardinality with a quick join count, don't assume from the name. `one_to_many` / `many_to_many` = a
  fan-out you must handle with symmetric aggregates.
- **Measure candidates** — numeric columns that sum meaningfully (amounts, quantities, fees). Note null
  rate and min/max; a negative `amount` may be a refund that changes the definition.
- **Dimension candidates** — descriptive / lower-cardinality columns (status, category, region, channel).
- **Time spine** — the event timestamp(s) that anchor trends and period-over-period.
- **Fact vs dimension** — facts are tall, numeric, FK-heavy, timestamped; dimensions are descriptive and
  keyed. This tells you which views become measures and which become the things you slice by.

Output of Move 1: a **grain map** (table → grain, PK, FKs, measure/dimension columns, time column).

---

## Move 2 — Identify the source system & industry (semantic)

Naming conventions betray the source system. Recognize it, because the *right* model for SAP is not the
right model for Salesforce, and the standard is usually documented.

| Signature (tables / columns) | Likely source system | Notes that change the model |
|---|---|---|
| `VBAK`/`VBAP`, `MARA`, `KNA1`, `BSEG`, `MANDT`, `MATNR`, `WERKS` | **SAP ERP** | Header/item split (VBAK↔VBAP on `VBELN`); **always filter `MANDT`** (client); amounts in doc currency (`WAERK`) need conversion; units (`MEINS`). |
| `Account`, `Opportunity`, `Lead`, `Id`, `IsDeleted`, `CreatedDate`, `__c` | **Salesforce** | Soft deletes (`IsDeleted`); record types; pipeline = Opportunity stages; 18-char ids. |
| `events`, `event_params`, `user_pseudo_id`, `event_timestamp` | **GA4 / Firebase** | Nested `event_params`; sessionization is derived, not stored. |
| `orders`, `order_items`, `products`, `users`, `inventory_items` | **Commerce (e.g., theLook)** | Classic retail star; line-grain fan-out on order joins. |
| `claims`, `members`, `providers`, `encounters`, `procedure_code` | **Healthcare / payer** | FHIR/claims; PHI → security is not optional; code sets (ICD/CPT). |
| `policies`, `premiums`, `losses`, `exposures` | **Insurance** | Earned vs written premium; loss ratio definitions vary — source them. |
| `trips`, `fare`, `pickup_*`, `dropoff_*` | **Mobility / transport** | Trip grain; geo dimensions; time-of-day patterns. |
| `loans`, `accounts`, `transactions`, `balances` | **Banking / fintech** | Point-in-time balances vs flows; regulatory metrics. |

Recognize the **industry** from the entities even when the source system is bespoke: orders/products →
retail; claims/encounters → healthcare; policies/premiums → insurance; trips/fares → mobility;
loans/accounts → banking; opportunities/pipeline → B2B sales.

**If you are confident** what the source/industry is → go research it (Move 3).
**If you are not** → ask, don't guess (question bank below). One wrong assumption about what a row means
poisons every measure built on it.

---

## Move 3 — Research the standard model, joins, and metrics

When you know the system/industry, look it up rather than reinvent it. Research two things:

1. **The source system's data model** — canonical table relationships, join keys, and known gotchas.
   - *SAP SD example:* `VBAK` (sales order header) 1→N `VBAP` (items) on `VBELN`; deliveries `LIKP`/`LIPS`;
     billing `VBRK`/`VBRP`; filter `MANDT`; net value `NETWR`, currency `WAERK`. Build the item view at
     line grain, header attributes joined `many_to_one`, and let symmetric aggregates protect header-level
     sums from the item fan-out.
   - *Salesforce example:* Opportunity is the pipeline fact; stage + amount + close date drive pipeline,
     win-rate, and velocity metrics; exclude `IsDeleted`.
2. **The industry's standard KPIs — with exact definitions.** Do not ship "revenue" without knowing which
   revenue. Source the definition and record it.
   - *Retail / e-commerce:* GMV, net revenue (of returns/discounts), AOV, units per order, conversion
     rate, repeat-purchase rate, cohort retention, gross margin, inventory sell-through.
   - *B2B SaaS/sales:* ARR/MRR, pipeline coverage, win rate, sales cycle, net revenue retention, churn.
   - *Healthcare payer:* PMPM cost, medical loss ratio, admits/1000, readmission rate.
   - *Insurance:* earned/written premium, loss ratio, combined ratio, retention.
   - *Banking:* NIM, deposit growth, delinquency/charge-off rate, CLV.

**Put the sourced definition in the measure's `description`** — that is the certification and the AI's
dictionary in one. "Net revenue = gross − returns − discounts; shipped/delivered only. Def: <source>."

When research is genuinely inconclusive, fall back to the question bank — a sourced "we asked the owner"
beats a confident guess every time.

---

## Move 4 — Derive the metric & dashboard plan, then confirm

Turn research into a concrete plan the user signs off on before you write LookML.

- **Metric catalog** — for each proposed measure: name, grain, plain-language definition (with source),
  `type`/composition, `value_format`. Compose derived metrics (AOV, margin %, retention) *by reference*
  over base measures — never re-aggregate raw columns.
- **Dashboard set — industry-standard, not ad hoc.** Propose the dashboards that industry actually runs,
  each holding only certified fields (see `dashboards.md` for the build + design rules):
  - *Retail:* **Executive Revenue** (GMV/AOV/orders/customers + trend + category), **Merchandising**
    (product/category/subcategory performance, sell-through), **Customer & Cohort** (repeat rate,
    retention, LTV), **Marketing/Acquisition** (channel mix, CAC, conversion).
  - *SaaS:* **Revenue/ARR**, **Pipeline & Forecast**, **Retention & Churn**, **Product Usage**.
  - Match the set to the industry you identified; each dashboard = one audience, one question
    (the design rules in `dashboards.md`).
- **When discovery spans MULTIPLE domains or source systems** (e.g. several datasets/warehouses), plan the
  organization, not just the dashboards: **one model + folder per data domain**, **≥1 dashboard per
  explore** as a coverage floor, and a single **cross-domain Executive Summary** rolling up one headline
  KPI per domain. Consider a **hub-and-spoke** split (shared certified hub → domain spokes). Folders go
  **by data domain, not by team** (see the content-organization section of `dashboards.md`).
- **Surface assumptions.** List every inference discovery made (grain, join cardinality, which status gates
  revenue, currency handling) as an explicit assumption for the user to confirm or correct.

Only after the user confirms the brief do you enter the normal 9-step build workflow in `SKILL.md`.

---

## Question bank — when the data isn't self-explanatory

Ask the few questions that most change the model. Prefer asking over guessing on any of these:

- **Business & industry:** What does this company/team do, and what decisions should this model support?
- **Grain:** What does one row of `<table>` represent? Is there a column that's unique per row?
- **The money column:** Which column is revenue/amount? Is it gross, net of discounts, net of tax? Any
  currency conversion? Which order/transaction **statuses** count toward it (e.g., exclude cancelled)?
- **Time:** Which timestamp anchors trends — created, ordered, shipped, posted?
- **Joins:** Does one `<order>` have many `<line>`s? Can a `<customer>` appear in more than one region?
- **Audiences & security:** Who consumes this (exec, ops, partner, AI agent)? What must each *not* see
  (row-level by region/tenant, column-level for PII/financials)?

---

## The Discovery Brief (the artifact Move 1–4 produce)

A short, reviewable summary you present before building:

```
SOURCE SYSTEM:  <e.g., SAP SD / Salesforce / theLook commerce / bespoke>   (confidence + why)
INDUSTRY:       <e.g., retail e-commerce>
GRAIN MAP:      <table → one row = …; PK; FKs>
JOIN GRAPH:     <fact → dims, each with verified relationship>
TIME SPINE:     <the anchor timestamp(s)>
METRIC CATALOG: <name · grain · definition (source) · format>   × N
DASHBOARDS:     <industry-standard set, each: audience + KPIs + breakdowns>
ASSUMPTIONS:    <every inference the user should confirm>
SECURITY:       <CANNOT be introspected — comes from the OWNER's policy. Where access clearly SHOULD
                 exist (PII/financial columns, a tenant/region key), scaffold a fail-closed
                 access_filter/access_grant STUB + "# TODO: confirm policy with owner"; never invent the
                 actual rule. Flag this for the security pass.>
REVIEW:         This brief + the generated model is a HIGH-LEVEL SKELETON — a starting draft. It must be
                reviewed by a domain owner (business logic) and a LookML/security reviewer (governance)
                before it is trusted or deployed. Offer the user a secondary security-&-governance pass.
```

This brief is the input to the build. It is also the thing that makes the resulting model *defensible*:
every number traces to a sourced definition, every join to a verified cardinality, every dashboard to a
standard the industry recognizes.
