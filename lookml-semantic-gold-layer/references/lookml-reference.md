# LookML Quick Reference

Condensed from Appendix A of *The Semantic Gold Layer*, verified against Google Looker documentation
(`cloud.google.com/looker/docs`). Not exhaustive — consult the official reference for the full parameter
catalog. Every pattern below is chosen because it is load-bearing for a correct, governed model.

## Project files

| File | Purpose |
|---|---|
| `*.model.lkml` | One `connection` + `explore` definitions; `include`s views |
| `*.view.lkml` | One `view` = one table; dimensions, measures, filters, parameters |
| `*.explore.lkml` | Optional home for `explore` definitions |
| `*.dashboard.lookml` | Code-defined dashboards |
| `manifest.lkml` | One per project (root): `project_name`, dependencies, constants, `application`, `visualization` |

## Model file

```lookml
connection: "@{connection_name}"        # or a literal "warehouse_name"
include: "/views/*.view.lkml"
include: "/explores/*.explore.lkml"
label: "Project Label"
week_start_day: monday
fiscal_month_offset: 0
datagroup: my_datagroup { sql_trigger: SELECT MAX(loaded_at) FROM refined.t ;; max_cache_age: "24 hours" }
```

## SQL reference operators (inside `sql:` blocks, terminated by `;;`)

| Operator | Meaning |
|---|---|
| `${TABLE}` | This view's underlying table |
| `${field_name}` | Another field's SQL expression, same view |
| `${other_view.field}` | A field in another view |
| `${EXTENDED}` | (in an extending object) the parent's SQL |

## Dimensions

```lookml
dimension: id {
  primary_key: yes          # REQUIRED for correct joins / symmetric aggregates
  type: number
  sql: ${TABLE}.id ;;
  hidden: yes
}
dimension: name {
  type: string              # string(default) number yesno date date_time time tier
  sql: ${TABLE}.name ;;     #   duration location zipcode distance unquoted
  label: "Name"
  description: "Plain-language meaning — also the AI's dictionary."
  group_label: "Attributes"
  value_format_name: usd    # decimal_0/1/2 usd usd_0 gbp eur percent_0/1/2 id
}
dimension: tier {
  type: tier
  tiers: [0, 25, 50, 100]
  style: integer            # classic | interval | integer | relational
  sql: ${price} ;;
}
```

## Dimension groups (time)

```lookml
dimension_group: created {
  type: time
  timeframes: [raw, time, date, week, month, quarter, year, day_of_week, hour_of_day]
  datatype: timestamp       # epoch | timestamp | datetime | date | yyyymmdd
  convert_tz: yes
  sql: ${TABLE}.created_at ;;
}
# generates created_date, created_month, ... ; reference ${created_date}, NOT ${created}

dimension_group: since_signup {
  type: duration
  intervals: [day, week, month, year]
  sql_start: ${TABLE}.signup_ts ;;
  sql_end: CURRENT_TIMESTAMP ;;
}
```

## Measures

```lookml
measure: total_revenue {
  type: sum                 # count count_distinct sum sum_distinct average min max
  sql: ${quantity} * ${unit_price} ;;   # median percentile number string yesno list
  filters: [status: "shipped,delivered"]#   running_total percent_of_total ...
  value_format_name: usd
  label: "Total Revenue"
  description: "Certified by Finance. Owner: finance-analytics."
}
measure: order_count { type: count_distinct  sql: ${order_id} ;; }
measure: aov {                                  # COMBINE measures via type: number
  type: number
  sql: ${total_revenue} / NULLIF(${order_count}, 0) ;;
  value_format_name: usd
}
# RULE: aggregate-type measures (sum/count/...) may NOT reference other measures. Use type: number.
```

## Explores and joins

```lookml
explore: order_items {
  label: "Sales Analysis"
  join: orders {
    type: left_outer        # left_outer(default) inner full_outer cross
    relationship: many_to_one   # many_to_one(default) one_to_one one_to_many many_to_many
    sql_on: ${order_items.order_id} = ${orders.order_id} ;;
    view_label: "Order"
    fields: [orders.ship_region, orders.order_date]   # restrict exposed fields
  }
  # relationship one_to_many / many_to_many => FAN-OUT => symmetric aggregates engage
  # (require primary_key on each view; on by default)
  sql_always_where: ${order_items.status} != 'test' ;;
  always_filter: { filters: [orders.order_date: "90 days"] }
  persist_with: my_datagroup
}
```

