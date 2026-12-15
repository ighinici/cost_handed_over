-- STATUS: run 15 Dec (queries/results/wg_members_current_affiliation_20261215.csv)
-- Working Group members of current Actions with their institution, city and country.
-- UNTESTED draft: rewrite of elwin/queries_elwin/Query_WG_members.txt (that file is unchanged).
--
-- What changed against the original:
--  1. Institution, city and country now all come from ONE affiliation record per person
--     (the user's primary professional affiliation in v2). The original took MIN(prio) in a
--     GROUP BY, so institution/city/country could be mixed from two different records.
--  2. No fallback to ecostdb.zzz_user_institution (legacy, frozen snapshot; CONTEXT rule 34).
--  3. People without a primary affiliation are KEPT (LEFT JOINs) with empty institution/city/country.
--     The original dropped them. To drop them again, add: AND aff.user_id IS NOT NULL
--  4. Duplicate and deleted user accounts are excluded (duplicate_of_id IS NULL AND is_deleted IS NULL).
--  5. A person is a WG member of an Action once, even with several WG nominations in it (DISTINCT).
-- Country = AFFILIATION country (organisation address of the primary affiliation), not personal country.
-- Personal data (names, e-mail, birth year) is output because the list of members is the purpose.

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
FROM wg_nominations wg
JOIN ecost2db.cost_action act ON act.id = wg.action_id AND act.status_id = 1
JOIN ecost2db.user u          ON u.id = wg.user_id
                             AND u.duplicate_of_id IS NULL
                             AND u.is_deleted IS NULL
LEFT JOIN ecost2db.email em   ON em.id = u.primary_email_id
LEFT JOIN affiliation aff     ON aff.user_id = u.id;

/*
SELECT COUNT(*) AS row_count
FROM (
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
	    aff.country
	FROM wg_nominations wg
	JOIN ecost2db.cost_action act ON act.id = wg.action_id AND act.status_id = 1
	JOIN ecost2db.user u          ON u.id = wg.user_id
	                             AND u.duplicate_of_id IS NULL
	                             AND u.is_deleted IS NULL
	LEFT JOIN ecost2db.email em   ON em.id = u.primary_email_id
	LEFT JOIN affiliation aff     ON aff.user_id = u.id
) t
where institution_name is null;
*/
