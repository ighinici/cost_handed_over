-- 07 Schema probes. STATUS after the runs of 7 Dec 2026 (results in misc_info/probe_query_results/):
--
--  ANSWERED (recorded in reference/JOIN_GUIDE.md, VIEWS.md, GLOSSARY.md, CONTEXT.md): probes 1-4, 5 (v2 FK columns, complete),
--  6-11, 13 (group kinds AGA/PAYG), 14-15 (v1/v2 overlap, partly), 16 (YRI flag, partly), 17 (CSO_MEMBER nodeId).
--  Probe 12 answered in part (response, attendance_type); mc_decision codes still unknown.
--
--  Second batch answered: 5b (v1 FKs), 14b (twins DO have v1 expenditures), 16b (flag = year-birth <= 40), 18a (group names),
--  19a/b (v1 STSM to 2021, v2 from 2021; grantSystem split). 18b and 20 were inconclusive (see 18c, 20b).
--  Third batch: 14c (twins have v1 rows and v2 claims, amounts unknown), 18c (response 2 declined, 1 accepted, 0 pending),
--  20b (FA_R/PR2_R nodeId = report id, confirmed), 19a re-run unchanged. 14d (EMPTY: twins have no type-4 submitted expenditure), 19c (v1 STSM rows from 2022: no detail, all with expenditures).
--  14e (twin rows are all type 1, submitted 0), 19d (about one per Action and year, 5-13M a year).
--  19e (those v1 STSM rows are type 1, unsubmitted budget lines, zero payments).
--  Probe 21 answered (10 Dec, q21.csv: 23,060 of 129,205 nominated people have no primary affiliation). Probe 22 answered 10 Dec (q22_202311-202410_20261210.csv, FINDINGS.md section 2). Probe 23 answered 11 Dec (q23.csv, FINDINGS.md section 1). Probe 24 answered 11 Dec (q24.csv, FINDINGS.md section 1); see also reference/OPEN_QUESTIONS.md.
-- Run each statement separately. Read-only. Column names verified against schema/*_schema_20261207.csv.

-- Probe 11. Names behind the status codes (small lookup tables)
SELECT * FROM ecost2db.cost_action_status;
SELECT * FROM ecost2db.cost_domain;
SELECT * FROM ecost2db.affiliation_category;
SELECT * FROM ecost2db.organisation_sector;
SELECT * FROM ecost2db.grant_type;
SELECT * FROM ecost2db.grant_sub_type;

-- Probe 12. What do the codes in event_participant.response, participant_attendance.attendance_type and
-- meeting.mc_decision mean? Look for an enum in the code base or ask the platform team; the data alone can hint:
SELECT ep.response, COUNT(*) AS n, SUM(ep.cancelled_at IS NOT NULL) AS cancelled, SUM(ep.responded_at IS NOT NULL) AS responded
FROM ecost2db.event_participant ep GROUP BY ep.response;
SELECT pat.attendance_type, pat.attended, COUNT(*) AS n
FROM ecost2db.participant_attendance pat GROUP BY pat.attendance_type, pat.attended;
SELECT mt.mc_decision, COUNT(*) AS n, MIN(mt.mc_decision_date) AS first_date, SUM(mt.mc_decision_date IS NULL) AS no_date
FROM ecost2db.meeting mt GROUP BY mt.mc_decision;

-- Probe 13. The activity group table, which q2a did not return (the file held only the query text)
SELECT ag.id, ag.parent_id, ag.name, ag.financial_period_id, ag.centralized_management
FROM ecost2db.activity_group ag
ORDER BY ag.financial_period_id IS NULL, ag.id DESC LIMIT 30;
SELECT ag.centralized_management, ag.financial_period_id IS NOT NULL AS has_period, COUNT(*) AS n
FROM ecost2db.activity_group ag GROUP BY ag.centralized_management, has_period;

-- Probe 14. Do v1 and v2 money overlap for instruments that have a v2 twin? (decides how to union v1 and v2 spending)
SELECT ic.actionId,
       COUNT(*) AS twin_instruments,
       (SELECT SUM(ee.unit_amount * ee.weight) FROM ecostdb.expenditure_expenditures ee
         WHERE ee.instrument_id IN (SELECT i2.id FROM ecostdb.instrument_CostInstrument i2
                                    WHERE i2.actionId = ic.actionId
                                      AND EXISTS (SELECT 1 FROM ecost2db.activity a WHERE a.id = i2.relatedV2ActivityId))
           AND ee.typeOfExpenditure = 4) AS v1_amount
FROM ecostdb.instrument_CostInstrument ic
WHERE EXISTS (SELECT 1 FROM ecost2db.activity a WHERE a.id = ic.relatedV2ActivityId)
GROUP BY ic.actionId
ORDER BY twin_instruments DESC LIMIT 10;
-- Then, for one actionId from the result, compare with the v2 side (claims of those activities, state = 'paid').

-- Probe 15. How many v1 instruments are cancelled / have a v2 twin, by type and year (scope of the v1/v2 overlap)
SELECT ic.instrumentTypeName, YEAR(ic.commitementDate) AS yr,
       COUNT(*) AS n,
       SUM(EXISTS (SELECT 1 FROM ecost2db.activity a WHERE a.id = ic.relatedV2ActivityId)) AS with_existing_v2_twin
FROM ecostdb.instrument_CostInstrument ic
GROUP BY ic.instrumentTypeName, yr
ORDER BY yr DESC, n DESC;

-- Probe 16. The 'platform' YRI flag against the two written rules, on participant_details (current year of the activity)
SELECT pd.is_young_researcher,
       SUM((YEAR(CURDATE()) - pd.user_birth_year) <  40) AS rule_lt_40,
       SUM((YEAR(CURDATE()) - pd.user_birth_year) <= 40) AS rule_le_40,
       COUNT(*) AS n
FROM ecost2db.participant_details pd
GROUP BY pd.is_young_researcher;
-- Better still: replace CURDATE() by the year of each activity (see 03 query 3g).

-- Probe 17. Positions with no view and no confirmed nodeId meaning: sample a few
SELECT nn.position, nn.nodeId, COUNT(*) AS n
FROM ecostdb.nomination_nomination nn
WHERE nn.expired = 0 AND nn.deleted = 0
  AND nn.position IN ('MC_IP_COUNTRY','MC_NN_COUNTRY','MC_NON_COST_PARTICIPANT','FA_R','PR2_R','MC_OBSERVER','CSO_MEMBER')
GROUP BY nn.position, nn.nodeId
ORDER BY nn.position, n DESC LIMIT 40;

-- Probe 5b. v1 FK columns (same export as probe 5, for ecostdb). Save as schema/ecostdb_fk_columns_<yyyymmdd>.csv.
SELECT table_name, column_name, referenced_table_name, referenced_column_name
FROM information_schema.key_column_usage
WHERE table_schema = 'ecostdb' AND referenced_table_name IS NOT NULL
ORDER BY table_name, column_name;

-- Probe 14b. Full-population v1/v2 money overlap: twin instruments that have v1 expenditures, by year of the instrument.
SELECT YEAR(ic.sortingDate) AS yr, COUNT(DISTINCT ic.id) AS twin_instruments_with_v1_expenditures
FROM ecostdb.instrument_CostInstrument ic
JOIN ecost2db.activity a ON a.id = ic.relatedV2ActivityId
JOIN ecostdb.expenditure_expenditures ee ON ee.instrument_id = ic.id
GROUP BY YEAR(ic.sortingDate)
ORDER BY yr;

-- Probe 16b. Does participant_details.is_young_researcher follow (meeting year - birth year) < 40 or <= 40?
-- (meetings only; the year is that of the first session)
SELECT my.yr - pd.user_birth_year AS age_in_meeting_year, pd.is_young_researcher, COUNT(*) AS n
FROM ecost2db.participant_details pd
JOIN ecost2db.participant part ON part.id = pd.participant_id
JOIN (SELECT mt.id AS activity_id, YEAR(MIN(es.start)) AS yr
      FROM ecost2db.meeting mt
      JOIN ecost2db.event_session es ON es.event_id = mt.event_id
      GROUP BY mt.id) my ON my.activity_id = part.activity_id
WHERE pd.user_birth_year IS NOT NULL AND my.yr - pd.user_birth_year BETWEEN 37 AND 43
GROUP BY age_in_meeting_year, pd.is_young_researcher
ORDER BY age_in_meeting_year, pd.is_young_researcher;

-- Probe 18a. Activity group name prefixes and whether they have a period / parent.
SELECT SUBSTRING_INDEX(ag.name, '-', 1) AS prefix, ag.centralized_management,
       ag.financial_period_id IS NOT NULL AS has_period, ag.parent_id IS NOT NULL AS has_parent, COUNT(*) AS n
FROM ecost2db.activity_group ag
GROUP BY prefix, ag.centralized_management, has_period, has_parent
ORDER BY n DESC;

-- Probe 18b. Invitation reply vs actual attendance.
SELECT ep.response, MAX(pat.attended) AS attended_any_day, COUNT(DISTINCT ep.id) AS n
FROM ecost2db.event_participant ep
LEFT JOIN ecost2db.participant_attendance pat ON pat.participant_id = ep.id
GROUP BY ep.response, ep.id IS NULL
ORDER BY ep.response;

-- Probe 19a. v1 STSM instruments vs v2 STSM grants by year (do the two populations overlap?).
SELECT 'v1' AS src, YEAR(ic.sortingDate) AS yr, COUNT(*) AS n
FROM ecostdb.instrument_CostInstrument ic
JOIN ecostdb.instrument_STSM s ON s.id = ic.id
GROUP BY YEAR(ic.sortingDate)
UNION ALL
SELECT 'v2', YEAR(g.start_date), COUNT(*)
FROM ecost2db.`grant` g
WHERE g.sub_type_id = 7
GROUP BY YEAR(g.start_date);

-- Probe 19b. Split of v1 financial periods by grantSystem.
SELECT p.grantSystem, p.deleted, COUNT(*) AS n
FROM ecostdb.instrument_FinancialPeriod p
GROUP BY p.grantSystem, p.deleted;

-- Probe 20. Test whether FA_R / PR2_R nodeId is a report id: list a few nodeIds with matching report rows.
SELECT n.position, n.nodeId, COUNT(*) AS n_nominations
FROM ecostdb.nomination_nomination n
WHERE n.position IN ('FA_R', 'PR2_R') AND n.expired = 0 AND n.deleted = 0
GROUP BY n.position, n.nodeId
ORDER BY n.position, LENGTH(n.nodeId), n.nodeId
LIMIT 50;

-- Probe 14c. Do twins have v1 expenditure AMOUNTS as well as v2 claims? (per year, twin instruments only)
-- Look up the amount column of ecostdb.expenditure_expenditures first: python3 -I tools/check_query.py --table expenditure_expenditures
SELECT YEAR(ic.sortingDate) AS yr,
       COUNT(DISTINCT ic.id) AS twins,
       COUNT(DISTINCT ee.id) AS v1_expenditure_rows,
       COUNT(DISTINCT ec.id) AS v2_claims
FROM ecostdb.instrument_CostInstrument ic
JOIN ecost2db.activity a ON a.id = ic.relatedV2ActivityId
LEFT JOIN ecostdb.expenditure_expenditures ee ON ee.instrument_id = ic.id
LEFT JOIN ecost2db.participant part ON part.activity_id = a.id
LEFT JOIN ecost2db.expenses_claim ec ON ec.participant_id = part.id
GROUP BY YEAR(ic.sortingDate)
ORDER BY yr;

-- Probe 18c. Invitation reply vs attendance per participant.
SELECT t.response, t.attended_any, COUNT(*) AS n
FROM (SELECT ep.id, ep.response, COALESCE(MAX(pat.attended), 0) AS attended_any
      FROM ecost2db.event_participant ep
      LEFT JOIN ecost2db.participant_attendance pat ON pat.participant_id = ep.id
      GROUP BY ep.id, ep.response) t
GROUP BY t.response, t.attended_any
ORDER BY t.response, t.attended_any;

-- Probe 20b. Do the PR2_R and FA_R nodeIds match report ids? (counts of nominations whose nodeId exists in the report tables)
SELECT n.position,
       COUNT(*) AS nominations,
       SUM(n.nodeId IN (SELECT CAST(id AS CHAR) FROM ecostdb.reporting_MFA_PR2)) AS matches_pr2_id,
       SUM(n.nodeId IN (SELECT CAST(id AS CHAR) FROM ecostdb.action_reportFA)) AS matches_fa_id
FROM ecostdb.nomination_nomination n
WHERE n.position IN ('FA_R', 'PR2_R') AND n.expired = 0 AND n.deleted = 0
GROUP BY n.position;

-- Probe 14d. Money of twin instruments: v1 reimbursements (platform rule: type 4, submitted, unit_amount * weight) vs v2 paid claims.
SELECT v1.yr, v1.twins_with_type4, v1.v1_amount, v2.v2_paid_amount
FROM (SELECT YEAR(ic.sortingDate) AS yr, COUNT(DISTINCT ic.id) AS twins_with_type4, SUM(ex.unit_amount * ex.weight) AS v1_amount
      FROM ecostdb.instrument_CostInstrument ic
      JOIN ecost2db.activity a ON a.id = ic.relatedV2ActivityId
      JOIN ecostdb.expenditure_expenditures ex ON ex.instrument_id = ic.id AND ex.typeOfExpenditure = 4 AND ex.submitted = 1
      GROUP BY YEAR(ic.sortingDate)) v1
LEFT JOIN (SELECT YEAR(ic.sortingDate) AS yr, SUM(ec.total_amount) AS v2_paid_amount
           FROM ecostdb.instrument_CostInstrument ic
           JOIN ecost2db.activity a ON a.id = ic.relatedV2ActivityId
           JOIN ecost2db.participant part ON part.activity_id = a.id
           JOIN ecost2db.expenses_claim ec ON ec.participant_id = part.id AND ec.state = 'paid'
           GROUP BY YEAR(ic.sortingDate)) v2 ON v2.yr = v1.yr
ORDER BY v1.yr;

-- Probe 19c. What are the v1 STSM instrument rows from 2022 on (no instrument_STSM detail rows, no twins)?
SELECT YEAR(ic.commitementDate) AS yr, ic.statusId, ic.cancelled, COUNT(*) AS n,
       SUM(EXISTS (SELECT 1 FROM ecostdb.instrument_STSM s WHERE s.id = ic.id)) AS with_stsm_detail,
       SUM(EXISTS (SELECT 1 FROM ecostdb.expenditure_expenditures ex WHERE ex.instrument_id = ic.id)) AS with_expenditures
FROM ecostdb.instrument_CostInstrument ic
WHERE ic.instrumentTypeName = 'STSM' AND YEAR(ic.commitementDate) >= 2021
GROUP BY YEAR(ic.commitementDate), ic.statusId, ic.cancelled
ORDER BY yr, ic.statusId;

-- Probe 14e. Which expenditure types do the twins' v1 rows have? (explains the empty probe 14d)
SELECT ex.typeOfExpenditure, ex.submitted, COUNT(*) AS n, COUNT(DISTINCT ic.id) AS twins
FROM ecostdb.instrument_CostInstrument ic
JOIN ecost2db.activity a ON a.id = ic.relatedV2ActivityId
JOIN ecostdb.expenditure_expenditures ex ON ex.instrument_id = ic.id
GROUP BY ex.typeOfExpenditure, ex.submitted
ORDER BY n DESC;

-- Probe 19d. Are the v1 STSM instrument rows from 2022 on one carrier per Action and year, and what do they hold?
SELECT YEAR(ic.commitementDate) AS yr, COUNT(*) AS instruments, COUNT(DISTINCT ic.actionId) AS actions,
       SUM(ex.unit_amount * ex.weight) AS amount, COUNT(DISTINCT ex.typeOfExpenditure) AS expenditure_types
FROM ecostdb.instrument_CostInstrument ic
JOIN ecostdb.expenditure_expenditures ex ON ex.instrument_id = ic.id
WHERE ic.instrumentTypeName = 'STSM' AND YEAR(ic.commitementDate) >= 2022
GROUP BY YEAR(ic.commitementDate)
ORDER BY yr;

-- Probe 19e. Type, state and platform treatment of the v1 STSM instruments from 2022 on.
SELECT YEAR(ic.commitementDate) AS yr, ic.instrumentType, ex.typeOfExpenditure, ex.submitted,
       COUNT(*) AS expenditure_rows, SUM(ex.unit_amount * ex.weight) AS amount,
       SUM(ex.finalPayment) AS final_payment, SUM(ex.prepayment) AS prepayment
FROM ecostdb.instrument_CostInstrument ic
JOIN ecostdb.expenditure_expenditures ex ON ex.instrument_id = ic.id
WHERE ic.instrumentTypeName = 'STSM' AND YEAR(ic.commitementDate) >= 2022
GROUP BY YEAR(ic.commitementDate), ic.instrumentType, ex.typeOfExpenditure, ex.submitted
ORDER BY yr, ex.typeOfExpenditure, ex.submitted;

-- Probe 21 (answered 10 Dec: 106,145 with / 23,060 without a primary affiliation). Do people with an active MC delegate or WG member nomination have a primary affiliation?
-- 47% of all users have none (FINDINGS.md section 1); COST_RULES section 4 says participants must mark one as primary.
-- If the share without one is small here, the gap is mostly profiles that never joined an Action.
SELECT (u.primary_professional_affiliation_id IS NULL) AS no_primary_affiliation, COUNT(DISTINCT u.id) AS people
FROM ecostdb.nomination_nomination n
JOIN ecost2db.user u ON u.id = n.user_user_user_id AND u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
WHERE n.position IN ('WG_MEMBER', 'MC_DELEGATE') AND n.expired = 0 AND n.deleted = 0
GROUP BY 1;

-- Probe 22 (ANSWERED 10 Dec, q22_202311-202410_20261210.csv for 2023-24; rerun 15 Dec for 2024-25: q22_202411-202510_20261215.csv). Why do the two developer ITC-participation methods differ for 1 Nov 2023 - 31 Oct 2024?
-- Lists every (Action, ITC country) pair counted by only one method, with flags that explain it.
-- v1 = dev/queries_kpi_dev/q_country_itc_pct_participation_v1.sql (MC delegates from nomination nodeId),
-- v2 = ..._v2.sql (MC delegates from the view cost_action_member_country_nomination). WG members are identical in both.
-- Reading the flags: side 'only_v1' with mc_nominations_current = 0 -> an expired or deleted delegate nomination (v1 does not filter it);
-- side 'only_v2' with mc_current_active_user_with_affiliation = 0 -> the delegate's user is inactive or has no primary affiliation (v1 needs both);
-- has_member_country_row = 0 on 'only_v1' -> the view drops delegates of a country that is not a member country of the Action.
-- Change the four numbers in params to test another window.
WITH params AS (
    SELECT 2023 AS begin_year, 11 AS begin_month, 2024 AS end_year, 10 AS end_month
),
actions AS (
    SELECT a.id, a.code
    FROM ecost2db.cost_action a
    CROSS JOIN params p
    WHERE a.domain_id != 13
      AND (YEAR(a.start_date) < p.end_year OR (YEAR(a.start_date) = p.end_year AND MONTH(a.start_date) <= p.end_month))
      AND (YEAR(a.end_date) > p.begin_year OR (YEAR(a.end_date) = p.begin_year AND MONTH(a.end_date) >= p.begin_month))
),
v1_pairs AS (
    SELECT DISTINCT a.id AS cost_action_id, ca.id AS country_affiliation_id
    FROM ecostdb.nomination_nomination n
    JOIN ecost2db.user u ON u.id = n.user_user_user_id AND u.is_deleted IS NULL AND u.is_active = 1
    JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
    JOIN ecost2db.organisation_address oa ON oa.id = pa.work_address_id
    JOIN ecost2db.organisation o ON o.id = oa.organisation_id
    JOIN ecost2db.organisation_address opa ON opa.id = o.primary_address_id
    JOIN ecost2db.country c ON c.code = opa.country_code
    LEFT JOIN ecostdb.action_workgroup wg
           ON wg.id = CONVERT(IF(n.position = 'WG_MEMBER', n.nodeId, NULL), UNSIGNED) AND n.expired IS FALSE AND n.deleted IS FALSE
    JOIN ecost2db.country_affiliation ca
           ON ca.id = IF(n.position = 'MC_DELEGATE', SUBSTRING_INDEX(n.nodeId, '.', -1), c.affiliation_id) AND ca.is_itc = 1
    JOIN actions a
           ON a.id = IF(n.position = 'MC_DELEGATE', SUBSTRING_INDEX(n.nodeId, '.', 1), wg.action_cgs_action_id)
    WHERE n.position IN ('WG_MEMBER', 'MC_DELEGATE')
),
v2_raw AS (
    SELECT wg.action_cgs_action_id AS cost_action_id, c.affiliation_id AS country_affiliation_id
    FROM ecostdb.nomination_nomination n
    JOIN ecost2db.user u ON u.id = n.user_user_user_id AND u.is_deleted IS NULL AND u.is_active = 1
    JOIN ecostdb.action_workgroup wg ON wg.id = CONVERT(IF(n.position = 'WG_MEMBER', n.nodeId, NULL), UNSIGNED) AND n.expired IS FALSE AND n.deleted IS FALSE
    JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
    JOIN ecost2db.organisation_address oa ON oa.id = pa.work_address_id
    JOIN ecost2db.organisation o ON o.id = oa.organisation_id
    JOIN ecost2db.organisation_address opa ON opa.id = o.primary_address_id
    JOIN ecost2db.country c ON c.code = opa.country_code
    WHERE n.position = 'WG_MEMBER'
    UNION
    SELECT m.cost_action_id, m.country_affiliation_id
    FROM ecost2db.cost_action_member_country_nomination m
),
v2_pairs AS (
    SELECT DISTINCT r.cost_action_id, r.country_affiliation_id
    FROM v2_raw r
    JOIN actions a ON a.id = r.cost_action_id
    JOIN ecost2db.country_affiliation ca ON ca.id = r.country_affiliation_id AND ca.is_itc = 1
),
diffs AS (
    SELECT 'only_v1' AS side, p1.cost_action_id, p1.country_affiliation_id
    FROM v1_pairs p1
    LEFT JOIN v2_pairs p2 ON p2.cost_action_id = p1.cost_action_id AND p2.country_affiliation_id = p1.country_affiliation_id
    WHERE p2.cost_action_id IS NULL
    UNION ALL
    SELECT 'only_v2', p2.cost_action_id, p2.country_affiliation_id
    FROM v2_pairs p2
    LEFT JOIN v1_pairs p1 ON p1.cost_action_id = p2.cost_action_id AND p1.country_affiliation_id = p2.country_affiliation_id
    WHERE p1.cost_action_id IS NULL
)
SELECT d.side,
       ca.name AS country,
       a.code AS action_code,
       (SELECT COUNT(*) FROM ecostdb.nomination_nomination n
         WHERE n.position = 'MC_DELEGATE'
           AND SUBSTRING_INDEX(n.nodeId, '.', 1) = d.cost_action_id AND SUBSTRING_INDEX(n.nodeId, '.', -1) = d.country_affiliation_id) AS mc_nominations_any,
       (SELECT COUNT(*) FROM ecostdb.nomination_nomination n
         WHERE n.position = 'MC_DELEGATE' AND n.expired = 0 AND n.deleted = 0
           AND SUBSTRING_INDEX(n.nodeId, '.', 1) = d.cost_action_id AND SUBSTRING_INDEX(n.nodeId, '.', -1) = d.country_affiliation_id) AS mc_nominations_current,
       (SELECT COUNT(*) FROM ecostdb.nomination_nomination n
         JOIN ecost2db.user u ON u.id = n.user_user_user_id
         WHERE n.position = 'MC_DELEGATE' AND n.expired = 0 AND n.deleted = 0
           AND SUBSTRING_INDEX(n.nodeId, '.', 1) = d.cost_action_id AND SUBSTRING_INDEX(n.nodeId, '.', -1) = d.country_affiliation_id
           AND u.is_deleted IS NULL AND u.is_active = 1
           AND u.primary_professional_affiliation_id IS NOT NULL) AS mc_current_active_user_with_affiliation,
       EXISTS (SELECT 1 FROM ecost2db.cost_action_member_country m
                WHERE m.cost_action_id = d.cost_action_id
                  AND m.country_affiliation_id = d.country_affiliation_id) AS has_member_country_row
FROM diffs d
JOIN ecost2db.country_affiliation ca ON ca.id = d.country_affiliation_id
JOIN ecost2db.cost_action a ON a.id = d.cost_action_id
ORDER BY d.side, ca.name, a.code;

-- Probe 23 (ANSWERED 11 Dec, q23.csv). Several professional_affiliation rows per user: how many users, and does the primary affiliation always point to one of the user's own rows?
-- Background (user, 11 Dec): professional_affiliation has 314,178 rows but only 288,790 distinct user_id (unfiltered: duplicates and deleted users included).
-- Population: users with duplicate_of_id IS NULL AND is_deleted IS NULL. Run as one statement.
-- Reading: if primary_points_to_other_users_row = 0 and users_2plus_rows_no_primary is small, joining through user.primary_professional_affiliation_id (one id per user) is safe.
-- users_2plus_rows_different_countries counts the users for whom the choice of affiliation could change the KPI country.
WITH per_user AS (
    SELECT pa.user_id, COUNT(*) AS n_rows, COUNT(DISTINCT opa.country_code) AS n_countries
    FROM ecost2db.professional_affiliation pa
    LEFT JOIN ecost2db.organisation_address oa ON oa.id = pa.work_address_id
    LEFT JOIN ecost2db.organisation o ON o.id = oa.organisation_id
    LEFT JOIN ecost2db.organisation_address opa ON opa.id = o.primary_address_id
    GROUP BY pa.user_id
)
SELECT COUNT(*) AS users_with_rows,
       MAX(p.n_rows) AS max_rows_per_user,
       SUM(p.n_rows > 1) AS users_2plus_rows,
       SUM(p.n_rows > 1 AND p.n_countries > 1) AS users_2plus_rows_different_countries,
       SUM(p.n_rows > 1 AND u.primary_professional_affiliation_id IS NULL) AS users_2plus_rows_no_primary,
       SUM(p.n_rows > 1 AND u.primary_professional_affiliation_id IN
           (SELECT x.id FROM ecost2db.professional_affiliation x WHERE x.user_id = u.id)) AS users_2plus_rows_primary_is_own_row,
       (SELECT COUNT(*)
          FROM ecost2db.user u2
          JOIN ecost2db.professional_affiliation x ON x.id = u2.primary_professional_affiliation_id
         WHERE u2.duplicate_of_id IS NULL AND u2.is_deleted IS NULL AND x.user_id <> u2.id) AS primary_points_to_other_users_row
FROM per_user p
JOIN ecost2db.user u ON u.id = p.user_id AND u.duplicate_of_id IS NULL AND u.is_deleted IS NULL;

-- Probe 24 (ANSWERED 11 Dec, q24.csv). Are the users without a primary affiliation mostly inactive accounts?
-- Population: users with duplicate_of_id IS NULL AND is_deleted IS NULL, split by is_active. Run as one statement.
SELECT u.is_active,
       COUNT(*) AS users,
       SUM(u.primary_professional_affiliation_id IS NULL) AS without_primary,
       SUM(u.primary_professional_affiliation_id IS NOT NULL) AS with_primary
FROM ecost2db.`user` u
WHERE u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
GROUP BY u.is_active;
