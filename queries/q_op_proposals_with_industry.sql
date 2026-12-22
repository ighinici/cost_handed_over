-- STATUS: untested
-- % of approved proposals that feature participants from industry / SMEs, per SGA.
-- Result file: queries/results/q_op_proposals_with_industry_<starting_year>-<ending_year>_<yyyymmdd>.csv (grouped counts, no personal data)
-- INPUT: :starting_year and :ending_year (calendar years). Window = 1 Nov :starting_year to 31 Oct :ending_year; one result row per FP9 SGA
--   period fully inside it (GLOSSARY "SGA period"; dates from ecost2db.specific_grant_agreement). Example: 2024 and 2026 -> SGA 2.1 (2024-11-01 to 2025-10-31) and SGA 2.2.
--   HeidiSQL/DBeaver ask for both values when the statement runs. Run as one statement.
-- POPULATION "approved proposals": ecostdb.sesa_proposal.statusId = 10 (New Action, Approved; GLOSSARY) and deleted = 0, that became an Action:
--   sesa_proposedAction.action_number = cost_action.code (JOIN_GUIDE section 6), Innovator Grants (domain_id 13) excluded.
--   A proposal belongs to the SGA in which its Action STARTS (cost_action.start_date); proposals whose Action has no start date yet are not in any SGA.
-- MAIN PROPOSER: sesa_Participant.participationType_id = 1, statusId = 5 (accepted), deleted = 0. n_main_proposers should equal n_proposals; a difference means
--   a proposal without (or with several) main-proposer rows.
-- v1 tables are needed because the Open Call (SESA) exists only in v1 (CONTEXT rule 35).
-- PARTICIPANTS: all accepted proposers (sesa_Participant.statusId = 5, deleted = 0), not only the main proposer.
-- INDUSTRY / SME: sesa_Participant.organisation_sector_code at proposal time. 'PRC' = business enterprise (SME), 'PUB' = business enterprise (large)
--   (JOIN_GUIDE section 2, the platform's own odd codes). pct_business counts PRC or PUB ("industry/SMEs"); pct_sme counts PRC only.
--   Which codes the column really holds is NOT verified (assumed to be the organisation_sector codes): check SELECT organisation_sector_code, COUNT(*) ... GROUP BY 1.
--   Participants with no sector code cannot count; n_proposals_with_sector says how many proposals have at least one participant with a code.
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
    SELECT a.sga, a.proposal_id,
           MAX(p.organisation_sector_code IN ('PRC', 'PUB'))   AS has_business,
           MAX(p.organisation_sector_code = 'PRC')             AS has_sme,
           MAX(p.organisation_sector_code IS NOT NULL AND p.organisation_sector_code <> '') AS has_sector_data
    FROM approved a
    LEFT JOIN ecostdb.sesa_Participant p ON p.proposal_id = a.proposal_id AND p.statusId = 5 AND p.deleted = 0
    GROUP BY a.sga, a.proposal_id
)
SELECT sga,
       COUNT(*)                                       AS n_proposals,
       SUM(has_sector_data)                           AS n_proposals_with_sector,
       SUM(has_business)                              AS n_with_business,
       ROUND(100 * SUM(has_business) / COUNT(*), 1)   AS pct_business,
       SUM(has_sme)                                   AS n_with_sme,
       ROUND(100 * SUM(has_sme) / COUNT(*), 1)        AS pct_sme
FROM per_proposal
GROUP BY sga
ORDER BY sga;
