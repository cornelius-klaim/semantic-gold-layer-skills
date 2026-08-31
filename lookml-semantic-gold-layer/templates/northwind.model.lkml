# northwind.model.lkml — an annotated model + explore that embodies the eight properties.
# One connection, includes the views, defines a focused explore with CORRECT relationships,
# fail-closed row-level security, and cache tied to the upstream ETL.

connection: "@{connection_name}"
include: "/views/*.view.lkml"

label: "Northwind — Sales"
week_start_day: monday
fiscal_month_offset: 0                      # Singular: fiscal calendar defined once, model-wide

# --- Testable/performance: cache invalidates when the refined tables reload, never on a clock ---
datagroup: sales_default {
  sql_trigger: SELECT MAX(loaded_at) FROM refined.order_items ;;
  max_cache_age: "24 hours"
}

# --- Governed: object-level grant for sensitive fields ---
access_grant: can_view_margin {
  user_attribute: department
  allowed_values: ["finance", "executive"]
}

# --- Small: a focused explore — a few core concepts, not every joined table ---
explore: order_items {
  label: "Sales Analysis"
  description: "Line-grain sales: revenue, orders, AOV by product, customer, and time."
  persist_with: sales_default

  # Grain-correct: declare the REAL cardinality on every join (verify it; do not guess).
  # orders is many_to_one from the line grain; customers is many_to_one from orders.
  join: orders {
    type: left_outer
    relationship: many_to_one
    sql_on: ${order_items.order_id} = ${orders.order_id} ;;
    view_label: "Order"
  }
  join: customers {
    type: left_outer
    relationship: many_to_one
    sql_on: ${orders.customer_id} = ${customers.customer_id} ;;
    view_label: "Customer"
  }
  # NOTE ON FAN-OUT: if you join a one_to_many fact here (e.g. returns keyed by a compound key),
  # set relationship: one_to_many and rely on symmetric aggregates (primary_key on every view) —
  # a wrong relationship silently multiplies revenue. Never sum an order-grain fee across lines.

  # --- Secure: row-level security that FAILS CLOSED (empty attribute => no rows) ---
  access_filter: {
    field: customers.region
    user_attribute: allowed_region
  }

  # sane default so an unbounded scan can't happen by accident
  always_filter: {
    filters: [orders.order_date: "90 days"]
  }
}
