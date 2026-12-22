-- STATUS: untested
-- % of main proposers of approved proposals who come from an Inclusiveness Target Country (ITC), per SGA.
-- Result file: queries/results/q_op_main_proposers_itc_<starting_year>-<ending_year>_<yyyymmdd>.csv (grouped counts, no personal data)
-- INPUT: :starting_year and :ending_year (calendar years). Window = 1 Nov :starting_year to 31 Oct :ending_year; one result row per FP9 SGA
--   period fully inside it (GLOSSARY "SGA period"; dates from ecost2db.specific_grant_agreement). Example: 2024 and 2026 -> SGA 2.1 (2024-11-01 to 2025-10-31) and SGA 2.2.
--   HeidiSQL/DBeaver ask for both values when the statement runs. Run as one statement.
-- POPULATION "approved proposals": ecostdb.sesa_proposal.statusId = 10 (New Action, Approved; GLOSSARY) and deleted = 0, that became an Action:
--   sesa_proposedAction.action_number = cost_action.code (JOIN_GUIDE section 6), Innovator Grants (domain_id 13) excluded.
--   A proposal belongs to the SGA in which its Action STARTS (cost_action.start_date); proposals whose Action has no start date yet are not in any SGA.
-- MAIN PROPOSER: sesa_Participant.participationType_id = 1, statusId = 5 (accepted), deleted = 0. n_main_proposers should equal n_proposals; a difference means
--   a proposal without (or with several) main-proposer rows.
-- v1 tables are needed because the Open Call (SESA) exists only in v1 (CONTEXT rule 35).
-- ITC: the proposal-time snapshot sesa_Participant.isITC = 1 (JOIN_GUIDE section 6: the right source for proposal-level KPIs, not the current affiliation).
--   It is the country of the institution given in the proposal. Percentage over main proposers with a non-null isITC (n_flag_known).
WITH sga AS (
    SELECT s.name AS sga, s.start_date AS p_start, s.end_date AS p_end
    FROM ecost2db.specific_grant_agreement s
    WHERE s.name LIKE 'FP9-SGA%'
      AND s.start_date >= STR_TO_DATE(CONCAT(:starting_year, '-11-01'), '%Y-%m-%d')
      AND s.end_date   <= STR_TO_DATE(CONCAT(:ending_year, '-10-31'), '%Y-%m-%d')
),
approved AS (                     -- one row per approved proposal, with its SGA and the Open Call year
    SELECT sp.id AS proposal_id, CAST(cal.year AS UNSIGNED) AS oc_year, sga.sga
    FROM ecostdb.sesa_proposal sp
    JOIN ecostdb.sesa_calendar cal ON cal.id = sp.calendar_id AND cal.deleted = 0
    JOIN (SELECT DISTINCT proposal_id, action_number FROM ecostdb.sesa_proposedAction) pa ON pa.proposal_id = sp.id
    JOIN ecost2db.cost_action ca   ON ca.code = pa.action_number AND ca.domain_id <> 13 AND ca.start_date IS NOT NULL
    JOIN sga                       ON ca.start_date BETWEEN sga.p_start AND sga.p_end
    WHERE sp.statusId = 10 AND sp.deleted = 0
),
main AS (                       -- the main proposer of each approved proposal
    SELECT a.sga, a.proposal_id, a.oc_year, p.birth_year, p.gender, p.isITC, p.is_young_researcher
    FROM approved a
    JOIN ecostdb.sesa_Participant p ON p.proposal_id = a.proposal_id
     AND p.participationType_id = 1 AND p.statusId = 5 AND p.deleted = 0
)
SELECT sga,
       COUNT(DISTINCT proposal_id)                                         AS n_proposals,
       COUNT(*)                                                            AS n_main_proposers,
       SUM(isITC IS NOT NULL)                                              AS n_flag_known,
       SUM(isITC = 1)                                                      AS n_itc,
       ROUND(100 * SUM(isITC = 1) / NULLIF(SUM(isITC IS NOT NULL), 0), 1)  AS pct_itc
FROM main
GROUP BY sga
ORDER BY sga;
