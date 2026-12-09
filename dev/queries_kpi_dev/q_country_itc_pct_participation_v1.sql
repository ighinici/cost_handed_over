# Impact analysis → Strategic indicators - developers version
# Average percentage of COST Actions in which each ITC participates
SELECT country_affiliation_name as name_country, (cost_actions_participating / sum_of_all_cost_actions) * 100 AS percentage_actions
FROM (
         SELECT COUNT(distinct cost_action.id) AS cost_actions_participating,
                country_affiliation.id         AS country_affiliation_id,
                country_affiliation.name       AS country_affiliation_name
         FROM ecostdb.nomination_nomination nomination
                  JOIN ecost2db.user
                       ON user.id = nomination.user_user_user_id AND user.is_deleted is null and user.is_active = 1
                  JOIN ecost2db.professional_affiliation
                       ON professional_affiliation.id = user.primary_professional_affiliation_id
                  JOIN ecost2db.organisation_address ON organisation_address.id = professional_affiliation.work_address_id
                  JOIN ecost2db.organisation organisation ON organisation.id = organisation_address.organisation_id
                  JOIN ecost2db.organisation_address organistion_primary_address
                       ON organistion_primary_address.id = organisation.primary_address_id
                  JOIN ecost2db.country iso_country ON iso_country.code = organistion_primary_address.country_code
                  LEFT JOIN ecostdb.action_workgroup workgroup
                            on workgroup.id = CONVERT(nomination.nodeId, UNSIGNED)
                                AND nomination.expired is false
                                AND nomination.deleted is false
                  JOIN ecost2db.country_affiliation
                       ON country_affiliation.id = if(
                               nomination.position = "MC_DELEGATE",
                               substring_index(nomination.nodeId, '.', -1),
                               iso_country.affiliation_id)
                           AND country_affiliation.is_itc = 1
                  JOIN ecost2db.cost_action
                       ON cost_action.id = if(
                               nomination.position = "MC_DELEGATE",
                               substring_index(nomination.nodeId, '.', 1),
                               workgroup.action_cgs_action_id)
                           AND cost_action.domain_id != 13 # Exclude the "COST Innovators Grant" actions
                           AND (YEAR(start_date) < :end_year OR (YEAR(start_date) = :end_year AND MONTH(start_date) <= :end_month))
                           AND (YEAR(end_date) > :begin_year OR (YEAR(end_date) = :begin_year AND MONTH(end_date) >= :begin_month))
         WHERE nomination.position IN ("WG_MEMBER", "MC_DELEGATE")
         GROUP BY country_affiliation.id
     ) stats_per_country
         JOIN (
    SELECT COUNT(*) AS sum_of_all_cost_actions
    FROM ecost2db.cost_action
    WHERE cost_action.domain_id != 13 # Exclude the "COST Innovators Grant" actions
      AND (YEAR(start_date) < :end_year OR (YEAR(start_date) = :end_year AND MONTH(start_date) <= :end_month))
      AND (YEAR(end_date) > :begin_year OR (YEAR(end_date) = :begin_year AND MONTH(end_date) >= :begin_month))
) total_stats
ORDER BY country_affiliation_name ASC;
 