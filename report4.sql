SELECT 
    SUM(
        CASE 
            WHEN bt.txn_direction = 'R' THEN -1
            WHEN btt.code = 'purchase' AND bt.txn_direction NOT IN ('A', 'R') THEN 1
            ELSE 0
        END
    ) AS txn_count,
    SUM(
        CASE 
            WHEN btt.code = 'refund' OR bt.txn_direction IN ('A', 'R') THEN -line.quantity
            WHEN btt.code = 'purchase' THEN line.quantity
            ELSE 0
        END
    ) AS total_quantity,
    SUM(
        CASE 
            WHEN btt.code = 'refund' OR bt.txn_direction IN ('A', 'R') THEN -line."receiverBillingAmount"
            WHEN btt.code = 'purchase' THEN line."receiverBillingAmount"
            ELSE 0.0
        END
    ) AS total_amount
FROM bo_txn bt
JOIN bo_txn_type btt 
    ON bt.txn_type_id = btt.id
JOIN bo_txn_receipt btr 
    ON btr.id = bt.id
CROSS JOIN LATERAL jsonb_to_recordset((btr.receipt_data::jsonb -> 'positions')) AS line (
    "goodsItemId" NUMERIC,
    "quantity" NUMERIC,
    "receiverBillingAmount" NUMERIC
)
JOIN gds_goods_item ggi 
    ON ggi.id = line."goodsItemId"
JOIN gds_goods_group ggg 
    ON ggi.goods_group_id = ggg.id
JOIN gds_goods_group pgg 
    ON ggg.parent_group_id = pgg.id 
   AND pgg.code = 'FUEL'
WHERE bt.txn_date >= TO_TIMESTAMP($P{DATE_FROM}, 'YYYYMMDDHH24MISS')
  AND bt.txn_date <= TO_TIMESTAMP($P{DATE_TO}, 'YYYYMMDDHH24MISS')
  AND ($P{PROD} IS NULL OR ggi.code = $P{PROD});
