#"Number of Management Committee from ISO Countries
# the reporting period and trend since SGA1.1."

SELECT country_affiliation.name                    as affiliation,
       country.name                                as country,
       COALESCE(mc_participation.`#FP9-SGA1.1`, 0) as `MC #FP9-SGA1.1`,
       COALESCE(mc_participation.`#FP9-SGA1.2`, 0) as `MC #FP9-SGA1.2`,
       COALESCE(mc_participation.`#FP9-SGA1.3`, 0) as `MC #FP9-SGA1.3`,
       COALESCE(mc_participation.`#FP9-SGA2.1`, 0) as `MC #FP9-SGA2.1`,
       COALESCE(mc_participation.`#FP9-SGA2.2`, 0) as `MC #FP9-SGA2.2`,
       COALESCE(mc_participation.`#FP9-SGA3.1`, 0) as `MC #FP9-SGA3.1`
FROM ecost2db.country
         JOIN ecost2db.country_affiliation ON country.affiliation_id = country_affiliation.id
         JOIN (SELECT country.code                           as country,
                      SUM(if(sga.name = 'FP9-SGA1.1', 1, 0)) as '#FP9-SGA1.1',
                      SUM(if(sga.name = 'FP9-SGA1.2', 1, 0)) as '#FP9-SGA1.2',
                      SUM(if(sga.name = 'FP9-SGA1.3', 1, 0)) as '#FP9-SGA1.3',
                      SUM(if(sga.name = 'FP9-SGA2.1', 1, 0)) as '#FP9-SGA2.1',
                      SUM(if(sga.name = 'FP9-SGA2.2', 1, 0)) as '#FP9-SGA2.2',
                      SUM(if(sga.name = 'FP9-SGA3.1', 1, 0)) as '#FP9-SGA3.1'
               FROM ecost2db.specific_grant_agreement sga
                        JOIN ecost2db.cost_action_financial_period fp on fp.sga_grant_id = sga.id
                        JOIN ecost2db.cost_action on cost_action.id = fp.action_id
                        JOIN ecost2db.cost_action_member_country_nomination nomination
                             on nomination.cost_action_id = cost_action.id
                        JOIN ecost2db.user on nomination.user_id = user.id
                        JOIN ecost2db.professional_affiliation
                             on user.primary_professional_affiliation_id = professional_affiliation.id
                        JOIN ecost2db.organisation_address
                             on organisation_address.id = professional_affiliation.work_address_id
                        JOIN ecost2db.country ON country.code = organisation_address.country_code
               GROUP BY country.code) mc_participation ON country.code = mc_participation.country
ORDER BY affiliation, country;