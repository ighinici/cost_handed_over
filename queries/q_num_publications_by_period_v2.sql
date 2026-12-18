-- STATUS: untested
-- Question: average number of qualifying publications per Additional Outputs report, for Actions that ended in a window and whose
-- final report was confirmed by the Chair. Rewrite of temp/q_num_publications_by_period_v2.sql.
-- Inputs: :starting_year, :ending_year  (e.g. 2023 and 2025).
--   One row per window, labelled window_year = :starting_year ... :ending_year - 1. Each window is retrospective, covers two financial years
--   and ends on 31 Oct of window_year + 1: end_date from 1 Nov (window_year - 1) to 31 Oct (window_year + 1).
--   For 2023 and 2025: window_year 2023 = 1 Nov 2022 - 31 Oct 2024; window_year 2024 = 1 Nov 2023 - 31 Oct 2025.
--   2023 and 2024 gives the single window of the original query. :ending_year must be greater than :starting_year (equal values give no rows).
--   The windows overlap: an Action that ended in the shared year is counted in both rows (do not add the rows up).
-- Qualifying publication: not deleted, and peerReviewed = 2 or doiAgency <> 0.
-- Columns: reports_with_publications = denominator (Additional Outputs reports with at least one qualifying publication; reports with none
--   are not counted), publications = numerator (their qualifying publications), avg_publications_per_report = numerator / denominator.
-- Not excluded: Innovator Grant Actions (domain_id = 13), as in the original.
-- Result file: queries/results/q_num_publications_by_period_<starting_year>-<ending_year>_<yyyymmdd>.csv (no personal data).
-- Expected warnings: none.

-- 1. One row per window.
WITH RECURSIVE
-- Window end years y: :starting_year + 1 ... :ending_year (the displayed window_year is y - 1)
years AS (
    SELECT :starting_year + 1 AS y
    UNION ALL
    SELECT y + 1 FROM years WHERE y < :ending_year
),

-- Retrospective two-year windows: 1 Nov (y - 2) to 31 Oct y (end exclusive: 1 Nov y)
windows AS (
    SELECT y,
           CAST(CONCAT(y - 2, '-11-01') AS DATE) AS window_start,
           CAST(CONCAT(y,     '-11-01') AS DATE) AS window_end_excl
    FROM years
),

-- Actions whose final report was confirmed by the Chair
confirmed_actions AS (
    SELECT DISTINCT fa.actionId AS action_id
    FROM ecostdb.action_reportFA fa
    WHERE fa.ChairSubmissionConfirm = 1
),

-- Additional Outputs reports of those Actions that ended in each window
outputs AS (
    SELECT w.y, ao.id AS report_ao_id
    FROM windows w
    JOIN ecost2db.cost_action ca
        ON  ca.end_date >= w.window_start
        AND ca.end_date <  w.window_end_excl
    JOIN confirmed_actions cfa ON cfa.action_id = ca.id
    JOIN ecostdb.action_reportFAsections fas ON fas.actionId = ca.id
    JOIN ecostdb.action_reportAdditionalOutputs ao ON ao.reportFAId = fas.id
),

-- Qualifying publications per report, per window
publications_per_report AS (
    SELECT o.y, rp.reportAOId AS report_ao_id, COUNT(*) AS number_pub
    FROM outputs o
    JOIN ecostdb.action_reportPublications rp ON rp.reportAOId = o.report_ao_id
    WHERE rp.deleted = 0
      AND (rp.peerReviewed = 2 OR rp.doiAgency <> 0)
    GROUP BY o.y, rp.reportAOId
)

SELECT w.y - 1                              AS window_year,
       w.window_start,
       w.window_end_excl - INTERVAL 1 DAY   AS window_end,
       COUNT(ppr.report_ao_id)              AS reports_with_publications,
       SUM(ppr.number_pub)                  AS publications,
       AVG(ppr.number_pub)                  AS avg_publications_per_report
FROM windows w
LEFT JOIN publications_per_report ppr ON ppr.y = w.y
GROUP BY w.y, w.window_start, w.window_end_excl
ORDER BY w.y;
