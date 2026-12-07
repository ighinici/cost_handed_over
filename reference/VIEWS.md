# v2 views: what they are and what they tell us

Source: `information_schema.views` exported on 7 Dec 2026 (`schema/ecost2db_views_20261207.csv`; cleaned text in `VIEW_DEFINITIONS.md`). **All 22 views are in `ecost2db`; `ecostdb` has none.** Several views read straight from v1 tables, so they are the platform's own v1↔v2 glue. Their logic is also the closest thing to an official definition of several statistics.

## The 22 views
| View | Built from | Meaning |
|---|---|---|
| `cost_action_financial_period` | v1 `instrument_FinancialPeriod` (1:1, columns renamed to snake_case; `periodNumber` → `number`) | Same ids and rows as v1 (5,124 = 5,124, probe 3). **Use it instead of the cross-database table.** |
| `cost_action_work_plan` | v1 `instrument_ActionWorkplan` (1:1) | `periodId` → `financial_period_id`, `createdBy` → `created_by_id`. |
| `cost_action_member_country_nomination` | `cost_action_member_country` ⨝ v1 `nomination_nomination` (MC_DELEGATE) | One row per **MC delegate**: `cost_action_id`, `country_affiliation_id`, `user_id`, `start_date`, `position_id = 'ROLE_MC_DELEGATE'`, `nominated_by_id`. Filters `deleted = 0 AND expired = 0` only (`activated` is ignored, as the handover advises). Inner-joined to `cost_action_member_country`, so a delegate nominated for a country that is not a member country of the Action is dropped. |
| `cost_action_positions` | v1 `nomination_nomination` | Action-level **non-delegate, non-WG** positions with the Action id already parsed. `position_id` = v1 `position` with a `ROLE_` prefix, except `MC_CHAIR` → `ROLE_ACTION_CHAIR`, `MC_VICECHAIR` → `ROLE_ACTION_VICECHAIR`, `MC_CHAIRCANDIDATE` → `ROLE_ACTION_CHAIR_CANDIDATE`. Covers only: `SO_ACTION, AO_ACTION, FO_ACTION, SAO_ACTION, ACTION_PROPOSER, MC_CHAIRCANDIDATE, STSM_CO, ACTION_SCIENCE_COMMUNICATION_MANAGER, CONFERENCE_GRANT_COORDINATOR, VIRTUAL_NETWORKING_SUPPORT, GRANT_AWARDING_COORDINATOR, MC_CHAIR, MC_VICECHAIR`. Active only (`deleted = 0 AND expired = 0`). **Does not contain WG members, WG leaders or MC delegates.** `cost_action_id` is varchar. |
| `cost_action_position_invitations` | v1 `nomination_nrequest` | Same positions, but pending invitations (not declined, not claimed). |
| `country_affiliation_position` | v1 `nomination_nomination` | `CNC` and `CNC_ASSISTANT`; `nodeId` is the **country_affiliation id**. |
| `grant_holder_authority` (+ `_invitation`) | v1 `nomination_nomination` ⨝ `grant_holder` | `GH_SR, GH_MA, GH_FR, GH_LR`; `nodeId` is the **grant_holder id**; `representative_id` is the user. |
| `sesa_proposal_expertise_combined` | v2 `sesa_proposal_expertise_customized` ∪ v1 `sesa_proposalExpertise` | Research areas per proposal: the Science-Officer-customised set where it exists, otherwise the proposer's own. **Use this for "research areas of a proposal".** Uses `ROW_NUMBER() OVER`, so the server is MySQL 8+. |
| `contact_owner_user_tags` | | contacts |
| `grid_claim` | claims, activities, groups, positions | Claims grid. Shows how a claim reaches its Action and SGA (see below). |
| `grid_cost_actions`, `grid_cost_actions_extra_info`, `grid_cost_actions_selection` | `cost_action`, chair nomination, MC nominations | Actions grid with chair and "countries represented in MC". |
| `grid_statistics_actions` | `cost_action`, `cost_action_member_country`, v1 `action_NCI`, `action_Expertise` | Per-Action statistics. |
| `grid_statistics_events` | v1 `instrument_*` ∪ v2 `event`/`activity` ∪ v2 `grant` | Event list with city, country, participants (v1 + v2). |
| `grid_statistics_management_committee` | `nomination_nomination` (MC and STSM_CO positions), `user`, `user_ResearchArea` | MC roster statistics (gender, age band, core research area, YRI). |
| `grid_statistics_reimbursements` | v1 expenditures ∪ v2 claims ∪ v2 grants | Reimbursed amount per country, year, instrument. Same logic as `misc_info/grant_types.txt`. |
| `grid_e_signature`, `grid_finance_invoice`, `grid_user_bank_account`, `grid_user_email` | | finance/admin grids (bank data: sensitive) |

