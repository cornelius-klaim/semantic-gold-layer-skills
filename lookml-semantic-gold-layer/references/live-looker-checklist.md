# Live Looker — build, validate & render checklist (API/SDK)

Hard-won operational checks for when you **connect to a real Looker instance** to introspect a warehouse,
build a model, validate it, and render dashboards programmatically (Looker SDK / API). Read this before
driving Looker headlessly — each item below is a wall that has cost real time. Do them in order.

## Introspection — read any warehouse through Looker (no separate DB creds)

Use Looker's **SQL Runner API** against an existing connection to profile *any* dataset the connection's
service account can read — including cross-project public data (`bigquery-public-data.*`):
```python
sq  = sdk.create_sql_query(models.SqlQueryCreate(connection_name="<conn>", sql=SQL))
rows = json.loads(sdk.run_sql_query(sq.slug, result_format="json"))
```
- **Enumerate** with `INFORMATION_SCHEMA` / `__TABLES__`; **profile** grain, keys, cardinality, status
  distributions, min/max time — all through the same connection.
- **BigQuery reserved words break aliases.** `SELECT COUNT(*) AS rows` → *"Unexpected keyword ROWS"*.
  Never alias to `rows`, `order`, `groups`, `hash`, etc. — pick `n_rows`, quote identifiers.
- A connection can read **public datasets in another project** as long as its SA has `bigquery.jobs.create`
  in its own project (it does) — public data is world-readable, so no extra grants.

## Building a NEW model — the two collisions that 404 you

1. **View names are PROJECT-GLOBAL.** Two views with the same `view:` name *anywhere* in the project (even
   in different folders or different models) make the name unresolvable — you get *"Explore name must match
   a view name"* and *"Could not find a field named X"* on a file that looks correct. **Fix:** give a new/
   second model's views unique names (prefix, e.g. `tl_`), or put it in a **separate project**. Verify with
   a project-wide grep for duplicate `view:` names before pushing.
2. **A `.model.lkml` file is not a usable model until the model OBJECT is registered.** Dropping a model
   file in the repo is not enough — `all_lookml_models` won't list it and `lookml_model_explore(...)` /
   `run_inline_query(model=...)` fail with **"<model> Not Found"**. Register it:
   ```python
   sdk.create_lookml_model(models.WriteLookmlModel(
       name="<model>", project_name="<project>", allowed_db_connection_names=["<conn>"]))
   ```
   (Re-running create on an existing model raises *"Validation Failed"* — harmless; catch and continue.)

## Includes — the cross-file rule that caused a multi-day goose chase

If a **layered** project (separate `views/base/`, `views/logic/` refinements, `explores/` files) reports
*"Could not find a view named X to extend, possible missing include in view file"* or *"Explore name must
match a view name"* — the view file exists and the model globs it, yet it "won't load" — the cause is
**almost always a missing cross-file `include`**, NOT the folder name, subfolders, or API-vs-IDE project.
**Every refinement file (`view: +X`) and every explore file must `include:` the base view file(s) it
references, directly.** The model's glob include does not propagate to sibling files. (Details +
examples: `model-best-practices.md`.) This compiles layered subfolders cleanly on any project. Do NOT
"fix" it by collapsing to a self-contained single file — that just hides the missing include. Always
`validate_project` → **0 errors** before building dashboards.

## Rendering — the production requirement

**`create_dashboard_render_task` renders the PRODUCTION model, not your dev branch.** A dashboard on a
dev-only model fails with *"query failed: Model Not Found"* even though `run_inline_query` works in your dev
session. To render you must have the model **deployed to production**:
```python
sdk.deploy_ref_to_production(project_id="<project>", branch="<branch>")   # ⚠ changes production
```
- **Know your project's deploy model — it may PUSH your dev branch onto `main`.** On a basic git setup
  (bare/GitHub, `pull_request_mode: off`), `deploy_ref_to_production` 404s and only `deploy_to_production`
  works — and it **pushes your currently-checked-out dev branch to the remote production branch (`main`)**
  before deploying. That means every `deploy_to_production` you run while a demo branch is checked out
  silently rewrites `main` with your throwaway commits. Before deploying: check
  `project(...).git_production_branch_name` and be aware whatever is in your dev workspace becomes `main`.
  To restore afterward: force-push `main` back to its pre-session SHA
  (`gh api -X PATCH .../git/refs/heads/main -f sha=<FULL40> -F force=true` — needs the **full** 40-char
  SHA), reset dev to the restored `main`, `deploy_to_production` again (now a no-op that cleans production),
  then `delete_lookml_model`. Verify: the demo model no longer queries in production and the real model(s)
  still do.
