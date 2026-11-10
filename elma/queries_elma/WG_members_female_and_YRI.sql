SELECT
    co.name,
    COUNT(DISTINCT awg.action_cgs_action_id, nom_wg.user_user_user_id) AS female_wg_members

FROM
(
    SELECT *
    FROM ecostdb.nomination_nomination
    WHERE position = 'WG_MEMBER'
      AND deleted = 0
      AND expired = 0
) nom_wg

JOIN ecostdb.action_workgroup awg
    ON awg.id = nom_wg.nodeId

JOIN ecost2db.user u
    ON u.id = nom_wg.user_user_user_id

JOIN
(
    SELECT
        user_id,
        institution_name,
        city,
        country_id,
        MIN(prio) AS prio
    FROM
    (
        SELECT
            A1.id AS user_id,
            institution_name,
            city,
            affiliation_id AS country_id,
            1 AS prio
        FROM
        (
            SELECT id, primary_professional_affiliation_id
            FROM ecost2db.user
        ) A1
        JOIN
        (
            SELECT id, work_address_id
            FROM ecost2db.professional_affiliation
        ) A2
            ON A1.primary_professional_affiliation_id = A2.id
        JOIN
        (
            SELECT id, organisation_id, country_code, city
            FROM ecost2db.organisation_address
        ) A3
            ON A3.id = A2.work_address_id
        JOIN
        (
            SELECT id, name AS institution_name, organisation_sector_id, state
            FROM ecost2db.organisation
        ) A4
            ON A4.id = A3.organisation_id
        JOIN
        (
            SELECT code, affiliation_id
            FROM ecost2db.country
        ) A5
            ON A5.code = A3.country_code

        UNION

        SELECT
            user_user_user_id AS user_id,
            name AS institution_name,
            city,
            country_country_country_id AS country_id,
            2 AS prio
        FROM ecostdb.zzz_user_institution
        WHERE is_primary = 1
          AND deleted = 0
    ) X1
    GROUP BY user_id
) usi
    ON nom_wg.user_user_user_id = usi.user_id

JOIN ecost2db.country_affiliation co
    ON usi.country_id = co.id

JOIN ecost2db.cost_action ca
    ON awg.action_cgs_action_id = ca.id

WHERE ca.end_date>now()
	AND ca.start_date<NOW()
    -- ca.start_date >= '2025-10-01'
   -- AND u.gender_code = 'F'
   AND u.birth_year >= '1986'
   AND co.affiliation_category_code IN ('CPM', 'NNC', 'IPC')

GROUP BY co.name

ORDER BY female_wg_members DESC;