The statistics views can be queried directly (`SELECT * FROM ecost2db.grid_statistics_reimbursements`) and are a good **cross-check** for your own totals.

## Logic worth reusing (all read from the view definitions)

**Positions and `nodeId`** (extends `JOIN_GUIDE.md` §3). Active v1 nominations on 7 Dec 2026 (`expired = 0 AND deleted = 0`), with the meaning of `nodeId`:
| Position | n | `nodeId` |
|---|---|---|
| `WG_MEMBER` | 319,591 | `action_workgroup.id` |
| `MC_DELEGATE` | 67,616 | `'<action_id>.<country_affiliation_id>'` |
| `MC_SUPPLEANT` | 13,601 | same format as `MC_DELEGATE` (the MC statistics view treats them alike) |
| `WG_LEADER` | 4,464 | `action_workgroup.id` |
| `MC_CHAIR`, `MC_VICECHAIR` | 1,548 / 1,445 | action id (the grid view matches `'<action_id>._'`; the positions view takes the part before the period) |
| `AO_ACTION`, `SO_ACTION`, `FO_ACTION`, `SAO_ACTION` | 1,373 / 1,225 / 493 / 143 | action id (staff roles; `AO_ACTION` = administrative officer in `grid_claim`) |
| `GH_SR, GH_MA, GH_FR, GH_LR` | 1,127 / 1,110 / 1,103 / 1,098 | `grant_holder.id` |
| `MC_IP_COUNTRY`, `MC_NN_COUNTRY` | 1,097 / 753 | not defined by any view found; probably MC representatives of IPC / NNC countries |
| `ACTION_SCIENCE_COMMUNICATION_MANAGER` | 668 | action id |
| `FA_R`, `PR2_R` | 609 / 493 | rapporteurs of FA / PR2 reports; `nodeId` = `action_reportFA.id` / `reporting_MFA_PR2.id` (confirmed, probe 20b) |
| `CSO_MEMBER` | 24 | `country_affiliation.id` (probe 17) |
| `GRANT_AWARDING_COORDINATOR` | 536 | action id |
| `MC_NON_COST_PARTICIPANT` | 400 | not confirmed |
| `STSM_CO` | 250 | action id (the MC statistics view joins `a.id = n.nodeId`) |
| `CONFERENCE_GRANT_COORDINATOR`, `MC_EC_AGENCY`, `CNC`, `MC_INTERNATIONAL_ORGANIZATION`, `MC_OBSERVER_PARTNER_MEMBER`, `MC_OBSERVER_SPECIFIC_ORGANISATION`, `MC_EURTD_ORGANIZATION`, `CNC_ASSISTANT`, `ACTION_PROPOSER`, `VIRTUAL_NETWORKING_SUPPORT`, `MC_CHAIRCANDIDATE`, `MC_INTERNATIONAL_BODY_PARTICIPANT`, `MC_EC_PARTICIPANT`, `MC_OBSERVER` | 43, 42, 42, 40, 37, 25, 20, 13, 9, 6, 4, 3, 3, 1 | `CNC`/`CNC_ASSISTANT`: country_affiliation id; others unconfirmed |

Counts will drift; re-run `queries/07_schema_probes.sql` probe 4 to refresh.

