SELECT DISTINCT country_affiliation.name , country_affiliation.is_itc
FROM ecost2db.grant_holder gh
JOIN ecost2db.cost_action  on gh.cost_action_id = cost_action.id
JOIN ecost2db.organisation_address oa on gh.organisation_address_id = oa.id
JOIN ecost2db.country on country.code = oa.country_code
JOIN ecost2db.country_affiliation  on country_affiliation.id=country.affiliation_id
WHERE gh.state = 'ASSIGNED'
and (
    YEAR(cost_action.end_date) > (:begin_year) OR
    (YEAR(cost_action.end_date) = (:begin_year) AND MONTH(cost_action.end_date) >= (:begin_month))
    )
AND (
    YEAR(cost_action.start_date) < (:end_year) OR
    (YEAR(cost_action.start_date) = (:end_year) AND MONTH(cost_action.start_date) <= (:end_month))
    )
ORDER BY country_affiliation.name;
