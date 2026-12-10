-- 01 Actions and membership: link nomination_nomination (v1) to cost_action / user (v2).
-- Patterns follow elwin/queries_elwin/Query_MCmembers.txt, Query_WG_members.txt,
-- Query_mandatory_leadership.txt.

-- 1a. MC delegates per Action (the Action id is the part of nodeId before the period)
SELECT ca.code AS action_code,
       nn.position,
       nn.user_user_user_id AS user_id,
       SUBSTRING_INDEX(nn.nodeId, '.', -1) AS country_affiliation_id   -- the part after the period
FROM ecostdb.nomination_nomination nn
JOIN ecost2db.cost_action ca
  ON ca.id = SUBSTRING_INDEX(nn.nodeId, '.', 1)
WHERE nn.position = 'MC_DELEGATE'
  AND nn.expired = 0 AND nn.deleted = 0     -- `activated` is obsolete (handover) and ignored by the platform's own view
  AND ca.status_id = 1;
-- Query_MCmembers.txt still filters activated = 1; compare the two counts if you need to reconcile an old report.

-- 1b. MC membership through the v2 view (recommended in misc_info)
SELECT cost_action_id, country_affiliation_id
FROM ecost2db.cost_action_member_country_nomination;

-- 1c. Working group members: nodeId is the action_workgroup id
SELECT ca.code AS action_code,
       nn.position,
       nn.user_user_user_id AS user_id,
       wg.id AS workgroup_id
FROM ecostdb.nomination_nomination nn
JOIN ecostdb.action_workgroup wg ON wg.id = CONVERT(IF(nn.position IN ('WG_MEMBER', 'WG_LEADER'), nn.nodeId, NULL), UNSIGNED)
JOIN ecost2db.cost_action ca     ON ca.id = wg.action_cgs_action_id
WHERE nn.position IN ('WG_MEMBER', 'WG_LEADER')
  AND nn.expired = 0 AND nn.deleted = 0
  AND ca.status_id = 1;

-- 1d. Mandatory leadership (core group): WG leaders resolve via workgroup, the others via Action id
SELECT code AS action_code, position, user_id
FROM (
    SELECT wg.action_cgs_action_id AS action_id, nn.position, nn.user_user_user_id AS user_id
    FROM ecostdb.nomination_nomination nn
    JOIN ecostdb.action_workgroup wg ON wg.id = CONVERT(IF(nn.position IN ('WG_MEMBER', 'WG_LEADER'), nn.nodeId, NULL), UNSIGNED)
    WHERE nn.position = 'WG_LEADER' AND nn.expired = 0 AND nn.deleted = 0
    UNION
    SELECT CAST(SUBSTRING_INDEX(nn.nodeId, '.', 1) AS UNSIGNED), nn.position, nn.user_user_user_id
    FROM ecostdb.nomination_nomination nn
    WHERE nn.position IN ('MC_CHAIR','MC_VICECHAIR','STSM_CO',
                          'ACTION_SCIENCE_COMMUNICATION_MANAGER','GRANT_AWARDING_COORDINATOR')
      AND nn.expired = 0 AND nn.deleted = 0       -- activated ignored, as in the platform's cost_action_positions view
) lead
JOIN ecost2db.cost_action ca ON ca.id = lead.action_id AND ca.status_id = 1;

-- 1e. Non-mandatory leadership (all v2)
SELECT ca.code AS action_code, lp.name AS position, ln.user_id
FROM ecost2db.cost_action_leadership_position lp
JOIN ecost2db.cost_action_leadership_nomination ln
  ON ln.position_id = lp.id AND ln.expired_at IS NULL
JOIN ecost2db.cost_action ca ON ca.id = lp.cost_action_id AND ca.status_id = 1;

-- 1f. Action <-> original proposal (join on CODE, not id)
SELECT ca.code, sp.id AS proposal_id, sp.statusId
FROM ecost2db.cost_action ca
JOIN ecostdb.sesa_proposedAction pa ON pa.action_number = ca.code
JOIN ecostdb.sesa_proposal sp       ON sp.id = pa.proposal_id;

-- 1g. Platform views (definitions in reference/VIEWS.md). Confirmed by probes 1 and 4.
--     MC delegates, with the Action and the country already split. Excludes MC_SUPPLEANT.
SELECT ca.code, mcn.country_affiliation_id, mcn.user_id, mcn.start_date
FROM ecost2db.cost_action_member_country_nomination mcn
JOIN ecost2db.cost_action ca ON ca.id = mcn.cost_action_id;

--     Chair, vice-chair, coordinators and staff roles. position_id examples: ROLE_ACTION_CHAIR,
--     ROLE_ACTION_VICECHAIR, ROLE_ACTION_SCIENCE_COMMUNICATION_MANAGER, ROLE_GRANT_AWARDING_COORDINATOR,
--     ROLE_STSM_CO, ROLE_SO_ACTION, ROLE_AO_ACTION, ROLE_FO_ACTION. NOT WG members/leaders, NOT MC delegates.
SELECT ca.code, cp.position_id, cp.user_id, cp.start_date
FROM ecost2db.cost_action_positions cp
JOIN ecost2db.cost_action ca ON ca.id = cp.cost_action_id;       -- cost_action_id is varchar; MySQL casts it

-- 1g2. Mandatory leadership (core group) the short way: WG leaders from v1, everything else from the views
SELECT ca.code AS action_code, 'ROLE_WG_LEADER' AS position_id, nn.user_user_user_id AS user_id
FROM ecostdb.nomination_nomination nn
JOIN ecostdb.action_workgroup wg ON wg.id = CONVERT(IF(nn.position IN ('WG_MEMBER', 'WG_LEADER'), nn.nodeId, NULL), UNSIGNED) AND wg.deleted = 0
JOIN ecost2db.cost_action ca     ON ca.id = wg.action_cgs_action_id
WHERE nn.position = 'WG_LEADER' AND nn.expired = 0 AND nn.deleted = 0
UNION ALL
SELECT ca.code, cp.position_id, cp.user_id
FROM ecost2db.cost_action_positions cp
JOIN ecost2db.cost_action ca ON ca.id = cp.cost_action_id
WHERE cp.position_id IN ('ROLE_ACTION_CHAIR', 'ROLE_ACTION_VICECHAIR', 'ROLE_GRANT_AWARDING_COORDINATOR',
                         'ROLE_ACTION_SCIENCE_COMMUNICATION_MANAGER', 'ROLE_STSM_CO');
-- Differences from 1d: the views read the same nominations (deleted = 0, expired = 0), so counts should agree.
-- Verify the two against each other once; the handover's list of core positions does not include STSM_CO, the archive's does.

-- 1h. Count people once: exclude merged duplicates and deleted profiles
SELECT u.id, u.first_name, u.last_name
FROM ecost2db.user u
WHERE u.duplicate_of_id IS NULL AND u.is_deleted IS NULL AND u.is_active = 1;

-- 1i. MC countries per Action as the platform counts them (grid_cost_actions): member countries with at least one delegate
SELECT mc.cost_action_id,
       COUNT(*) AS member_countries,
       SUM(EXISTS (SELECT 1 FROM ecost2db.cost_action_member_country_nomination n
                   WHERE n.cost_action_id = mc.cost_action_id
                     AND n.country_affiliation_id = mc.country_affiliation_id)) AS countries_with_delegate
FROM ecost2db.cost_action_member_country mc
GROUP BY mc.cost_action_id;
