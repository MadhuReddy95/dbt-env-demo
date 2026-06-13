select order_id, amount, status
from {{ source('raw', 'raw_orders') }}
