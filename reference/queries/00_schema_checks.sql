-- 00 Schema checks: run these first. They verify the assumptions in the reference docs.
-- Everything is read-only.

-- Column lists are in schema/*_schema_*.csv (snapshot 17 Nov 2026) and reference/COLUMNS_*.md.
-- To refresh them, run this once per database and export as CSV:
--   SELECT TABLE_SCHEMA, TABLE_NAME, COLUMN_NAME, DATA_TYPE, ORDINAL_POSITION
--   FROM information_schema.columns WHERE TABLE_SCHEMA IN ('ecost2db','ecostdb')
--   ORDER BY TABLE_SCHEMA, TABLE_NAME, ORDINAL_POSITION;
--
-- Also export view definitions (this settles which objects are views and how they are built):
--   SELECT TABLE_SCHEMA, TABLE_NAME, VIEW_DEFINITION FROM information_schema.views
--   WHERE TABLE_SCHEMA IN ('ecost2db','ecostdb');

-- Declared foreign keys in v2 (the handover says to read these in HeidiSQL)
SELECT table_name, column_name, referenced_table_name, referenced_column_name
FROM information_schema.key_column_usage
WHERE table_schema = 'ecost2db' AND referenced_table_name IS NOT NULL
ORDER BY table_name, column_name;

-- Row counts and last update, to spot dead v1 tables
SELECT table_schema, table_name, table_rows, update_time
FROM information_schema.tables
WHERE table_schema IN ('ecostdb','ecost2db')
ORDER BY table_schema, table_rows DESC;

-- Lookup values the docs hard-code
SELECT * FROM ecost2db.grant_sub_type;
SELECT * FROM ecost2db.grant_type;
SELECT * FROM ecost2db.grant_type_category;
SELECT * FROM ecost2db.country_affiliation LIMIT 20;
SELECT DISTINCT position FROM ecostdb.nomination_nomination;
SELECT DISTINCT state FROM ecost2db.expenses_claim;
SELECT DISTINCT state FROM ecost2db.activity;
SELECT DISTINCT confidence_level FROM ecostdb.user_ResearchArea;
SELECT DISTINCT response FROM ecost2db.event_participant;
SELECT DISTINCT attendance_type FROM ecost2db.participant_attendance;
SELECT * FROM ecost2db.cost_action_status;
SELECT * FROM ecost2db.cost_domain;
SELECT * FROM ecost2db.organisation_sector;
SELECT * FROM ecost2db.affiliation_category;
SELECT DISTINCT entity_type FROM ecost2db.activity;
SELECT DISTINCT participation_type FROM ecost2db.participant;
SELECT statusId, COUNT(*) FROM ecostdb.sesa_proposal GROUP BY statusId;
