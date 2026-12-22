-- STATUS: untested
-- % of main proposers of approved proposals who are young researchers (YRI), per SGA.
-- Result file: queries/results/q_op_main_proposers_young_researchers_<starting_year>-<ending_year>_<yyyymmdd>.csv (grouped counts, no personal data)
-- INPUT: :starting_year and :ending_year (calendar years). Window = 1 Nov :starting_year to 31 Oct :ending_year; one result row per FP9 SGA
--   period fully inside it (GLOSSARY "SGA period"; dates from ecost2db.specific_grant_agreement). Example: 2024 and 2026 -> SGA 2.1 (2024-11-01 to 2025-10-31) and SGA 2.2.
--   HeidiSQL/DBeaver ask for both values when the statement runs. Run as one statement.
-- POPULATION "approved proposals": ecostdb.sesa_proposal.statusId = 10 (New Action, Approved; GLOSSARY) and deleted = 0, that became an Action:
--   sesa_proposedAction.action_number = cost_action.code (JOIN_GUIDE section 6), Innovator Grants (domain_id 13) excluded.
--   A proposal belongs to the SGA in which its Action STARTS (cost_action.start_date); proposals whose Action has no start date yet are not in any SGA.
-- MAIN PROPOSER: sesa_Participant.participationType_id = 1, statusId = 5 (accepted), deleted = 0. n_main_proposers should equal n_proposals; a difference means
--   a proposal without (or with several) main-proposer rows.
-- v1 tables are needed because the Open Call (SESA) exists only in v1 (CONTEXT rule 35).
-- YOUNG RESEARCHER (official definition, CONTEXT rule 32): oc_year - birth_year <= 40, birth year = sesa_Participant.birth_year, reference year = year of the Open Call.
--   pct_young uses it; pct_young_flag uses the stored snapshot sesa_Participant.is_young_researcher for comparison (they agree for about 95% of boundary rows).
--   Percentages are over main proposers with a known birth year (n_known_birth_year); the rest are shown, not counted as non-young.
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
       COUNT(DISTINCT proposal_id)                                           AS n_proposals,
       COUNT(*)                                                              AS n_main_proposers,
       SUM(birth_year IS NOT NULL)                                           AS n_known_birth_year,
       SUM(birth_year IS NOT NULL AND oc_year - birth_year <= 40)            AS n_young,
       ROUND(100 * SUM(birth_year IS NOT NULL AND oc_year - birth_year <= 40) / NULLIF(SUM(birth_year IS NOT NULL), 0), 1) AS pct_young,
       ROUND(100 * SUM(is_young_researcher = 1) / NULLIF(SUM(is_young_researcher IS NOT NULL), 0), 1)                     AS pct_young_flag
FROM main
GROUP BY sga
ORDER BY sga;
