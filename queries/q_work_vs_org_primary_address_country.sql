-- STATUS: run (result in FINDINGS.md section 3; files queries/results/work_vs_org_primary_address_country_a.csv and _b.csv). Read-only, two statements; run them separately. Counts only, no personal data.
-- Question: for users with a primary affiliation, does the country of the affiliation's WORK address (organisation_address.country_code, as in
-- dev/q_mc_iso_countries.sql and dev/q_wg_iso_countries.sql) differ from the country of the ORGANISATION'S PRIMARY address (as in the developer
-- ITC queries and in CONTEXT rule 4)? If the two almost never differ, the choice does not matter for KPIs.
-- Population: duplicate_of_id IS NULL AND is_deleted IS NULL, with a complete chain (inner joins, as in the KPI chain).
-- Result file: queries/results/work_vs_org_primary_address_country_<yyyymmdd>.csv (one per statement, suffix _1 and _2).
-- Expected warnings: none.

-- 1. Totals.
SELECT COUNT(*) AS users_with_chain,
       SUM(oa.country_code <> opa.country_code) AS different_country,
       SUM(oa.country_code IS NULL OR opa.country_code IS NULL) AS missing_country
FROM ecost2db.`user` u
JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
JOIN ecost2db.organisation_address oa ON oa.id = pa.work_address_id
JOIN ecost2db.organisation o ON o.id = oa.organisation_id
JOIN ecost2db.organisation_address opa ON opa.id = o.primary_address_id
WHERE u.duplicate_of_id IS NULL AND u.is_deleted IS NULL;

-- 2. The country pairs that differ (work address country, organisation primary address country), most frequent first.
SELECT oa.country_code AS work_address_country,
       opa.country_code AS organisation_primary_address_country,
       COUNT(*) AS users
FROM ecost2db.`user` u
JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
JOIN ecost2db.organisation_address oa ON oa.id = pa.work_address_id
JOIN ecost2db.organisation o ON o.id = oa.organisation_id
JOIN ecost2db.organisation_address opa ON opa.id = o.primary_address_id
WHERE u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
  AND oa.country_code <> opa.country_code
GROUP BY oa.country_code, opa.country_code
ORDER BY users DESC;
