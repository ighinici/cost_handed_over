-- 03 Activities -> participants -> claims (v2), with the v1 financial-period bridge.
-- The ERD shows NO declared FK on activity_group.financial_period_id. The v1 join below is a convention.
-- See 07_schema_probes.sql probe 3 for whether v2 cost_action_financial_period can replace it.
-- Source: Q_all_payments.txt, Query_participation_v1_v2.txt, misc_info/grant_types.txt.

-- 3a. Skeleton: one row per participant claim, with Action, instrument, country and dates
SELECT ca.code        AS action_code,
       act.id         AS activity_id,
       act.entity_type,
       part.id        AS participant_id,
       part.user_id,
       part.participation_type,
       pd.institution_country_code,
       cc.affiliation_id AS country_affiliation_id,
       gr.sub_type_id,
       ec.total_amount,
       ec.state,
       COALESCE(gr.end_date, mt_ev.end_date, ts_ev.end_date, diss.commitment_date) AS instrument_date
FROM ecost2db.expenses_claim ec
JOIN ecost2db.participant part       ON part.id = ec.participant_id
JOIN ecost2db.activity act           ON act.id  = part.activity_id
JOIN ecost2db.activity_group ag      ON ag.id   = act.group_id
JOIN ecostdb.instrument_FinancialPeriod fp ON fp.id = ag.financial_period_id AND fp.deleted = 0   -- v1 bridge
JOIN ecost2db.cost_action ca         ON ca.id   = fp.actionId
LEFT JOIN ecost2db.participant_details pd ON pd.participant_id = part.id
LEFT JOIN ecost2db.country cc        ON cc.code = pd.institution_country_code
LEFT JOIN ecost2db.grant gr          ON gr.id = act.id
LEFT JOIN ecost2db.meeting mt        ON mt.id = act.id
LEFT JOIN ecost2db.training_school ts ON ts.id = act.id
LEFT JOIN (SELECT event_id, MIN(start) AS start_date, MAX(`end`) AS end_date
           FROM ecost2db.event_session GROUP BY event_id) mt_ev ON mt_ev.event_id = mt.event_id
LEFT JOIN (SELECT event_id, MIN(start) AS start_date, MAX(`end`) AS end_date
           FROM ecost2db.event_session GROUP BY event_id) ts_ev ON ts_ev.event_id = ts.event_id
LEFT JOIN ecost2db.dissemination diss ON diss.id = act.id
WHERE ec.state IN ('submitted', 'approved', 'paid');

-- 3b. Label the grant sub-type from the lookup tables (names as in grant_type / grant_sub_type, probe 11)
SELECT gr.sub_type_id, st.name AS sub_type, gt.short_name AS grant_type, COUNT(*) AS n
FROM ecost2db.`grant` gr
JOIN ecost2db.grant_sub_type st ON st.id = gr.sub_type_id
JOIN ecost2db.grant_type gt     ON gt.id = st.type_id
GROUP BY gr.sub_type_id, st.name, gt.short_name;
-- Mapping: 1 VNS; 2 VM; 3-4 DCG; 5-6 ITC conference (old, until 2024-11-01); 7 STSM; 8-9 ITC conference (new); 10-11 YRI.

-- 3c. Paid amount per year and instrument (v2 only, so it misses pre-migration history)
SELECT YEAR(COALESCE(gr.end_date, mt_ev.end_date, ts_ev.end_date)) AS yr,
       act.entity_type,
       SUM(ec.total_amount) AS paid
FROM ecost2db.expenses_claim ec
JOIN ecost2db.participant part ON part.id = ec.participant_id
JOIN ecost2db.activity act     ON act.id  = part.activity_id
LEFT JOIN ecost2db.grant gr    ON gr.id = act.id
LEFT JOIN ecost2db.meeting mt  ON mt.id = act.id
LEFT JOIN ecost2db.training_school ts ON ts.id = act.id
LEFT JOIN (SELECT event_id, MAX(`end`) AS end_date FROM ecost2db.event_session GROUP BY event_id) mt_ev ON mt_ev.event_id = mt.event_id
LEFT JOIN (SELECT event_id, MAX(`end`) AS end_date FROM ecost2db.event_session GROUP BY event_id) ts_ev ON ts_ev.event_id = ts.event_id
WHERE ec.state = 'paid'
GROUP BY yr, act.entity_type
ORDER BY yr, act.entity_type;

-- 3d. Meeting attendance for one Action (pattern from Q_attendance.txt). Set the code.
SELECT part.id AS participant_id, part.user_id, pd.institution_country_code,
       MAX(pat.attended) AS attended,
       ec.total_amount IS NOT NULL AS was_reimbursed
FROM ecost2db.activity_group ag
JOIN ecost2db.activity act   ON act.group_id = ag.id
JOIN ecost2db.meeting mt     ON mt.id = act.id
JOIN ecost2db.participant part ON part.activity_id = act.id
LEFT JOIN ecost2db.participant_details pd ON pd.participant_id = part.id
LEFT JOIN ecost2db.participant_attendance pat ON pat.participant_id = part.id
LEFT JOIN ecost2db.expenses_claim ec ON ec.participant_id = part.id
WHERE ag.name LIKE 'AGA-CA23150%'                       -- action code
  AND COALESCE(pd.institution_name, '') NOT LIKE 'Cost Association'
GROUP BY part.id, part.user_id, pd.institution_country_code, ec.total_amount;

