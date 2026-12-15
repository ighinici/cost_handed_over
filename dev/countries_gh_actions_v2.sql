SELECT *
FROM (
         SELECT
             country_affiliation.name as 'country_affiliation',
             COUNT(DISTINCT cost_action.id) as '#Actions',
             GROUP_CONCAT(DISTINCT cost_action.code) 'Action codes',
             GROUP_CONCAT(DISTINCT sga.name) as 'SGA codes',
             COUNT(DISTINCT gh.id) as '#Action Grant Holders',
             COUNT(DISTINCT oa.organisation_id) as '#Organisations',
             COUNT(DISTINCT fp.id) as '#Periods',
             country_affiliation.is_itc
         FROM  ecost2db.specific_grant_agreement sga
        JOIN ecost2db.cost_action_financial_period fp on fp.sga_grant_id=sga.id
        JOIN ecost2db.grant_holder gh on gh.id=fp.action_gh_id
      JOIN ecost2db.cost_action  on gh.cost_action_id = cost_action.id
      JOIN ecost2db.organisation_address oa on gh.organisation_address_id = oa.id
      JOIN ecost2db.country on country.code = oa.country_code
      JOIN ecost2db.country_affiliation  on country_affiliation.id=country.affiliation_id
         WHERE
          sga.name in ('FP9-SGA2.1', 'FP9-SGA2.2')
            AND fp.deleted is false
         GROUP BY country_affiliation
     ) sga_gh_participation_by_country_affiliation
ORDER BY country_affiliation