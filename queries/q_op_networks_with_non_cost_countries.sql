-- STATUS: untested
-- % of approved proposals ((future) networks) that attracted participants from non-COST countries, per SGA.
-- Result file: queries/results/q_op_networks_with_non_cost_countries_<starting_year>-<ending_year>_<yyyymmdd>.csv (grouped counts, no personal data)
-- INPUT: :starting_year and :ending_year (calendar years). Window = 1 Nov :starting_year to 31 Oct :ending_year; one result row per FP9 SGA
--   period fully inside it (GLOSSARY "SGA period"; dates from ecost2db.specific_grant_agreement). Example: 2024 and 2026 -> SGA 2.1 (2024-11-01 to 2025-10-31) and SGA 2.2.
--   HeidiSQL/DBeaver ask for both values when the statement runs. Run as one statement.
-- POPULATION "approved proposals": ecostdb.sesa_proposal.statusId = 10 (New Action, Approved; GLOSSARY) and deleted = 0, that became an Action:
--   sesa_proposedAction.action_number = cost_action.code (JOIN_GUIDE section 6), Innovator Grants (domain_id 13) excluded.
--   A proposal belongs to the SGA in which its Action STARTS (cost_action.start_date); proposals whose Action has no start date yet are not in any SGA.
-- MAIN PROPOSER: sesa_Participant.participationType_id = 1, statusId = 5 (accepted), deleted = 0. n_main_proposers should equal n_proposals; a difference means
--   a proposal without (or with several) main-proposer rows.
-- v1 tables are needed because the Open Call (SESA) exists only in v1 (CONTEXT rule 35).
-- PARTICIPANTS: all accepted proposers (statusId = 5, deleted = 0). Country = sesa_Participant.institution_CountryId (a country_affiliation id, JOIN_GUIDE section 1),
--   i.e. the country of the institution given in the proposal.
-- NON-COST COUNTRY: affiliation category other than CFM (Full Member) and CCM (Cooperating Member); is_cost_country = 1 only for those two (LOOKUP_TABLES).
--   So CPM (South Africa), NNC, IPC and the international/EU categories all count as non-COST.
-- DEPRECATED ids: five countries have an old deprecated row (e.g. Armenia, Ukraine, Albania, Georgia, categorised NNC) next to the current one (CFM). A proposal that stored an
--   old id would look non-COST, so the category is taken from the CURRENT row (country_affiliation.code = country.code, country.affiliation_id) when it exists.
-- Participants without a country are ignored (n_proposals_with_country counts proposals with at least one participant that has one).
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
           MAX(COALESCE(cur.affiliation_category_code, pc.affiliation_category_code) NOT IN ('CFM', 'CCM')) AS has_non_cost,
           MAX(pc.id IS NOT NULL)                                                                         AS has_country
    FROM approved a
    LEFT JOIN ecostdb.sesa_Participant p   ON p.proposal_id = a.proposal_id AND p.statusId = 5 AND p.deleted = 0
    LEFT JOIN ecost2db.country_affiliation pc ON pc.id = p.institution_CountryId
    LEFT JOIN ecost2db.country c           ON c.code = pc.code
    LEFT JOIN ecost2db.country_affiliation cur ON cur.id = c.affiliation_id
    GROUP BY a.sga, a.proposal_id
)
SELECT sga,
       COUNT(*)                                          AS n_proposals,
       SUM(has_country)                                  AS n_proposals_with_country,
       SUM(has_non_cost)                                 AS n_with_non_cost,
       ROUND(100 * SUM(has_non_cost) / COUNT(*), 1)      AS pct_with_non_cost
FROM per_proposal
GROUP BY sga
ORDER BY sga;
