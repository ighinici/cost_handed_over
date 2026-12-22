-- STATUS: run 2026-12-22 (queries/results/q_sga_activities.csv; results in FINDINGS section 7)
-- Activities deployed per SGA, FP9-SGA1.1 to FP9-SGA2.2.
-- Result file: queries/results/q_sga_activities.csv  (grouped counts, no personal data)
-- Run as one statement (no :parameters).
--
-- "Deployed" is read as: an activity of an Action, not cancelled or rejected. Counted per SGA through the platform's own link:
--   activity.group_id -> activity_group (AGA-<code>-<n>, carries financial_period_id)
--   -> cost_action_financial_period (fp.deleted = 0) -> fp.sga_grant_id -> specific_grant_agreement.name.
-- Columns: activities_approved = state 'approved' (the confirmed ones); activities_not_cancelled = approved + submitted + new
--   (the platform lists events and grants excluding cancelled and rejected, CONTEXT rule 27); then the approved count by type.
-- Honoraria (entity_type 'honorarium') are payments, not activities: excluded.
-- Innovator Grant Actions (domain_id 13) are excluded.
-- LIMITS:
--   * Activities in centralised PAYG groups (444 groups, no financial_period_id) are NOT counted: they do not sit in any SGA via this route
--     (CONTEXT rule 29). Say so when quoting the numbers.
--   * The SGA is the one of the grant-agreement period the activity was booked in, not derived from the activity's own date.
--   * An Action with two financial periods in the same SGA would count its activities once per activity (they sit in one group, so no duplication).
-- Only v2 tables are used (cost_action_financial_period is the v2 view over the v1 period table).
SELECT sga.name                                                           AS sga,
       sga.start_date                                                     AS p_start,
       sga.end_date                                                       AS p_end,
       COUNT(DISTINCT CASE WHEN a.state = 'approved' THEN a.id END)       AS activities_approved,
       COUNT(DISTINCT a.id)                                               AS activities_not_cancelled,
       COUNT(DISTINCT CASE WHEN a.state = 'approved' AND a.entity_type = 'meeting'         THEN a.id END) AS approved_meetings,
       COUNT(DISTINCT CASE WHEN a.state = 'approved' AND a.entity_type = 'training_school' THEN a.id END) AS approved_training_schools,
       COUNT(DISTINCT CASE WHEN a.state = 'approved' AND a.entity_type = 'grant'           THEN a.id END) AS approved_grants,
       COUNT(DISTINCT CASE WHEN a.state = 'approved' AND a.entity_type = 'dissemination'   THEN a.id END) AS approved_dissemination,
       COUNT(DISTINCT CASE WHEN a.state = 'approved' AND a.entity_type = 'oersa'           THEN a.id END) AS approved_oersa
FROM ecost2db.specific_grant_agreement sga
JOIN ecost2db.cost_action_financial_period fp ON fp.sga_grant_id = sga.id AND fp.deleted = 0
JOIN ecost2db.cost_action ca                  ON ca.id = fp.action_id AND ca.domain_id <> 13
JOIN ecost2db.activity_group ag               ON ag.financial_period_id = fp.id
JOIN ecost2db.activity a                      ON a.group_id = ag.id
                                             AND a.state NOT IN ('cancelled', 'rejected')
                                             AND a.entity_type <> 'honorarium'
WHERE sga.name IN ('FP9-SGA1.1', 'FP9-SGA1.2', 'FP9-SGA1.3', 'FP9-SGA2.1', 'FP9-SGA2.2')
GROUP BY sga.name, sga.start_date, sga.end_date
ORDER BY sga.start_date;
