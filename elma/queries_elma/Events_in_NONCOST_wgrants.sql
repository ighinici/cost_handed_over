select *  from(
SELECT cob.name AS country_name, instrument_type, participant_id, activity_id, 
action_code FROM(
select part.id as participant_id, act.id as activity_id, 
e_c.total_amount AS total_amount,
coalesce(gr.country_id, gr_a.country_id, mt_e.country_id, ts_e.country_id,999) as country_id, 
ca.code as action_code, 
year(coalesce(gr.end_date, gr_a.end_date, mt_ev.end_date, ts_ev.end_date,diss.commitment_date)) 
as year_instrument,
month(coalesce(gr.end_date, gr_a.end_date,

 mt_ev.end_date, ts_ev.end_date,diss.commitment_date)) 
as month_instrument,
case when act.entity_type like "meeting" then "Meeting"
when act.entity_type like "training_school" then "Training School"
when act.entity_type like "dissemination" then "Dissemination"
when gr.sub_type_id=1 then "VNS grant"
when gr.sub_type_id=2 then "VM grant"
when gr.sub_type_id=3 then "Dissemination conference"
when gr.sub_type_id=4 then "Dissemination conference"
when gr.sub_type_id=5 then "Conference grant"
when gr.sub_type_id=6 then "Conference grant"
when gr.sub_type_id=7 then "STSM"
else 999 end as instrument_type,
case 
when act.entity_type like "meeting" and part.participation_type like "meeting" then "Meeting participant"
when act.entity_type like "meeting" 
and part.participation_type like "local_organizer" then "Meeting organiser"
when act.entity_type like "training_school" 
and part.participation_type like "local_organizer" then "School organiser"
when act.entity_type like "training_school"
and part.participation_type like "trainer" then "School trainer"
when act.entity_type like "training_school"
and part.participation_type like "trainee" then "School trainee"
when gr.sub_type_id=1 then "Virtual grantee"
when gr.sub_type_id=2 then "Virtual grantee"
when gr.sub_type_id=3 then "Dissemination conference grantee"
when gr.sub_type_id=4 then "Dissemination conference grantee"
when gr.sub_type_id=5 then "Conference grantee"
when gr.sub_type_id=6 then "Conference grantee"
when gr.sub_type_id=7 then "STSM grantee"
when act.entity_type like "dissemination" then "Dissemination beneficiary"
else 999 end as participant_type
from ecost2db.expenses_claim e_c 
JOIN (select id, activity_id, participation_type from ecost2db.participant) part on part.id=e_c.participant_id
JOIN (select participant_id, institution_country_code from ecost2db.participant_details) p_d 
on part.id=p_d.participant_id
JOIN(SELECT id, group_id, entity_type from ecost2db.activity) act on part.activity_id=act.id
JOIN (select id, financial_period_id from ecost2db.activity_group) a_g on act.group_id=a_g.id 
JOIN (select id, actionId from ecostdb.instrument_FinancialPeriod) fp on a_g.financial_period_id=fp.id
join ( select id, code from ecost2db.cost_action
) ca on fp.actionId=ca.id
join ecost2db.country co on co.code=p_d.institution_country_code
left join (
select id, extra_data->>"$.hostInstitutionCountry" as country_id, start_date, end_date, sub_type_id
from ecost2db.grant) gr on gr.id=act.id
left join (
select id, extra_data->>"$.conferenceCountry" as country_id, start_date, end_date, sub_type_id
from ecost2db.grant) gr_a on gr_a.id=act.id
left join ecost2db.meeting mt on mt.id=act.id
left join ecost2db.training_school ts on ts.id=act.id 
left join (select event_id, min(start) as start_date, max(end) as end_date
from ecost2db.event_session group by event_id) mt_ev on mt.event_id=mt_ev.event_id
left join (select event_id, min(start) as start_date, max(end) as end_date
from ecost2db.event_session group by event_id) ts_ev on ts.event_id=ts_ev.event_id 
left join (select id, country_id 
from ecost2db.event evt ) mt_e on mt_e.id=mt.event_id
left join (select  id, country_id 
from ecost2db.event evt) ts_e on ts_e.id=ts.event_id
left join (select id, commitment_date from ecost2db.dissemination) diss
on act.id=diss.id
where e_c.state="paid" or e_c.state="approved"
or e_c.state="submitted") All_expenses_B
join
(select code as code_id, affiliation_id from ecost2db.country) cou
on cou.code_id=All_expenses_B.country_id
join
(select * from ecost2db.country_affiliation
WHERE affiliation_category_code LIKE "IPC"
OR affiliation_category_code LIKE "NNC"
OR affiliation_category_code LIKE "CPM") cob on cou.affiliation_id=cob.id
WHERE (year_instrument=2025 AND month_instrument>=11)
OR (year_instrument=2026 AND month_instrument<=10)) X_total