-- Staging model: one row for each order of the seed, with clean column names and types.
select
    cast(order_id as int) as order_id,
    cast(customer_id as int) as customer_id,
    cast(order_date as date) as order_date,
    lower(trim(status)) as order_status,
    cast(amount as decimal(10, 2)) as order_amount
from {{ ref('sample_orders') }}
