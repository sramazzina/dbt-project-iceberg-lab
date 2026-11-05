-- Incremental model: an example of the MERGE pattern on Iceberg.
-- The first run creates the table. The next runs select only the orders that are not older
-- than the most recent order in the table, and merge them on order_id
-- (MERGE INTO ... WHEN MATCHED UPDATE ... WHEN NOT MATCHED INSERT).
{{
    config(
        materialized='incremental',
        incremental_strategy='merge',
        unique_key='order_id'
    )
}}

select
    order_id,
    customer_id,
    order_date,
    order_status,
    order_amount,
    current_timestamp() as loaded_at
from {{ ref('stg_orders') }}

{% if is_incremental() %}
where order_date >= (select max(order_date) from {{ this }})
{% endif %}
