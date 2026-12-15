-- 06 Grants, STSM, honoraria, events and claim detail (v2). Columns verified against schema/*_schema_*.csv.
-- Run each statement separately.
-- Assumption (probe 8): subtype tables (grant, meeting, honorarium, ...) share the activity id.

-- 6a. The grant type hierarchy
SELECT st.id AS sub_type_id, st.name AS sub_type, st.max_amount,
       gt.id AS grant_type_id, gt.name AS grant_type, gt.short_name, gt.is_conference, gt.discontinued_at,
       gc.name AS category
FROM ecost2db.grant_sub_type st
JOIN ecost2db.grant_type gt          ON gt.id = st.type_id
LEFT JOIN ecost2db.grant_type_category gc ON gc.id = gt.category_id
ORDER BY gt.id, st.id;

-- 6b. STSM grants with the Action, the grantee and the payment (grant = activity subtype; STSM = sub_type 7)
SELECT ca.code AS action_code,
       g.id AS grant_id, g.amount AS approved_amount, g.start_date, g.end_date, g.approved_at,
       part.user_id,
       pd.institution_country_code AS home_country_code, pd.is_itc, pd.is_young_researcher,
       JSON_UNQUOTE(JSON_EXTRACT(g.extra_data, '$.hostInstitutionCountry')) AS host_country_code,
       JSON_UNQUOTE(JSON_EXTRACT(g.extra_data, '$.hostInstitutionCity'))    AS host_city,
       ec.state AS claim_state, ec.total_amount
FROM ecost2db.`grant` g
JOIN ecost2db.activity act         ON act.id = g.id
JOIN ecost2db.activity_group ag    ON ag.id = act.group_id
JOIN ecost2db.cost_action_financial_period fp ON fp.id = ag.financial_period_id AND fp.deleted = 0   -- or the v1 table, see 03
JOIN ecost2db.cost_action ca       ON ca.id = fp.action_id
JOIN ecost2db.participant part     ON part.activity_id = act.id
LEFT JOIN ecost2db.participant_details pd ON pd.participant_id = part.id
LEFT JOIN ecost2db.expenses_claim ec      ON ec.participant_id = part.id
WHERE g.sub_type_id = 7
  AND act.state NOT IN ('cancelled', 'rejected');
-- The host (destination) country lives in grant.extra_data (probe 10), as an ISO code. Do NOT extract the host contact
-- person (name/e-mail) that the same json holds.

-- 6c. Grants per type and year (all grant sub-types, with their group names)
SELECT YEAR(g.start_date) AS yr, gt.short_name, COUNT(*) AS n, SUM(g.amount) AS approved_amount
FROM ecost2db.`grant` g
JOIN ecost2db.grant_sub_type st ON st.id = g.sub_type_id
JOIN ecost2db.grant_type gt     ON gt.id = st.type_id
GROUP BY yr, gt.short_name
ORDER BY yr, gt.short_name;

-- 6d. Honoraria are an activity type of their own
SELECT ca.code AS action_code, h.id AS honorarium_id, h.reference_date, h.default_amount,
       part.user_id, ec.total_amount, ec.state
FROM ecost2db.honorarium h
JOIN ecost2db.activity act         ON act.id = h.id
JOIN ecost2db.activity_group ag    ON ag.id = act.group_id
JOIN ecost2db.cost_action_financial_period fp ON fp.id = ag.financial_period_id AND fp.deleted = 0
JOIN ecost2db.cost_action ca       ON ca.id = fp.action_id
LEFT JOIN ecost2db.participant part ON part.activity_id = act.id
LEFT JOIN ecost2db.expenses_claim ec ON ec.participant_id = part.id;
-- Compare with elwin/queries_elwin/Unsorted/HU_honoraria.txt.

-- 6e. Claim items: cost breakdown per claim (entity_type tells the item subtype)
SELECT ec.id AS claim_id, ec.state, ec.total_amount,
       ci.entity_type AS item_type, SUM(ci.amount) AS item_amount, COUNT(*) AS n_items
FROM ecost2db.expenses_claim ec
JOIN ecost2db.expenses_claim_item ci ON ci.expenses_claim_id = ec.id
GROUP BY ec.id, ec.state, ec.total_amount, ci.entity_type;
-- Currency: ci.currency_id → ecost2db.currency (look up its columns first); total_amount is presumably in EUR.

-- 6f. Participants by activity type and participation type
SELECT act.entity_type, part.participation_type, COUNT(*) AS n
FROM ecost2db.participant part
JOIN ecost2db.activity act ON act.id = part.activity_id
GROUP BY act.entity_type, part.participation_type
ORDER BY act.entity_type, n DESC;

-- 6g. Invitations vs attendance vs claims for meetings of one Action (set the code)
--     event_participant.response is the invitation reply (int; values via probe 6); attendance is per day.
SELECT part.id AS participant_id, part.user_id,
       ep.response, ep.responded_at, ep.cancelled_at,
       MAX(pat.attended) AS attended_any_day, COUNT(pat.day) AS days_recorded,
       ec.total_amount IS NOT NULL AS has_claim
FROM ecost2db.cost_action ca
JOIN ecost2db.cost_action_financial_period fp ON fp.action_id = ca.id AND fp.deleted = 0
JOIN ecost2db.activity_group ag    ON ag.financial_period_id = fp.id
JOIN ecost2db.activity act         ON act.group_id = ag.id
JOIN ecost2db.meeting mt           ON mt.id = act.id
JOIN ecost2db.participant part     ON part.activity_id = act.id
LEFT JOIN ecost2db.event_participant ep ON ep.id = part.id                 -- shared id, probe 8
LEFT JOIN ecost2db.participant_attendance pat ON pat.participant_id = part.id
LEFT JOIN ecost2db.expenses_claim ec ON ec.participant_id = part.id
WHERE ca.code = 'CA23150'
GROUP BY part.id, part.user_id, ep.response, ep.responded_at, ep.cancelled_at, ec.total_amount;

-- 6h. Event dates, venue country and sessions
SELECT ev.id AS event_id, ev.city, ev.country_id AS country_code,
       MIN(es.start) AS first_session, MAX(es.`end`) AS last_session, COUNT(es.id) AS sessions
FROM ecost2db.event ev
JOIN ecost2db.event_session es ON es.event_id = ev.id
GROUP BY ev.id, ev.city, ev.country_id;

-- 6i. STSM and conference grants by host/venue country (the platform's own rule, grid_statistics_events)
SELECT COALESCE(JSON_UNQUOTE(JSON_EXTRACT(g.extra_data, '$.hostInstitutionCountry')),
                JSON_UNQUOTE(JSON_EXTRACT(g.extra_data, '$.conferenceCountry'))) AS country_code,
       gt.short_name, YEAR(g.start_date) AS yr, COUNT(*) AS n, SUM(g.amount) AS approved_amount
FROM ecost2db.`grant` g
JOIN ecost2db.grant_sub_type st ON st.id = g.sub_type_id
JOIN ecost2db.grant_type gt     ON gt.id = st.type_id
JOIN ecost2db.activity act      ON act.id = g.id AND act.state NOT IN ('cancelled', 'rejected')
WHERE st.type_id IN (3, 4, 5)
GROUP BY country_code, gt.short_name, yr;
-- grant.amount is the approved amount; what was actually paid is on expenses_claim (state = 'paid'), see 6b.
