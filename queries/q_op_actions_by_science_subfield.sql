-- STATUS: untested
-- Science sub fields with the % of Actions (approved proposals) in which each is represented, per SGA.
-- Result file: queries/results/q_op_actions_by_science_subfield_<starting_year>-<ending_year>_<yyyymmdd>.csv (grouped counts, no personal data)
-- INPUT: :starting_year and :ending_year (calendar years). Window = 1 Nov :starting_year to 31 Oct :ending_year; one result row per FP9 SGA
--   period fully inside it (GLOSSARY "SGA period"; dates from ecost2db.specific_grant_agreement). Example: 2024 and 2026 -> SGA 2.1 (2024-11-01 to 2025-10-31) and SGA 2.2.
--   HeidiSQL/DBeaver ask for both values when the statement runs. Run as one statement.
-- POPULATION "approved proposals": ecostdb.sesa_proposal.statusId = 10 (New Action, Approved; GLOSSARY) and deleted = 0, that became an Action:
--   sesa_proposedAction.action_number = cost_action.code (JOIN_GUIDE section 6), Innovator Grants (domain_id 13) excluded.
--   A proposal belongs to the SGA in which its Action STARTS (cost_action.start_date); proposals whose Action has no start date yet are not in any SGA.
-- MAIN PROPOSER: sesa_Participant.participationType_id = 1, statusId = 5 (accepted), deleted = 0. n_main_proposers should equal n_proposals; a difference means
--   a proposal without (or with several) main-proposer rows.
-- v1 tables are needed because the Open Call (SESA) exists only in v1 (CONTEXT rule 35).
-- SCIENCE SUB FIELDS: as in q_op_actions_min_2_subfields.sql (sesa_proposal_expertise_combined -> classification_ResearchArea -> classification_ScienceSubfield).
--   An Action counts once per sub field however many of its research areas fall in it. The percentages do not add to 100 (an Action has several sub fields).
--   Every sub field appears in every SGA, with 0 where no Action has it; the denominator is all approved proposals of the SGA (n_actions).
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
totals AS (
    SELECT sga, COUNT(*) AS n_actions FROM approved GROUP BY sga
),
pairs AS (                       -- distinct (proposal, sub field)
    SELECT DISTINCT a.sga, a.proposal_id, ss.id AS subfield_id
    FROM approved a
    JOIN ecost2db.sesa_proposal_expertise_combined e ON e.proposal_id = a.proposal_id
    JOIN ecostdb.classification_ResearchArea ra      ON ra.id = e.classification_research_area_id
    JOIN ecostdb.classification_ScienceSubfield ss   ON ss.id = ra.classification_science_subfield_id
)
SELECT t.sga,
       sf.title                                                            AS science_field,
       ss.title                                                            AS science_subfield,
       t.n_actions,
       COUNT(pr.proposal_id)                                               AS n_actions_with_subfield,
       ROUND(100 * COUNT(pr.proposal_id) / t.n_actions, 1)                 AS pct_actions
FROM totals t
CROSS JOIN ecostdb.classification_ScienceSubfield ss
JOIN ecostdb.classification_ScienceField sf ON sf.id = ss.classification_science_field_id
LEFT JOIN pairs pr ON pr.sga = t.sga AND pr.subfield_id = ss.id
GROUP BY t.sga, sf.title, ss.title, t.n_actions
ORDER BY t.sga, pct_actions DESC, ss.title;
