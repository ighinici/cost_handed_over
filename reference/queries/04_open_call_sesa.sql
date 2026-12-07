-- 04 Open Call (SESA). Almost all v1, linked to v2 by user.id and Action code.
-- Source: Q_count_propos_time.txt, Q_RPM.txt, Q_PR1.txt, Handover.docx.

-- 4a. Proposals per call, with submission outcome
SELECT cal.reference_prefix AS call_ref,
       sp.id AS proposal_id,
       sp.statusId,
       CASE WHEN sp.statusId IN (1, 12) THEN 'not submitted'
            WHEN sp.statusId = 10 THEN 'successful'
            WHEN sp.statusId = 8  THEN 'unsuccessful'
            ELSE 'other / in process' END AS outcome
FROM ecostdb.sesa_proposal sp
JOIN ecostdb.sesa_calendar cal ON cal.id = sp.calendar_id;

-- 4b. Proposers per proposal (accepted participants), with v2 user data
SELECT sp.id AS proposal_id,
       p.participationType_id,          -- 1 = main proposer
       u.id AS user_id, u.first_name, u.last_name
FROM ecostdb.sesa_proposal sp
JOIN ecostdb.sesa_Participant p ON p.proposal_id = sp.id AND p.statusId = 5 AND p.deleted = 0
JOIN ecost2db.user u            ON u.id = p.userId;

-- 4b2. Proposal-level snapshot flags (use these for 'KPI at proposal level'; no need for current affiliation)
SELECT p.proposal_id,
       COUNT(*)                         AS proposers,
       SUM(p.isITC)                     AS itc_proposers,
       SUM(p.is_young_researcher)       AS young_proposers,
       COUNT(DISTINCT p.institution_CountryId) AS countries
FROM ecostdb.sesa_Participant p
WHERE p.statusId = 5 AND p.deleted = 0
GROUP BY p.proposal_id;

-- 4c. Proposals with at least 7 accepted proposers (signalling query; the existing one also
--     filters by date relative to collection_EndDate, see Q_count_propos_time.txt)
SELECT proposal_id, COUNT(*) AS n_proposers
FROM ecostdb.sesa_Participant
WHERE statusId = 5 AND deleted = 0
GROUP BY proposal_id
HAVING COUNT(*) >= 7;

-- 4d. Evaluations (type_id: 1 IER, 2 CER, 3/4 review panel)
SELECT ev.proposal_id, ev.type_id, ev.stage_id, ev.user_id, ev.selectedExpert_id   -- note the underscore
FROM ecostdb.sesa_Evaluation ev;

-- 4d2. Proposal -> Action through the proposal itself (sesa_proposal.actionNumber is also the Action code)
SELECT sp.id AS proposal_id, sp.actionNumber, ca.id AS cost_action_id, ca.code
FROM ecostdb.sesa_proposal sp
JOIN ecost2db.cost_action ca ON ca.code = sp.actionNumber;

-- 4e. Proposal -> Action -> PR1 report
SELECT ca.code, pr1.*
FROM ecostdb.action_reportPR1 pr1
JOIN ecost2db.cost_action ca       ON ca.id = pr1.actionId
JOIN ecostdb.sesa_proposedAction pa ON pa.action_number = ca.code
JOIN ecostdb.sesa_proposal sp      ON sp.id = pa.proposal_id
WHERE ca.code LIKE 'CA23%';
