# Impact analysis → Strategic indicators - developers version 2
# Average percentage of COST Actions in which each ITC participates
SELECT country_affiliation_name as name_country, (cost_actions_participating / sum_of_all_cost_actions) * 100 AS percentage_actions
FROM (
    SELECT  COUNT(cost_action_id) AS cost_actions_participating, country_affiliation_id, country_affiliation_name
    FROM (
        SELECT DISTINCT cost_action_id, country_affiliation_id, country_affiliation.name as country_affiliation_name
        FROM (
            SELECT workgroup.action_cgs_action_id as cost_action_id, country.affiliation_id as country_affiliation_id
            FROM ecostdb.nomination_nomination nomination
            JOIN ecost2db.user
               ON user.id = nomination.user_user_user_id AND user.is_deleted is null and user.is_active = 1
            JOIN ecostdb.action_workgroup workgroup
               ON workgroup.id = CONVERT(nomination.nodeId, UNSIGNED) AND nomination.expired is false AND
                  nomination.deleted is false
            JOIN ecost2db.professional_affiliation
               ON professional_affiliation.id = user.primary_professional_affiliation_id
            JOIN ecost2db.organisation_address
               ON organisation_address.id = professional_affiliation.work_address_id
            JOIN ecost2db.organisation organisation ON organisation.id = organisation_address.organisation_id
            JOIN ecost2db.organisation_address organistion_primary_address
               ON organistion_primary_address.id = organisation.primary_address_id
            JOIN ecost2db.country ON country.code = organistion_primary_address.country_code
             WHERE nomination.position = "WG_MEMBER"
             # country and action from workgroup_members

            UNION

            SELECT action_country_nomination.cost_action_id, action_country_nomination.country_affiliation_id
            FROM ecost2db.cost_action_member_country_nomination action_country_nomination
            # country and action from  management_committee_members
        ) coutry_participation
        JOIN ecost2db.cost_action ON cost_action.id = cost_action_id
           AND cost_action.domain_id != 13 # Exclude the "COST Innovators Grant" actions
           AND (YEAR(start_date) < :end_year OR (YEAR(start_date) = :end_year AND MONTH(start_date) <= :end_month))
           AND (YEAR(end_date) > :begin_year OR (YEAR(end_date) = :begin_year AND MONTH(end_date) >= :begin_month))
        JOIN ecost2db.country_affiliation ON country_affiliation.id = country_affiliation_id
            AND country_affiliation.is_itc = 1
      ) unique_data
    GROUP BY country_affiliation_id

     ) stats_per_country
JOIN (
    SELECT COUNT(*) AS sum_of_all_cost_actions
    FROM ecost2db.cost_action
    WHERE cost_action.domain_id != 13 # Exclude the "COST Innovators Grant" actions
      AND (YEAR(start_date) < :end_year OR (YEAR(start_date) = :end_year AND MONTH(start_date) <= :end_month))
      AND (YEAR(end_date) > :begin_year OR (YEAR(end_date) = :begin_year AND MONTH(end_date) >= :begin_month))
) total_stats
ORDER BY country_affiliation_name ASC;