## Derived tables and PDTs

```lookml
# SQL-based
view: v { derived_table: { sql: SELECT ... ;; datagroup_trigger: my_datagroup } }

# Native (DRY — built from existing certified model fields; PREFER THIS)
view: v {
  derived_table: {
    explore_source: order_items {
      column: customer_key { field: customers.customer_key }
      column: revenue { field: order_items.total_revenue }   # certified measure
      derived_column: first_order { sql: MIN(order_ts) ;; }
    }
    datagroup_trigger: my_datagroup
    increment_key: "order_date"     # incremental PDT
    increment_offset: 3             # rebuild last 3 periods for late data
  }
}
# Persistence: datagroup_trigger (recommended) | sql_trigger_value | interval_trigger | persist_for
```

## Caching and aggregate awareness

```lookml
datagroup: my_datagroup {
  sql_trigger: SELECT MAX(loaded_at) FROM refined.order_items ;;
  max_cache_age: "24 hours"
}
# apply: explore { persist_with: my_datagroup }   (default cache age otherwise = 1 hour)

explore: order_items {
  aggregate_table: daily_category {
    query: { dimensions: [products.category, orders.order_date]
             measures: [order_items.total_revenue, order_items.order_count] }
    materialization: { datagroup_trigger: my_datagroup }
  }
}
```

## Liquid and parameters

```lookml
parameter: grain {
  type: unquoted            # unquoted for structural switches; string/number/date for values
  allowed_value: { label: "Day" value: "day" }
  allowed_value: { label: "Month" value: "month" }
  default_value: "month"
}
dimension: dyn_date {
  sql: {% if grain._parameter_value == 'day' %} ${order_date}
       {% elsif grain._parameter_value == 'month' %} ${order_month} {% endif %} ;;
}
# templated filter (into derived-table SQL):
#   WHERE {% condition region_filter %} ship_region {% endcondition %}
# user attribute:  {{ _user_attributes['allowed_region'] }}
# in html/link:    {{ value }}  {{ rendered_value }}  {{ linked_value }}
```

## Reuse

```lookml
explore: base { extension: required  view_name: order_items  join: orders {...} }
explore: concrete { extends: [base]  always_filter: { filters: [...] } }   # extending wins conflicts

include: "/views/base/order_items.view.lkml"  # REQUIRED in a refinement file — and in any explore file
view: +order_items { measure: new_metric {...}  final: yes }   # refine in place; last wins
```
**Cross-file `include` rule (the #1 layered-LookML footgun):** a refinement file (`view: +X`) and every
*explore* file must `include:` the base view file(s) they reference — the **model's glob include is not
enough** (Looker resolves each file against its own includes). Missing it → *"Could not find a view named
X to extend, possible missing include in view file"* / *"Explore name must match a view name"* even though
the view exists. See the layered-structure section of `model-best-practices.md`.

## Governance

```lookml
# model level
access_grant: can_view_financials { user_attribute: department  allowed_values: ["finance","executive"] }

# field level
measure: margin { required_access_grants: [can_view_financials] ... }

# explore level — row-level security (FAIL CLOSED)
explore: order_items {
  access_filter: { field: orders.ship_region  user_attribute: allowed_region }   # preferred, per-user
  sql_always_where:                                                              # for complex logic
    {% if _user_attributes['allowed_region'] == '' %} 1=0
    {% else %} ${orders.ship_region} = '{{ _user_attributes['allowed_region'] }}' {% endif %} ;;
}
```

## Data test (Testable)

```lookml
test: revenue_matches_known_good {
  explore_source: order_items {
    column: total_revenue {}
    filters: [orders.order_date: "2024-01"]
  }
  assert: jan_revenue_is_correct { expression: ${order_items.total_revenue} = 152340.00 ;; }
}
```