**Action ↔ activity groups** (`grid_claim`, probe 2):
- `cost_action.activity_group_id` → the Action's own group (its `name` equals the Action code; its `parent_id` is a single common root).
- The Action's financial-period groups ("AGA-<code>…" in `Q_attendance.txt`) are **children** of that group: `ag.parent_id = cost_action.activity_group_id`, and they carry `financial_period_id` (only 1,915 groups do).
- So an activity reaches its Action either through the period (`ag.financial_period_id` → `cost_action_financial_period.action_id`) or through the group tree (`ag.parent_id = cost_action.activity_group_id`).
- **Three kinds of groups** (probe 13): the Action's own group (name = code, no period);
  - **AGA groups** `AGA-<code>-<n>` (children of it, 1,915 of them, the only ones with a period, `centralized_management = 0`);
  - **PAYG groups** `PAYG-<code>` for centrally organised events (no period, `centralized_management = 1`; the archive's `Q_attendance_centralised.txt` selects them by name).
  - `centralized_management = 1` is true for every group that has no period (1,479).
  - `grid_claim` takes the SGA from `cost_action_financial_period.sga_grant_id` for AGA groups and from `activity_group.budget_id` → `budget_owner` → `budget_code` → `specific_grant_agreement` otherwise.
  - Some centralised meetings are not under any Action (`ca.code` is null in `grid_claim`).

- **Grant types missing from the platform's statistics**: `grid_statistics_events` and `grid_statistics_reimbursements` only handle `grant_sub_type.type_id` 1-5 (VNS, VM, DCG, ITC conference (old), STSM).
  - Grants of **type 6 (ITC conference) and 7 (YRI conference), in force since 2024-11-01, are not in these views**, so totals from your own queries will exceed the views' for 2024-11 onwards by exactly those grants.
  - Account for this in any cross-check.

**Cancelled/rejected activities**: the platform excludes `activity.state IN ('cancelled','rejected')` when listing events and grants (`grid_statistics_events`). Existing money queries only filter on the claim state.

**Grant host country** (`grid_statistics_events`): STSM: `JSON_UNQUOTE(JSON_EXTRACT(g.extra_data,'$.hostInstitutionCountry'))` (ISO code), with `$.hostInstitutionCity`, `$.hostInstitutionName`. Conference grants: `$.conferenceCountry`. The STSM `extra_data` also holds a **host contact person name and e-mail (personal data)**: never extract those. Platform grant type groups: `grant_sub_type.type_id` 1-2 virtual, 3-4 conference, 5 STSM.

**Platform instrument filter for v1 events/reimbursements**: `instrument_CostInstrument.instrumentType IN (0,1,2,3,10)` and, when going through the financial period, `p.rollingWorkplanId = i.workplanId AND p.deleted = 0 AND p.grantSystem = 1`.

- **Young researcher**: `grid_statistics_management_committee` computes `(current_year − birth_year) < 40`.
  - The **official** definition (user, 7 Dec 2026) is under 40 or turning 40 in the reference year, i.e. `year − birth_year <= 40`, so the view undercounts people born exactly 40 years before the reference year.
  - Use `<= 40` in new queries and say so when comparing with the view.
  - `participant_details.is_young_researcher` is the platform flag at participation time and follows `<= 40` for about 95% of boundary rows.

**MC statistics view extras**: PhD year from `education` (`level_id = 4`, `year_awarded`); core research area from `user_ResearchArea.confidence_level = 'core'`; user filter `u.is_deleted IS NULL`.

**MC countries per Action** (`grid_cost_actions`, `grid_statistics_actions`): countries counted as "represented in the MC" = `cost_action_member_country` rows that have at least one active `MC_DELEGATE` nomination with `nodeId = '<action_id>.<country_affiliation_id>'`. "Number of COST countries" = member-country rows with `date_mou_accepted IS NOT NULL`.

**Action NCI** (`grid_statistics_actions`): `action_NCI(ActionId, NonCOSTcountryId, statusId)`; `statusId = 10` is counted as an approved non-COST-country participation, joined to `country_affiliation` with `deprecated = 0`. The view calls the count `number_of_itcs`, which is misleading; it counts these non-COST countries.
