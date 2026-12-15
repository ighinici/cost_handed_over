-- STATUS: untested (the region codes were checked with a probe; the main query has not been run)
-- MC delegates and WG members from EU Outermost Regions, by SGA period (SGA 1.1 to 2.1).
-- UNTESTED draft. Region codes checked against the probe; the main query itself has not been run.
-- Region of a person = region of the work address of the primary affiliation (organisation_address.region_id).
-- People are counted once per type, period and region (a person in both MC and WG counts in both columns).

-- 1. PROBE (already run, result in misc_info/probe_query_results/q_outermost_regions.csv): region codes are FR91-FR94, ES7/ES70, PT20, PT3/PT30; Mayotte is not in the table.

-- 2. MAIN QUERY
WITH
-- SGA periods (GLOSSARY.md), 1 Nov - 31 Oct
periods AS (
    SELECT 'SGA11' AS sga, DATE '2021-11-01' AS p_start, DATE '2022-10-31' AS p_end
    UNION ALL SELECT 'SGA12', DATE '2022-11-01', DATE '2023-10-31'
    UNION ALL SELECT 'SGA13', DATE '2023-11-01', DATE '2024-10-31'
    UNION ALL SELECT 'SGA21', DATE '2024-11-01', DATE '2025-10-31'
    UNION ALL SELECT 'SGA22', DATE '2025-11-01', DATE '2026-10-31'
),
outermost_regions AS (                         -- level-2 region.code -> label (codes from probe)
    SELECT 'France: French Guyana'    AS region_label, 'FR93' AS code_prefix
    UNION ALL SELECT 'France: Guadeloupe',    'FR91'
    UNION ALL SELECT 'France: Martinique',    'FR92'
    UNION ALL SELECT 'France: Reunion',       'FR94'
    UNION ALL SELECT 'Spain: Canary Islands', 'ES70'
    UNION ALL SELECT 'Portugal: Azores',      'PT20'
    UNION ALL SELECT 'Portugal: Madeira',     'PT30'
),
user_region AS (
    SELECT u.id AS user_id, o.region_label
    FROM ecost2db.user u
    JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
    JOIN ecost2db.organisation_address oa     ON oa.id = pa.work_address_id
    JOIN ecost2db.region r                    ON r.code = oa.region_id
    JOIN outermost_regions o                  ON r.code LIKE CONCAT(o.code_prefix, '%')
    WHERE u.duplicate_of_id IS NULL
      AND u.is_deleted IS NULL
),
-- MC delegates and WG members with their Action
nominations AS (
    SELECT 'MC' AS member_type, nn.user_user_user_id AS user_id,
           CAST(SUBSTRING_INDEX(nn.nodeId, '.', 1) AS UNSIGNED) AS action_id,
           nn.startDate, nn.endDate
    FROM ecostdb.nomination_nomination nn
    WHERE nn.position = 'MC_DELEGATE' AND nn.deleted = 0
    UNION ALL
    SELECT 'WG', nn.user_user_user_id, wg.action_cgs_action_id, nn.startDate, nn.endDate
    FROM ecostdb.nomination_nomination nn
    JOIN ecostdb.action_workgroup wg
      ON wg.id = CONVERT(IF(nn.position = 'WG_MEMBER', nn.nodeId, NULL), UNSIGNED)
     AND wg.deleted = 0
    WHERE nn.position = 'WG_MEMBER' AND nn.deleted = 0
),
-- who was a member of an ongoing Action during which period
member_period AS (
    SELECT DISTINCT p.sga, n.member_type, ur.region_label, ur.user_id
    FROM nominations n
    JOIN user_region ur       ON ur.user_id = n.user_id
    JOIN ecost2db.cost_action a ON a.id = n.action_id AND a.domain_id <> 13
    JOIN periods p
      ON n.startDate <= p.p_end   AND COALESCE(n.endDate, '9999-12-31') >= p.p_start   -- nomination overlaps period
     AND a.start_date <= p.p_end  AND COALESCE(a.end_date, '9999-12-31') >= p.p_start  -- Action ongoing in period
),
counts AS (
    SELECT region_label, sga, member_type, COUNT(*) AS members
    FROM member_period
    GROUP BY region_label, sga, member_type
)
SELECT o.region_label,
       COALESCE(SUM(CASE WHEN c.sga = 'SGA11' AND c.member_type = 'MC' THEN c.members END), 0) AS MC_members_SGA11,
       COALESCE(SUM(CASE WHEN c.sga = 'SGA12' AND c.member_type = 'MC' THEN c.members END), 0) AS MC_members_SGA12,
       COALESCE(SUM(CASE WHEN c.sga = 'SGA13' AND c.member_type = 'MC' THEN c.members END), 0) AS MC_members_SGA13,
       COALESCE(SUM(CASE WHEN c.sga = 'SGA21' AND c.member_type = 'MC' THEN c.members END), 0) AS MC_members_SGA21,
       COALESCE(SUM(CASE WHEN c.sga = 'SGA22' AND c.member_type = 'MC' THEN c.members END), 0) AS MC_members_SGA22,
       COALESCE(SUM(CASE WHEN c.sga = 'SGA11' AND c.member_type = 'WG' THEN c.members END), 0) AS WG_members_SGA11,
       COALESCE(SUM(CASE WHEN c.sga = 'SGA12' AND c.member_type = 'WG' THEN c.members END), 0) AS WG_members_SGA12,
       COALESCE(SUM(CASE WHEN c.sga = 'SGA13' AND c.member_type = 'WG' THEN c.members END), 0) AS WG_members_SGA13,
       COALESCE(SUM(CASE WHEN c.sga = 'SGA21' AND c.member_type = 'WG' THEN c.members END), 0) AS WG_members_SGA21,
       COALESCE(SUM(CASE WHEN c.sga = 'SGA22' AND c.member_type = 'WG' THEN c.members END), 0) AS WG_members_SGA22
FROM outermost_regions o
LEFT JOIN counts c ON c.region_label = o.region_label
GROUP BY o.region_label
ORDER BY o.region_label;
