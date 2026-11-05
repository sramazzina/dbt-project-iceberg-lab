-- Mart model: number of orders and total amount for each order status.
select
    order_status,
    count(*) as order_count,
    sum(order_amount) as total_amount
from {{ ref('stg_orders') }}
group by order_status
