-- 05 KPI building blocks. Compose these with 01 and 02.
-- Based on dev/queries_kpi_dev/q_country_itc_pct_participation_v2.sql (the PREFERRED method, view-based; v1 parses nodeId and differs slightly in past windows; benchmark values for the 2025-26 window: JOIN_GUIDE section 2) and the handover KPI definitions.
-- Set the reporting window with the @variables.

SET @start_y = 2025, @start_m = 11, @end_y = 2026, @end_m = 10;

-- 5a. Actions ongoing in the window (Innovator Grants excluded)
CREATE TEMPORARY TABLE IF NOT EXISTS tmp_actions AS
SELECT id, code, start_date, end_date
FROM ecost2db.cost_action
WHERE domain_id <> 13
  AND (YEAR(start_date) < @end_y   OR (YEAR(start_date) = @end_y   AND MONTH(start_date) <= @end_m))
  AND (YEAR(end_date)   > @start_y OR (YEAR(end_date)   = @start_y AND MONTH(end_date)   >= @start_m));

-- 5b. (Action, ITC country) participation = MC delegates UNION WG members
SELECT DISTINCT cost_action_id, country_affiliation_id
FROM (
    SELECT m.cost_action_id, m.country_affiliation_id
    FROM ecost2db.cost_action_member_country_nomination m
    UNION
    SELECT wg.action_cgs_action_id, c.affiliation_id
    FROM ecostdb.nomination_nomination nn
    JOIN ecost2db.user u ON u.id = nn.user_user_user_id AND u.is_deleted IS NULL AND u.is_active = 1
    JOIN ecostdb.action_workgroup wg ON wg.id = CONVERT(IF(nn.position IN ('WG_MEMBER', 'WG_LEADER'), nn.nodeId, NULL), UNSIGNED)
    JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
    JOIN ecost2db.organisation_address oa ON oa.id = pa.work_address_id
    JOIN ecost2db.organisation o ON o.id = oa.organisation_id
    JOIN ecost2db.organisation_address opa ON opa.id = o.primary_address_id
    JOIN ecost2db.country c ON c.code = opa.country_code
    WHERE nn.position = 'WG_MEMBER' AND nn.expired IS FALSE AND nn.deleted IS FALSE
) p
JOIN tmp_actions ta ON ta.id = p.cost_action_id
JOIN ecost2db.country_affiliation ca ON ca.id = p.country_affiliation_id AND ca.is_itc = 1;
-- % of Actions per ITC = COUNT(*) per country / (SELECT COUNT(*) FROM tmp_actions)

-- 5c. Share of women among MC Chairs (similar for any position and attribute)
SELECT AVG(u.gender_code = 'F') AS share_women
FROM ecostdb.nomination_nomination nn
JOIN tmp_actions ta ON ta.id = CAST(SUBSTRING_INDEX(nn.nodeId, '.', 1) AS UNSIGNED)
JOIN ecost2db.user u ON u.id = nn.user_user_user_id
WHERE nn.position = 'MC_CHAIR' AND nn.expired = 0 AND nn.deleted = 0;

-- 5d. Young researcher test (age <= 40 in the reference year)
--     u.birth_year >= @start_y - 40

-- 5e. Proposal-level ITC share (handover KPI "% of ITCs at proposal level"): snapshot flags on sesa_Participant
--     ITC share of the unique COST countries in each submitted proposal needs the country list per proposal:
SELECT p.proposal_id,
       COUNT(DISTINCT p.institution_CountryId) AS countries,
       COUNT(DISTINCT CASE WHEN ca.is_itc = 1 THEN p.institution_CountryId END) AS itc_countries
FROM ecostdb.sesa_Participant p
JOIN ecostdb.sesa_proposal sp ON sp.id = p.proposal_id AND sp.statusId NOT IN (1, 12)
JOIN ecost2db.country_affiliation ca ON ca.id = p.institution_CountryId
WHERE p.statusId = 5 AND p.deleted = 0
GROUP BY p.proposal_id;
-- The handover restricts to COST countries; add a filter on ca.affiliation_category_code once its values are known (00_schema_checks).
