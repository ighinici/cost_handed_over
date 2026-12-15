-- zzz-allowed: legacy primary institution is used as a labelled fallback when a person has no v2 primary affiliation
-- STATUS: run 15 Dec (queries/results/wg_members_priority_affiliation_20261215.csv)
-- Working Group members of current Actions with institution, city and country, using a PRIORITY ORDER of affiliation sources.
-- UNTESTED draft. Based on queries/q_wg_members_current_affiliation.sql; same filters and output columns, plus `source`.
--
-- priority_affiliation 1 = v2 primary professional affiliation (ecost2db)
-- priority_affiliation 2 = legacy primary institution (ecostdb.zzz_user_institution; frozen snapshot, may be out of date)
-- ROW_NUMBER() keeps exactly ONE whole record per person (lowest priority number; legacy ties broken by highest id),
-- so institution, city and country always come from the same record (the old MIN(prio) + GROUP BY could mix them).
-- Legacy is used only when the person has no v2 record. `source` shows which one was used: filter on source = 'v2'
-- to get the same result as q_wg_members_current_affiliation.sql; source = 'legacy' should be the 27 rows seen in the comparison.
--
-- Differences against the old Query_WG_members.txt:
--  * a v2 record with an unknown country code is kept (country empty) instead of being skipped in favour of the legacy record;
--  * duplicate/deleted accounts excluded; a person with no record at all is kept with blanks.
-- Legacy country id is read as a country_affiliation id (as the old query did; JOIN_GUIDE marks this as inferred).
-- Country = affiliation country. Personal data (names, e-mail, birth year) is output because the member list is the purpose.

WITH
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
affiliation_candidates AS (
    SELECT u.id AS user_id,
           org.name AS institution_name,
           oa.city AS city,
           c.affiliation_id AS country_id,
           1 AS priority_affiliation,
           0 AS tie_breaker
    FROM ecost2db.user u
    JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
    JOIN ecost2db.organisation_address oa     ON oa.id = pa.work_address_id
    JOIN ecost2db.organisation org            ON org.id = oa.organisation_id
    LEFT JOIN ecost2db.country c              ON c.code = oa.country_code
    UNION ALL
    SELECT zi.user_user_user_id,
           zi.name,
           zi.city,
           zi.country_country_country_id,
           2,
           zi.id
    FROM ecostdb.zzz_user_institution zi
    WHERE zi.is_primary = 1
      AND zi.deleted = 0
),
priority_ranked AS (
    SELECT user_id, institution_name, city, country_id, priority_affiliation,
           ROW_NUMBER() OVER (PARTITION BY user_id
                              ORDER BY priority_affiliation ASC, tie_breaker DESC) AS rn
    FROM affiliation_candidates
),
affiliation AS (               -- exactly one row per user
    SELECT pr.user_id,
           pr.institution_name,
           pr.city,
           ca.name AS country,
           CASE pr.priority_affiliation WHEN 1 THEN 'v2' ELSE 'legacy' END AS source
    FROM priority_ranked pr
    LEFT JOIN ecost2db.country_affiliation ca ON ca.id = pr.country_id
    WHERE pr.rn = 1
)
SELECT DISTINCT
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
    aff.country,
    aff.source
FROM wg_nominations wg
JOIN ecost2db.cost_action act ON act.id = wg.action_id AND act.status_id = 1
JOIN ecost2db.user u          ON u.id = wg.user_id
                             AND u.duplicate_of_id IS NULL
                             AND u.is_deleted IS NULL
LEFT JOIN ecost2db.email em   ON em.id = u.primary_email_id
LEFT JOIN affiliation aff     ON aff.user_id = u.id;
