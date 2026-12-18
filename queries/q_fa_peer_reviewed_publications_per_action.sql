-- STATUS: run 17 Dec 2026 (queries/results/q_fa_peer_reviewed_publications_per_action_202411-202510_20261217*.csv and _202511-202610_*; detail files reconcile with the summaries)
-- Peer-reviewed publications reported in the Final Achievement (FA) report, per Action ending in a reporting period.
-- Successor of temp/q_num_publications_by_period_v1.sql and _v2.sql ("v3").
-- Input: :starting_year  = calendar year in which the period starts; period = 1 Nov :starting_year to 31 Oct (:starting_year + 1),
--        e.g. 2024 -> 1 Nov 2024 - 31 Oct 2025. Run once per period.
--
-- Population: Actions whose end_date falls in the period AND that have an FA report confirmed by the Chair
--   (action_reportFA.chairSubmissionConfirm = 1, as in v1/v2). Innovator Grants (domain_id = 13) excluded (KPI convention).
-- Publications: action_reportPublications of the Action's FA sections, deleted = 0 and peerReviewed = 2
--   (the flag used in v1/v2; its meaning "2 = peer reviewed" is inherited, not verified).
--   Unlike v1/v2, the "OR doiAgency <> 0" branch is dropped: only the peer-reviewed flag counts.
-- Average is PER ACTION: the denominator is every Action in the population, including those with 0 peer-reviewed publications
--   (v1/v2 averaged per Additional Outputs report and silently dropped reports without a qualifying publication).
--   The second average (only Actions with at least one) is given to compare with the old figures.
-- Statement 1 = summary (run first). Statement 2 = one row per Action, to sanity-check statement 1 (run second).

-- 1. Summary for the period
WITH period AS (
    SELECT STR_TO_DATE(CONCAT(:starting_year, '-11-01'), '%Y-%m-%d')                       AS period_start,
           DATE_ADD(STR_TO_DATE(CONCAT(:starting_year, '-11-01'), '%Y-%m-%d'), INTERVAL 1 YEAR) AS period_end_excl
),
submitted_fa AS (
    SELECT DISTINCT fa.actionId AS action_id
    FROM ecostdb.action_reportFA fa
    WHERE fa.chairSubmissionConfirm = 1
),
actions AS (
    SELECT ca.id AS action_id, ca.code AS action_code
    FROM ecost2db.cost_action ca
    JOIN period p       ON ca.end_date >= p.period_start AND ca.end_date < p.period_end_excl
    JOIN submitted_fa s ON s.action_id = ca.id
    WHERE COALESCE(ca.domain_id, 0) <> 13
),
pubs_per_action AS (
    SELECT fas.actionId AS action_id, COUNT(*) AS peer_reviewed_pubs
    FROM ecostdb.action_reportFAsections fas
    JOIN ecostdb.action_reportAdditionalOutputs ao ON ao.reportFAId = fas.id
    JOIN ecostdb.action_reportPublications rp      ON rp.reportAOId = ao.id
    WHERE rp.deleted = 0
      AND rp.peerReviewed = 2
    GROUP BY fas.actionId
)
SELECT CONCAT(DATE_FORMAT(p.period_start, '%d %b %Y'), ' - ',
              DATE_FORMAT(p.period_end_excl - INTERVAL 1 DAY, '%d %b %Y')) AS period,
       COUNT(a.action_id)                                   AS actions_with_submitted_fa,
       SUM(pa.action_id IS NOT NULL)                        AS actions_with_peer_reviewed_pubs,
       COALESCE(SUM(pa.peer_reviewed_pubs), 0)              AS total_peer_reviewed_pubs,
       ROUND(COALESCE(SUM(pa.peer_reviewed_pubs), 0) / NULLIF(COUNT(a.action_id), 0), 2)
                                                            AS avg_per_action,
       ROUND(AVG(pa.peer_reviewed_pubs), 2)                 AS avg_per_action_with_pubs_only
FROM period p
LEFT JOIN actions a          ON 1 = 1
LEFT JOIN pubs_per_action pa ON pa.action_id = a.action_id
GROUP BY p.period_start, p.period_end_excl;

-- 2. Detail: one row per Action of the population (same logic as statement 1)
WITH period AS (
    SELECT STR_TO_DATE(CONCAT(:starting_year, '-11-01'), '%Y-%m-%d')                       AS period_start,
           DATE_ADD(STR_TO_DATE(CONCAT(:starting_year, '-11-01'), '%Y-%m-%d'), INTERVAL 1 YEAR) AS period_end_excl
),
submitted_fa AS (
    SELECT DISTINCT fa.actionId AS action_id
    FROM ecostdb.action_reportFA fa
    WHERE fa.chairSubmissionConfirm = 1
),
pubs_per_action AS (
    SELECT fas.actionId AS action_id, COUNT(*) AS peer_reviewed_pubs
    FROM ecostdb.action_reportFAsections fas
    JOIN ecostdb.action_reportAdditionalOutputs ao ON ao.reportFAId = fas.id
    JOIN ecostdb.action_reportPublications rp      ON rp.reportAOId = ao.id
    WHERE rp.deleted = 0
      AND rp.peerReviewed = 2
    GROUP BY fas.actionId
)
SELECT ca.id AS action_id, ca.code AS action_code, ca.end_date,
       COALESCE(pa.peer_reviewed_pubs, 0) AS peer_reviewed_pubs
FROM ecost2db.cost_action ca
JOIN period p       ON ca.end_date >= p.period_start AND ca.end_date < p.period_end_excl
JOIN submitted_fa s ON s.action_id = ca.id
LEFT JOIN pubs_per_action pa ON pa.action_id = ca.id
WHERE COALESCE(ca.domain_id, 0) <> 13
ORDER BY ca.code;
