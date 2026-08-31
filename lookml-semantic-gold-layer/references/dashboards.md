# Writing LookML Dashboards

A LookML dashboard (`*.dashboard.lookml`) is a **coded, reviewed, version-controlled view onto the
Semantic Gold Layer**. Its governing rule, from Chapter 25 of the book:

> **A dashboard holds zero business logic.** Every tile *references* certified measures and dimensions
> from the governed model; it never redefines them. Filters, row-level security, and definitions all
> flow through from the model, so one dashboard file — opened by three regional managers — shows each of
> them only their own region's numbers automatically, with no per-user logic anywhere in the file.

If you find yourself writing a table calculation or a tile-level filter that *creates* a metric or a
segment, stop: push that logic down into the model as a certified field (see `anti-patterns.md` #6).

Syntax below is verified against Google Looker documentation (`cloud.google.com/looker/docs`, 2025–2026).

## File shape

```lookml
# dashboards/executive_overview.dashboard.lookml
- dashboard: executive_overview
  title: "Executive Overview"
  layout: newspaper                 # newspaper | grid | static | tile  (tabs REQUIRE newspaper)
  preferred_viewer: dashboards-next # the modern (and now only) viewer

  filters: [ ... ]                  # shared, model-constrained filters
  elements: [ ... ]                 # tiles, each referencing a model/explore/fields
```

## Dashboard-level filters

```lookml
  filters:
    - name: date_range
      title: "Date Range"
      type: date_filter             # date_filter | field_filter | number_filter | string_filter
      default_value: "last 90 days"
    - name: region
      title: "Region"
      type: field_filter            # field_filter constrains to a model field's values
      model: northwind
      explore: order_items
      field: orders.ship_region
      # required, allow_multiple_values, and value-constraints are also available
```

Wire each filter to a tile with a `listen:` block on the element (below). A `field_filter` bound to a
governed field means the filter's allowed values come from the model — the business vocabulary, not free
text.

## Elements (tiles)

```lookml
  elements:
    - name: revenue_trend
      title: "Revenue Trend"
      type: looker_line             # see "Common visualization types" below
      model: northwind
      explore: order_items
      dimensions: [orders.order_month]
      measures: [order_items.total_revenue]   # a CERTIFIED measure — referenced, never redefined
      sorts: [orders.order_month desc]
      limit: 500
      listen:                       # connect shared filters to THIS tile's query
        date_range: orders.order_date
        region: orders.ship_region
      # newspaper positioning (24-column grid):
      row: 0
      col: 0
      width: 12
      height: 6
```

## Tabs (modern dashboards)

Tabs group elements into switchable views. **Requirements:** the dashboard must use
`layout: newspaper`; every element must declare which tab it belongs to via `tab_name`. Filters are
dashboard-level (shown on a tab only if a tile on that tab listens to them).

```lookml
- dashboard: sales_overview
  title: "Sales Overview"
  layout: newspaper                 # REQUIRED for tabs
  preferred_viewer: dashboards-next

  # Define the tabs (order here = tab order left-to-right)
  tabs:
    - name: overview
      label: "Overview"
    - name: detail
      label: "Detail"

  filters:
    - name: date_range
      title: "Date Range"
      type: date_filter
      default_value: "last 90 days"

  elements:
    - name: total_revenue_kpi
      title: "Total Revenue"
      type: single_value
      model: northwind
      explore: order_items
      measures: [order_items.total_revenue]
      listen: { date_range: orders.order_date }
      tab_name: overview            # <-- assigns this tile to the Overview tab
      row: 0
      col: 0
      width: 6
      height: 4

    - name: revenue_by_customer
      title: "Revenue by Customer"
      type: looker_grid
      model: northwind
      explore: order_items
      dimensions: [customers.name]
      measures: [order_items.total_revenue, order_items.order_count]
      listen: { date_range: orders.order_date }
      tab_name: detail              # <-- assigns this tile to the Detail tab
      row: 0
      col: 0
      width: 24
      height: 8
```

Notes on tabs:
- `tab_name` **must be specified on every element** once `tabs:` is present.
- Tabs work only with the `newspaper` layout method.
- (On Looker 26.8+, tab usage is observable via the Dashboard Tabs metrics in System Activity.)

## Layout methods

| `layout:` | Behavior |
|---|---|
| `newspaper` | 24-column responsive grid; position with `row`/`col`/`width`/`height`. **Required for tabs.** |
| `grid` | Dynamic widths based on rows. |
| `static` | Manual pixel positioning with `top`/`left`. |
| `tile` | Width follows the browser. |

## Common visualization types (`type:` on an element)

`single_value`, `looker_line`, `looker_area`, `looker_column`, `looker_bar`, `looker_pie`,
`looker_scatter`, `looker_grid` (table), `table` (legacy), `looker_map`, `looker_google_map`,
`looker_geo_choropleth`, `looker_geo_coordinates`, `looker_funnel`, `looker_timeline`, `looker_boxplot`,
`looker_wordcloud`, `text` (markdown tile). Custom/marketplace viz use their manifest id.

**Don't stop at the basic four.** Every dashboard should include *several* of the richer types, matched to
the question — they're what makes a board interesting rather than a grid of bars:
- **Geography** → `looker_geo_choropleth` (filled map by region/state) or `looker_map`/`looker_geo_coordinates`
  (points from lat/long). Use it on any domain with a state/region/coordinate dimension.
- **Two-way comparison** → a **pivoted** grouped/stacked `looker_column`/`looker_area` (set `pivots:` to a
  second dimension) — e.g. revenue by month **pivoted by** category.
- **Relationship between two measures** → `looker_scatter` (e.g. avg price vs. margin %, sized by volume).
- **Ordered funnel** → `looker_funnel` for step counts (page_view → add_to_cart → checkout → purchase).
- **Detail with emphasis** → `looker_grid` with **conditional formatting / data bars** so the table itself
  encodes magnitude.
- **Distribution / density** → `looker_boxplot`, or a dimension×time **heatmap** built as a pivoted grid.
The `vis_config` for these carries the type plus its options (series colors, `show_value_labels`,
`map_plot_mode`, `pivots`, conditional-formatting rules); build it as the tile's `vis_config` JSON.

## Other capabilities (governed presentation, still zero logic)

- **Cross-filtering:** clicking a data point in one tile filters the others; enabled per dashboard (and
  allowed per instance). It re-scopes queries through the model — it does not create new metrics.
- **Conditional formatting / series colors** live on the element as presentation parameters
  (e.g. table `conditional_formatting`, `series_colors`) — styling, never definition.
- **`text` tiles** carry markdown headers/notes.
- **Row-level security flows through automatically:** because every tile queries the governed explore,
  the model's `access_filter` scopes each tile per viewer — no per-user logic in the dashboard file.

## Theming (configured OUTSIDE LookML — do not look for a `theme:` param)

**There is no `theme:` parameter for a LookML dashboard.** Visual style — colors, fonts, tile borders,
backgrounds, corner radius, the corporate look — is **not** expressed in `*.dashboard.lookml`. The LookML
file owns *layout and content* (which tile, what viz, which filters it listens to); *style* is applied at
the presentation layer:

- **Themes** are created/managed in **Admin → Platform → Themes** (UI) or via the **Theme API**
  (`all_themes`, `theme`, `default_theme`, `ThemeSettings`). A theme controls key/text/background color,
  font family + font source, color collection, and tile styling (title/text/background color, box shadow,
  row/column gap, border radius, margins, title font size).
- **Applied** three ways: the **instance default**, **per-dashboard** via the dashboard's **Style** panel
  (Theme field), or — for embeds — the **`theme` URL parameter** (`&theme=MyBrand`).
- **Internal Dashboard Theming** (Public Preview, Looker ~2026) extends themes from embed-only to
  dashboards viewed *inside* Looker. Admin enables the preview feature; requires the Admin role or the
  `manage_internal_themes` permission; the Themes page gains **Internal** and **Embedded** tabs. Also
  carries into PDF downloads.
- **Legacy exception:** an `embed_style` block *can* appear inside a LookML dashboard with a few settings
  (`background_color`, `title_color`, `tile_background_color`, `tile_text_color`, `show_title`,
  `show_filters_bar`) for embed contexts. Treat it as legacy — **prefer themes**.

Why this matters for the method: styling is presentation, not definition — the same separation as a
certified metric, one level up. Define the look once (a theme), reference it everywhere, never hand-style
per tile (beyond content-driven `conditional_formatting`/`series_colors`). So: if asked to "theme" or
"brand" a dashboard, point to Admin Themes / the Theme API — **do not** invent LookML for it.

## Design principles (a governed dashboard still has to be readable)

Zero logic is necessary, not sufficient. Apply these when building or reviewing:

- **One dashboard, one question, one audience** (the *Small* property applied to presentation). An
  executive overview and an operational drill-down are two dashboards, not one long scroll.
- **Inverted pyramid:** the number that answers the dashboard's question goes **top-left**; supporting
  detail below/right. Most readers stop after the first screen.
- **Tabs for progressive disclosure:** an *Overview* tab (headline KPIs + trend), a *Detail*/*Diagnostics*
  tab for depth — instead of a 30-tile monolith.
- **Constrain choices:** a few shared `field_filter`s with sensible defaults; ~8–12 tiles; one grain per
  tile (never mix per-order and per-line in one glance).
- **Labels for newcomers, certified fields only**, and **performance is a design property** — lean on
  datagroup caching / aggregate awareness so the board actually loads.

## Content organization (folders, coverage, boards)

*Where* dashboards live is part of the design. Grounded best practice (Looker docs + community consensus):

- **Folders by DATA DOMAIN / subject area, not by team.** Org charts churn; data domains (commerce,
  mobility, claims) are stable — folder-by-team rots, folder-by-domain survives reorgs.
- **Coverage floor: ≥1 dashboard per explore.** Every exposed explore gets at least one curated dashboard
  so no governed surface is a dead end. It is a *floor*, not a 1:1 rule — a busy explore may warrant two
  (exec + operational, different audiences); a dashboard still answers one question for one audience, never
  a field-dump of the whole explore.
- **One executive summary above all domains** — a single cross-domain scorecard (5–7 headline KPIs, one per
  domain) that links down. Top-down hierarchy: company summary → domain overview → per-explore detail.
- **Boards** as a navigation layer *over* folders (personal / team / department front doors) — discovery
  shouldn't depend on the folder path.
- **Access by group, on the folder** (fail closed); the exec summary is shared with all.
- **Scale with hub-and-spoke** — a shared hub of certified models feeding per-domain spokes, each its own
  folder + steward.

Canonical tree:
```
Shared/
├── Executive Summary/        # cross-domain scorecard (5–7 KPIs, links down)
├── <Domain A>/               # e.g. Commerce
│   ├── Overview              # domain KPIs
│   ├── <Explore 1>/          # ≥1 dashboard per explore, audience-driven
│   └── <Explore 2>/
└── <Domain B>/               # e.g. Mobility …
```

Build via API: `create_folder(WriteFolder(name, parent_id))` for the tree (nest for subfolders), then
place each dashboard with `folder_id`. **Folders are content objects — no model deploy needed to create
them** (the dashboards inside still need their model in production to render). See
`live-looker-checklist.md`.

## Rich, sectioned dashboards — the default build target (≥20 visualizations)

A dashboard with five single-value tiles is a stub, not a deliverable. Every dashboard you build should be
**rich and sectioned**: at least **20 visualization tiles**, organized into labelled bands with **heading +
subheading text tiles** so it reads top-to-bottom. (This is compatible with "one question, one audience" —
the bands *are* the progressive disclosure; use tabs to split if it gets long. The older "~8–12 tiles"
note is the floor for a single focused tab, not a ceiling for the whole board.)

**The section pattern that works** (adapt per domain):
1. **Title band** — a text tile: dashboard title + one-line subtitle (grain, source, window).
2. **Headline metrics** — text heading, then a row of **single_value** KPI tiles (aim 6–10) from the
   certified measures. Headline number top-left.
3. **Trends over time** — text heading, then `looker_line`/`looker_area` by month/week + `looker_column`
   by **day-of-week** and **hour-of-day** for seasonality. (Skip for a snapshot with no time spine —
   substitute a geography/segment band instead.)
4. **Breakdowns** — text heading, then `looker_bar`/`looker_column`/`looker_pie` of the primary measure by
   **each meaningful dimension**, plus a few secondary-measure and pivoted variants.
5. **Detail** — text heading, then a `looker_grid` table (dimension × several measures).

**Vary the visualization types** — single_value · looker_line · looker_area · looker_column · looker_bar ·
looker_pie · looker_grid · looker_map (where geo exists) — matched to the question, not for decoration.

**Building it via the API** (what actually works headlessly):
- **Heading/subheading tiles are `type: "text"` elements** with `title_text` (heading) + `subtitle_text`
  (subheading) — no query. Vis tiles are `type: "vis"` with a `query_id` (`create_query` first).
- **Lay it out on ONE `newspaper` layout**: create the dashboard, create every element, then reuse the
  single auto-created layout (delete any extra empty layout — see the empty-tab trap) and position each
  component with `update_dashboard_layout_component(row/column/width/height)` on a 24-column grid
  (KPI ≈ w4 h3 six-across; charts ≈ w12 h7–8 two-across; text bands w24 h1–2; table w24 h9).
- **Verify each field exists before you build 200 tiles** — timeframes vary by view (e.g. a
  `dimension_group` without `day_of_week`/`hour_of_day`). A quick `run_inline_query` per risky field, and
  **wrap each tile's creation in try/except so one missing field skips that tile, not the whole dashboard.**
- Set `value_format`, `sorts`, and `limit` per tile so it renders correctly with no post-editing.
- The **cross-domain executive summary is rich too**: a KPI *and* a signature chart per domain (≥20 tiles),
  each tile pointing at its own model (`WriteQuery.model` per tile).

## Checklist for a dashboard change

- [ ] Every tile references certified model fields; **no** table calc or tile filter redefines a metric.
- [ ] Shared filters are `field_filter`s bound to governed fields (business vocabulary), and each tile
      `listen`s to them.
- [ ] If tabbed: `layout: newspaper`, `tabs:` defined, and **every** element has a `tab_name`.
- [ ] Row-level security is inherited from the explore (not re-implemented per tile).
- [ ] Readable: headline number top-left, one grain per tile.
- [ ] **Rich & sectioned: ≥20 visualization tiles**, organized into labelled bands with heading +
      subheading **text tiles**, and a **variety** of viz types (KPIs, trends, breakdowns, a detail table).
- [ ] No styling smuggled into LookML — any theming/branding is a **theme** (Admin/API), not a `theme:` param.
- [ ] The file is a reviewable commit — the dashboard is a *governed view*, holding no meaning of its own.
