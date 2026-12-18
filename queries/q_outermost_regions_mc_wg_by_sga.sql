-- STATUS: run 2026-12-18 (queries/results/q_outermost_regions_mc_wg_by_sga_0_20261218.csv and _1_20261218.csv; probe 7 rerun confirms chairs and vice-chairs map to Actions)
-- MC and WG members from EU Outermost Regions, by SGA period (SGA 1.1 to 2.2). MC = every MC_ position (delegates, substitutes,
-- chair, vice-chair, observers...), WG = WG_MEMBER and WG_LEADER. Strict delegates/members only: filter on MC_DELEGATE / WG_MEMBER.
-- Input value: :use_postal_fallback  (0 = region from organisation_address.region_id only; 1 = also infer it from the postal code when region_id is empty)
-- Run it twice (0, then 1) and compare. Result files: q_outermost_regions_mc_wg_by_sga_postal0_<yyyymmdd>.csv and ..._postal1_<yyyymmdd>.csv in queries/results/.
-- MC_OBSERVER_SPECIFIC_ORGANISATION has a UUID nodeId (no Action), so it is never counted; MC_OBSERVER_PARTNER_MEMBER nodeIds match no Action (probes 6, 7, 18 Dec).
-- Region of a person = region of the work address of the primary affiliation (organisation_address.region_id).
--   Only 45% (ES), 41% (FR) and 60% (PT) of WG members' work addresses have a region_id (probe, SGA 1.2 window), so postal0 is a lower bound.
--   Postal rules (fallback only): ES 35xxx/38xxx = Canary Islands; PT 90xx-94xx = Madeira, 95xx-99xx = Azores; FR 971-974xx = Guadeloupe, Martinique, French Guyana, Reunion.
--   People with no primary affiliation (about 12% of WG members) have no work address and are never counted.
-- People are counted once per type, period and region (a person in both MC and WG counts in both columns).
-- Probes behind this query: queries/q_outermost_regions_probes.sql.

-- Statement 1 (the only one in this file)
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
-- postal code ranges, used only when :use_postal_fallback = 1 and the address has no region_id
postal_rules AS (
    SELECT 'ES' AS country_code, '35' AS pc_from, '35' AS pc_to, 'Spain: Canary Islands' AS region_label
    UNION ALL SELECT 'ES', '38',  '38',  'Spain: Canary Islands'
    UNION ALL SELECT 'PT', '90',  '94',  'Portugal: Madeira'
    UNION ALL SELECT 'PT', '95',  '99',  'Portugal: Azores'
    UNION ALL SELECT 'FR', '971', '971', 'France: Guadeloupe'
    UNION ALL SELECT 'FR', '972', '972', 'France: Martinique'
    UNION ALL SELECT 'FR', '973', '973', 'France: French Guyana'
    UNION ALL SELECT 'FR', '974', '974', 'France: Reunion'
),
-- work address of the primary affiliation, one row per person
work_address AS (
    SELECT u.id AS user_id, oa.country_code, oa.region_id,
           REPLACE(TRIM(oa.postal_code), ' ', '') AS pc
    FROM ecost2db.user u
    JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
    JOIN ecost2db.organisation_address oa     ON oa.id = pa.work_address_id
    WHERE u.duplicate_of_id IS NULL
      AND u.is_deleted IS NULL
),
-- people living in an outermost region: by region_id, else (optionally) by a well-formed postal code
user_region AS (
    SELECT wa.user_id, COALESCE(o.region_label, pr.region_label) AS region_label
    FROM work_address wa
    LEFT JOIN outermost_regions o ON o.code_prefix = wa.region_id
    LEFT JOIN postal_rules pr
           ON :use_postal_fallback = 1
          AND wa.region_id IS NULL
          AND pr.country_code = wa.country_code
          AND ((wa.country_code = 'PT'             AND wa.pc REGEXP '^[0-9]{4}(-[0-9]{3})?$')
            OR (wa.country_code IN ('ES', 'FR')    AND wa.pc REGEXP '^[0-9]{5}$'))
          AND LEFT(wa.pc, CHAR_LENGTH(pr.pc_from)) BETWEEN pr.pc_from AND pr.pc_to
    WHERE o.region_label IS NOT NULL OR pr.region_label IS NOT NULL
),
-- MC and WG members with their Action: ALL positions starting with MC_ or WG_ (list: JOIN_GUIDE section 3)
-- The Action id is only read when nodeId starts with digits followed by a dot or the end ('n', 'n.n', 'n.X' as for chairs). Other values (e.g. UUIDs) give a NULL Action, so the
-- row drops out at the join to cost_action instead of being truncated to a wrong number ("Truncated incorrect INTEGER value").
nominations AS (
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
