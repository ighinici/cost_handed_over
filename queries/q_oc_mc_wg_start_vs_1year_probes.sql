-- STATUS: run 2026-12-22 (misc_info/probe_query_results/q_oc_mc_wg_start_vs_1year_probe1_20261222.csv; result in FINDINGS section 6)
-- Probe for q_oc_mc_wg_start_vs_1year.sql: why does an OC have no 1-year figure? Uses cost_action.start_date only.
-- Result file: misc_info/probe_query_results/q_oc_mc_wg_start_vs_1year_probe1_<yyyymmdd>.csv  (grouped counts, no personal data)
-- Paste the result under the statement as a comment.

-- 1. Per OC: how many Actions, how many have a start date, the earliest and latest start, and the first date at which a 1-year figure exists.
SELECT cal.reference_prefix AS oc,
       COUNT(DISTINCT ca.id)                              AS actions,
       COUNT(DISTINCT CASE WHEN ca.start_date IS NOT NULL THEN ca.id END) AS with_start_date,
       MIN(ca.start_date)                                 AS earliest_start,
       MAX(ca.start_date)                                 AS latest_start,
       DATE_ADD(MIN(ca.start_date), INTERVAL 1 YEAR)      AS first_1y_date,
       COUNT(DISTINCT CASE WHEN DATE_ADD(ca.start_date, INTERVAL 1 YEAR) <= CURDATE() THEN ca.id END) AS actions_1y_passed
FROM ecostdb.sesa_proposedAction pa
JOIN ecostdb.sesa_proposal sp  ON sp.id = pa.proposal_id AND sp.deleted = 0
JOIN ecostdb.sesa_calendar cal ON cal.id = sp.calendar_id AND cal.deleted = 0 AND CAST(cal.year AS UNSIGNED) >= 2024
JOIN ecost2db.cost_action ca   ON ca.code = pa.action_number AND ca.domain_id <> 13
GROUP BY cal.reference_prefix, cal.year
ORDER BY cal.year, cal.reference_prefix;
