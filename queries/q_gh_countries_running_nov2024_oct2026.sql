-- STATUS: run 14 Dec (result: JOIN_GUIDE section 3, Grant Holders)
-- Countries (affiliation) of the Grant Holders of Actions running between 1 Nov 2024 and 31 Oct 2026 (inclusive), with ITC flag.
-- Country = country of the Grant Holder's organisation address (grant_holder.organisation_address_id -> country -> country_affiliation).
-- "Running" = Action dates overlap the window. Innovator Grants (domain_id = 13) excluded (KPI convention).
-- Only grant_holder.state = 'ASSIGNED' counted (probe gh_state_counts_nov2024_oct2026.csv: ASSIGNED 419 rows / 394 Actions;
-- CANDIDATE 9, NEW 8, REJECTED 4 read as not-yet/never Grant Holder: inferred, not confirmed).

SELECT ca.id   AS country_affiliation_id,
       ca.name AS country_affiliation,
       ca.is_itc,
       CASE WHEN ca.is_itc = 1 THEN 'Yes' ELSE 'No' END AS itc,
       COUNT(DISTINCT gh.cost_action_id) AS actions_with_gh_in_country,
       COUNT(DISTINCT gh.id)             AS grant_holders
FROM ecost2db.grant_holder gh
JOIN ecost2db.cost_action a            ON a.id = gh.cost_action_id
JOIN ecost2db.organisation_address oa  ON oa.id = gh.organisation_address_id
JOIN ecost2db.country c                ON c.code = oa.country_code
JOIN ecost2db.country_affiliation ca   ON ca.id = c.affiliation_id
WHERE gh.state = 'ASSIGNED'
  AND a.domain_id <> 13
  AND a.start_date <= '2026-10-31'
  AND a.end_date   >= '2024-11-01'
GROUP BY ca.id, ca.name, ca.is_itc
ORDER BY ca.name;


-- Probe (run separately): grant_holder.state values and counts for the same Actions
SELECT gh.state, COUNT(*) AS n, COUNT(DISTINCT gh.cost_action_id) AS actions
FROM ecost2db.grant_holder gh
JOIN ecost2db.cost_action a ON a.id = gh.cost_action_id
WHERE a.domain_id <> 13
  AND a.start_date <= '2026-10-31'
  AND a.end_date   >= '2024-11-01'
GROUP BY gh.state;


-- Check A (run separately): running Actions with no ASSIGNED Grant Holder, by domain
SELECT a.domain_id, COUNT(*) AS actions_without_assigned_gh
FROM ecost2db.cost_action a
WHERE a.start_date <= '2026-10-31'
  AND a.end_date   >= '2024-11-01'
  AND NOT EXISTS (SELECT 1 FROM ecost2db.grant_holder gh
                  WHERE gh.cost_action_id = a.id AND gh.state = 'ASSIGNED')
GROUP BY a.domain_id;

-- Check B (run separately): Actions with more than one ASSIGNED Grant Holder, and in how many countries
SELECT gh.cost_action_id, COUNT(*) AS assigned_ghs, COUNT(DISTINCT oa.country_code) AS countries
FROM ecost2db.grant_holder gh
JOIN ecost2db.cost_action a           ON a.id = gh.cost_action_id
JOIN ecost2db.organisation_address oa ON oa.id = gh.organisation_address_id
WHERE gh.state = 'ASSIGNED'
  AND a.start_date <= '2026-10-31'
  AND a.end_date   >= '2024-11-01'
GROUP BY gh.cost_action_id
HAVING COUNT(*) > 1;

-- Check C (run separately): does the country list depend on the 25 Actions with two ASSIGNED Grant Holders?
-- Assumes the higher grant_holder.id is the later Grant Holder (UNVERIFIED: grant_holder has no date column).
SELECT ca.name AS country_affiliation,
       COUNT(DISTINCT g.cost_action_id)                              AS actions_all_ghs,
       COUNT(DISTINCT CASE WHEN g.rn = 1 THEN g.cost_action_id END)  AS actions_latest_gh_only
FROM (SELECT gh.id, gh.cost_action_id, gh.organisation_address_id,
             ROW_NUMBER() OVER (PARTITION BY gh.cost_action_id ORDER BY gh.id DESC) AS rn
      FROM ecost2db.grant_holder gh
      WHERE gh.state = 'ASSIGNED') g
JOIN ecost2db.cost_action a            ON a.id = g.cost_action_id
JOIN ecost2db.organisation_address oa  ON oa.id = g.organisation_address_id
JOIN ecost2db.country c                ON c.code = oa.country_code
JOIN ecost2db.country_affiliation ca   ON ca.id = c.affiliation_id
WHERE a.domain_id <> 13
  AND a.start_date <= '2026-10-31'
  AND a.end_date   >= '2024-11-01'
GROUP BY ca.name
ORDER BY actions_latest_gh_only, ca.name;
