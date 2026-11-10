SELECT *
FROM (

    /* New eCOST model */
    SELECT
        u.id AS user_id,
        u.first_name,
        u.last_name,
        o.name AS institution_name,
        oa.city,
        oa.country_code,
        1 AS priority_source,
        'ecost2db' AS source
    FROM ecost2db.user u
    JOIN ecost2db.professional_affiliation pa
        ON u.primary_professional_affiliation_id = pa.id
    JOIN ecost2db.organisation_address oa
        ON pa.work_address_id = oa.id
    JOIN ecost2db.organisation o
        ON oa.organisation_id = o.id
    JOIN ecost2db.country c
        ON c.code = oa.country_code
    WHERE oa.country_code = 'ZA'

    UNION ALL

    /* Legacy eCOST model */
    SELECT
        zi.user_user_user_id AS user_id,
        u.first_name,
        u.last_name,
        zi.name AS institution_name,
        zi.city,
        zi.countryCode AS country_code,
        2 AS priority_source,
        'ecostdb' AS source
    FROM ecostdb.zzz_user_institution zi
    JOIN ecost2db.user u
    	ON zi.user_user_user_id = u.id
    WHERE zi.is_primary = 1
      AND zi.deleted = 0
      AND (
            zi.countryCode = 'ZA'
      )

) affiliations
ORDER BY institution_name, user_id;