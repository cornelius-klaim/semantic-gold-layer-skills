# order_items.view.lkml — an annotated view that embodies the eight properties.
# Points at the REFINED zone at its lowest (line) grain — never a pre-aggregated gold table.
# Copy and adapt; keep the primary_key, the labels/descriptions, and the type:number composition.

view: order_items {
  sql_table_name: refined.order_items ;;   # Silver / Refined Zone, lowest grain

  # --- Grain-correct: a primary key is REQUIRED so joins and symmetric aggregates are safe ---
  dimension: id {
    primary_key: yes
    type: number
    sql: ${TABLE}.order_item_id ;;
    hidden: yes                              # Discoverable: hide plumbing
  }

  dimension: order_id {
    type: number
    sql: ${TABLE}.order_id ;;
    hidden: yes                              # a foreign key — plumbing, not a business field
  }

  # --- Discoverable: every exposed field gets a label + a plain-language description ---
  dimension: status {
    type: string
    sql: ${TABLE}.status ;;
    label: "Order Item Status"
    description: "Fulfilment status of this line: placed, shipped, delivered, cancelled, returned."
    group_label: "Order Item"
  }

  dimension: quantity {
    type: number
    sql: ${TABLE}.quantity ;;
    group_label: "Order Item"
    description: "Units of the product on this order line."
  }

  dimension: unit_price {
    type: number
    sql: ${TABLE}.unit_price ;;
    value_format_name: usd
    group_label: "Order Item"
    description: "List price per unit at time of sale, before discount."
  }

  dimension: discount_rate {
    type: number
    sql: ${TABLE}.discount_rate ;;
    value_format_name: percent_1
    hidden: yes
  }

  # --- Singular + Grain-correct: revenue defined ONCE, at line grain, filtered to real sales ---
  measure: total_revenue {
    type: sum
    sql: ${quantity} * ${unit_price} * (1 - ${discount_rate}) ;;
    filters: [status: "shipped,delivered"]
    value_format_name: usd
    label: "Total Revenue"
    description: "Net revenue = qty x unit_price x (1 - discount), shipped/delivered only. Certified by Finance. Owner: finance-analytics. Status: certified."
  }

  measure: order_count {
    type: count_distinct
    sql: ${order_id} ;;                      # distinct so line fan-out does not inflate the count
    label: "Order Count"
    description: "Distinct orders that contain at least one qualifying line."
  }

  # --- Singular: combined metrics are composed with type:number OVER existing measures ---
  #     (an aggregate measure must never be re-summed; never re-write the SUM here)
  measure: average_order_value {
    type: number
    sql: ${total_revenue} / NULLIF(${order_count}, 0) ;;
    value_format_name: usd
    label: "Average Order Value"
    description: "Total Revenue / Order Count. Certified. Owner: finance-analytics."
  }
}
