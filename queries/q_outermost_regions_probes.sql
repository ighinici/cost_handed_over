-- STATUS: run 2026-12 (exact dates not recorded; statements 1 and 4 in misc_info/probe_query_results/q_outermost_regions.csv and q_outermost_country_postal_code.csv, 2, 3 and 5 pasted in the conversation; 6 and 7 run 2026-12-18 in queries/results/q_outermost_regions_probes_6_20261218.csv and _7_20261218.csv)
-- Probes behind q_outermost_regions_mc_wg_by_sga.sql. Run each statement separately. SGA 1.2 window = 2022-11-01 to 2023-10-31.

-- Statement 1: how are the outermost regions coded in ecost2db.region?
-- Result: FR91-FR94, ES70 (ES7 level 1), PT20, PT30 (PT3 level 1); no Mayotte.
SELECT r.code, r.name, r.level, r.country_affiliation_id
FROM ecost2db.region r
WHERE r.code LIKE 'FRY%' OR r.code LIKE 'ES70%' OR r.code LIKE 'PT20%' OR r.code LIKE 'PT30%'
   OR r.name LIKE '%Guyan%'  OR r.name LIKE '%Guadeloupe%' OR r.name LIKE '%Martinique%'
   OR r.name LIKE '%Reunion%' OR r.name LIKE '%Réunion%'   OR r.name LIKE '%Mayotte%'
   OR r.name LIKE '%Canar%'  OR r.name LIKE '%Azores%'     OR r.name LIKE '%Madeira%'
ORDER BY r.code;

-- Statement 2: do WG members of the SGA 1.2 window have a primary affiliation?
-- Result: 37,571 yes, 4,840 no, 22 user missing/deleted/duplicate.
SELECT CASE WHEN u.id IS NULL THEN 'user missing/deleted/duplicate'
            WHEN u.primary_professional_affiliation_id IS NULL THEN 'no primary affiliation'
            ELSE 'has affiliation' END AS status,
       COUNT(DISTINCT nn.user_user_user_id) AS people
FROM ecostdb.nomination_nomination nn
JOIN ecostdb.action_workgroup wg
  ON wg.id = CONVERT(IF(nn.position = 'WG_MEMBER', nn.nodeId, NULL), UNSIGNED) AND wg.deleted = 0
JOIN ecost2db.cost_action a ON a.id = wg.action_cgs_action_id AND a.domain_id <> 13
LEFT JOIN ecost2db.user u
  ON u.id = nn.user_user_user_id AND u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
WHERE nn.position = 'WG_MEMBER' AND nn.deleted = 0
  AND nn.startDate <= '2023-10-31' AND COALESCE(nn.endDate, '9999-12-31') >= '2022-11-01'
  AND a.start_date <= '2023-10-31' AND COALESCE(a.end_date, '9999-12-31') >= '2022-11-01'
GROUP BY 1;

-- Statement 3: how often does the work address have a region (ES, PT, FR), for WG members with an affiliation?
-- Result: people / with work region / with personal region = ES 3121/1402/834, FR 1674/682/384, PT 1936/1158/603.
SELECT oa.country_code,
       COUNT(DISTINCT u.id)                                              AS people,
       COUNT(DISTINCT CASE WHEN oa.region_id IS NOT NULL THEN u.id END)  AS with_work_region,
       COUNT(DISTINCT CASE WHEN u.region_code IS NOT NULL THEN u.id END) AS with_personal_region
FROM ecostdb.nomination_nomination nn
JOIN ecostdb.action_workgroup wg
  ON wg.id = CONVERT(IF(nn.position = 'WG_MEMBER', nn.nodeId, NULL), UNSIGNED) AND wg.deleted = 0
JOIN ecost2db.cost_action a ON a.id = wg.action_cgs_action_id AND a.domain_id <> 13
JOIN ecost2db.user u ON u.id = nn.user_user_user_id AND u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
JOIN ecost2db.organisation_address oa ON oa.id = pa.work_address_id
WHERE nn.position = 'WG_MEMBER' AND nn.deleted = 0
  AND oa.country_code IN ('ES', 'PT', 'FR')
  AND nn.startDate <= '2023-10-31' AND COALESCE(nn.endDate, '9999-12-31') >= '2022-11-01'
  AND a.start_date <= '2023-10-31' AND COALESCE(a.end_date, '9999-12-31') >= '2022-11-01'
