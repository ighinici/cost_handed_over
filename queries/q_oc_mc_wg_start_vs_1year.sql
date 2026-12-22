-- STATUS: run 2026-12-22 (misc_info/probe_query_results/q_oc_mc_wg_start_vs_1year_oc2022on_20261222.csv; results in FINDINGS section 6)
-- Average number of MC and WG members per Action at its start and exactly 1 year later, per Open Call (OC) since 2022.
-- Result file: misc_info/probe_query_results/q_oc_mc_wg_start_vs_1year_oc2022on_<yyyymmdd>.csv  (grouped averages, no personal data)
-- Run as one statement (no :parameters).
--
-- Action -> OC: ecostdb.sesa_proposedAction.action_number = ecost2db.cost_action.code (JOIN_GUIDE section 6, "joined by code");
--   sesa_proposedAction.proposal_id -> sesa_proposal (deleted = 0) -> sesa_proposal.calendar_id -> ecostdb.sesa_calendar (OC-<year>-<batch>). OC "since 2022" = sesa_calendar.year >= 2022, deleted = 0.
--   Only Actions that exist in cost_action are counted, i.e. proposals that became Actions.
-- Action dates: cost_action.start_date. Actions without a start date are left out. Innovator Grants (domain_id 13) excluded.
-- Members: every nomination whose position starts with MC_ or WG_ (as requested: all positions, so MC chairs, substitutes, observers, WG leaders ...).
--   Action from nodeId with the guarded pattern of reference/queries/05_kpi_building_blocks.sql 5g (MC_: first part of nodeId; WG_: action_workgroup.id).
--   nomination deleted = 0; expired is NOT filtered (it describes the clone date, not the reference date).
-- Snapshot at a date D: DATE(startDate) <= D AND (endDate IS NULL OR DATE(endDate) >= D).
--   The second condition goes beyond "nomination date <= start date": a nomination that ended before D was not a member at D.
--   Drop it if you want exactly the first rule.
-- Two measures per snapshot:
--   *_nominations = nomination rows (a person with two positions counts twice);
--   *_people      = distinct people (duplicate_of_id IS NULL AND is_deleted IS NULL), counted once per Action.
-- "After exactly 1 year": D = start_date + 1 YEAR. Only Actions whose D is already past (D <= today) enter the 1-year average
--   (a future D would show today's nominations as if they were final). n_actions_1y says how many that is; the start average covers all Actions
--   started so far (n_actions_start). Actions that have not started yet are excluded from both.
-- Actions with no nomination at a date contribute 0 to that average (LEFT JOIN, COALESCE).
-- v1 tables needed: nomination_nomination, action_workgroup (WG nominations have no v2 table), sesa_proposedAction and sesa_calendar (OC, v1 only).
WITH oc_action AS (               -- one row per Action and OC
    SELECT DISTINCT ca.id AS action_id, ca.start_date, cal.reference_prefix AS oc, cal.year AS oc_year
    FROM ecostdb.sesa_proposedAction pa
    JOIN ecostdb.sesa_proposal sp  ON sp.id = pa.proposal_id AND sp.deleted = 0
    JOIN ecostdb.sesa_calendar cal ON cal.id = sp.calendar_id AND cal.deleted = 0 AND CAST(cal.year AS UNSIGNED) >= 2022
    JOIN ecost2db.cost_action ca   ON ca.code = pa.action_number AND ca.domain_id <> 13 AND ca.start_date IS NOT NULL
),
nominations AS (                  -- MC_ and WG_ nominations with their Action (pattern 5g)
    SELECT nn.user_user_user_id AS user_id,
           CASE WHEN nn.nodeId REGEXP '^[0-9]+(\\.|$)'
                THEN CAST(SUBSTRING_INDEX(nn.nodeId, '.', 1) AS UNSIGNED) END AS action_id,
           nn.startDate, nn.endDate
    FROM ecostdb.nomination_nomination nn
    WHERE nn.position LIKE 'MC\\_%' AND nn.deleted = 0
    UNION ALL
    SELECT nn.user_user_user_id, wg.action_cgs_action_id, nn.startDate, nn.endDate
    FROM ecostdb.nomination_nomination nn
    JOIN ecostdb.action_workgroup wg
      ON wg.id = CASE WHEN nn.nodeId REGEXP '^[0-9]+$' THEN CAST(nn.nodeId AS UNSIGNED) END
     AND wg.deleted = 0
    WHERE nn.position LIKE 'WG\\_%' AND nn.deleted = 0
),
per_action AS (
    SELECT oa.oc, oa.oc_year, oa.action_id,
           (oa.start_date <= CURDATE())                               AS started,
           (DATE_ADD(oa.start_date, INTERVAL 1 YEAR) <= CURDATE())    AS one_year_passed,
           COUNT(CASE WHEN DATE(n.startDate) <= oa.start_date
                       AND (n.endDate IS NULL OR DATE(n.endDate) >= oa.start_date) THEN 1 END)                AS start_nominations,
           COUNT(DISTINCT CASE WHEN DATE(n.startDate) <= oa.start_date
                       AND (n.endDate IS NULL OR DATE(n.endDate) >= oa.start_date) THEN n.user_id END)        AS start_people,
           COUNT(CASE WHEN DATE(n.startDate) <= DATE_ADD(oa.start_date, INTERVAL 1 YEAR)
                       AND (n.endDate IS NULL OR DATE(n.endDate) >= DATE_ADD(oa.start_date, INTERVAL 1 YEAR)) THEN 1 END)         AS y1_nominations,
           COUNT(DISTINCT CASE WHEN DATE(n.startDate) <= DATE_ADD(oa.start_date, INTERVAL 1 YEAR)
                       AND (n.endDate IS NULL OR DATE(n.endDate) >= DATE_ADD(oa.start_date, INTERVAL 1 YEAR)) THEN n.user_id END) AS y1_people
    FROM oc_action oa
    LEFT JOIN nominations n ON n.action_id = oa.action_id
    LEFT JOIN ecost2db.user u ON u.id = n.user_id
    WHERE n.user_id IS NULL OR (u.duplicate_of_id IS NULL AND u.is_deleted IS NULL)
    GROUP BY oa.oc, oa.oc_year, oa.action_id, oa.start_date
)
SELECT oc,
       SUM(started)                                                         AS n_actions_start,
       ROUND(AVG(CASE WHEN started THEN start_nominations END), 1)          AS avg_nominations_at_start,
       ROUND(AVG(CASE WHEN started THEN start_people END), 1)               AS avg_people_at_start,
       SUM(one_year_passed)                                                 AS n_actions_1y,
       ROUND(AVG(CASE WHEN one_year_passed THEN y1_nominations END), 1)     AS avg_nominations_after_1y,
       ROUND(AVG(CASE WHEN one_year_passed THEN y1_people END), 1)          AS avg_people_after_1y
FROM per_action
GROUP BY oc, oc_year
ORDER BY oc_year, oc;
