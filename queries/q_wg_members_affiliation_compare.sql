-- zzz-allowed: measures the old fallback logic, so it must read the legacy table
-- STATUS: run 14 Dec (result: FINDINGS.md section 1, fallback priority)
-- Comparison: old WG-members affiliation logic (elwin/queries_elwin/Query_WG_members.txt) vs the
-- corrected one (queries/q_wg_members_current_affiliation.sql). UNTESTED draft.
-- Returns ONLY the WG-member rows (one per Action + person) where institution, city or country differ.
-- No names or e-mails: user_id and action_code are enough to look a case up.
-- Run as a single statement. An empty result means the two versions agree on every row.
--
-- old_prio : 1 = old query picked up the v2 record, 2 = it used the legacy zzz_ table
--            (MIN(prio) over the group; the non-aggregated columns of that group may still come
--            from the other record: that is the flaw being measured)
-- v2_records / legacy_records : how many candidate records the old query saw for the person
--
-- diff_type:
--   NEW BLANK, OLD FROM LEGACY : person has no v2 primary affiliation; old query used the legacy copy
--   MIXED OR STALE (prio 1)    : old said prio 1 but its values differ from the v2 record
--                                (values taken from the legacy row, or mixed)
--   OTHER                      : any other difference (look at the values)

WITH
members AS (
    SELECT DISTINCT nn.user_user_user_id AS user_id,
           aw.action_cgs_action_id AS action_id
    FROM ecostdb.nomination_nomination nn
    JOIN ecostdb.action_workgroup aw ON aw.id = nn.nodeId
    JOIN ecost2db.cost_action act    ON act.id = aw.action_cgs_action_id AND act.status_id = 1
    JOIN ecost2db.user u             ON u.id = nn.user_user_user_id
                                    AND u.duplicate_of_id IS NULL AND u.is_deleted IS NULL
    WHERE nn.position = 'WG_MEMBER' AND nn.expired = 0 AND nn.deleted = 0
),
-- NEW logic: one whole v2 record per user
new_inst AS (
    SELECT u.id AS user_id, org.name AS institution_name, oa.city, ca.name AS country
    FROM ecost2db.user u
    JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
    JOIN ecost2db.organisation_address oa     ON oa.id = pa.work_address_id
    JOIN ecost2db.organisation org            ON org.id = oa.organisation_id
    LEFT JOIN ecost2db.country c              ON c.code = oa.country_code
    LEFT JOIN ecost2db.country_affiliation ca ON ca.id = c.affiliation_id
),
-- OLD logic, copied as it was (same UNION, same GROUP BY on MIN(prio))
old_union AS (
    SELECT u.id AS user_id, org.name AS institution_name, oa.city, c.affiliation_id AS country_id, 1 AS prio
    FROM ecost2db.user u
    JOIN ecost2db.professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id
    JOIN ecost2db.organisation_address oa     ON oa.id = pa.work_address_id
    JOIN ecost2db.organisation org            ON org.id = oa.organisation_id
    JOIN ecost2db.country c                   ON c.code = oa.country_code
    UNION
    SELECT zi.user_user_user_id, zi.name, zi.city, zi.country_country_country_id, 2
    FROM ecostdb.zzz_user_institution zi
    WHERE zi.is_primary = 1 AND zi.deleted = 0
),
old_inst AS (
    SELECT user_id, institution_name, city, country_id, MIN(prio) AS prio,
           SUM(prio = 1) AS v2_records, SUM(prio = 2) AS legacy_records
    FROM old_union
    GROUP BY user_id
)
SELECT m.user_id,
       act.code AS action_code,
       oi.prio  AS old_prio,
       oi.v2_records, oi.legacy_records,
       CASE
         WHEN ni.user_id IS NULL AND oi.user_id IS NOT NULL THEN 'NEW BLANK, OLD FROM LEGACY'
         WHEN oi.prio = 1 THEN 'MIXED OR STALE (prio 1)'
         ELSE 'OTHER'
       END AS diff_type,
       oi.institution_name AS old_institution, ni.institution_name AS new_institution,
       oi.city             AS old_city,        ni.city             AS new_city,
       oca.name            AS old_country,     ni.country          AS new_country
FROM members m
JOIN ecost2db.cost_action act        ON act.id = m.action_id
LEFT JOIN old_inst oi                ON oi.user_id = m.user_id
LEFT JOIN ecost2db.country_affiliation oca ON oca.id = oi.country_id
LEFT JOIN new_inst ni                ON ni.user_id = m.user_id
WHERE NOT (oi.institution_name <=> ni.institution_name)
   OR NOT (oi.city             <=> ni.city)
   OR NOT (oca.name            <=> ni.country)
ORDER BY diff_type, act.code, m.user_id;
