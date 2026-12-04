with r as (
select  every( 'FUEL'=ggg.code ) over ( partition by bt.ret_ref_number order by  bt.ret_ref_number)::int  np 
,every( 'FUEL'<>ggg.code ) over ( partition by bt.ret_ref_number order by  bt.ret_ref_number)::int  nnp 
,bt.orig_number
,bt.ret_ref_number
,row_number() over(partition by ret_ref_number order by bt.txn_date desc, bt.id desc  ) as N
,txn_direction
from bo_txn bt
join bo_txn_type btt on btt.id = bt.txn_type_id and btt.code ='purchase'
left join tpk_sandbox.lty_document ld on ld.txn_id =bt.id 
join tpk_sandbox.lty_bonus_balance_entry lbbe on lbbe.doc_id = ld.id  
join tpk_sandbox.lty_line_item_filter llif on llif.bonus_rule_id  = lbbe.rule_id 
join gds_goods_group ggg on  ( llif.attributes::json->>'goodsGroupId' ) = ggg.id ::text 

--group by ggg.code, bt.ret_ref_number
where(  ( bt.txn_date::timestamp  without time zone  BETWEEN to_timestamp( $P{DATE_FROM}, 'YYYYMMDDHH24MISS')::timestamp  without time zone AND  to_timestamp($P{DATE_TO}, 'YYYYMMDDHH24MISS')::timestamp  without time zone )) 

and bt.status  ='FD'
),
r1 as ( select distinct sum(np) np ,sum(nnp) nnp , r.orig_number, sum(1) cnt
from r
where N=1 and txn_direction ='O'
group by r.orig_number
)
select r1.np, r1.nnp, 	cnt - r1.np - r1.nnp misc, cnt, r1.orig_number 
		,ca.country 
		,ca.region
		,ca.district
		,ca.city
		,ca.city_2
		,ca.street
		,ca.house_number
		,ca.house_number_2
		,ca.house_number_3
		,ca.house_number_4 
		,cd."name" division_name
from r1
left join  tpk_sandbox.term_terminal tt on tt.terminal_number =r1.orig_number
		left join tpk_sandbox.bo_accessor acq_ba on acq_ba.id = tt.accessor_id
		left join tpk_sandbox.crm_division cd on cd.id = acq_ba.crm_division_id  and cd.audit_state = 'A'
				LEFT JOIN (select 	ca.division_id
									,ca.country 
									,ca.region
									,ca.district
									,ca.city
									,ca.city_2
									,ca.street
									,ca.house_number
									,ca.house_number_2
									,ca.house_number_3
									,ca.house_number_4 
									from tpk_sandbox.crm_address ca 
									join tpk_sandbox.crm_address_type cat on cat.id = ca.type_id and cat.code ='ACTUAL_ADDRESS' and cat.audit_state = 'A'
									where ca.audit_state = 'A'
			) ca on ca.division_id = cd.id]]