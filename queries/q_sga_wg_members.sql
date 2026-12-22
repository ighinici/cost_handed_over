-- STATUS: run 2026-12-22 (queries/results/q_sga_wg_members.csv; results in FINDINGS section 7)
-- Working Group members per SGA, FP9-SGA1.1 to FP9-SGA2.2.
-- Result file: queries/results/q_sga_wg_members.csv  (grouped counts, no personal data)
-- Run as one statement (no :parameters).
--
-- Method (CONTEXT rule 8, building block 5g): a WG_MEMBER nomination counts for an SGA when
--   (a) the nomination overlaps the SGA period (startDate <= period end AND COALESCE(endDate, far future) >= period start), and
--   (b) the Action was ongoing in the period (start_date/end_date overlap), status Running or Complete, not an Innovator Grant (domain_id 13).
-- Periods come from ecost2db.specific_grant_agreement (exact dates, same as GLOSSARY "SGA period").
-- Nominations: position = 'WG_MEMBER', deleted = 0. NOT filtered on expired = 0: that flag describes the clone date, and the date overlap
--   already decides whether the nomination was valid in the period. (Developer query dev/q_wg_iso_countries.sql has neither filter and takes every WG_ position.)
-- People: duplicate_of_id IS NULL AND is_deleted IS NULL (CONTEXT rule 20). No affiliation or country needed, so no affiliation join.
-- Columns: wg_members = distinct people per SGA (a person in two Actions counts once);
--          wg_nominations = person x Action rows (a person in two Actions counts twice).
-- v1 tables needed: nomination_nomination and action_workgroup (WG members have no v2 table or view).
WITH sga AS (
    SELECT s.id, s.name AS sga, s.start_date AS p_start, s.end_date AS p_end
    FROM ecost2db.specific_grant_agreement s
    WHERE s.name IN ('FP9-SGA1.1', 'FP9-SGA1.2', 'FP9-SGA1.3', 'FP9-SGA2.1', 'FP9-SGA2.2')
),
wg AS (
    SELECT nn.user_user_user_id AS user_id, aw.action_cgs_action_id AS action_id, nn.startDate, nn.endDate
    FROM ecostdb.nomination_nomination nn
    JOIN ecostdb.action_workgroup aw ON aw.id = nn.nodeId AND aw.deleted = 0
    WHERE nn.position = 'WG_MEMBER'
      AND nn.deleted = 0
)
SELECT sga.sga,
       sga.p_start,
       sga.p_end,
       COUNT(DISTINCT wg.user_id)                    AS wg_members,
       COUNT(*)                                      AS wg_nominations,
       COUNT(DISTINCT wg.action_id)                  AS actions_with_wg_members
FROM sga
JOIN ecost2db.cost_action a
  ON
	 a.domain_id <> 13 AND
     a.status_id IN (1, 3)
 AND a.start_date <= sga.p_end AND COALESCE(a.end_date, '9999-12-31') >= sga.p_start
JOIN wg
  ON wg.action_id = a.id
 AND wg.startDate <= sga.p_end AND COALESCE(wg.endDate, '9999-12-31') >= sga.p_start
JOIN ecost2db.user u
  ON u.id = wg.user_id AND u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
GROUP BY sga.sga, sga.p_start, sga.p_end
ORDER BY sga.p_start;

