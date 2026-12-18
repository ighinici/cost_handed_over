-- STATUS: untested
-- Distinct persons in a MANDATORY COST Action leadership position, SGA2 = 1 Nov 2024 - 31 Oct 2026.
-- Mandatory positions (COST_RULES.md section 3, B 3.9): Chair (MC_CHAIR), Vice Chair (MC_VICECHAIR),
--   GH Scientific Representative (GH_SR), WG Leader (WG_LEADER), Grant Awarding Coordinator
--   (GRANT_AWARDING_COORDINATOR), Science Communication Coordinator (ACTION_SCIENCE_COMMUNICATION_MANAGER).
-- Source: v1 ecostdb.nomination_nomination (positions are not all in a v2 view; JOIN_GUIDE section 3).
-- Window: 2024-11-01 .. 2026-10-31 inclusive (written as >= '2024-11-01' and <= '2026-10-31').
-- Actions: running in the window (start_date <= end of window AND end_date >= start), Innovator Grants
--   (domain_id = 13) excluded. Persons: duplicate_of_id IS NULL AND is_deleted IS NULL, counted once.
-- Run the statements one at a time, in order. No parameters.

-- 1. Probe: are startDate / endDate filled for these positions, and what does `expired` look like?
SELECT n.position, n.expired, n.deleted,
       COUNT(*) AS nominations,
       SUM(n.startDate IS NOT NULL) AS with_start,
       SUM(n.endDate IS NOT NULL)   AS with_end,
       MIN(n.startDate) AS min_start, MAX(n.endDate) AS max_end
FROM ecostdb.nomination_nomination n
WHERE n.position IN ('MC_CHAIR','MC_VICECHAIR','GH_SR','WG_LEADER',
                     'GRANT_AWARDING_COORDINATOR','ACTION_SCIENCE_COMMUNICATION_MANAGER')
GROUP BY n.position, n.expired, n.deleted
ORDER BY n.position, n.expired, n.deleted;

-- 2. Main count: nominations current on the clone date (expired = 0, deleted = 0) of Actions running in the window.
WITH noms AS (
  SELECT n.user_user_user_id AS user_id, n.position,
         CASE n.position
           WHEN 'WG_LEADER' THEN w.action_cgs_action_id
           WHEN 'GH_SR'     THEN gh.cost_action_id
           ELSE CONVERT(SUBSTRING_INDEX(n.nodeId, '.', 1), UNSIGNED)
         END AS action_id
  FROM ecostdb.nomination_nomination n
  LEFT JOIN ecostdb.action_workgroup w
         ON n.position = 'WG_LEADER' AND w.id = CONVERT(IF(n.position = 'WG_LEADER', n.nodeId, NULL), UNSIGNED)
        AND w.deleted = 0
  LEFT JOIN ecost2db.grant_holder gh
         ON n.position = 'GH_SR' AND gh.id = CONVERT(IF(n.position = 'GH_SR', n.nodeId, NULL), UNSIGNED)
        AND gh.state = 'ASSIGNED'
  WHERE n.position IN ('MC_CHAIR','MC_VICECHAIR','GH_SR','WG_LEADER',
                       'GRANT_AWARDING_COORDINATOR','ACTION_SCIENCE_COMMUNICATION_MANAGER')
    AND n.expired = 0 AND n.deleted = 0
)
SELECT COUNT(DISTINCT noms.user_id) AS distinct_persons,
       COUNT(DISTINCT noms.action_id) AS actions
FROM noms
JOIN ecost2db.cost_action a ON a.id = noms.action_id
JOIN ecost2db.user u ON u.id = noms.user_id
  AND u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
WHERE a.domain_id <> 13
  AND a.start_date <= '2026-10-31'
  AND a.end_date   >= '2024-11-01';

-- 3. Same count per position (a person with two positions appears in each row, so rows do not add up to statement 2).
WITH noms AS (
  SELECT n.user_user_user_id AS user_id, n.position,
         CASE n.position
           WHEN 'WG_LEADER' THEN w.action_cgs_action_id
           WHEN 'GH_SR'     THEN gh.cost_action_id
           ELSE CONVERT(SUBSTRING_INDEX(n.nodeId, '.', 1), UNSIGNED)
         END AS action_id
  FROM ecostdb.nomination_nomination n
  LEFT JOIN ecostdb.action_workgroup w
         ON n.position = 'WG_LEADER' AND w.id = CONVERT(IF(n.position = 'WG_LEADER', n.nodeId, NULL), UNSIGNED)
        AND w.deleted = 0
  LEFT JOIN ecost2db.grant_holder gh
         ON n.position = 'GH_SR' AND gh.id = CONVERT(IF(n.position = 'GH_SR', n.nodeId, NULL), UNSIGNED)
        AND gh.state = 'ASSIGNED'
  WHERE n.position IN ('MC_CHAIR','MC_VICECHAIR','GH_SR','WG_LEADER',
                       'GRANT_AWARDING_COORDINATOR','ACTION_SCIENCE_COMMUNICATION_MANAGER')
    AND n.expired = 0 AND n.deleted = 0
)
SELECT noms.position, COUNT(DISTINCT noms.user_id) AS distinct_persons, COUNT(DISTINCT noms.action_id) AS actions
FROM noms
JOIN ecost2db.cost_action a ON a.id = noms.action_id
JOIN ecost2db.user u ON u.id = noms.user_id
  AND u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
WHERE a.domain_id <> 13
  AND a.start_date <= '2026-10-31'
  AND a.end_date   >= '2024-11-01'
GROUP BY noms.position
ORDER BY noms.position;
