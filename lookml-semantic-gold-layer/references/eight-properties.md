# The Eight Properties of a Good Semantic Model

The acceptance criteria for any Semantic Gold Layer, from Chapter 8 of *The Semantic Gold Layer*. A
model is not "good LookML" because it parses; it is good when it satisfies these eight properties. Each
is paired here with the LookML mechanism that realizes it.

| # | Property | The test | LookML mechanism |
|---|----------|----------|------------------|
| 1 | **Singular** | Every business concept and metric is defined **exactly once** (DRY). No metric drift. | Define each measure once; compose combined metrics with `type: number` over existing measures; native derived tables via `explore_source`; shared config in constants/datagroups. |
| 2 | **Grain-correct** | The model encodes the exact grain of every fact and the true cardinality of every relationship, so aggregation is right across joins. | `primary_key` on every view; `relationship` on every join (verified); symmetric aggregates handle fan-out. |
| 3 | **Governed** | Definitions are owned by accountable stewards, certified, and changed through a reviewable, version-tracked process. | Git PRs; steward approval for certified metrics; owner + certification status in each `description`. |
| 4 | **Secure** | Row- and object-level access rules live **in the model** and are inherited by every downstream consumer. Access **fails closed**. | `access_filter` (per-user), `access_grant` + `required_access_grants`; fail-closed `sql_always_where`. |
| 5 | **Discoverable** | Comprehensive metadata — labels, plain-language descriptions, logical groupings — makes the model navigable by a human and mappable by a machine. | `label`, `description`, `group_label`; `hidden: yes` on plumbing. |
| 6 | **Testable** | Automated assertions verify core metrics against known-good ground truth, preventing silent regressions. | LookML validation; `test:` data tests; run in CI on every PR. |
| 7 | **Small** | Each model holds ~3–5 core concepts (the "PowerPoint Slide Rule"); large domains split into composable models. | Focused explores; `extends` / refinements; one project per domain; hub-and-spoke for shared concepts. |
| 8 | **Shippable** | Delivery follows the Minimum Viable Data Product cadence: a narrow, complete, certified product that ships in weeks. | A small model that fully answers one current business question; built on shared bases; discoverable, addressable, owned. |

## The priority order when they conflict

Properties **2 (Grain-correct)** and **4 (Secure)** are the ones that produce a *wrong* or *leaked*
number — the failures that destroy trust fastest. **1 (Singular)** is what stops meaning from drifting
over time. Defend those three first (the three-question gate). Properties 5–8 defend against a model
that is correct but unusable or unmaintainable — important, but a usable-yet-wrong model is worse than a
correct-yet-plain one.

## Content vs. enforcement

Getting the *content* right (properties 1, 2, 5) is most of the value and can be reasoned about in
review. But **enforcement** — properties 4 and 6, where the model *cannot* produce a wrong or leaked
answer rather than merely being *documented* not to — is what makes the layer trustworthy for an AI
that will otherwise answer anyway. Prefer mechanisms that enforce (a `relationship` that engages
symmetric aggregates, an `access_filter` that fails closed, a `test:` that blocks the PR) over
mechanisms that merely describe (a comment, a naming convention, a wiki page).
