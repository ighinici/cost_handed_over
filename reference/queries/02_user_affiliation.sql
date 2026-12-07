-- 02 User -> institution -> country. The pattern repeats in nearly every roster query.
-- ERD-confirmed chain. Note that user also has its own FK to country/region (a personal country, not used here);
-- KPIs use the affiliation country from this chain. ecostdb.user_institution (used by older queries) is NOT in the ERD.
-- Source: Query_MCmembers.txt, Query_affiliation_v1_v2.txt.

-- 2a. v2 chain only (users with a migrated primary affiliation)
SELECT u.id AS user_id,
       u.first_name, u.last_name, u.gender_code, u.birth_year,
       e.email,
       o.name  AS institution_name,
       oa.city,
       c.code  AS country_code,
       ca.id   AS country_affiliation_id,
       ca.name AS country_name,
       ca.is_itc
FROM ecost2db.user u
JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
JOIN ecost2db.organisation_address oa     ON oa.id = pa.work_address_id
JOIN ecost2db.organisation o              ON o.id  = oa.organisation_id
JOIN ecost2db.country c                   ON c.code = oa.country_code
JOIN ecost2db.country_affiliation ca      ON ca.id = c.affiliation_id
LEFT JOIN ecost2db.email e                ON e.id  = u.primary_email_id;

-- 2b. v2 first, v1 fallback. Priority 1 = v2, 2 = legacy.
SELECT user_id, institution_name, city, country_id
FROM (
    SELECT t.*, ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY prio) AS rn
    FROM (
        SELECT u.id AS user_id, o.name AS institution_name, oa.city,
               c.affiliation_id AS country_id, 1 AS prio
        FROM ecost2db.user u
        JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
        JOIN ecost2db.organisation_address oa     ON oa.id = pa.work_address_id
        JOIN ecost2db.organisation o              ON o.id  = oa.organisation_id
        JOIN ecost2db.country c                   ON c.code = oa.country_code
        UNION ALL
        SELECT zi.user_user_user_id, zi.name, zi.city,
               zi.country_country_country_id, 2
        FROM ecostdb.zzz_user_institution zi
        WHERE zi.is_primary = 1 AND zi.deleted = 0
    ) t
) x
WHERE rn = 1;
-- MySQL is 8.x (a platform view uses ROW_NUMBER), so this form works. The existing queries use GROUP BY user_id
-- with MIN(prio), which keeps the best priority per user but not necessarily the matching institution row.

-- 2c. Organisation sector label (verify the code mapping in organisation_sector first)
SELECT o.id, o.name, o.organisation_sector_id, o.state
FROM ecost2db.organisation o
WHERE o.state <> 'LEGACY';