- Deploying a branch deploys the **whole project at that ref** — other models on the project move too.
  Confirm the branch = `main + your additions` so nothing else regresses.
- **Production deploy is a consequential, gated action.** Get explicit user consent (the harness will block
  it in auto mode otherwise), and treat it as *deploy → render → restore*: redeploy `main`
  (`deploy_ref_to_production(project_id, branch="main")`) and `delete_lookml_model(<model>)` to return the
  instance to its original state.
- User-defined dashboards created via the API **do** render once their model is in production (that's the
  reliable path used for book/demo figures) — no need to deploy LookML *dashboard* objects.

## Non-destructive workflow (the pattern that works)

1. Push model to a **throwaway branch** of the project's git repo.
2. `update_session(workspace_id="dev")` → `update_git_branch(name=<branch>)` → `reset_project_to_remote`.
3. `create_lookml_model(...)` if it's a new model · `validate_project` → **0 errors**.
4. Smoke-test measures with `run_inline_query` in **dev** (proves fields resolve before any deploy).
5. Only if rendering is needed and **consented**: `deploy_ref_to_production(branch)` → build user-defined
   dashboards via API → `create_dashboard_render_task` → `render_task` (poll) → `render_task_results`.
6. **Clean up:** delete demo dashboards, `deploy_ref_to_production(branch="main")`, `delete_lookml_model`,
   delete the throwaway branch (Looker `delete_git_branch` also removes the remote branch), set dev back to
   `main`. Verify only `main` (+ standing personal dev branch) remain.

## Building dashboards via API — the empty-tab trap

**Do NOT call `create_dashboard_layout` when building a dashboard via the API.** `create_dashboard` (or
adding the first element) already auto-creates a `newspaper` layout, and your elements attach to it. A
second `create_dashboard_layout` adds an **empty, `active` layout** — and in dashboards-next each layout is
a **tab**, so you get an empty, *unnamed* tab next to your real content (the real layout ends up
`active: false`). Instead: create the dashboard, create the elements, then **reuse the auto-created
layout** — fetch `dashboard_layouts(id,active,dashboard_layout_components(...))`, pick the one **with
components**, `update_dashboard_layout(type="newspaper", active=True)`, **delete any other (empty)
layouts**, then position components on it. Verify: a correct single-view dashboard has exactly **1 layout**
(and shows no tab bar). `layouts=1` is the check.

## Rendering polish (for figures)

- Render at ~1560px wide; trim the *"Generated by Looker on <date>"* footer (bottom ~58px) and trailing
  whitespace with PIL for a clean book/report figure.
- Value formats: `$#,##0` on money KPIs, `#,##0` on counts, `percent_1` on ratios — set per measure so the
  render is correct without post-editing.
- A single-value tile with a dimension that has **one distinct value** renders as one bar — check
  cardinality (`APPROX_COUNT_DISTINCT`) before choosing a breakdown dimension.

## Dashboard tabs via API (and the empty-tab bug)

- **Empty/unnamed tab bug:** `create_dashboard` auto-makes a default layout; if you then call
  `create_dashboard_layout(...)`, you end up with **two layouts → two tabs, both unnamed** (`tabs: - name:
  '' label: ''` in the generated LookML). Fix: keep the layout that has the components, `delete_dashboard_
  layout(...)` the empty one(s), and `update_dashboard_layout(active=True)` on the keeper → single layout,
  no tab bar.
- **Proper NAMED tabs (a tab = a `dashboard_layout` whose `label` is the tab name):** there is **no**
  `create_dashboard_layout_component`; a component is auto-created for an element in the **currently active
  layout**. So to place tiles on the right tab: create the labelled layouts (`WriteDashboardLayout(type:
  newspaper, label: "Sales")`, etc.), delete the unlabelled default, then for each tab **set its layout
  active** (`update_dashboard_layout(active=True)` on it, `False` on the others) BEFORE creating that tab's
  elements; position each with `update_dashboard_layout_component(row/column/width/height)`. Leave the tab
  you want shown first active at the end.
- **Get canonical LookML from any built/UI dashboard:** `sdk.dashboard_lookml(dashboard_id)` returns the
  full generated `*.dashboard.lookml` (tabs → `tabs: [{name,label}]`, elements → `tab_name:`). Drop the
  instance-specific `preferred_slug:` line and commit it as the governed dashboard file. This is the most
  reliable way to produce correct tabbed LookML.
