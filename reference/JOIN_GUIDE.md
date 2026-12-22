# Join guide: exact columns for the core chains

- Column names below are **verified against the newest schema snapshot** (`schema/*_schema_20261207.csv`, 7 Dec 2026).
  - View logic comes from the exported view definitions (`VIEWS.md`, `VIEW_DEFINITIONS.md`); value lists and overlaps come from the probe results of 7 Dec (`misc_info/probe_query_results/`).
  - Whether a join is *meaningful* comes from the handover, `misc_info/` and existing queries, and is marked where it is only inferred.
  - Full column lists: `COLUMNS_ecost2db.md`, `COLUMNS_ecostdb.md`.
  - Declared FK pairs: `FK_RELATIONSHIPS.md`.
  - Inferred FK columns for every declared FK: `FK_COLUMN_MAP.md`.

**Before writing any new query**, look up each table you use (`python3 -I tools/check_query.py --table <name>`), and afterwards run `python3 -I tools/check_query.py your.sql`.

## 0. Conventions
- **v2 ids**: `activity`, `activity_group`, `participant`, `expenses_claim`, `expenses_claim_item`, `event`, `event_session`, `organisation_address`, `professional_affiliation`, `cost_action_leadership_*` use **char (UUID-like) ids**. `user`, `cost_action`, `organisation`, `email`, `country_affiliation`, `grant_type`, `grant_sub_type` use **int** ids. `country.code` and `affiliation_category.code` are char codes.
- **v1 ids** are int, except the `vc` columns noted (e.g. `instrument_CostInstrument.relatedV2ActivityId`, `sesa_Participant.professional_affiliation_id`).
- **v1 column naming is inconsistent**: `selectedExpert_id`, `user_user_user_id`, `action_cgs_action_id`, `countryId`, `userId`, `proposer_userId`. **Always look up the column; do not guess the spelling.** (Two of my first-draft queries guessed `selectedExpertId` and `is_attending`, which do not exist.)
- MySQL compares char and int ids loosely, but joins across char vs varchar columns can hit collation errors; if so, add `COLLATE utf8mb4_general_ci` (check the actual collation of the columns).
- Cross-database joins use `ecostdb.x` / `ecost2db.y` explicitly.
- **Server is MySQL 8.x**: the view `sesa_proposal_expertise_combined` uses `ROW_NUMBER() OVER`, and the ERD data source is `mysql8`. Window functions, CTEs and `JSON_EXTRACT` are available. (Run `SELECT VERSION();` once to record the exact minor version.)
- **Prefer the v2 views over hand-parsing v1** where they cover the need (`VIEWS.md`): `cost_action_financial_period`, `cost_action_member_country_nomination`, `cost_action_positions`, `country_affiliation_position`, `grant_holder_authority`, `sesa_proposal_expertise_combined`. They are exactly the platform's own definitions.

## 1. Bridges between v1 and v2 (no declared FKs)

| v1 side | v2 side | Notes |
|---|---|---|
| `nomination_nomination.user_user_user_id` | `user.id` | all positions |
| `nomination_nomination.nodeId` | see §3 | depends on `position` |
| `action_workgroup.action_cgs_action_id` | `cost_action.id` | |
| `instrument_CostInstrument.actionId` | `cost_action.id` | **direct**, no need to go through the financial period |
| `instrument_CostInstrument.relatedV2ActivityId` (vc) | `activity.id` (char) | links a v1 instrument to its v2 activity. **Probe 9 (7 Dec 2026): 153,426 v1 instruments; 24,277 have a link; only 18,009 of those resolve to an existing v2 activity** (6,268 links dangle). To avoid double counting in a v1+v2 union, exclude a v1 instrument only when its twin exists: `NOT EXISTS (SELECT 1 FROM ecost2db.activity a WHERE a.id = ic.relatedV2ActivityId)`. |
| `instrument_FinancialPeriod.actionId` | `cost_action.id` | |
| `instrument_FinancialPeriod.id` | `activity_group.financial_period_id` (int) | the v2 activity group carries the v1 period id. Only 1,915 groups (the Action-grant-agreement groups) have one; other groups are null |
| `instrument_FinancialPeriod` (all columns) | `cost_action_financial_period` | **confirmed view** over the v1 table, 1:1 with renamed columns (`action_id`, `rolling_workplan_id`, `grant_system`, `deleted`, `number`…). Same 5,124 rows; all 1,915 `activity_group.financial_period_id` values match both. Use the v2 name in new queries (it hides the cross-database join but the data is the same). |
| `instrument_ActionWorkplan` | `cost_action_work_plan` | **confirmed view**, 1:1 |
| `instrument_Beneficiary.userId` | `user.id` | |
| `instrument_Beneficiary.countryId`, `sesa_Participant.countryId/institution_CountryId`, `sesa_proposal.COSTAffiliationCountry_Id` | `country_affiliation.id` | v1 country ids are affiliation ids (inferred from existing queries) |
| `sesa_Participant.userId`, `sesa_Evaluation.user_id`, `sesa_SelectedExperts.user_id`, `sesa_ReviewPanelMember.user_id`, `sesa_proposal.proposer_userId`, `sesa_proposal.assignedSO_userId`, `sesa_proposal.actionSO_userId` | `user.id` | |
| `sesa_Participant.professional_affiliation_id` (vc) | `professional_affiliation.id` | snapshot of the proposer's affiliation |
| `sesa_proposedAction.action_number`, `sesa_proposal.actionNumber` | `cost_action.code` | joined by code |
| `action_reportPR1.actionId`, `action_reportFA.actionId`, `action_reportFAsections.actionId` | `cost_action.id` | |
| `user_ResearchArea.user_id` | `user.id` | `confidence_level` (vc) marks core expertise (check values) |

