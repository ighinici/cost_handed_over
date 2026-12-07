-- 08 Cross-checks against the platform's own statistics views (see reference/VIEWS.md).
-- The grid_statistics_* views are queryable. Use them to sanity-check any new query's totals.
-- Run each statement separately.
-- CAVEAT (probe 11/13): the grid_statistics_events and _reimbursements views only handle grant_sub_type.type_id 1-5.
-- Grant types 6 (ITC conference) and 7 (YRI conference), in force since 2024-11-01, are NOT in them, so your own totals
-- will exceed the views' from that date on by those grants.

-- 8a. Official reimbursed amounts per country, year and instrument (v1 history + v2 claims + v2 grants).
--     Note the filters baked in: v2 claims must be 'paid'; v1 uses submitted expenditures on instrumentType IN (0,1,2,3,10).
SELECT sorting_date AS yr, instrument_type, SUM(total_amount_reimbursed) AS reimbursed
FROM ecost2db.grid_statistics_reimbursements
GROUP BY sorting_date, instrument_type
ORDER BY sorting_date DESC, instrument_type;

-- 8b. Official event list (v1 + v2), with host country and participant counts
SELECT code AS action_code, type, city, country, participants
FROM ecost2db.grid_statistics_events
LIMIT 100;

-- 8c. Official per-Action statistics: MC countries, ITC (non-COST) countries, research areas
SELECT action_code, number_cost_countries, number_of_itcs, cost_countries_represented_in_mc
FROM ecost2db.grid_statistics_actions
LIMIT 100;

-- 8d. Official MC roster statistics (contains names; do not export; use aggregates)
SELECT position, gender, COUNT(*) AS n, SUM(is_young_researcher) AS young
FROM ecost2db.grid_statistics_management_committee
GROUP BY position, gender;
-- is_young_researcher here is (year - birth_year) < 40.

-- 8e. A reproduction of 8a for v2 paid claims, to compare with your own query for the same year
SELECT YEAR(es.start_date) AS yr, UPPER(act.entity_type) AS instrument_type, SUM(ec.total_amount) AS paid
FROM ecost2db.expenses_claim ec
JOIN ecost2db.participant part ON part.id = ec.participant_id
JOIN ecost2db.activity act     ON act.id = part.activity_id
JOIN ecost2db.meeting mt       ON mt.id = act.id
JOIN (SELECT event_id, MIN(start) AS start_date FROM ecost2db.event_session GROUP BY event_id) es ON es.event_id = mt.event_id
WHERE ec.state = 'paid'
GROUP BY yr, instrument_type;
-- Differences from 8a (meetings only here, the platform also unions training schools) are expected; the point is that
-- YEAR(first session start) is the platform's year for meetings and training schools.
