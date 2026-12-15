-- 02 User -> institution -> country. The pattern repeats in nearly every roster query.
-- ERD-confirmed chain. Note that user also has its own FK to country/region (a personal country, not used here);
-- KPIs use the affiliation country from this chain. ecostdb.user_institution (used by older queries) is NOT in the ERD.
-- Source: Query_MCmembers.txt, Query_affiliation_v1_v2.txt.

-- 2a. v2 chain only (users with a migrated primary affiliation; this is only ~53% of people, see FINDINGS.md section 1)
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

-- 2b. All people, with country where a primary affiliation exists (LEFT JOINs: ~47% of people have none, see FINDINGS.md section 1).
-- No zzz_* fallback: those tables are legacy and must not be used (CONTEXT rule 34).
-- A user_id lookup in professional_affiliation recovers only 7 of the people without a primary affiliation (probe 2d, 9 Dec), so no fallback is needed.
SELECT u.id AS user_id, o.name AS institution_name, oa.city, c.affiliation_id AS country_id
FROM ecost2db.user u
LEFT JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
LEFT JOIN ecost2db.organisation_address oa     ON oa.id = pa.work_address_id
LEFT JOIN ecost2db.organisation o              ON o.id  = oa.organisation_id
LEFT JOIN ecost2db.country c                   ON c.code = oa.country_code
WHERE u.duplicate_of_id IS NULL AND u.is_deleted IS NULL;

-- 2d. PROBE (run 9 Dec: 253,970 users without primary, 7 with some affiliation row): do users without a primary affiliation have professional_affiliation rows via user_id?
SELECT COUNT(*) AS users_without_primary,
       SUM(EXISTS (SELECT 1 FROM ecost2db.professional_affiliation pa WHERE pa.user_id = u.id)) AS with_some_affiliation_row
FROM ecost2db.user u
WHERE u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
  AND u.primary_professional_affiliation_id IS NULL;

-- 2c. Organisation sector label (verify the code mapping in organisation_sector first)
SELECT o.id, o.name, o.organisation_sector_id, o.state
FROM ecost2db.organisation o
WHERE o.state <> 'LEGACY';
