-- STATUS: untested
-- Working Group members of Actions that were running at some point in an SGA period, with institution, city, country.
-- UNTESTED draft. Based on queries/q_wg_members_current_affiliation.sql (same affiliation logic and person filters).
--
-- INPUT: :starting_year = calendar year in which the SGA period starts (1 Nov).
--   2025 -> SGA 2.2 = 2025-11-01 .. 2026-10-31   (periods in GLOSSARY.md; label known for 2021-2027, else NULL)
--   HeidiSQL/DBeaver ask for the value of :starting_year when the statement runs.
--
-- Action filter: running at some point in the period = start_date <= period end AND end_date >= period start
--   (Actions overlapping the period by even one day; NULL end_date is treated as still running).
-- CHANGED against the base query: status_id IN (1, 3) (Running, Complete) instead of status_id = 1.
--   status_id = 1 alone would drop Actions that have since finished, which are the ones a past period needs.
--   New (2) and Proposed (4) Actions are left out. Innovator Grants (domain_id 13) are NOT excluded (as in the base query).
-- LIMIT: nominations are filtered on expired = 0 AND deleted = 0, i.e. WG members as of the clone, not as of the period.
--   Someone whose WG nomination ended during or before the period is not listed.
-- Country = affiliation country (primary affiliation's organisation address). People without one are kept, with blanks.
-- Personal data (names, e-mail, birth year) is output because the list of members is the purpose.

WITH
period AS (                    -- SGA period of the input year: 1 Nov .. 31 Oct
    SELECT CASE :starting_year
               WHEN 2021 THEN 'SGA 1.1' WHEN 2022 THEN 'SGA 1.2' WHEN 2023 THEN 'SGA 1.3'
               WHEN 2024 THEN 'SGA 2.1' WHEN 2025 THEN 'SGA 2.2' WHEN 2026 THEN 'SGA 3.1'
               WHEN 2027 THEN 'SGA 3.2'
           END AS sga_period,
           STR_TO_DATE(CONCAT(:starting_year, '-11-01'), '%Y-%m-%d')       AS period_start,
           STR_TO_DATE(CONCAT(:starting_year + 1, '-10-31'), '%Y-%m-%d')   AS period_end
),
wg_nominations AS (            -- WG members: nodeId = action_workgroup.id (CONTEXT rule 1)
    SELECT nn.user_user_user_id AS user_id,
           nn.position,
           aw.action_cgs_action_id AS action_id
    FROM ecostdb.nomination_nomination nn
    JOIN ecostdb.action_workgroup aw ON aw.id = nn.nodeId
    WHERE nn.position = 'WG_MEMBER'
      AND nn.expired = 0
      AND nn.deleted = 0
),
affiliation AS (               -- exactly one row per user: the primary affiliation
    SELECT u.id AS user_id,
           org.name AS institution_name,
           oa.city,
           ca.name  AS country
    FROM ecost2db.user u
    JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
    JOIN ecost2db.organisation_address oa     ON oa.id = pa.work_address_id
    JOIN ecost2db.organisation org            ON org.id = oa.organisation_id
    LEFT JOIN ecost2db.country c              ON c.code = oa.country_code
    LEFT JOIN ecost2db.country_affiliation ca ON ca.id = c.affiliation_id
)
SELECT DISTINCT
    p.sga_period,
    p.period_start,
    p.period_end,
    act.code                       AS action_code,
    act.subject                    AS action_title,
    DATE(act.start_date)           AS action_start_date,
    DATE(act.end_date)             AS action_end_date,
    wg.position,
    CASE u.title_id WHEN 1 THEN 'Dr' WHEN 2 THEN 'Mr' WHEN 3 THEN 'Ms' WHEN 4 THEN 'Prof' END AS title,
    u.first_name,
    u.last_name,
    u.gender_code                  AS gender,
    u.birth_year,
    em.email,
    aff.institution_name,
    aff.city,
    aff.country
FROM period p
JOIN ecost2db.cost_action act ON act.status_id IN (1, 3)
                             AND act.start_date <= p.period_end
                             AND (act.end_date IS NULL OR act.end_date >= p.period_start)
JOIN wg_nominations wg        ON wg.action_id = act.id
JOIN ecost2db.user u          ON u.id = wg.user_id
                             AND u.duplicate_of_id IS NULL
                             AND u.is_deleted IS NULL
LEFT JOIN ecost2db.email em   ON em.id = u.primary_email_id
LEFT JOIN affiliation aff     ON aff.user_id = u.id;
