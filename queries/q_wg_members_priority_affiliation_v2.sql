-- STATUS: run 15 Dec (queries/results/wg_members_priority_affiliation_v2_20261215.csv)
-- Working Group members of current Actions with institution, city and country; affiliation read ONLY from ecost2db.
-- UNTESTED draft. Variant of queries/q_wg_members_priority_affiliation.sql WITHOUT ecostdb.zzz_user_institution.
-- (WG nominations themselves still come from ecostdb.nomination_nomination + action_workgroup: they exist only in v1, CONTEXT rule 1.)
--
-- zzz_user_institution was migrated to ecost2db.professional_affiliation (JOIN_GUIDE "zzz_ tables"), so the fallback
-- now looks at the person's OTHER professional_affiliation rows instead of the legacy table:
--   priority_affiliation 1 = the primary affiliation (user.primary_professional_affiliation_id)
--   priority_affiliation 2 = any other professional_affiliation row of the user (pa.user_id)
-- ROW_NUMBER() keeps one whole record per person. professional_affiliation has no date or flag column to rank rows
-- (JOIN_GUIDE section 2), so among several priority-2 rows the highest pa.id wins: deterministic but ARBITRARY.
-- `source` shows which was used: 'primary' or 'other_affiliation'. Filter on source = 'primary' to get the same rows
-- as q_wg_members_current_affiliation.sql.
--
-- EXPECTATION: FINDINGS.md section 1 says only 7 of ~254,000 users without a primary affiliation have any other
-- professional_affiliation row. This query will probably recover few or none of the 27 people that only the legacy
-- table filled. Compare with queries/results/wg_members_priority_affiliation_*.csv to see which remain blank.
-- Country = affiliation country (organisation address). People with no record at all are kept with blanks.
-- Personal data (names, e-mail, birth year) is output because the member list is the purpose.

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
           pa.id AS affiliation_id,
           org.name AS institution_name,
           oa.city AS city,
           c.affiliation_id AS country_id,
           CASE WHEN pa.id = u.primary_professional_affiliation_id THEN 1 ELSE 2 END AS priority_affiliation
    FROM ecost2db.user u
    JOIN ecost2db.professional_affiliation pa ON pa.user_id = u.id
    JOIN ecost2db.organisation_address oa     ON oa.id = pa.work_address_id
    JOIN ecost2db.organisation org            ON org.id = oa.organisation_id
    LEFT JOIN ecost2db.country c              ON c.code = oa.country_code
),
priority_ranked AS (
    SELECT user_id, institution_name, city, country_id, priority_affiliation,
           ROW_NUMBER() OVER (PARTITION BY user_id
                              ORDER BY priority_affiliation ASC, affiliation_id DESC) AS rn
    FROM affiliation_candidates
),
affiliation AS (               -- exactly one row per user
    SELECT pr.user_id,
           pr.institution_name,
           pr.city,
           ca.name AS country,
           CASE pr.priority_affiliation WHEN 1 THEN 'primary' ELSE 'other_affiliation' END AS source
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
