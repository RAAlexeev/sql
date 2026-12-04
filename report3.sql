WITH card_events AS (
    SELECT 
        ba.id AS accessor_id,
        ba.client_id,
        ba.access_number,
        -- Дата последнего сгорания бонусов
        MAX(ld.event_date) FILTER (WHERE ldt.code = 'BONUS_EXPIRATION') AS exp_date,
        -- Дата последней покупки
        MAX(ld.event_date) FILTER (WHERE ldt.code = 'TXN') AS txn_date,
        -- Сумма сгоревших бонусов (берется для самого свежего сгорания)
        (
            ARRAY_AGG(lec.amount ORDER BY ld.event_date DESC) 
            FILTER (WHERE ldt.code = 'BONUS_EXPIRATION')
        )[1] AS last_exp_amount
    FROM bo_accessor ba
    JOIN tpk_sandbox._lty_document ld 
        ON ld.bo_agreement_id = ba.agreement_id 
    JOIN tpk_sandbox.lty_document_type ldt 
        ON ldt.id = ld.document_type_id
    JOIN tpk_sandbox.lty_bonus_balance_entry lbbe 
        ON lbbe.doc_id = ld.id
    LEFT JOIN tpk_sandbox.lty_entry_clearance lec 
        ON lec.spending_entry_id = lbbe.id
    WHERE ldt.code IN ('BONUS_EXPIRATION', 'TXN')
      AND ($P{CARD_NUMBER} IS NULL OR POSITION(ba.access_number IN $P{CARD_NUMBER}) > 0)
      AND ld.event_date >= TO_TIMESTAMP($P{DATE_FROM}, 'YYYYMMDDHH24MISS') - INTERVAL '1 year'
      AND ld.event_date <= TO_TIMESTAMP($P{DATE_TO}, 'YYYYMMDDHH24MISS')
    GROUP BY ba.id, ba.client_id, ba.access_number
    HAVING 
        -- Проверяем, что есть оба события и разрыв между покупкой и сгоранием > 1 года
        MAX(ld.event_date) FILTER (WHERE ldt.code = 'BONUS_EXPIRATION') 
            > MAX(ld.event_date) FILTER (WHERE ldt.code = 'TXN') + INTERVAL '1 year'
        AND MAX(ld.event_date) FILTER (WHERE ldt.code = 'BONUS_EXPIRATION') IS NOT NULL
        AND (
            $P{EX_DATE_FROM} IS NULL 
            OR MAX(ld.event_date) FILTER (WHERE ldt.code = 'BONUS_EXPIRATION') 
               BETWEEN TO_TIMESTAMP($P{EX_DATE_FROM}, 'YYYYMMDDHH24MISS') 
                   AND TO_TIMESTAMP($P{EX_DATE_TO}, 'YYYYMMDDHH24MISS')
        )
)
SELECT 
    ce.access_number,
    ce.exp_date,
    ce.txn_date,
    ce.last_exp_amount AS amount,
    cca.phone,
    cls.status
FROM card_events ce
-- Подтягиваем телефоны только для отфильтрованных карт
LEFT JOIN LATERAL (
    SELECT STRING_AGG(DISTINCT cca.value, '|') AS phone
    FROM crm_client_attribute cca
    JOIN crm_client_attribute_type ccat 
        ON ccat.id = cca.type_id 
       AND ccat.code = 'MOBILE_PHONE'
    WHERE cca.client_id = ce.client_id
      AND cca.audit_state = 'A'
) cca ON TRUE
-- Подтягиваем статусы и блокировки только для отфильтрованных карт
LEFT JOIN LATERAL (
    SELECT STRING_AGG(DISTINCT ccv."name", '|') AS status
    FROM cls_actual_classifier_ref cacr
    JOIN cls_classifier_type cct 
        ON cct.id = cacr.classifier_type_id
    JOIN cls_classifier_value ccv 
        ON ccv.id = cacr.classifier_value_id
    JOIN cls_domain_entity_type cdet 
        ON cdet.id = cct.domain_entity_type_id
    WHERE cacr.domain_entity_id = ce.accessor_id
      AND cdet.code = 'ACCESSOR'
      AND ccv.audit_state = 'A'
      AND cct.code IN ('CARD_BLOCKED_SB', 'CARD_BLOCKED_CL', 'CARD_STATUS')
      AND ccv.code <> 'NO'
) cls ON TRUE;