## 2. Users, affiliation, country (v2)
```sql
user u
  JOIN professional_affiliation pa ON pa.id = u.primary_professional_affiliation_id      -- both char
  JOIN organisation_address oa     ON oa.id = pa.work_address_id
  JOIN organisation o              ON o.id  = oa.organisation_id
  JOIN country c                   ON c.code = oa.country_code
  JOIN country_affiliation ca      ON ca.id = c.affiliation_id
  LEFT JOIN email e                ON e.id  = u.primary_email_id          -- email.user_id also points back
```
- `organisation.primary_address_id` → `organisation_address.id`. KPI queries use the organisation's **primary** address country rather than the user's work address.
- Sector: `organisation.organisation_sector_id` (vc) = `organisation_sector.code`: `HES` higher education and research-performing, `PRC` **business, SME**, `PUB` **business, large** (the platform's own odd codes), `REC` government, `OTH` non-profit, `ERC` European RTD organisation, `EUC` EU institutions/bodies, `IOC` international organisation.
  - `is_specific_organisation = 1` for ERC, EUC, IOC.
  - Category: `organisation.affiliation_category_code` = `affiliation_category.code`;
  - `country_affiliation.affiliation_category_code` likewise.
  - **`affiliation_category`**: `CFM` COST Full Member (order 1), `CCM` COST Cooperating Member (2), `CPM` COST Partner Member (3), `NNC` Near Neighbour Country (4), `IPC` International Partner (5), `ERC` European RTD Organisation (6), `EUC` EU institutions (7), `IOC` International Organisation (8).
  - **`is_cost_country = 1` only for CFM and CCM**.
  - Full value lists, the 25 ITC rows and the five countries that have both an old (deprecated) and a current `country_affiliation` row (Armenia, Ukraine, Albania, Georgia, India): `LOOKUP_TABLES.md`. `country.affiliation_id` points to the current id.
  - Probe `deprecated_country_affiliation_usage` (15 Dec, `misc_info/probe_query_results/deprecated_country_affiliation_usage.csv`, all 22 deprecated rows) found no use of any old id in `cost_action_member_country` or in current (`expired = 0`, `deleted = 0`) `MC_DELEGATE` nominations, except Yugoslavia (id 181, deprecated but category CFM): 56 member-country rows, 0 current nominations.
  - So KPIs by `country_affiliation.id` are not split for Armenia, Ukraine, Albania, Georgia or India.
  - Not checked: expired nominations, `CNC` nominations and other tables that hold a country id.
- `organisation.state` (`LEGACY` = migrated), `organisation.pic`, `organisation.from_cordis_database`.
- Probe 7 (7 Dec): personal-address country equals the affiliation country for 276,748 users, differs for 11,385 (4%) and is missing for 2, so **the choice of country changes results**. State which one a query uses.
- **Region of a person** (NUTS-style regions, e.g. EU Outermost Regions): `organisation_address.region_id` → `region.code` (`level` 1 or 2, `country_affiliation_id`); level-2 codes: `FR91`-`FR94`, `ES70`, `PT20`, `PT30` (no Mayotte). Only about 41-60% of work addresses in FR, ES and PT carry a `region_id` (`FINDINGS.md` section 5), so a count by region is a **lower bound**. A fallback by postal code (ES 35/38, PT 90-94 Madeira and 95-99 Azores, FR 971-974) is in `queries/q_outermost_regions_mc_wg_by_sga.sql` (`:use_postal_fallback`). `user.region_code` is the person's own region and is filled even less often.
- **Other country columns** (do not confuse): `user.address_country_code` (personal address), `user.region_code`; `participant_details.account_holder_address_country_code`, `bank_address_country_code` (bank data, sensitive). The affiliation country at participation time is `participant_details.institution_country_code`.
- `user.duplicate_of_id` → merged duplicate profiles: filter `duplicate_of_id IS NULL` when counting people. `user.is_deleted` is a **datetime** (null = not deleted). `user.is_active`, `user.is_expert`, `user.gender_code` (char), `user.birth_year`, `user.orcid_id`.
- **Users and affiliation coverage.** Counts and probe results: `FINDINGS.md` section 1.
  - About half of all users (42% of active users) have no primary affiliation, so an inner JOIN on the chain drops them: use a LEFT JOIN and state how they are treated. Only 7 of them have any `professional_affiliation` row.
  - The chain is all-or-nothing (no dangling ids, addresses or countries).
  - Users with several affiliation rows always have a primary that is one of their own rows: join through `user.primary_professional_affiliation_id`, never through `pa.user_id`.
  - Name the population (with a user count) in every result.
  - **No fallback inside v2**: a lookup by `professional_affiliation.user_id` recovers nothing worth the complexity. Treat these users as having no known affiliation and exclude them (or report them as "no affiliation") in country KPIs. State the share excluded.
  - **Fallback priority for lists of people** (user decision, 15 Dec; applies to lists where a blank institution matters, e.g. WG member lists; country KPIs keep the rule above):
    - Priority 1 = the v2 primary affiliation (chain above). Priority 2 = the legacy primary institution, `ecostdb.zzz_user_institution` with `is_primary = 1 AND deleted = 0` (columns `name`, `city`, `country_country_country_id`, read as a `country_affiliation.id`, inferred like other v1 country ids). Legacy is used only when priority 1 does not exist.
    - Pick **one whole record per person** with `ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY priority_affiliation, <legacy id DESC>)` and keep `rn = 1`. Do **not** use `MIN(prio)` with `GROUP BY`: the other columns are not tied to the minimum row, so institution, city and country can come from different records (the flaw of `elwin/queries_elwin/Query_WG_members.txt`).
    - Label the origin in a `source` column (`v2` / `legacy`) and start the file with `-- zzz-allowed: <reason>` so `check_query.py` prints "allowed legacy table". The legacy table is a frozen snapshot; its values may be out of date.
    - Template: `queries/q_wg_members_priority_affiliation.sql` (legacy fallback); v2-only variant: `queries/q_wg_members_priority_affiliation_v2.sql` (it does not recover the 27 people: `FINDINGS.md` section 1); without any fallback: `queries/q_wg_members_current_affiliation.sql`.
- **ITC participation KPI: methods and decision.** Benchmarks (2023-24, 2024-25, 2025-26) and the probe 22 results that explain the v1 / v2 differences: `FINDINGS.md` section 2.
  - Definition in the dev query: Actions (not Innovator Grants) overlapping the window with at least one active user (`is_active = 1`) in that country as `MC_DELEGATE` (country from the `nodeId`) or `WG_MEMBER` (country = **organisation primary address**, via the user's primary affiliation), divided by all such Actions. Inner joins on the primary affiliation, so users without one (see above) never count as WG members (`FINDINGS.md` section 1). The ITC list is `country_affiliation.is_itc = 1`.
  - Two independent methods, both known correct (user, 9 Dec) and both giving the 2025-26 benchmark (`FINDINGS.md` section 2): `_v1` reads MC delegates from `nomination_nomination.nodeId` (country = part after the dot); `_v2` takes MC delegates from the view `ecost2db.cost_action_member_country_nomination` and WG members from `nomination_nomination` + `action_workgroup`, joined with `UNION` and de-duplicated before counting. `queries/05` 5b follows the `_v2` pattern. The view is a good replacement for parsing `nodeId` in the current window, but not identical for past windows (see below).
  - **The two methods are not equivalent.** They agree for 2025-26 but differ slightly for 2023-24 and 2024-25 (`FINDINGS.md` section 2); both are known correct, so they answer slightly different questions. The MC-delegate side differs by definition:
    - `_v1` (nodeId): counts the delegate only if the user is active, not deleted and has a primary affiliation (inner joins); does **not** filter `expired`/`deleted` on the nomination; does not need a `cost_action_member_country` row.
    - `_v2` (view): filters the nomination `deleted = 0 AND expired = 0`, needs a `cost_action_member_country` row for that country and Action, but has **no** user filter (inactive users and users without primary affiliation count).
  - **Decision (user, 9 Dec): `_v2` is the preferred method.** New ITC-participation and similar country KPIs follow `_v2` (MC delegates from the view `cost_action_member_country_nomination`, WG members from `nomination_nomination` + `action_workgroup`, `UNION`, then de-duplicate). `_v1` stays as a cross-check only. Validate rewrites against the `_v2` columns of the benchmarks.
- `user_stats(user_id, last_login_date, last_seen_date, status)`.
- **`zzz_` tables** (v1, legacy: **do not use in new queries**, except the labelled fallback for lists of people described above; source `misc_info/migration_of_zzz_tables.txt`). Take the data from the v2 tables:
  - `zzz_user_institution` → `professional_affiliation` (+ `organisation_address`, `organisation`)
  - `zzz_user_institutiontype` → `affiliation_category`
  - `zzz_organisation_Organisation` → `organisation` (`state = 'LEGACY'`)
  - `zzz_organisation_OrganisationProperty` / `…Type` → `organisation_sector` (converted, not migrated)
  - `zzz_cordis_extract` → `organisation` and `organisation_address`
  - `zzz_cgs_ActionGH` → `grant_holder`
  - `zzz_expenditure_currency` / `…currencyrate` → `currency` / `currency_rate`
  - For MC delegates use the view `ecost2db.cost_action_member_country_nomination`, not `nomination_nomination.nodeId`.
  - Note: the source text says `zzz_organisation_Organisation` became `organisation` "as type='LEGACY'", but `organisation` has no `type` column; the legacy marker is `organisation.state = 'LEGACY'` (column check). The source wording is probably loose.
- **History of the institution data** (colleague's text, `misc_info/migration_of_zzz_tables.txt`, 15 Dec; not verified in the data):
  - Up to about 2012 the only data was an address kept in the `user` table; it is still requested today, but only the phone number is in use.
  - 2012-2024: the "user institution" concept, introduced for the first form of international cooperation ('non cost country participation').
  - 2020: the international cooperation project was simplified: a closed list of unique institutions approved by the CSO. Participation was based on representing those institutions, not linked directly to users (legacy project, kept for history).
  - 2024: the "Unique Organisations" project migrated international cooperation, Grant Holder participation and User Institutions into new `ecost2db` structures; the old ones were renamed `zzz_` and are no longer used. `zzz_user_institution` and `zzz_organisation_Organisation` were merged into a single structure (`organisation` and `professional_affiliation`).
  - Possible link to the missing primary affiliations (hypothesis, not stated by the source): users who registered before institutions existed, or who never had a user institution, got no `professional_affiliation` (OPEN_QUESTIONS 7).

## 3. Actions, membership, leadership
**v1 nominations** — `nomination_nomination(id, user_user_user_id, position, nodeId, startDate, endDate, activated, expired, deleted)`:
- `MC_DELEGATE`: `SUBSTRING_INDEX(nodeId,'.',1)` = `cost_action.id`; after the period = `country_affiliation.id`.
- **Country of a nomination** (colleague, 15 Dec, `misc_info/nomination_affiliation_users.txt`): if the country of the nomination's affiliation differs from the country of the user's primary affiliation, use the nomination's ISO country.
  - For MC delegates this is the country in the `nodeId` (view column `country_affiliation_id`; numeric ISO 3166 code, stored as text, in `country_affiliation.iso_code`; alpha-2 is `country_affiliation.code`), as both developer ITC queries already do.
  - Not verified for other positions: `nomination_nomination` has no country column besides the `nodeId`, so how another nomination type stores its own affiliation is an open question (OPEN_QUESTIONS 12b).
- **Developer queries: MC delegates and WG members by country and SGA** (`dev/q_mc_iso_countries.sql`, `dev/q_wg_iso_countries.sql`, from the platform developers, 15 Dec). The analysis (country chain, counting, filters not applied, the work-address result) is in `FINDINGS.md` section 3.
  - **SGA link**: `cost_action_financial_period.sga_grant_id` → `specific_grant_agreement.id` (view column; no declared FK). An Action counts for an SGA when one of its financial periods carries that `sga_grant_id`. `specific_grant_agreement.name` is the label (`FP9-SGA1.1` …).
- Never cast a whole `nodeId` to a number unless the row is a `WG_*` position: `'535.23'` raises "Truncated incorrect INTEGER value". Use `CONVERT(IF(position = 'WG_MEMBER', nodeId, NULL), UNSIGNED)` or compare the `SUBSTRING_INDEX` parts (`check_query.py` warns).
- `MC_CHAIR`, `MC_VICECHAIR`, `GRANT_AWARDING_COORDINATOR`, `ACTION_SCIENCE_COMMUNICATION_MANAGER`, `STSM_CO`: `nodeId` = `cost_action.id` (the positions view reads it as `SUBSTRING_INDEX(nodeId,'.',1)` for chair/vice-chair).
- `WG_MEMBER`, `WG_LEADER`: `nodeId` = `action_workgroup.id` → `action_workgroup.action_cgs_action_id` = `cost_action.id` (`action_workgroup(id, wgNumber, label, action_cgs_action_id, deleted)`; also filter `action_workgroup.deleted = 0`).
- **All distinct `nomination_nomination.position` values** (list supplied by the user, 18 Dec 2026; 28 values; `nodeId` meanings in `VIEWS.md` and above):
  - `MC_` (16): `MC_CHAIR`, `MC_CHAIRCANDIDATE`, `MC_DELEGATE`, `MC_EC_AGENCY`, `MC_EC_PARTICIPANT`, `MC_EURTD_ORGANIZATION`, `MC_INTERNATIONAL_BODY_PARTICIPANT`, `MC_INTERNATIONAL_ORGANIZATION`, `MC_IP_COUNTRY`, `MC_NN_COUNTRY`, `MC_NON_COST_PARTICIPANT`, `MC_OBSERVER`, `MC_OBSERVER_PARTNER_MEMBER`, `MC_OBSERVER_SPECIFIC_ORGANISATION`, `MC_SUPPLEANT`, `MC_VICECHAIR`.
  - `WG_` (2): `WG_LEADER`, `WG_MEMBER`.
  - Other (10): `GH_SR`, `GRANT_AWARDING_COORDINATOR`, `PR2_R`, `PRCA`, `PRCM`, `REVIEW_PANEL_MEMBER`, `SAO_ACTION`, `SO_ACTION`, `STSM_CO`, `VIRTUAL_NETWORKING_SUPPORT`. `PRCA` and `PRCM` appear in no document here, so their `nodeId` is unknown. The list is not exhaustive for other nomination tables or later clones: re-check with `SELECT DISTINCT position`.
  - **Do not select positions with `LIKE 'MC%'` and cast `nodeId` directly.** A version of the outermost-regions query did, and it raised "Truncated incorrect INTEGER value: '<uuid>'" (a UUID `nodeId` is cut to its leading digits and would match a wrong Action). **Confirmed cause (probe 6, 18 Dec, `FINDINGS.md` section 4): all 28 `MC_OBSERVER_SPECIFIC_ORGANISATION` nominations have a UUID `nodeId`.**
  - Ready to paste, with the period overlap: `reference/queries/05_kpi_building_blocks.sql` 5g (and the SGA periods CTE, 5f).
  - Safe pattern for a broader set: `CASE WHEN nodeId REGEXP '^[0-9]+(\\.|$)' THEN CAST(SUBSTRING_INDEX(nodeId, '.', 1) AS UNSIGNED) END` (digits followed by a dot or the end; **do not use `^[0-9]+(\\.[0-9]+)?$`**: chairs and vice-chairs have a non-numeric suffix and would be dropped). Non-matching rows get a NULL Action and drop out at the join. Probe 7 (18 Dec): the first part is an existing Action id for 100% of `MC_DELEGATE`, `MC_SUPPLEANT`, `MC_CHAIRCANDIDATE`, `MC_IP_COUNTRY`, `MC_NN_COUNTRY`, `MC_NON_COST_PARTICIPANT`, `MC_EC_*`, `MC_EURTD_ORGANIZATION`, `MC_INTERNATIONAL_*` and `MC_OBSERVER` rows (consistent with an Action id, not proof); for `MC_OBSERVER_PARTNER_MEMBER` (37) none matches an Action; `MC_OBSERVER_SPECIFIC_ORGANISATION` has no Action in `nodeId`. `MC_CHAIR` (1,675) and `MC_VICECHAIR` (1,642) also match an Action in every row once the suffix after the period is allowed (probe 7 rerun, 18 Dec).
- `MC_SUPPLEANT`: same `'<action_id>.<country_affiliation_id>'` format as `MC_DELEGATE` (the platform's MC statistics view treats the two alike).
- `CNC`, `CNC_ASSISTANT`: `nodeId` = `country_affiliation.id`. `GH_SR`, `GH_MA`, `GH_FR`, `GH_LR`: `nodeId` = `grant_holder.id`. `SO_ACTION`, `AO_ACTION`, `FO_ACTION`, `SAO_ACTION`: action id.
- `REVIEW_PANEL_MEMBER`: first part of `nodeId` = a country id (from an existing query; no view confirms it).
- Full position list with counts and meanings: `VIEWS.md`.

**v2 views that already expose the same data (definitions confirmed, see `VIEWS.md`)**:
- `cost_action_member_country_nomination(id, cost_action_id, position_id = 'ROLE_MC_DELEGATE', country_affiliation_id, user_id, start_date, nominated_by_id)`: **MC delegates** with Action and country already split.
  - Defined as `cost_action_member_country` inner-joined to v1 `nomination_nomination` (MC_DELEGATE, `deleted = 0`, `expired = 0`;
  - `activated` is **not** used).
  - It silently drops a delegate whose country is not a member country of the Action.
  - `MC_SUPPLEANT` (substitutes) are not in it.
- `cost_action_positions(id, cost_action_id vc, position_id, user_id, start_date, appointed_by_id)`: only the Action-level roles `ROLE_ACTION_CHAIR`, `ROLE_ACTION_VICECHAIR`, `ROLE_ACTION_CHAIR_CANDIDATE`, `ROLE_ACTION_SCIENCE_COMMUNICATION_MANAGER`, `ROLE_GRANT_AWARDING_COORDINATOR`, `ROLE_STSM_CO`, `ROLE_CONFERENCE_GRANT_COORDINATOR`, `ROLE_VIRTUAL_NETWORKING_SUPPORT`, `ROLE_ACTION_PROPOSER` and the staff roles `ROLE_SO_ACTION`, `ROLE_AO_ACTION`, `ROLE_FO_ACTION`, `ROLE_SAO_ACTION`.
  - **No WG members, WG leaders or MC delegates.** Counts match the active v1 nominations one for one (probe 4).
- `country_affiliation_position` (CNC, CNC_ASSISTANT; `country_affiliation_id`), `grant_holder_authority` (GH_SR/MA/FR/LR; `grant_holder_id`, `representative_id`).
- So: **WG membership and WG leadership still need `nomination_nomination` + `action_workgroup`**; chairs, vice-chairs, coordinators and delegates can come from the views.
- Not in any view: `MC_SUPPLEANT` (13,601), `MC_IP_COUNTRY`, `MC_NN_COUNTRY`, `MC_NON_COST_PARTICIPANT`, observers, `CSO_MEMBER`, `FA_R`, `PR2_R`.
- `cost_action_member_country(id, cost_action_id, country_affiliation_id, date_mou_accepted, date_mc_approval)`: which countries are MC members of an Action. `management_committee_substitute(cost_action_id, nominee_id, substitute_id, member_country_id, start_date, end_date, accepted_at)`.
- Non-mandatory leadership: `cost_action_leadership_position(id, cost_action_id, name)` → `cost_action_leadership_nomination(position_id, user_id, expired_at)`.
- WG applications: `cost_action_working_group_application(cost_action_id, user_id, state, working_group_ids json, submitted_at, reviewed_at)`.

- `cost_action(id, code, subject, acronym, status_id (`cost_action_status`: 1 Running = 286 Actions, 2 New = CSO approved, 3 Complete = 1,607, 4 Proposed; counts on 7 Dec 2026), domain_id, payment_system_id, start_date, end_date, cso_approval_date, entry_into_force_date, activity_group_id, proposal_reference, mou_reference)`;
  - `status_id` → `cost_action_status`, `domain_id` → `cost_domain` (1 BMBS, 2 FA, 3 FPS, 4 MPNS, 5 CMST, 6 ESSEM, 7 ICT, 8 TUD, 9 ISCH, 10 TDP trans-domain, 11 TN targeted networks, 12 CA COST Action, **13 CIG COST Innovators Grant**).
  - Existing queries' `status_id = 1` = Running Actions.
- **Grant Holders**: `grant_holder(id, cost_action_id, organisation_address_id, reference, state)`, plus a bank-account FK (sensitive, never select); no dates on the table.
  - Country of the GH: `organisation_address_id` → `organisation_address.country_code` → `country.affiliation_id` → `country_affiliation` (ITC flag `is_itc`).
  - Query: `queries/q_gh_countries_running_nov2024_oct2026.sql` (countries of GHs of Actions running 1 Nov 2024 - 31 Oct 2026, with ITC flag).
  - **`state`** (probe, 14 Dec 2026, full population, Actions running in the window, Innovator Grants excluded; `misc_info/probe_query_results/gh_state_counts_nov2024_oct2026.csv`): `ASSIGNED` 419 rows / 394 Actions; `CANDIDATE` 9; `NEW` 8; `REJECTED` 4. The dev team's query (`dev/countries_gh_actions.sql`) filters `ASSIGNED`. Reading CANDIDATE/NEW/REJECTED as not (yet) Grant Holder is an **inference**, not confirmed (OPEN_QUESTIONS).
  - **Two ASSIGNED GHs on one Action** (same window, `ASSIGNED` only, domain 13 excluded in the probes, check B): 25 Actions have exactly two (419 - 394 = 25); 15 with the two GHs in different countries, 10 in the same country. Which one is current is unknown (no dates; check C assumed a higher `grant_holder.id` is later, unverified).
  - **Result of the query** (user, 14 Dec 2026): 37 affiliation countries, 21 of them ITC (Albania, Bosnia and Herzegovina, Bulgaria, Croatia, Cyprus, Czechia, Estonia, Greece, Hungary, Lithuania, Malta, Moldova, Montenegro, North Macedonia, Poland, Portugal, Romania, Serbia, Slovakia, Slovenia, Türkiye).
  - Grant Holder rows sum to 419 (no GH lost to a missing country); per-country Actions sum to 409 = 394 + the 15 two-country Actions.
  - Using only the latest GH per Action (check C) leaves the same 37 countries, so the list does not depend on the double GHs. Only 2 running Actions (domain 12) have no ASSIGNED GH (check A).
  - **Not a check:** the user's count of Actions with `start_date <= '2026-11-01'` and `end_date >= '2024-11-01'` is also 409, but that is a coincidence of a different population (all domains, window end one day later; Actions starting on 1 Nov 2026 are probably the difference, unverified).
  - **Dev query bug** (found 14 Dec): `dev/countries_gh_actions.sql` joined `country_affiliation.is_itc = country.affiliation_id` (the join is `country_affiliation.id = country.affiliation_id`); the file is corrected now. `check_query.py` warns on any join of a flag column (`is_*`) with an id column, since the column-name check alone passed the bug.

## 4. Activities, participants, claims (v2)
- **Financial periods** (colleague, 15 Dec, `misc_info/financial_periods.txt`): a financial period maps one to one to an AGA (people sometimes wrongly call the period itself an AGA). An invalid or cancelled period is not deleted but marked `deleted`: always exclude deleted periods (`fp.deleted = 0`; the `deleted is false` of the source means the same), in the view `cost_action_financial_period` and in v1 `instrument_FinancialPeriod`. The building blocks in `reference/queries/` 03 and 06 now apply it. Archive queries that omit it may count cancelled periods.
```sql
cost_action ca
  JOIN cost_action_financial_period fp ON fp.action_id = ca.id            -- or v1 ecostdb.instrument_FinancialPeriod fp ON fp.actionId = ca.id
  JOIN activity_group ag               ON ag.financial_period_id = fp.id
  JOIN activity act                    ON act.group_id = ag.id
  JOIN participant part                ON part.activity_id = act.id
  JOIN expenses_claim ec               ON ec.participant_id = part.id
```
- `activity(id, state, name, entity_type, reference_number, group_id, goals, output, manually_added)`; `entity_type` values: meeting, training_school, dissemination, oersa, grant, honorarium (probe 8).
- `activity_group(id, parent_id, name, financial_period_id, centralized_management, budget_id, contacts_id)`: hierarchical.
  - `cost_action.activity_group_id` is the Action's own group (`name` = Action code; its `parent_id` is a single shared root).
  - Group kinds (probes 2, 13, 18a; details in §10b): (a) the **Action's own group** (`name` = Action code, no period).
  - (b) **AGA groups** `AGA-<code>-<n>` (n = financial period number): children of the Action group, the only groups with a `financial_period_id` (1,915; all `centralized_management = 0`; IG Actions too, e.g. `AGA-IG18213-1`).
  - (c) **period-less centralised groups** (1,479, all `centralized_management = 1`): 444 are `PAYG-<code>` (centrally organised events of an Action); the rest are named by purpose or year and belong to no Action (§10b). The flag means "no grant-agreement period".
  - So an activity reaches its Action by `ag.financial_period_id → cost_action_financial_period.action_id` **only if it sits in an AGA group**; centralised (PAYG) activities need the group tree (`ag.parent_id = ca.activity_group_id`) or the code in the group name (`SUBSTRING(ag.name, 6, 7)` after `PAYG-`, `SUBSTRING(ag.name, 5, 7)` after `AGA-`).
  - Centralised groups reach a budget via `budget_id → budget_owner → budget_code → specific_grant_agreement`; some centralised activities are not under any Action (`ca.code` is null in `grid_claim`).
- **Subtype tables join on the shared id, confirmed** (probe 8: 0 orphans in each): `meeting.id` (12,181), `training_school.id` (1,910), `grant.id` (29,494), `dissemination.id` (3,429), `oersa.id` (938), `honorarium.id` (133) = `activity.id` (48,085 activities in total, entity_type values exactly these six).
- `participant(id, user_id, activity_id, entity_type, participation_type, added_by_system)`; subtype tables share `participant.id` (**confirmed**, 0 orphans: `event_participant` 810,437 rows, `grant_participant` 29,494; the others follow the declared FK `id → participant.id`). `participant.entity_type` has at least `event` and `honorarium` (the claims grid filters on them).
- `participant_details(participant_id, user_first_name, user_last_name, user_gender_code, user_birth_year, institution_name, institution_city, institution_country_code, is_itc, is_eci, is_phdstudent, is_young_researcher, institution_sanction_state, …bank columns…)`.
  - **Snapshot flags at participation time**: `is_itc`, `is_eci`, `is_young_researcher`.
  - For historical KPIs (e.g. "% young researchers in activities") they are the natural source; they can differ from the current profile.
- `participant_attendance(participant_id, day, attended, attendance_type)`: `attendance_type` is NULL for 643,055 rows (older rows;
  - `attended` is set to 0 or 1), 1 for 180,874 (always `attended = 1`), 0 for 200,676 (always `attended = 0`) and 2 for 43,075 (always `attended = 0`; some other non-attendance reason).
  - **`attended` is the reliable flag**;
  - `attendance_type` only adds the reason for type 2.
  - **One row per day**, so take `MAX(attended)` per participant (as `Q_attendance.txt` does) or count days.
- `event_participant(id, response, responded_at, sent_at, cancelled_at, …)`: the invitation.
  - `response` values on 7 Dec: 1 → 273,082 (273,077 have `responded_at`); 2 → 68,324 (all responded); 0 → 277,701 (only 51,143 responded; 7,260 cancelled);
  - NULL → 191,330 (none responded; 3,297 cancelled).
  - So **NULL = no answer recorded, 1 and 2 are two answers, 0 is a default that mixes unanswered with some answered rows**.
  - Which of 1/2 means accept/decline is **not documented** (probe 18 compares with attendance).
  - There is no `is_attending`; to find who was invited use `event_participant`, to find who attended use `participant_attendance.attended`.
  - `event_session_participant(id, session_id, participant_id, eligibility)`: per-session link.
- `expenses_claim(id, participant_id, state, total_amount, claimed_amount, workflow, signature_request_id, invoice_id)`.
  - **`state` values (7 Dec)**: `paid` 180,078;
  - `new` 1,369;
  - `approved` 737;
  - `submitted` 252;
  - `los_new` 1.
  - **`workflow` values**: `claim_simple` 157,734;
  - `claim_3_step` 15,165;
  - `los` 5,931 (local organiser support, inferred);
  - `dissemination` 2,878;
  - `oersa` 729;
  - `expenses_claim_item(id, expenses_claim_id, amount, quantity, entity_type, currency_id)`;
  - `currency_id` joins `currency.code` (not `id`).
  - Items give the cost-type breakdown via `entity_type`.
- `activity.state` values: `approved` 38,713; `new` 8,784; `submitted` 330; `rejected` 161; `cancelled` 97. The platform lists events and grants excluding `cancelled` and `rejected`.
- `meeting(id, event_id, mc_decision, mc_decision_date, reimbursable_days, …)` (`mc_decision` values 1 → 8,098; 5 → 1,262; 2 → 928; 3 → 440; 4 → 402;
  - NULL → 1,051 (no decision, no date); the decision date is always set when the value is, earliest 2015-01-01 for 1-3; meanings undocumented), `training_school(id, event_id, trainers_estimate, trainees_estimate, …)`, `event(id, country_id, venue, city, type, url)`, `event_session(id, event_id, start, end, name, type)`.
  - Event dates are `MIN(event_session.start)` / `MAX(event_session.end)` per `event_id`.
  - **`event` has only `id` (no `event_id`); `event_session.event_id`, `meeting.event_id` and `training_school.event_id` point to `event.id`.** No declared FK links `event` to `activity`: reach an event from an activity via `meeting.id` / `training_school.id = activity.id`, then `.event_id = event.id` (whether `event.id = activity.id` is **unverified**, probe in `queries/q_academy_distinct_participants.sql` statement 2).
- `dissemination(id, type_id, category_id, approved_amount, forecast_amount, commitment_date, …)`, `oersa(id, type_id, associated_activity_id, approved_amount, forecast_amount, commitment_date, …)`, `honorarium(id, submit_deadline, reference_date, default_amount)`.
- `grant(id, amount, approved_at, start_date, end_date, sub_type_id, extra_data json, amount_requested, start_date_requested, end_date_requested)`; `grant_sub_type(id, type_id, name, max_amount)` → `grant_type(id, name, short_name, category_id, is_conference, enforced_at, discontinued_at, …)` → `grant_type_category(id, name)`. **Full lookup (probe 11, 7 Dec 2026)**:

  | sub_type | type | grant type (short) | variant | max € | notes |
  |---|---|---|---|---|---|
  | 1 | 1 | Virtual Networking Support (VNS) | Online | 4,000 | enforced 2020-05, category 3 |
  | 2 | 2 | Virtual Mobility (VM) | Online | 1,500 | 2020-05, category 1 |
  | 3 / 4 | 3 | Dissemination Conference (DCG) | face to face / online | 2,500 / 500 | from 2021-11, conference |
  | 5 / 6 | 4 | ITC Conference (`ITCYRIG`) | face to face / online | 2,000 / 500 | 2021-11 to **2024-11-01** (discontinued), conference |
  | 7 | 5 | Short-Term Scientific Mission (STSM) | face to face | 4,000 | 2021-11, category 1 |
  | 8 / 9 | 6 | Inclusiveness Target Countries Conference (`ITCG`) | face to face / online | 2,500 / 500 | from **2024-11-01**, conference |
  | 10 / 11 | 7 | Young Researcher and Innovator Conference (`YRIG`) | face to face / online | 2,500 / 500 | from 2024-11-01, conference |

-   So the archive's `CASE` labels "Conference grant" for sub_types 5/6 are the *old* ITC/YRI conference grants (until Oct 2024), "ITC Conference grant" 8/9 and "YRI Conference grant" 10/11 are the new ones.
  - `grant_type.is_conference = 1` for types 3, 4, 6, 7.
  - Categories: 1 (VM, STSM), 2 (all conferences), 3 (VNS); names in `grant_type_category`.
  - **The platform's `grid_statistics_*` views only handle `type_id` 1-5, so grants of types 6 and 7 (since Nov 2024) are missing from them.** The grant row has **no destination-country column**; it is in `extra_data` (json): STSM `$.hostInstitutionCountry` (ISO code), `$.hostInstitutionCity`, `$.hostInstitutionName`; conference grants `$.conferenceCountry`.
  - Use `JSON_UNQUOTE(JSON_EXTRACT(g.extra_data, '$.hostInstitutionCountry'))`.
  - The STSM json also holds a host contact person's name and e-mail: **never extract these**.
- `workflow_log(workflow_name, transition_name, subject_class, subject_id vc, user_id, transitioned_at)`: `subject_id` = id of the claim, grant, … (varchar, so cast carefully).

## 5. v1 money and instruments
```sql
instrument_CostInstrument ic                                       -- actionId, workplanId, instrumentTypeName, commitementDate, sortingDate, cancelled, relatedV2ActivityId
  JOIN instrument_ActionWorkplan awp   ON awp.id = ic.workplanId
  JOIN instrument_FinancialPeriod fp   ON fp.id  = awp.periodId     -- or fp.rollingWorkplanId = ic.workplanId
  JOIN expenditure_expenditures ee     ON ee.instrument_id = ic.id  -- unit_amount, weight, typeOfExpenditure, beneficiaryCategory, submitted, status
  JOIN instrument_Beneficiary ben      ON ben.id = ee.beneficiary_id -- userId, countryId, isITC, isECI, isPhDStudent
```
- `expenditure_expenditureDetails(id, expenditure_id, type_of_expense, amount, …)` → expense-type tables (`expenditure_accommodation`, …) whose `id` is the shared id.
- `cgs_ActionGrantAgreement(id, actionId, actionCode, periodId, workplanId, startDate, endDate, finalizedBudget, firstInstallment, secondInstallment, COSTSignDate, GHSignDate, GHInstitutionName, …)`. Joins by `actionId` and `periodId`.
- `instrument_Meeting.id`, `instrument_STSM.id`, `instrument_TrainingSchool.id`, … = `instrument_CostInstrument.id`; `gm_CostEvent(id, startDate, endDate, countryId, city, participants)` also shares that id.
- The v1 `instrument_Beneficiary` carries the same flags as v2 `participant_details` (`isITC`, `isECI`) and bank data (sensitive).

## 6. Open Call (v1)
```sql
sesa_calendar cal (id, reference_prefix, year, batch, collection_StartDate, collection_EndDate, …)
sesa_proposal sp  ON sp.calendar_id = cal.id          -- statusId, proposer_userId, dateSubmission, ranking, actionNumber, totCOSTcountries, resubmitedFromProposalId, deleted
sesa_Participant p ON p.proposal_id = sp.id           -- userId, participationType_id, statusId, deleted, isITC, is_young_researcher, birth_year, yearsSincePhD, organisation_sector_code, institution_CountryId, invitation_accepted_date
sesa_proposalExpertise pe ON pe.proposalId = sp.id     -- classification_research_area_id
sesa_Evaluation ev ON ev.proposal_id = sp.id           -- user_id, selectedExpert_id, type_id, stage_id, status, calendar_id
sesa_EvaluationMark em ON em.evaluation_id = ev.id     -- evaluation_question_category_id, evaluation_mark_category_id
sesa_SelectedExperts se ON se.proposal_id = sp.id      -- user_id, isRapporteur, typeId, honorariumRecipientId
sesa_ReviewPanel rp (calendar_id) ← sesa_ReviewPanelMember (panel_id, user_id, statusId)
sesa_proposedAction pa ON pa.proposal_id = sp.id       -- action_number = cost_action.code, approval_date
```
- **Action to Open Call**: `ecost2db.cost_action.code = ecostdb.sesa_proposedAction.action_number`, then `pa.proposal_id → sesa_proposal.id (deleted = 0)`, then `sesa_proposal.calendar_id → sesa_calendar.id` (label `reference_prefix`, `OC-<year>-<batch>`). `calendar_id` and `deleted` are on `sesa_proposal`, **not** on `sesa_proposedAction`. Use `SELECT DISTINCT` on Action and OC. Verified by probe 1 of `queries/q_oc_mc_wg_start_vs_1year_probes.sql`: every OC-2024-1 and OC-2025-1 Action found (70 and 80); results in `FINDINGS.md` section 6.
- **When an OC's Actions start**: use `cost_action.start_date`, not `sesa_calendar` dates (FINDINGS section 6: Sept-Oct of the year after the OC year).
- `sesa_Participant` stores per-proposal snapshots (`isITC`, `is_young_researcher`, sector code). It is the right source for **proposal-level KPIs** (% ITCs at proposal level) without going through current affiliation.
- Research area hierarchy: `classification_ResearchArea.classification_science_subfield_id` → `classification_ScienceSubfield.classification_science_field_id` → `classification_ScienceField`. Users: `user_ResearchArea(user_id, classification_research_area_id, confidence_level)`. Actions: `action_Expertise(proposed_action_id, classification_research_area_id)` (keys to `sesa_proposedAction.id`).
- Funders in action reports: `action_reportProposals.FunderTypeId` = `category_ActionProposalFunder.id`.

## 7. Action reporting (v1)
- `action_reportPR1(actionId, statusId, mpITC, mpECI, mpF, prop_*Pct*, action_*Pct*…)` (flat; one row per Action).
- FA: `action_reportFA(id, actionId, statusId, chairSubmissionConfirm, rapporteurSubmissionConfirm, …)`;
  - `action_reportFAsections(id, actionId, sectionType, …)` → `action_reportAdditionalOutputs(id, reportFAId, subSectionType, …)` (the FK points at `action_reportFAsections.id`) → `action_reportPublications(reportAOId, peerReviewed, outsideAcademia, publicationYear, doi, deleted, …)` and `action_reportProposals(reportAOId, MainProposerCountryId, FunderTypeId, ProposalResult, SubmissionYear, deleted, …)`.
- PR2: `reporting_MFA_PR2(…)` → `reporting_MFA_PR2Sections(id, pr2Id, sectionType, …)` → same shape (`additionalOutputsId` etc.).
- Status history: `common_Workflow(objectName, objectId, statusIdBefore, statusIdAfter, modifyOn)`.

## 8. Sensitive columns
- Never select these unless the task requires it, and never paste them into outputs: passwords, 2FA secrets and tokens (`user.password`, `totp_secret`, `backup_codes`, `activation_token`, `password_reset_token`, `nomination_nrequest.login/password`), bank data (`participant_details.*bank*/iban*/account_holder*`, `bank_account`, `instrument_Beneficiary` bank columns, `cgs_ActionGrantAgreement.GHIban_*`), phone numbers, VAT/fiscal codes, e-mail addresses (unless the output requires them).
  - Marked **⚠** in `COLUMNS_*.md`.
  - `tools/check_query.py` warns when a query touches them.

## 9. v1 vs v2 coverage and overlap (probes 14, 15, 7 Dec 2026)
- **Timeline of v2** (v1 instruments by commitment year, and how many have an existing v2 twin): v1 has instruments from 2009 to 2027.
  - **No twins before 2020.** Meetings and training schools get twins from 2020 (897 of 2,353 meetings in 2020; about 60% in 2021-2022; about 85% from 2023 on, e.g. 2,150 of 2,555 in 2023; 2,141 of 2,705 in 2026).
  - Dissemination twins start in 2022 (367 of 1,567), about 60% from 2023.
  - Oersa twins start in 2022-2023 (115 of 1,013 in 2023, 289 of 443 in 2026).
  - **STSM, conference grants and secretariat have no twins in any year** (v1 still holds 440-500 STSM per year in 2024-2026), so v1 and v2 STSM/conference-grant populations are not linked by `relatedV2ActivityId`; probe 19a shows the populations are **sequential, not overlapping**: v1 STSM instruments run 2009-2021 (896 in 2020, 1,112 in 2021, none later), v2 STSM grants (sub_type 7) start in 2021 (21) and then 1,802 (2022), 2,643 (2023), 2,725 (2024), 2,838 (2025), 3,672 (2026).
  - Only 2021 can contain both, and then only a few v2 rows; the v1 count by `sortingDate` year excludes later years, this **conflicts** with the probe-15 figure of 440-500 v1 STSM per year in 2024-2026 (probe 15 grouped by commitment year and instrument type; 19a joins `instrument_STSM` by `sortingDate` year).
  - Probe 19a was re-run with the same result (v1 `instrument_STSM` rows by `sortingDate` end in 2021).
  - Probe 19c: from 2022 on the v1 STSM instrument rows (381, 497, 440, 279, 496 in 2022-2026;
  - `statusId` NULL, none cancelled) have **no `instrument_STSM` detail row but all have expenditures**; in 2021, 1,123 of 1,605 rows have detail, the others do not.
  - So they are expenditure carriers, not STSM requests.
  - With about 300-500 per year (roughly the number of running Actions) they may be one aggregate instrument per Action and year, but this is a guess (probe 19d, answered below).
  - **Probe 19d**: these v1 STSM instruments (2022-2026: 381, 497, 440, 279, 496) belong to 265, 315, 275, 270, 331 Actions, so roughly one per Action and year with some Actions having several, not exactly one.
  - Each year they carry a single expenditure type and **5.2 to 13.0 million in `unit_amount * weight`** (7.06M in 2022, 10.43M in 2023, 10.46M in 2024, 5.20M in 2025, 13.04M in 2026).
  - **Probe 19e settles it: it is not money.** Every one of these rows (one per instrument) is `typeOfExpenditure = 1, submitted = 0`, `instrumentType = 2`, with `finalPayment = 0` and `prepayment = 0`.
  - They are budget/allocation lines for STSM per Action (the same budget type as the twins' rows), never reimbursements, and the platform's type-4 filter ignores them.
  - Do not count them as spend or as STSM grants.
  - After 2021 STSM comes from v2 grants only.
  - Probable reading (not proven): the v1 instrument rows of type STSM continue after 2021 (probe 15: 381 in 2022, 497 in 2023, 440 in 2024, 279 in 2025, 496 in 2026, none with a twin) but without detail rows in `instrument_STSM`, so grants of 2022 onwards are in v2 (1,802 to 3,672 per year) and the 280-500 v1 instrument rows per year are a separate small population.
  - Check what those rows are (probe 19c) before counting STSM from both sides after 2021.
  - For STSM, use v1 up to 2021 and v2 from 2021, and check 2021 explicitly.
- **Money overlap (probe 14b corrects probe 14)**: for the ten Actions with the most twins, v1 had no expenditure rows for twin instruments, but over the **whole population** twin instruments *with* v1 `expenditure_expenditures` rows exist in every year 2020-2027 (1,049; 1,206; 1,702; 3,518; 3,537; 2,053; 3,763; 1,181).
  - So the v1 expenditure rows and the v2 claims of a twin may both exist.
  - The probe counts instruments with at least one expenditure row, not amounts (rows may be zero or cancelled).
  - Superseded by probe 14e below: twins' v1 rows are budget lines (type 1, unsubmitted), so they carry no money; still exclude twins from v1 event counts with `NOT EXISTS (SELECT 1 FROM ecost2db.activity a WHERE a.id = ic.relatedV2ActivityId)`.
  - **Probe 14c** (rows, not amounts): twins have about 2 v1 expenditure rows each (e.g. 2,248 rows for 1,049 twins in 2020; 6,648 for 3,518 in 2023) and v2 claims in parallel (799 in 2020; 3,371 in 2021; 14,415 in 2022; 26,656 in 2024).
  - The 2027 rows (2,583 v1 vs 735 v2 claims) are future events, so those v1 rows are probably forecasts.
  - Probe 14e later showed these v1 rows are all `typeOfExpenditure = 1, submitted = 0` (budget lines).
  - **Probe 14d returned no rows**: no twin instrument has a type-4, `submitted = 1` v1 expenditure.
  - So the platform's reimbursement rule (type 4, submitted) does **not** double count twins, and "v1 type-4 submitted expenditures + v2 paid claims" is safe.
  - The twins' other v1 rows (types and `submitted = 0` rows not yet broken down; probe 14e) must not be summed as money.
  - **Probe 14e confirms it**: all 34,594 v1 expenditure rows of the 18,009 twins are `typeOfExpenditure = 1, submitted = 0` (budget/forecast lines, never reimbursements).
  - Never count `typeOfExpenditure = 1` as money.
  - Note that the platform's own v1 branch (`grid_statistics_reimbursements`) takes `typeOfExpenditure = 4 AND submitted = 1`, amount `unit_amount * weight`, and does not exclude twins, so it would double count if 14d finds type-4 amounts for twins.
- **Platform's own split** (`grid_statistics_events`, `grid_statistics_reimbursements`): the v1 branch only takes instruments whose financial period has `grantSystem = 1 AND deleted = 0` and `instrumentType IN (0,1,2,3,10)`; the v2 branch takes the v2 activities.
  - This is probably the intended boundary between the two systems (probe 19b: periods are `grantSystem = 1, deleted = 0` 4,603;
  - `grantSystem = 1, deleted = 1` 213;
  - `grantSystem = 0, deleted = 0` 254;
  - `grantSystem = 0, deleted = 1` 54, so the filter removes about 520 of 5,124 periods).

## 10. YRI flag and positions (probes 16, 17)
- `participant_details.is_young_researcher` (444,337 rows: 151,311 = 1; 241,641 = 0; 51,385 NULL) **cannot be reproduced from birth year and today's date**: 21,000 to 33,000 of the rows flagged 1 are older than 40 today (depending on the rule), so the flag was computed relative to the activity date.
  - **Probe 16b (meetings): the flag is 1 when `meeting_year − user_birth_year ≤ 40`** (age 37-39: almost all 1; age 40: 10,161 flagged 1 vs 521 flagged 0; age 41: 10,395 flagged 0 vs 268 flagged 1; age 42-43: all 0).
  - This matches the handover (`≤ 40`) and not the platform MC view (`< 40`).
  - The few exceptions (about 5% at age 40-41) are probably due to the exact date used.
  - NULL = not computed (about 1,000-1,250 per age, older rows).
- `CSO_MEMBER` (24): `nodeId` is a `country_affiliation.id` (values such as 1, 5, 6, 8, 10, … 81).
  - `FA_R` (609) and `PR2_R` (493): `nodeId` values are small integers occurring once each; probably the id of an FA report / PR2 report (not confirmed; probe 20).
  - **Probe 20b confirms**: all 609 `FA_R` nodeIds match `action_reportFA.id` and all 493 `PR2_R` nodeIds match `reporting_MFA_PR2.id` (the cross matches, 509 and 489, are coincidences of overlapping id ranges).
  - So `FA_R` / `PR2_R` are rapporteurs of an FA / PR2 report and the nodeId is that report's id.
  - `MC_IP_COUNTRY`, `MC_NN_COUNTRY`, `MC_NON_COST_PARTICIPANT` are still not resolved.
- **`event_participant.response` vs attendance (probe 18c, per participant)**: `response = 2` almost never attended (116 of 68,324), so it means **declined**;
  - `1` mostly attended (218,817 of 273,082), so **accepted**;
  - `0` mostly did not (33,688 of 277,701 attended), so **no reply / pending**;
  - `NULL` (191,330) rarely attended (4,601), so probably never invited through the platform or not applicable.
  - Because 12% of 'accepted' did not attend and 12% of 'pending' did, use `participant_attendance.attended` for attendance and the response only for invitation status.
  - (Probe 18b was flawed and is superseded.)

## 10b. Activity groups by name (probe 18a)
- 3,394 groups: 1,915 `AGA-…` (period, decentralised, parent set) and 1,479 centralised groups with no period, all but two with a parent (the roots are `Actions` and `All groups`).
  - Of the centralised ones, only 444 are `PAYG-<code>`.
  - The rest are named by **purpose or year**, not by Action: year groups (`2019`-`2025`, 22-29 each), committees and bodies (`OC`, `SC Honoraria`, `RP Meetings reimbursement`, `CIG Honorarium`, `RCAC …`, `CNC meeting reimbursements`, `Board Reimbursements`, `EE`/`iEE`/`MFA Honoraria`, `CSO decisions`), programmes (`COST Connect reimbursements`, `Global Networking …`, `SIPA reimbursements`, `Academic collaboration reimbursements`, `Info Days / Info sessions`), and `Task x.y`.
  - Activities in these groups do not belong to an Action: to reach an Action from them is impossible by design.
  - `centralized_management = 1` therefore means 'no period', not 'PAYG'.
  - A query by Action must start from `AGA` groups, or `PAYG-<code>` by name.

## 11. Export quirks
Exports from DBeaver in `misc_info/probe_query_results/` format numbers with thousands separators (`"8,703"`), dates as `dd/mm/yyyy hh:mm`, and null as `[NULL]` in some files. Strip those before computing with them. The FK, column and view exports in `schema/` are plain.

## 12. Snapshot caveat
- The column CSVs are the newest in `schema/` (**7 Dec 2026**).
  - Differences from the 17 Nov snapshot: v2 gained `user_sanction` and `profile_merge_request.mode`; v1 gained `sesa_EvaluationResolution`, `sesa_Evaluation.resolution_id` and `sesa_calendar.RCValidation_*` / `SOQualityCheck_*` dates.
  - If a query fails with "unknown column", refresh the CSVs (same five columns) and run `python3 -I tools/build_reference.py`.
  - `tools/` always picks the newest file per kind.

The v2 FK-column export (`schema/ecost2db_fk_columns_20261207.csv`, 239 rows) is complete and matches the ERD, so every v2 key in `FK_COLUMN_MAP.md` is declared. The v1 keys (85 in the ERD) are still inferred; probe 5b exports them.