-- 3e. v1 historic equivalent, for the UNION in multi-year reports
SELECT ca.code AS action_code,
       ic.instrumentTypeName,
       ben.userId AS user_id, ben.countryId AS country_affiliation_id,
       ee.unit_amount AS amount, YEAR(ic.commitementDate) AS yr
FROM ecostdb.expenditure_expenditures ee
JOIN ecostdb.instrument_CostInstrument ic  ON ic.id  = ee.instrument_id
JOIN ecostdb.instrument_Beneficiary ben    ON ben.id = ee.beneficiary_id
JOIN ecostdb.instrument_ActionWorkplan awp ON awp.id = ic.workplanId
JOIN ecostdb.instrument_FinancialPeriod fp ON fp.id  = awp.periodId AND fp.deleted = 0
JOIN ecost2db.cost_action ca               ON ca.id  = fp.actionId
WHERE ee.typeOfExpenditure = 4
  AND fp.title NOT LIKE 'PAYG%';

-- 3f. Reach the Action without leaving v2. cost_action_financial_period is a CONFIRMED 1:1 view over v1
--     instrument_FinancialPeriod (5,124 rows each; all activity_group.financial_period_id values match), so this is
--     the same data as the v1 join above, just spelled in v2 names.
SELECT ca.code AS action_code, act.entity_type, COUNT(DISTINCT part.id) AS participants
FROM ecost2db.cost_action ca
JOIN ecost2db.cost_action_financial_period fp ON fp.action_id = ca.id AND fp.deleted = 0
JOIN ecost2db.activity_group ag    ON ag.financial_period_id = fp.id
JOIN ecost2db.activity act         ON act.group_id = ag.id
JOIN ecost2db.participant part     ON part.activity_id = act.id
WHERE act.state NOT IN ('cancelled', 'rejected')            -- the platform's own filter for events and grants
GROUP BY ca.code, act.entity_type;

-- 3f2. Second route to the Action: the group tree. The period groups are children of the Action's own group.
--      (The platform's grid_claim uses this.) Centralised groups are not under an Action, so they drop out here.
SELECT ca.code AS action_code, ag.name AS group_name, ag.financial_period_id, COUNT(act.id) AS activities
FROM ecost2db.cost_action ca
JOIN ecost2db.activity_group ag ON ag.parent_id = ca.activity_group_id
LEFT JOIN ecost2db.activity act ON act.group_id = ag.id
GROUP BY ca.code, ag.name, ag.financial_period_id;
-- Compare the activity counts of 3f and 3f2 once to see which activities have no period.

-- 3g. Snapshot flags on participant_details give KPI numerators at participation time:
--     is_itc, is_eci, is_young_researcher, user_gender_code, user_birth_year, institution_country_code.
SELECT YEAR(COALESCE(mt_ev.end_date, ts_ev.end_date, gr.end_date)) AS yr,
       COUNT(*) AS reimbursed_participations,
       SUM(pd.is_young_researcher)    AS young_researchers,
       SUM(pd.user_gender_code = 'F') AS women,
       SUM(pd.is_itc)                 AS from_itc
FROM ecost2db.expenses_claim ec
JOIN ecost2db.participant part       ON part.id = ec.participant_id
JOIN ecost2db.participant_details pd ON pd.participant_id = part.id
JOIN ecost2db.activity act           ON act.id = part.activity_id
LEFT JOIN ecost2db.`grant` gr        ON gr.id = act.id
LEFT JOIN ecost2db.meeting mt        ON mt.id = act.id
LEFT JOIN ecost2db.training_school ts ON ts.id = act.id
LEFT JOIN (SELECT event_id, MAX(`end`) AS end_date FROM ecost2db.event_session GROUP BY event_id) mt_ev ON mt_ev.event_id = mt.event_id
LEFT JOIN (SELECT event_id, MAX(`end`) AS end_date FROM ecost2db.event_session GROUP BY event_id) ts_ev ON ts_ev.event_id = ts.event_id
WHERE ec.state IN ('submitted', 'approved', 'paid')
GROUP BY yr
ORDER BY yr;
-- YRI rules differ: the handover says born in or after (year - 40); the platform's MC statistics view uses
-- (year - birth_year) < 40, i.e. born after (year - 40). participant_details.is_young_researcher's rule is undocumented.
-- Compare the three on the same data before choosing one, and say which you used.

-- 3h. Avoid double counting in a v1 + v2 union (probe 9, 7 Dec 2026): of 153,426 v1 instruments, 24,277 point to a v2
--     activity but only 18,009 of those pointers resolve (6,268 dangle). So exclude a v1 instrument ONLY when its
--     v2 twin exists; keep the others.
SELECT ca.code AS action_code, ic.instrumentTypeName, COUNT(*) AS v1_only_instruments
FROM ecostdb.instrument_CostInstrument ic
JOIN ecost2db.cost_action ca ON ca.id = ic.actionId                    -- direct, no financial period needed
WHERE ic.cancelled = 0
  AND NOT EXISTS (SELECT 1 FROM ecost2db.activity a WHERE a.id = ic.relatedV2ActivityId)
GROUP BY ca.code, ic.instrumentTypeName;
-- Whether the money of a twin pair is also duplicated (v1 expenditure vs v2 claim) has not been checked.
-- Test on one Action: compare v1 SUM(unit_amount*weight) with v2 SUM(total_amount) for instruments that have a twin.
