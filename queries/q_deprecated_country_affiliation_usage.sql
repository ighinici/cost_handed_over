-- Are the deprecated country_affiliation rows still referenced? (the five old/new pairs: Armenia, Ukraine, Albania, Georgia, India)
-- STATUS: run 15 Dec (result: JOIN_GUIDE section 2, country; file misc_info/probe_query_results/deprecated_country_affiliation_usage.csv)
-- RUN 15 Dec (deprecated_country_affiliation_usage.csv; result in JOIN_GUIDE section 2). Read-only, one statement. Ask for the result as CSV in misc_info/probe_query_results/.
-- Columns: how many Action member-country rows and how many current MC delegate nominations (nodeId country part) use each deprecated id.
-- If both counts are 0 for a row, the old id is dead and KPIs by country_affiliation.id are not split. If not, join by country code or the new id.
-- Expected warnings: none (the nodeId part is compared with SUBSTRING_INDEX, not cast).
SELECT ca.id AS country_affiliation_id,
       ca.name,
       ca.code,
       ca.affiliation_category_code,
       (SELECT COUNT(*) FROM ecost2db.cost_action_member_country m
         WHERE m.country_affiliation_id = ca.id) AS member_country_rows,
       (SELECT COUNT(*) FROM ecostdb.nomination_nomination n
         WHERE n.position = 'MC_DELEGATE' AND n.expired = 0 AND n.deleted = 0
           AND SUBSTRING_INDEX(n.nodeId, '.', -1) = ca.id) AS current_mc_nominations
FROM ecost2db.country_affiliation ca
WHERE ca.deprecated = 1
ORDER BY ca.name, ca.id;
