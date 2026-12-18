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

-- 5f. SGA periods as a CTE (GLOSSARY.md "SGA period": one year, 1 Nov - 31 Oct). Paste it at the top of a query and join on the overlap.
--     Extend the list when a new period starts (3.1 = 2026-11-01 to 2027-10-31, 3.2 = 2027-11-01 to 2028-10-31).
WITH periods AS (
    SELECT 'SGA11' AS sga, DATE '2021-11-01' AS p_start, DATE '2022-10-31' AS p_end
    UNION ALL SELECT 'SGA12', DATE '2022-11-01', DATE '2023-10-31'
    UNION ALL SELECT 'SGA13', DATE '2023-11-01', DATE '2024-10-31'
    UNION ALL SELECT 'SGA21', DATE '2024-11-01', DATE '2025-10-31'
    UNION ALL SELECT 'SGA22', DATE '2025-11-01', DATE '2026-10-31'
)
SELECT * FROM periods;

-- 5g. MC and WG nominations with their Action, safe for every MC_ and WG_ position (FINDINGS section 4, probes 6 and 7, 18 Dec 2026).
--     Pattern verified by those probes; this combined statement was validated statically only, not run.
--     - nodeId is read only when it starts with digits followed by a dot or the end ('535', '535.23', chairs '535.x').
--       A UUID nodeId (all MC_OBSERVER_SPECIFIC_ORGANISATION rows) then gives a NULL Action instead of the warning
--       "Truncated incorrect INTEGER value" and a wrong Action. Never cast nodeId directly for a broad set of positions such as
--       all MC_ ones; the guarded CASE is what makes the broad set safe. (LIKE 'MC\_%' escapes the underscore; today it selects
--       the same positions as LIKE 'MC%'.)
--     - MC_ positions: the first part of nodeId is an Action id (probe 7: 100% match for every MC_ position except
--       MC_OBSERVER_PARTNER_MEMBER, whose numeric nodeId matches no Action, and MC_OBSERVER_SPECIFIC_ORGANISATION, a UUID).
--     - WG_ positions: the whole nodeId is action_workgroup.id (probe 7: every row matches).
--     Count people per type and SGA period (a person counts once per type and period); add the 5f CTE `periods` in front.
WITH nominations AS (
    SELECT 'MC' AS member_type, nn.user_user_user_id AS user_id,
           CASE WHEN nn.nodeId REGEXP '^[0-9]+(\\.|$)'
                THEN CAST(SUBSTRING_INDEX(nn.nodeId, '.', 1) AS UNSIGNED) END AS action_id,
           nn.startDate, nn.endDate
    FROM ecostdb.nomination_nomination nn
    WHERE nn.position LIKE 'MC\\_%' AND nn.deleted = 0
    UNION ALL
    SELECT 'WG', nn.user_user_user_id, wg.action_cgs_action_id, nn.startDate, nn.endDate
    FROM ecostdb.nomination_nomination nn
    JOIN ecostdb.action_workgroup wg
      ON wg.id = CASE WHEN nn.nodeId REGEXP '^[0-9]+$' THEN CAST(nn.nodeId AS UNSIGNED) END
     AND wg.deleted = 0
    WHERE nn.position LIKE 'WG\\_%' AND nn.deleted = 0
),
periods AS (
    SELECT 'SGA22' AS sga, DATE '2025-11-01' AS p_start, DATE '2026-10-31' AS p_end
)
SELECT p.sga, n.member_type, COUNT(DISTINCT n.user_id) AS people
FROM nominations n
JOIN ecost2db.cost_action a ON a.id = n.action_id AND a.domain_id <> 13
JOIN periods p
  ON n.startDate <= p.p_end AND COALESCE(n.endDate, '9999-12-31') >= p.p_start     -- nomination overlaps the period
 AND a.start_date <= p.p_end AND COALESCE(a.end_date, '9999-12-31') >= p.p_start   -- Action ongoing in the period
GROUP BY p.sga, n.member_type;
--     Only MC_DELEGATE / WG_MEMBER (no chairs, substitutes, observers, WG leaders): replace the position filters by = 'MC_DELEGATE' / = 'WG_MEMBER'.
--     Open: whether nominations should count only if they overlap the period or only if not expired (OPEN_QUESTIONS 13).
