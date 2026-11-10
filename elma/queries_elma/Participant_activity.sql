SELECT
    X_total.name,
    COUNT(DISTINCT X_total.participant_id) AS total_participants
    
FROM (
SELECT * from(
select ben.id as participant_id,
ic.id as activity_id, 
ee.unit_amount AS total_amount,
ben.countryId as country_id,
ca.code as action_code, year(ic.commitementDate) as year_instrument,
month(ic.commitementDate) as month_instrument,
case when ic.instrumentTypeName like "MEETING" then "Meeting"
when ic.instrumentTypeName like "TRAINING_SCHOOL" then "Training School"
when ic.instrumentTypeName like "STSM" then "STSM"
when ic.instrumentTypeName like "CONFERENCE_GRANT" then "Conference grant"
when ic.instrumentTypeName like "DISSEMINATION" then "Dissemination"
when ic.instrumentTypeName like "OERSA" then "Oersa"
else 999 end as instrument_type,
case when ee.beneficiaryCategory=1 then "Meeting participant"
when ee.beneficiaryCategory=2 then "STSM grantee"
when ee.beneficiaryCategory=3 then "Meeting organiser"
when ee.beneficiaryCategory=4 then "Dissemination"
when ee.beneficiaryCategory=5 then "School organiser"
when ee.beneficiaryCategory=6 then "School trainee"
when ee.beneficiaryCategory=7 then "School trainer"
when ee.beneficiaryCategory=10 then "Oersa"
when ee.beneficiaryCategory=14 then "Conference grantee"
else 999 end as participant_type
 from(
select id, unit_amount, instrument_id, beneficiary_id, beneficiaryCategory from ecostdb.expenditure_expenditures
where typeOfExpenditure=4) ee
JOIN (select id, workplanId, commitementDate,
instrumentTypeName from ecostdb.instrument_CostInstrument) ic on ee.instrument_id=ic.id
JOIN (select id, userId, countryId from ecostdb.instrument_Beneficiary) ben on ee.beneficiary_id=ben.id
JOIN (select id, periodId from ecostdb.instrument_ActionWorkplan) awp on ic.workplanId=awp.id
JOIN (SELECT id, title, actionId from ecostdb.instrument_FinancialPeriod) fp on awp.periodId=fp.id
JOIN (select id, code from ecost2db.cost_action
) ca on fp.actionId=ca.id
where fp.title not like "PAYG%") All_expenses_A

JOIN (
        SELECT *
        FROM ecost2db.country_affiliation
        WHERE affiliation_category_code IN ('NNC', 'IPC', 'CPM')
    ) coa ON All_expenses_A.country_id = coa.id
    WHERE year_instrument in (2026)


UNION

SELECT * FROM(
select part.id as participant_id, act.id as activity_id,
e_c.total_amount AS total_amount,
co.affiliation_id as country_id, 
ca.code as action_code, 
year(coalesce(gr.end_date, mt_ev.end_date, ts_ev.end_date,diss.commitment_date)) 
as year_instrument,
month(coalesce(gr.end_date, mt_ev.end_date, ts_ev.end_date,diss.commitment_date)) 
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
left join ecost2db.grant gr on gr.id=act.id
left join ecost2db.meeting mt on mt.id=act.id
left join ecost2db.training_school ts on ts.id=act.id 
left join (select event_id, min(start) as start_date, max(end) as end_date
from ecost2db.event_session group by event_id) mt_ev on mt.event_id=mt_ev.event_id
left join (select event_id, min(start) as start_date, max(end) as end_date
from ecost2db.event_session group by event_id) ts_ev on ts.event_id=ts_ev.event_id 
left join (select id, commitment_date from ecost2db.dissemination) diss
on act.id=diss.id
where e_c.state="paid" or e_c.state="approved"
or e_c.state="submitted") All_expenses_B

    JOIN (
        SELECT *
        FROM ecost2db.country_affiliation
        WHERE affiliation_category_code IN ('NNC', 'IPC', 'CPM')
    ) cob ON All_expenses_B.country_id = cob.id
    WHERE ((year_instrument=2025 AND month_instrument>=11)
OR (year_instrument=2026 AND month_instrument<=10))
-- year_instrument IN (2026)
) AS X_total

-- WHERE X_total.participant_type = 'Meeting participant'
-- WHERE X_total.participant_type = 'STSM grantee'
-- WHERE X_total.participant_type = 'Meeting organiser'
-- WHERE X_total.participant_type = 'School trainee'
-- WHERE X_total.participant_type = 'School trainer'
-- WHERE X_total.participant_type = 'School organiser'
-- WHERE X_total.participant_type = 'Virtual grantee'
-- WHERE X_total.participant_type = 'Dissemination conference grantee'


GROUP BY X_total.name
ORDER BY total_participants DESC, X_total.name;