GROUP BY oa.country_code;

-- Statement 4: for WG members WITHOUT region_id, what do their postal codes say?
-- Result (misc_info/probe_query_results/q_outermost_country_postal_code.csv): Canary Islands 26, Azores 8, Madeira 1, Reunion 2, Guadeloupe 2;
-- no postal code: ES 264, FR 54, PT 44; unexpected format: ES 114, FR 39, PT 146.
WITH people_no_region AS (
    SELECT DISTINCT u.id AS user_id, oa.country_code,
           REPLACE(TRIM(oa.postal_code), ' ', '') AS pc
    FROM ecostdb.nomination_nomination nn
    JOIN ecostdb.action_workgroup wg
      ON wg.id = CONVERT(IF(nn.position = 'WG_MEMBER', nn.nodeId, NULL), UNSIGNED) AND wg.deleted = 0
    JOIN ecost2db.cost_action a ON a.id = wg.action_cgs_action_id AND a.domain_id <> 13
    JOIN ecost2db.user u ON u.id = nn.user_user_user_id AND u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
    JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
    JOIN ecost2db.organisation_address oa ON oa.id = pa.work_address_id
    WHERE nn.position = 'WG_MEMBER' AND nn.deleted = 0
      AND oa.country_code IN ('ES', 'PT', 'FR')
      AND oa.region_id IS NULL
      AND nn.startDate <= '2023-10-31' AND COALESCE(nn.endDate, '9999-12-31') >= '2022-11-01'
      AND a.start_date <= '2023-10-31' AND COALESCE(a.end_date, '9999-12-31') >= '2022-11-01'
),
classified AS (
    SELECT user_id, country_code,
           CASE
               WHEN pc IS NULL OR pc = ''                                              THEN '(no postal code)'
               WHEN country_code = 'ES' AND pc NOT REGEXP '^[0-9]{5}$'                 THEN '(unexpected format)'
               WHEN country_code = 'FR' AND pc NOT REGEXP '^[0-9]{5}$'                 THEN '(unexpected format)'
               WHEN country_code = 'PT' AND pc NOT REGEXP '^[0-9]{4}(-[0-9]{3})?$'     THEN '(unexpected format)'
               WHEN country_code = 'ES' AND LEFT(pc, 2) IN ('35', '38')                THEN 'Spain: Canary Islands'
               WHEN country_code = 'PT' AND LEFT(pc, 2) BETWEEN '90' AND '94'          THEN 'Portugal: Madeira'
               WHEN country_code = 'PT' AND LEFT(pc, 2) BETWEEN '95' AND '99'          THEN 'Portugal: Azores'
               WHEN country_code = 'FR' AND LEFT(pc, 3) = '971'                        THEN 'France: Guadeloupe'
               WHEN country_code = 'FR' AND LEFT(pc, 3) = '972'                        THEN 'France: Martinique'
               WHEN country_code = 'FR' AND LEFT(pc, 3) = '973'                        THEN 'France: French Guyana'
               WHEN country_code = 'FR' AND LEFT(pc, 3) = '974'                        THEN 'France: Reunion'
               ELSE '(mainland / other)'
           END AS postal_guess
    FROM people_no_region
)
SELECT country_code, postal_guess, COUNT(DISTINCT user_id) AS people
FROM classified
GROUP BY country_code, postal_guess
ORDER BY country_code, postal_guess;

