WITH last_txns AS (
    SELECT 
        bt.id,
        bt.txn_date,
        bt.rcvr_number,
        bt.ret_ref_number,
        bt.rcvr_agreement_id,
        bt.orig_number,
        bt.merchant_name,
        ROW_NUMBER() OVER (
            PARTITION BY bt.rcvr_accessor_id 
            ORDER BY bt.txn_date DESC, bt.id DESC
        ) AS rn
    FROM bo_txn bt
    JOIN bo_txn_type btt 
        ON bt.txn_type_id = btt.id
    WHERE bt.txn_direction = 'O'
      AND btt.code = 'purchase'
      AND bt.status = 'FD'
      AND bt.txn_date >= TO_TIMESTAMP($P{DATE_FROM}, 'YYYYMMDDHH24MISS')
      AND bt.txn_date  'Да' OR ccv.name = 'Да')
        )
    )
    -- Проверка согласия на SMS (если параметр передан)
    AND (
        $P{SMS_NTF_ALLOWED} IS NULL
        OR EXISTS (
            SELECT 1
            FROM cls_actual_classifier_ref cacr
            JOIN cls_domain_entity_type cdet 
                ON cacr.domain_entity_type_id = cdet.id AND cdet.code = 'CLIENT'
            JOIN cls_classifier_type cct 
                ON cct.domain_entity_type_id = cdet.id AND cct.code = 'SMS_NTF_ALLOWED'
            LEFT JOIN cls_classifier_value ccv 
                ON cacr.classifier_value_id = ccv.id
            WHERE cacr.domain_entity_id = ba.client_id
              AND ($P{SMS_NTF_ALLOWED} <> 'Да' OR ccv.name = 'Да')
        )
    );
