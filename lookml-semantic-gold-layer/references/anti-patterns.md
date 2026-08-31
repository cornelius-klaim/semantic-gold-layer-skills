# Anti-Patterns — and the Fix for Each

The failure modes *The Semantic Gold Layer* exists to prevent. When you see one, name it and fix it;
several should be **refused** outright even if requested, because they reintroduce the exact problem the
layer solves.

## 1. The Golden Layer Trap
**Symptom:** Modeling LookML on top of pre-aggregated physical "gold" tables (daily rollups,
region×category marts). **Why it's wrong:** the detail below the table's grain is already summed away, so
you cannot drill down, cannot combine with facts at other grains, and an AI asked "why?" has nothing to
drill into and hallucinates. **Fix:** point views at the **Refined Zone at its lowest grain** and let
Looker aggregate on demand. Materialize (PDT / aggregate_table) only for *speed*, never to hold logic.

## 2. The Physical Fallacy
**Symptom:** Business logic ("revenue = shipped/delivered, net of discounts") baked into dozens of
physical ETL tables or scattered SQL scripts. **Why it's wrong:** the definition lives in many places
and drifts. **Fix:** define it **once**, virtually, as a certified measure; every consumer references
that one definition.

## 3. Fan-out double-counting
**Symptom:** A total silently multiplies — e.g. order-grain `shipping_fee` summed across the line rows it
fans out over, reporting 3× the real number. **Cause:** a `one_to_many` / `many_to_many` join without
the machinery to correct it. **Fix:** declare the **correct `relationship`** on every join (verify the
real cardinality — do not default to `many_to_one`), and put a **`primary_key` on every view** so
symmetric aggregates engage. Never hand-roll a `type: number` measure that writes a raw `SUM()`
reaching around the model and bypassing symmetric aggregation.

## 4. Redefining a metric (Singular violation)
**Symptom:** Two measures compute the same quantity; a "quick" second revenue measure with a slightly
different filter; an aggregate measure referenced inside another aggregate. **Fix:** define each metric
once; build combined metrics with `type: number` **over existing measures**. If a variant is genuinely
needed, derive it from the canonical one, don't fork it.

## 5. Security that fails open
**Symptom:** `sql_always_where` that, when a user attribute is empty/missing, returns *all* rows.
**Why it's catastrophic:** the one time it matters (a misconfigured user, an embed with no attribute) it
leaks everything. **Fix:** **fail closed** — empty attribute ⇒ `1=0` ⇒ no rows. Prefer `access_filter`.
Verify that API / embed / AI consumers inherit it.

## 6. Business logic in the dashboard
**Symptom:** A table calculation or tile-level filter that redefines a metric or a segment. **Why it's
wrong:** it escapes governance, can't be tested, and disagrees with the same "metric" elsewhere. **Fix:**
push the logic **down into the model** as a certified field; the dashboard should carry zero business
logic — it is a thin presentation of governed fields.

## 7. The haystack explore (Discoverable violation)
**Symptom:** Every raw column exposed, no labels, no descriptions, no grouping. **Why it's wrong:** a
human can't navigate it and a machine can't map language to it. **Fix:** `hidden: yes` on plumbing;
`label` + plain-language `description` on everything exposed; `group_label` to organize; expose the
business vocabulary and only that.

## 8. The monolith (Small / Shippable violation)
**Symptom:** One giant model / explore with 50 joined tables, built over months. **Fix:** the
**PowerPoint Slide Rule** — 3–5 core concepts per model; split into composable models sharing bases
(`extends` / refinements), one project per domain; ship each as an MVDP in weeks; shared concepts come
from a hub, not a copy.

## 9. "The dashboards still render" as proof
**Symptom:** Treating a green dashboard as evidence the numbers are right. **Why it's wrong:** rendering
tests plumbing, not definitional correctness. **Fix:** **data tests** asserting known-good values against
ground truth, plus LookML/SQL validation, run in CI on every PR.

## 10. Letting the model answer what it doesn't know (AI)
**Symptom:** Bolting a text-to-SQL agent onto the raw schema, or letting the semantic surface fall back
to free-form SQL when a question isn't modeled. **Why it's wrong:** it produces confident wrong answers
on exactly the questions the model was meant to protect. **Fix:** the business-facing AI surface answers
**only modeled fields** and **refuses** the rest ("that isn't modeled yet"), with a promotion path to
add it. Exploratory / un-curated data belongs to a separate builder's surface for technical users who
can verify the SQL — not to the governed business surface.