-- Statement 5: shapes of the Portuguese postal codes that failed the format check in statement 4.
-- Result: 146 people; only 1 starts with 90-99; 87 are '9999 999' (no hyphen, mainland), about 35 have the city appended. No format fix needed.
WITH people_pt AS (
    SELECT DISTINCT u.id AS user_id, TRIM(oa.postal_code) AS pc
    FROM ecostdb.nomination_nomination nn
    JOIN ecostdb.action_workgroup wg
      ON wg.id = CONVERT(IF(nn.position = 'WG_MEMBER', nn.nodeId, NULL), UNSIGNED) AND wg.deleted = 0
    JOIN ecost2db.cost_action a ON a.id = wg.action_cgs_action_id AND a.domain_id <> 13
    JOIN ecost2db.user u ON u.id = nn.user_user_user_id AND u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
    JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
    JOIN ecost2db.organisation_address oa ON oa.id = pa.work_address_id
    WHERE nn.position = 'WG_MEMBER' AND nn.deleted = 0
      AND oa.country_code = 'PT'
      AND oa.region_id IS NULL
      AND nn.startDate <= '2023-10-31' AND COALESCE(nn.endDate, '9999-12-31') >= '2022-11-01'
      AND a.start_date <= '2023-10-31' AND COALESCE(a.end_date, '9999-12-31') >= '2022-11-01'
),
unexpected AS (
    SELECT user_id, pc,
           REGEXP_REPLACE(REGEXP_REPLACE(pc, '[0-9]', '9'), '[A-Za-z]', 'A') AS shape
    FROM people_pt
    WHERE pc IS NOT NULL AND pc <> ''
      AND REPLACE(pc, ' ', '') NOT REGEXP '^[0-9]{4}(-[0-9]{3})?$'
)
SELECT shape,
       COUNT(DISTINCT user_id) AS people,
       COUNT(DISTINCT CASE WHEN LEFT(pc, 2) BETWEEN '90' AND '99' THEN user_id END) AS starts_90_to_99
FROM unexpected
GROUP BY shape
ORDER BY people DESC;

-- Statement 6 (untested): which positions have a nodeId that is not 'n' or 'n.n'? Context: the first run of the main query warned
-- "Truncated incorrect INTEGER value: '<uuid>'". Only positions with a non-numeric nodeId, or UUID-like values, are listed.
-- Result (18 Dec, all rows incl. deleted): MC_OBSERVER_SPECIFIC_ORGANISATION 28/28 UUID-like (the source of the warning); MC_CHAIR 1,699 and MC_VICECHAIR 1,672 are
-- not 'n' or 'n.n' (they look like '<action>.<x>'); MC_DELEGATE 7 and MC_SUPPLEANT 4 odd rows; MC_NON_COST_PARTICIPANT 9; PRCM 3 and PRCA 1 not numeric, not UUID.
SELECT nn.position,
       COUNT(*) AS rows_total,
       SUM(nn.nodeId REGEXP '^[0-9]+(\\.[0-9]+)?$')      AS numeric_node_id,
       SUM(nn.nodeId REGEXP '^[0-9a-f]{8}-[0-9a-f]{4}-') AS uuid_like
FROM ecostdb.nomination_nomination nn
GROUP BY nn.position
HAVING uuid_like > 0 OR numeric_node_id < rows_total
ORDER BY rows_total DESC;

-- Statement 7 (untested): for every MC_ and WG_ position, is nodeId numeric and does its first part match an Action (MC_) or a workgroup (WG_)?
-- Context: q_outermost_regions_mc_wg_all_positions_by_sga.sql reads the first part of nodeId as the Action id for ALL MC_ positions.
-- A position with a high numeric_node_id but a low first_part_is_action is read wrongly (or maps to the wrong Action).
-- Result (18 Dec, rerun with the pattern below): FINDINGS section 4. Chairs and vice-chairs match an Action in 100% of rows.
SELECT nn.position,
       COUNT(*) AS rows_total,
       SUM(nn.nodeId REGEXP '^[0-9]+(\\.|$)')       AS numeric_node_id,
       SUM(a.id IS NOT NULL)                         AS first_part_is_action,
       SUM(wg.id IS NOT NULL)                        AS whole_node_is_workgroup
FROM ecostdb.nomination_nomination nn
LEFT JOIN ecost2db.cost_action a
       ON a.id = CASE WHEN nn.nodeId REGEXP '^[0-9]+(\\.|$)'
                      THEN CAST(SUBSTRING_INDEX(nn.nodeId, '.', 1) AS UNSIGNED) END
LEFT JOIN ecostdb.action_workgroup wg
       ON wg.id = CASE WHEN nn.nodeId REGEXP '^[0-9]+$' THEN CAST(nn.nodeId AS UNSIGNED) END
WHERE nn.deleted = 0
  AND (nn.position LIKE 'MC\\_%' OR nn.position LIKE 'WG\\_%')
GROUP BY nn.position
ORDER BY nn.position;
