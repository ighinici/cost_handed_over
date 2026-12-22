-- STATUS: untested
-- % of all Actions (approved proposals) that cover at least 3 science sub fields, per SGA.
-- Result file: queries/results/q_op_actions_min_3_subfields_<starting_year>-<ending_year>_<yyyymmdd>.csv (grouped counts, no personal data)
-- INPUT: :starting_year and :ending_year (calendar years). Window = 1 Nov :starting_year to 31 Oct :ending_year; one result row per FP9 SGA
--   period fully inside it (GLOSSARY "SGA period"; dates from ecost2db.specific_grant_agreement). Example: 2024 and 2026 -> SGA 2.1 (2024-11-01 to 2025-10-31) and SGA 2.2.
--   HeidiSQL/DBeaver ask for both values when the statement runs. Run as one statement.
-- POPULATION "approved proposals": ecostdb.sesa_proposal.statusId = 10 (New Action, Approved; GLOSSARY) and deleted = 0, that became an Action:
--   sesa_proposedAction.action_number = cost_action.code (JOIN_GUIDE section 6), Innovator Grants (domain_id 13) excluded.
--   A proposal belongs to the SGA in which its Action STARTS (cost_action.start_date); proposals whose Action has no start date yet are not in any SGA.
-- MAIN PROPOSER: sesa_Participant.participationType_id = 1, statusId = 5 (accepted), deleted = 0. n_main_proposers should equal n_proposals; a difference means
--   a proposal without (or with several) main-proposer rows.
-- v1 tables are needed because the Open Call (SESA) exists only in v1 (CONTEXT rule 35).
-- SCIENCE SUB FIELDS of a proposal: its research areas (ecost2db.sesa_proposal_expertise_combined: the Science-Officer-customised set where it exists, else the proposer's own,
--   VIEWS.md) -> classification_ResearchArea.classification_science_subfield_id -> classification_ScienceSubfield. Distinct sub fields per proposal.
--   A proposal with no research area counts as 0 sub fields and stays in the denominator. (action_Expertise is not used: its key is documented as a proposedAction id
--   but the platform view grid_statistics_actions compares it with cost_action.id; unresolved.)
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
per_proposal AS (
    SELECT a.sga, a.proposal_id, COUNT(DISTINCT ss.id) AS n_subfields
    FROM approved a
    LEFT JOIN ecost2db.sesa_proposal_expertise_combined e ON e.proposal_id = a.proposal_id
    LEFT JOIN ecostdb.classification_ResearchArea ra      ON ra.id = e.classification_research_area_id
    LEFT JOIN ecostdb.classification_ScienceSubfield ss   ON ss.id = ra.classification_science_subfield_id
    GROUP BY a.sga, a.proposal_id
)
SELECT sga,
       COUNT(*)                                               AS n_actions,
       SUM(n_subfields = 0)                                   AS n_without_expertise,
       SUM(n_subfields >= 3)                                  AS n_with_at_least_3,
       ROUND(100 * SUM(n_subfields >= 3) / COUNT(*), 1)       AS pct_at_least_3
FROM per_proposal
GROUP BY sga
ORDER BY sga;
