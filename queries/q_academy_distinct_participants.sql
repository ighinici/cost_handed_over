-- STATUS: untested
-- COST Academy: distinct persons who attended a module, 1 Nov 2024 - 31 Oct 2026.
-- Parameters: :from = '2024-11-01', :to_excl = '2026-11-01' (half-open window).
-- Result file: queries/results/q_academy_distinct_participants_202411-202610_<yyyymmdd>.csv
-- Run the statements one at a time, in order.
-- Date = first session start. activity -> event is NOT a declared FK: the declared path is
-- activity.id = meeting.id (or training_school.id), then <subtype>.event_id = event.id,
-- then event_session.event_id = event.id. Statement 2 checks what Academy activities are.

-- 1. Which reference_number values does the pattern catch?
SELECT a.reference_number, a.entity_type, a.state, COUNT(*) AS n
FROM ecost2db.activity a
WHERE a.reference_number LIKE '%ACADEMY%'
GROUP BY a.reference_number, a.entity_type, a.state;

-- 2. Do Academy activities reach an event? (counts per route; expect no personal data)
SELECT a.entity_type,
       COUNT(*) AS activities,
       SUM(m.id IS NOT NULL) AS via_meeting,
       SUM(t.id IS NOT NULL) AS via_training_school,
       SUM(e.id IS NOT NULL) AS same_id_in_event
FROM ecost2db.activity a
LEFT JOIN ecost2db.meeting m ON m.id = a.id
LEFT JOIN ecost2db.training_school t ON t.id = a.id
LEFT JOIN ecost2db.event e ON e.id = a.id
WHERE a.reference_number LIKE '%COST_ACADEMY%'
GROUP BY a.entity_type;

-- 3. Distinct attendees. Event reached through meeting / training_school (declared FKs).
SELECT COUNT(DISTINCT p.user_id) AS distinct_users
FROM ecost2db.activity a
JOIN (SELECT m.id AS activity_id, m.event_id FROM ecost2db.meeting m
      UNION ALL
      SELECT t.id, t.event_id FROM ecost2db.training_school t) x ON x.activity_id = a.id
JOIN (SELECT es.event_id, MIN(es.start) AS first_start
      FROM ecost2db.event_session es
      GROUP BY es.event_id) ev ON ev.event_id = x.event_id
JOIN ecost2db.participant p ON p.activity_id = a.id
JOIN ecost2db.participant_attendance pa ON pa.participant_id = p.id AND pa.attended = 1
JOIN ecost2db.user u ON u.id = p.user_id
  AND u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
WHERE a.reference_number LIKE '%COST_ACADEMY%'
  AND a.state NOT IN ('cancelled','rejected')
  AND ev.first_start >= :from AND ev.first_start < :to_excl;
