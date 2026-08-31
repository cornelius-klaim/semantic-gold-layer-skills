# Semantic Gold Layer Review Checklist

Run every LookML change against this (Appendix B of the book). **Must** items are blocking — if one
fails, the change is not done. **Should** items are strong defaults; skip only with a reason.

## 1. Singular — every concept defined exactly once
- [ ] **Must:** Each metric is defined in exactly one place. No two measures compute the same business quantity.
- [ ] **Must:** Combined metrics (AOV, margin %) are built *by reference* (`type: number` over other measures), not by re-writing the aggregation.
- [ ] **Should:** No aggregation expression (a `SUM(...)`) appears more than once across the project.
- [ ] **Should:** Derived tables use native `explore_source` (referencing certified measures) rather than re-implementing logic in raw SQL.
- [ ] **Should:** Config that could scatter (connection name, fiscal calendar) is defined once (constants / model settings).

## 2. Grain-correct — aggregation is always right
- [ ] **Must:** Every view declares a `primary_key`.
- [ ] **Must:** Every join declares a `relationship`, and it is *correct* — verify the real cardinality; do not default to `many_to_one` blindly.
- [ ] **Must:** Measures stay correct across every fan-out (`one_to_many` / `many_to_many`) join in scope (symmetric aggregates engage; they require the primary keys above).
- [ ] **Should:** No hand-rolled `type: number` measure reaches around the model to write a raw `SUM()` that bypasses symmetric aggregation.

## 3. Governed — meaning is owned and certified
- [ ] **Must:** The change is a reviewable commit/PR, not an untracked edit in production.
- [ ] **Must:** A change to a *certified* metric's definition is approved by that metric's steward.
- [ ] **Should:** Every certified metric names its owner and certification status (in its `description`).
- [ ] **Should:** Experimental / in-review metrics are distinguishable from certified ones.

## 4. Secure — access rules live in the model
- [ ] **Must:** Row-level and object-level access is enforced *in the model* (`access_filter`, `access_grant`, `required_access_grants`).
- [ ] **Must:** Access rules **fail closed** — a missing/empty user attribute yields *no rows*, never all rows.
- [ ] **Must:** An AI / API / embed consumer inherits the user's row-level permissions automatically.
- [ ] **Should:** For embedded multi-tenant use, tenant isolation is driven by a *signed* user attribute the client cannot forge.
- [ ] **Should:** Content access and data access are both set deliberately (not conflated).

## 5. Discoverable — a consumer can find and understand it
- [ ] **Must:** Every exposed field has a human `label` and a plain-language `description`.
- [ ] **Must:** Technical / plumbing fields (surrogate keys, helper dimensions) are `hidden`.
- [ ] **Should:** Fields are organized with `group_label` so a newcomer navigates without tribal knowledge.
- [ ] **Should:** Descriptions are specific enough that a machine could map a natural-language term to the field.
- [ ] **Should:** The explore exposes the business's vocabulary and *only* that — no haystack of internal columns.

## 6. Testable — correctness can be verified
- [ ] **Must:** The model passes LookML validation.
- [ ] **Should:** Key metrics have data tests asserting known-good values against ground truth.
- [ ] **Should:** Validation and data tests run in CI on every pull request.
- [ ] **Should:** "The dashboards still render" is *not* accepted as evidence of definitional correctness.

## 7. Small — the PowerPoint Slide Rule
- [ ] **Should:** This model holds to roughly 3–5 core concepts.
- [ ] **Should:** If larger, it is split into composable smaller models sharing bases.
- [ ] **Should:** An explore exposes a focused, comprehensible neighborhood, not every joined table.

## 8. Shippable — the Minimum Viable Data Product
- [ ] **Should:** This model completely and correctly answers a specific, current business question.
- [ ] **Should:** It can ship in weeks as a standalone MVDP, not as part of a months-long monolith.
- [ ] **Should:** It is built on shared bases (`extends` / refinements) so it composes rather than duplicating.
- [ ] **Should:** It lives in the project of the *domain* that owns it; shared concepts come from the hub, not a copy.
- [ ] **Should:** It is a *data product* — discoverable, addressable, described, certified, owned, access-scoped.

---

## The one-line version

If you remember nothing else, ask three questions of any change:

1. **Is this concept defined exactly once, and referenced everywhere else?** (Singular)
2. **Are the primary keys and relationships right, so the numbers survive joins?** (Grain-correct)
3. **Does access fail closed, in the model, for every consumer including the AI?** (Secure)

Those three defend against a model that is *usable but wrong* or *leaks data* — the failures that destroy
trust fastest. The rest of the checklist defends against a model that is correct but unusable.
