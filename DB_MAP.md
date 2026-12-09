# ecostdb (v1) ↔ ecost2db (v2): map of structure and links

Sources: `elwin/Handover.docx`, `misc_info/*`, and the 67 query files in `dev`, `elwin`, `elma`.
Not verified against the live schema. Columns are only those seen in queries, so the lists are partial.
`[doc]` means stated in the handover or misc_info. `[q]` means inferred from how queries join.

## 1. Big picture

| | v1 `ecostdb` | v2 `ecost2db` |
|---|---|---|
| Age | Older; many tables are dead or historic | Newer; the active system |
| Naming | camelCase columns, module prefixes (`sesa_`, `instrument_`, `action_`, `cgs_`, `zzz_`) | snake_case, more normalised, real foreign keys |
| Holds today [doc] | Open Call (SESA), MFA/Action reporting (PR1, FA), financial periods and grant agreements, MC/WG nominations, research-area classification, a little user profile | Actions, users, affiliations/organisations, countries, networking activities (meetings, training schools, grants, dissemination, oersa), expense claims, workflow log, non-mandatory leadership |
| Historic only | Pre-migration activities (`instrument_*`, `expenditure_*`) and the old institutions (`zzz_*`) | |

Rule of thumb: **v2 `cost_action` and `user` are the hubs.** v1 tables hang off them through five bridge keys (section 3).

## 2. Domains and the tables that matter

### A. Actions (the central object)
- **v2 `cost_action`**: the most used table (48 of 67 queries). Key columns: `id`, `code`, `subject`, `start_date`, `end_date`, `status_id` (1 = active in the queries), `domain_id` (13 = Innovators Grant, excluded from KPIs).
  - Code patterns [doc]:
    - `CAnnxxx` = SESA, where nn is the call year.
    - `XXnnnn` = pre-SESA Domain Committee.
    - `IG`, `TA` and `TN` are special codes.
- v1 descriptive: `action_Deliverables`, `cgs_ActionObjectives`, `action_Expertise` (→ `classification_ResearchArea` → `ScienceSubfield` → `ScienceField`).
- v1 `action_workgroup` (`id`, `action_cgs_action_id` → `cost_action.id`): the working groups of an Action.

### B. People and membership
- **v1 `nomination_nomination`** is the membership table for everything. 29 queries use it.
  - `user_user_user_id` → `ecost2db.user.id`.
  - `position`: `MC_DELEGATE`, `WG_MEMBER`, `WG_LEADER`, `MC_CHAIR`, `MC_VICECHAIR`, `GRANT_AWARDING_COORDINATOR`, `ACTION_SCIENCE_COMMUNICATION_MANAGER`, `STSM_CO`, `REVIEW_PANEL_MEMBER`.
  - Flags: `expired`, `deleted`. `activated` is obsolete [doc], although some queries still use it.
  - **`nodeId` is a polymorphic key. It depends on `position`** (section 3).
- v2 `cost_action_member_country_nomination`: the view recommended instead of `nomination_nomination.nodeId` for MC membership [doc, misc_info].
- v2 `cost_action_working_group_application`: applications to become a WG member.
- v2 `cost_action_leadership_position` and `cost_action_leadership_nomination`: non-mandatory leadership (the query filters `expired_at IS NULL`).
- v2 **`user`**: `id`, `first_name`, `last_name`, `title_id`, `gender_code`, `birth_year`, `primary_email_id`, `primary_professional_affiliation_id`, `orcid_id`, `is_expert`, `is_active`, `is_deleted`.
  - `email.id` = `user.primary_email_id`.
  - `user_stats` holds last-seen date and status.
  - v1 `user_ResearchArea` holds the user's research areas.

### C. Affiliation chain (v2, all joins confirmed)
```
user.primary_professional_affiliation_id → professional_affiliation.id
professional_affiliation.work_address_id → organisation_address.id
organisation_address.organisation_id     → organisation.id        (organisation.primary_address_id → organisation_address.id)
organisation_address.country_code        → country.code
country.affiliation_id                   → country_affiliation.id  (name, is_itc, affiliation_category_code: CCM, CFM, NNC, IPC, CPM)
organisation.organisation_sector_id      → organisation_sector     (HES, PRC, PUB, REC, OTH, ERC, EUC, IOC)
```
- **`country` vs `country_affiliation`**:
  - `country` is a physical country, keyed by `code`.
  - `country_affiliation` is a COST membership category and the "affiliation country", keyed by `id`. KPIs use this one.
  - `country.affiliation_id` bridges the two. v1 stores `countryId` values that match `country_affiliation.id`.
- No `zzz_*` fallback in new queries (legacy; see `JOIN_GUIDE.md` "zzz_ tables"). Older queries that union v2 (prio 1) with `zzz_user_institution` (prio 2) are legacy.
  - Sector: `organisation.organisation_sector_id` (v2). The old v1 type ids (2 = HEI, 3 = Gov, 4 = Business, 5 = NGO) are only relevant when reading legacy queries.

### D. Networking activities and money (the part with the most v1/v2 mixing)
**v2 (current):**
```
activity (id, group_id, entity_type: meeting|training_school|dissemination|oersa|grant)
  ├─ 1:1 on id: meeting, training_school, grant, dissemination, oersa   (the subtype PK = activity.id)
  ├─ activity_group (financial_period_id; name 'AGA-CAxxxxx…' carries the action code)
  └─ participant (activity_id, user_id, participation_type: meeting|local_organizer|trainer|trainee)
        ├─ participant_details (participant_id; institution_country_code, institution_name, user_* snapshot)
        ├─ participant_attendance (participant_id, attended)
        └─ expenses_claim (participant_id, total_amount, state: submitted|approved|paid)
meeting/training_school.event_id → event → event_session (start, end; take min/max per event)
event.country_id → country.code
grant.sub_type_id → grant_sub_type.id → type_id
workflow_log (subject_id = expenses_claim.id | grant.id | …; transition_name 'submit'/'submit_report'; transitioned_at)
```
- `grant.sub_type_id` mapping, from the `CASE` statements in the queries:

| id | Meaning |
|---|---|
| 1 | VNS (virtual networking) |
| 2 | VM (virtual mobility) |
| 3, 4 | Dissemination conference |
| 5, 6 | Conference grant |
| 7 | STSM |
| 8, 9 | ITC conference grant |
| 10, 11 | YRI conference grant |

- Contradiction: `misc_info/grant_types.txt` says STSM is `grant_type.id = 5`, with sub_type 7 belonging to type 5. The `type_id` ranges used there are 1–2 virtual, 3–4 conference, 5 STSM. Both are consistent: `type_id` is the coarse level and `sub_type_id` the fine one.

**v1 (historic equivalent):**
```
instrument_CostInstrument (id, instrumentTypeName, instrumentType, workplanId, commitementDate, sortingDate, ActionId)
  ├─ workplanId → instrument_ActionWorkplan.id → periodId → instrument_FinancialPeriod.id
  ├─ gm_CostEvent.id = instrument_CostInstrument.id
  ├─ instrument_Beneficiary (instrumentId, userId, countryId)
  └─ expenditure_expenditures (instrument_id, beneficiary_id, typeOfExpenditure = 4 (reimbursement), beneficiaryCategory, unit_amount, weight, submitted)
instrument_FinancialPeriod.actionId → v2 cost_action.id        ← bridge
cgs_ActionGrantAgreement (periodId, finalizedBudget, COSTSignDate, startDate, endDate)
```
- `expenditure_expenditures.beneficiaryCategory` codes: 1 meeting participant, 2 STSM, 3 meeting organiser, 4 dissemination, 5 school organiser, 6 trainee, 7 trainer, 10 oersa, 14 conference grantee.
- Filter `title NOT LIKE 'PAYG%'` on `instrument_FinancialPeriod` is used to exclude pay-as-you-go periods.
- **Bridge in time**: v2 `activity_group.financial_period_id` → **v1** `instrument_FinancialPeriod.id`. Financial periods still live in v1; v2 exposes them through the view `cost_action_financial_period` (a 1:1 mirror, confirmed 7 Dec 2026), so every v2 money query reaches v1 data here even when it does not name `ecostdb`.
- Other v2 tables seen: `event_participant`, `event_session_participant` (invitations: `event_participant.response`; per-session link).

### E. Open Call / SESA (almost entirely v1)
```
sesa_calendar (reference_prefix 'oc-2025-1', collection_EndDate)   ← sesa_proposal.calendar_id
sesa_proposal (statusId: 1 deleted, 12 not submitted, 8 unsuccessful, 10 successful)
  ├─ sesa_Participant (proposal_id, userId, participationType_id 1 = main proposer, statusId 5 = accepted, institution_*)
  ├─ sesa_proposalExpertise → classification_ResearchArea
  ├─ sesa_proposalAssociatedDocument (keywords, summary)
  ├─ sesa_Evaluation (proposal_id, user_id | selectedExpert_id → sesa_SelectedExperts, type_id 1 IER, 2 CER, 3 RP-approved, 4 RP-non-approved)
  │     └─ sesa_EvaluationMark → …MarkComment → …MarkCommentCategory
  ├─ sesa_ReviewPanel (calendar_id) → sesa_ReviewPanelMember (user_id, statusId)
  └─ sesa_proposedAction (proposal_id, action_number = cost_action.code)   ← bridge to v2, by CODE not id
```
- Proposal statuses (`misc_info/proposal_statuses.txt`), used by `action_reportProposals`: 1 draft, 2 submitted, 3 under evaluation, 4 not eligible, 5 short listed, 6 not short listed, 7 selected, 8 not selected, 9 not approved, 10 new Action, 12 cancelled.
  - These are probably the same lookup as `sesa_proposal.statusId`, but that is not confirmed.
- `FunderTypeId` in `action_reportProposals` → `category_ActionProposalFunder` [doc].

### F. Action reporting (v1)
- `action_reportPR1` (`actionId` → `cost_action.id`): Periodic Report 1, with the ITC/ECI/gender percentages.
- `action_reportFA`, `action_reportFAsections`, `action_reportAdditionalOutputs` (`reportFAid` → `action_reportFAsections.id`), `action_reportProposals`: the Final Achievement report. This feeds the spin-off KPIs.
- PR1 joins to the original proposal with `sesa_proposedAction.action_number = cost_action.code`, then `sesa_proposal.id`.
- `common_Workflow` (`objectId`, `modifyOn`): v1 status history, used for proposal status dates. `workflow_log` is the v2 equivalent.

## 3. Cross-database links (the thing you asked for)

| # | From (v1) | To (v2) | Notes |
|---|---|---|---|
| 1 | `nomination_nomination.user_user_user_id` | `user.id` | All memberships and positions |
| 2 | `nomination_nomination.nodeId` | depends on `position` (see below) | The tricky one |
| 3 | `action_workgroup.action_cgs_action_id` | `cost_action.id` | WG → Action |
| 4 | `instrument_FinancialPeriod.actionId` | `cost_action.id` | Financial period → Action. Also reached from v2 via `activity_group.financial_period_id` |
| 5 | `instrument_Beneficiary.userId` | `user.id` | Historic beneficiaries |
| 6 | `instrument_Beneficiary.countryId`, `nomination` country part | `country_affiliation.id` | Country keys are affiliation ids, not `country.code` |
| 7 | `sesa_proposedAction.action_number` | `cost_action.code` | Join by **code**, not id |
| 8 | `action_reportPR1.actionId`, `action_reportFAsections.actionId` | `cost_action.id` | |
| 9 | `sesa_Evaluation.user_id`, `sesa_Participant.userId`, `sesa_ReviewPanelMember.user_id` | `user.id` | Proposers, experts and panel members are all v2 users |
| 10 | `zzz_user_institution.user_user_user_id`, `.organisation_id` | `user.id`; `organisation` (migrated) | Legacy affiliations (migrated to `professional_affiliation`; do not use) |

**`nomination_nomination.nodeId` by position** [doc, confirmed in queries]:
- `MC_DELEGATE`: `'<action_id>.<country_affiliation_id>'`, used via `SUBSTRING_INDEX(nodeId,'.',1)` and `…,-1)`.
- `MC_CHAIR`, `MC_VICECHAIR`, `GRANT_AWARDING_COORDINATOR`, `ACTION_SCIENCE_COMMUNICATION_MANAGER`, `STSM_CO`: `<action_id>` directly.
- `WG_MEMBER`, `WG_LEADER`: `<action_workgroup.id>` (v1), then `action_workgroup.action_cgs_action_id` gives the Action.
- `REVIEW_PANEL_MEMBER`: `'<country_id>.…'` (the first part is a country).

**Data migrated v1 → v2** (`misc_info/migration_of_zzz_tables.txt`; the `zzz_` tables are legacy and not to be used):

| v1 | v2 |
|---|---|
| `zzz_cgs_ActionGH` | `grant_holder` |
| `zzz_cordis_extract` | `organisation` and `organisation_address` |
| `zzz_organisation_Organisation` | `organisation` with `state='LEGACY'` |
| `zzz_organisation_OrganisationProperty` and `…Type` | `organisation_sector` (converted, not migrated) |
| `zzz_user_institution` | `professional_affiliation` |
| `zzz_user_institutiontype` | `affiliation_category` |
| `zzz_expenditure_currency` and `…currencyrate` | `currency` and `currency_rate` |

Consequence: old queries unioned v2 with `zzz_user_institution`. New queries use only the v2 targets in this table (user decision, 9 Dec).

## 4. Most-used tables (by number of the 67 query files)

| Rank | Table | Files | Role |
|---|---|---|---|
| 1 | v2 `cost_action` | 48 | Hub for everything |
| 2 | v2 `user` | 34 | Persons |
| 3 | v2 `country_affiliation` | 32 | Membership category and ITC flag |
| 4 | v1 `nomination_nomination` | 29 | All positions |
| 5 | v2 `country` | 29 | ISO code ↔ affiliation |
| 6 | v2 `participant` | 29 | Activity participation |
| 7 | v2 `activity` | 29 | Activity supertype |
| 8 | v2 `participant_details` | 28 | Snapshot of institution/country at participation time |
| 9 | v2 `meeting` | 25 | |
| 10 | v2 `activity_group` | 24 | |
| 11 | v1 `action_workgroup` | 23 | |
| 12 | v2 `expenses_claim` | 23 | |
| 13 | v1 `instrument_FinancialPeriod` | 20 | v1/v2 bridge for money |
| 14 | v2 `training_school` | 20 | |
| 15 | v2 `event_session` | 19 | |
| 16 | v2 `grant` | 16 | |
| 17 | v2 `professional_affiliation`, `organisation_address`, `organisation` | 14 each | Affiliation chain |
| 18 | v1 `user_institution` | 12 | |
| 19 | v1 `zzz_user_institution` | 9 | |
| 20 | v2 `event` | 9 | |
| 21 | v2 `dissemination` | 8 | |
| 22 | v1 `expenditure_expenditures`, `instrument_CostInstrument`, `instrument_Beneficiary`, `instrument_ActionWorkplan` | 7 each | Historic money |

The `sesa_*` and `action_report*` tables each appear in only 1–4 files, but they are the only source for the Open Call and reporting.

## 5. Recipes (how analyses connect the tables)

- **Who is in an Action (MC + WG)**: `nomination_nomination` filtered by position → resolve `nodeId` (section 3) → `cost_action` → `user` → affiliation chain → `country_affiliation`.
  - A country "participates" in an Action if it has an MC delegate (`cost_action_member_country_nomination`) or a WG member there. See `dev/queries_kpi_dev/q_country_itc_pct_participation.sql`.
- **Reimbursed participants and spend, all years**: UNION of the v1 branch (`expenditure_expenditures` → `instrument_*`) and the v2 branch (`expenses_claim` → `participant` → `activity` → `activity_group` → v1 `instrument_FinancialPeriod` → `cost_action`).
  - See `elwin/queries_elwin/Unsorted/Query_participation_v1_v2.txt`.
  - Current-year only (v2): `Q_all_payments.txt`.
- **STSM / grants**: v2 `grant` shares its PK with `activity`, so `grant.id = activity.id`, then `participant`, then `expenses_claim`.
- **Meeting attendance**: `activity` → `activity_group` (name `AGA-<code>`) → `meeting` → `event_session`. Participants come from `participant` and `participant_attendance`. Claims are left-joined.
- **Proposal → Action**: `sesa_proposal` → `sesa_proposedAction.action_number` = `cost_action.code`.
- **Young researcher / gender KPIs**: `user.birth_year`, `user.gender_code` (F), measured on `nomination_nomination` leadership positions.

## 6. Gotchas to remember
- Several `nodeId` meanings in one column (section 3). Never join it blindly.
- `country_affiliation.id` ≠ `country.code`. v1 country ids are affiliation ids.
- v1 `nomination_nomination.activated` is obsolete. Use `expired = 0 AND deleted = 0` (and `user.is_active` / `is_deleted` in v2).
- `participant_details` is a snapshot at participation. It can differ from the user's current affiliation.
- The `Cost Association` institution appears among participants (staff). `Q_attendance.txt` excludes it explicitly.
- v2 grant sub_type ids ≠ v1 `instrumentType` ids. Each query hard-codes its own `CASE`.
- Organisation duplicates and misclassification remain after the 2023 institutional refactoring [doc].
- The database is reachable only from the office or VPN, roughly 8:00–19:00 on weekdays [doc].

## 7. Open questions (need the live schema)
1. Full column lists and the declared foreign keys (HeidiSQL → Foreign keys tab on each v2 table, per the handover).
2. Whether `sesa_proposal.statusId` and `action_reportProposals` status share the lookup in `proposal_statuses.txt`.
3. Which v1 tables are truly dead. Run `SHOW TABLE STATUS` and compare `Update_time` and row counts.

## 8. Update after the ERDs (`schema/*.erd`)

Details in `reference/FK_RELATIONSHIPS.md` and `reference/SCHEMA_INVENTORY.md`. Summary of what changed:

**Confirmed**
- Affiliation chain, activity supertype/subtype, `participant` → `participant_details`, claims, grants hierarchy, and the v1 instrument and expenditure chain are all declared FKs. The "joins" in §2 are real.
- v2 hubs by incoming FKs: `user` (62), `country` (13), `cost_action` (11), `participant` (11), `activity` (10).
- No FK of any kind crosses the two databases. All §3 links are conventions.
- v1 declares only 84 FKs. 146 of its 230 tables have none, including all `sesa_*`, `nomination_*`, `action_workgroup` and `zzz_*`.

**New or corrected**
- `honorarium` is an activity type in v2 (with `honorarium_participant`). It was missing from §2D.
- Participant subtype tables: `event_`, `grant_`, `dissemination_`, `oersa_`, `honorarium_`, `local_organizer_participant`, all pointing at `participant`.
- Claim detail: `expenses_claim` → `expenses_claim_item` → typed item tables (flat rate, local/long-distance/other travel, dissemination, oersa, local-organiser support). Claim metadata tables hold session attendance and travel dates.
- `grant_sub_type` → `grant_type` → `grant_type_category`. This is the hierarchy behind the grant sub-type `CASE` blocks.
- `user` has its own FKs to `country` and `region` (a personal country). It is separate from the affiliation chain, and KPIs use the affiliation country. `organisation` also carries its own `affiliation_category`.
- `participant_details` has three country FKs, not one.
- `cost_action` has an FK to `activity_group`, and `activity_group` has a self-FK. The grouping is hierarchical. `activity_group.financial_period_id` has **no declared FK**.
- v2 has `cost_action_financial_period` and `cost_action_work_plan`: **confirmed views** over the v1 tables (see §10).
- `cost_action_member_country` is the base MC table. `cost_action_member_country_nomination` is a confirmed view (§10).
- `cost_action_positions` and `cost_action_position_invitations` exist in v2. They might be a v2 view of nominations (probe 4).
- v2 `specific_grant_agreement` (SGA) with budget tables. It is separate from the v1 AGA.
- v2 `aesa_calendar` appears to be the reformed-call calendar. The new technical annex is `sesa_technical_annex` → `form_document_*`.
- v1 financial period links to the workplan in **both** directions (3 FKs from `instrument_FinancialPeriod`). Two routes from an instrument to its period exist (see `FK_RELATIONSHIPS.md`).
- FA report tree: `action_reportFAsections` → `action_reportAdditionalOutputs` → publications/proposals/outputs. PR2 has the same shape under `reporting_MFA_PR2Sections`.
- **`ecostdb.user_institution`**, used in 12 query files, is **not in the v1 ERD**. Those queries are legacy and may be broken; the migrated data is in `ecost2db.professional_affiliation`.

**This section was written before the column lists and probe results; §9 and §10 supersede it where they differ.**

## 9. Update after the column lists (`schema/*_schema_*.csv`, snapshot 17 Nov 2026)

Column-level detail is in `reference/COLUMNS_*.md` and `reference/JOIN_GUIDE.md`. What changed:

**Answers to earlier open questions**
- `participant_details` has three country columns: `institution_country_code` (the one KPIs use), `account_holder_address_country_code` and `bank_address_country_code` (bank data). `user` has `address_country_code` and `region_code` (personal address).
- The "participant flags" exist: `participant_details.is_itc`, `is_eci`, `is_phdstudent`, `is_young_researcher`, `user_gender_code`, `user_birth_year`. v1 equivalents: `instrument_Beneficiary.isITC/isECI/isPhDStudent` and `sesa_Participant.isITC/is_young_researcher/birth_year/organisation_sector_code`. These are snapshots, not live profile data.
- `grant` has **no destination country column**. There is an `extra_data` json (probe 10).
- `event_participant` has `response` (int), not `is_attending`. Four Elwin queries (`Action_invit`, `Q_deepcheck_Act`, `Q_deepcheck_Gen`, `Q_deepcheck_Gen_Jul`) select `is_attending` and no longer work as written.
- `participant_attendance` is **per day** (`day`, `attended`, `attendance_type`).
- `user.duplicate_of_id` marks merged duplicate profiles; `user.is_deleted` is a datetime.

**New links**
- `instrument_CostInstrument.actionId` links straight to `cost_action.id`. No financial period is needed.
- `instrument_CostInstrument.relatedV2ActivityId` links a v1 instrument to its v2 activity (probe 9). It is the key to avoiding double counting in v1+v2 unions.
- `cost_action_financial_period` and `cost_action_work_plan` in v2 mirror v1's `instrument_FinancialPeriod` and `instrument_ActionWorkplan` column for column. `activity_group.financial_period_id` can probably be joined to the v2 object, with no cross-database join (probe 3).
- `cost_action_member_country_nomination(cost_action_id, country_affiliation_id, user_id, position_id, start_date)` and `cost_action_positions(cost_action_id, position_id, user_id, start_date)` are v2 objects that already hold the parsed Action id (probe 4).
- `sesa_proposal.actionNumber` carries the Action code directly.

**Confirmed broken in the existing query archive** (run `tools/check_query.py` to reproduce):
- 12 files use `ecostdb.user_institution`, which does not exist in the snapshot (legacy; use `ecost2db.professional_affiliation`): `NUTS_codes`, `Q_2023`, `Q_Act_WG`, `Q_BY_control`, `Q_Dir_report_1`, `Q_Dir_report_2`, `Q_Leeds_MCWG`, `Q_RU_WGM`, `Q_UA_WGM`, `Q_WBC_leadership`, `Q_WGmembers_mpAct`, `Q_v1` (all in `elwin/queries_elwin/Unsorted/`).
- `NUTS_codes.txt` also uses `ecostdb.organisation_Organisation` (legacy; use `ecost2db.organisation`).
- 4 files use `event_participant.is_attending` (above).
- All other 51 query files pass the column check. That check is static: it proves names exist, not that the logic is right.

**Tooling for future sessions**: `tools/check_query.py` (validate a query, look up a table, find a column). See `CLAUDE.md`.

## 10. Update after the probes and refreshed schema (7 Dec 2026)

Details in `reference/VIEWS.md`, `reference/VIEW_DEFINITIONS.md` and `reference/JOIN_GUIDE.md`. Probe results: `misc_info/probe_query_results/`.

**Structure**
- The 22 view objects are all in `ecost2db`; `ecostdb` has none. They read v1 tables directly and encode the platform's own logic. `grid_statistics_*` are the platform's statistics and can be queried to cross-check numbers.
- `cost_action_financial_period` and `cost_action_work_plan` are 1:1 views of `instrument_FinancialPeriod` and `instrument_ActionWorkplan` (5,124 periods each).
- `cost_action_member_country_nomination` = MC delegates (inner join of `cost_action_member_country` and the v1 nominations; ignores `activated`). `cost_action_positions` = chair, vice-chair, coordinators and staff roles with `ROLE_` names; it contains **no** WG members, WG leaders or MC delegates. `country_affiliation_position` (CNC) and `grant_holder_authority` (GH roles) complete the picture. WG membership still needs `nomination_nomination` + `action_workgroup`.
- `nodeId` meanings extended: `MC_SUPPLEANT` like delegates; `CNC*` = country affiliation id; `GH_*` = grant holder id; staff roles = action id.
- Activity groups: the Action's group (`cost_action.activity_group_id`) is the parent of its period groups; centralised groups are not under any Action (they reach the budget via `budget_id`).
- Subtype tables share primary keys: activity subtypes (6) and participant subtypes (checked for `event_` and `grant_`), with zero orphans. 48,085 activities: 12,181 meetings, 29,494 grants, 3,429 dissemination, 1,910 training schools, 938 oersa, 133 honoraria.
- v1/v2 overlap: 153,426 v1 instruments; 24,277 with `relatedV2ActivityId`; 18,009 of those resolve to a v2 activity.
- A grant's host country is in `grant.extra_data` (`$.hostInstitutionCountry`, `$.conferenceCountry`). The STSM json also contains a host contact name and e-mail: do not extract.
- The server is MySQL 8.x (a view uses `ROW_NUMBER() OVER`; the ERD data source is `mysql8`).

**Values (7 Dec 2026)**: activity state, claim state and workflow, `cost_action.status_id`, position counts: see `JOIN_GUIDE.md` §4 and `VIEWS.md`. Personal-address country equals the affiliation country for 276,748 users and differs for 11,385.

**Schema changes since 17 Nov**: v2 `user_sanction` (table), `profile_merge_request.mode`; v1 `sesa_EvaluationResolution`, `sesa_Evaluation.resolution_id`, `sesa_calendar.RCValidation_*` and `SOQualityCheck_*`.

**Still open**: names for `cost_action_status`; meanings of `event_participant.response`, `participant_attendance.attendance_type`, `meeting.mc_decision`; whether v1 and v2 *money* overlaps for twin instruments; complete FK-column export (probe 5 stopped at 200 rows); `activity_group` rows themselves (q2a held only the query text). Probes 11-17 in `queries/07_schema_probes.sql`.

**Query archive**: unchanged. The same 16 files still fail the column check against the 7 Dec snapshot (12 with `ecostdb.user_institution`, which does not exist; `NUTS_codes` also `organisation_Organisation`; 4 with `event_participant.is_attending`, the column is `response`). `user_institution` is not a view either (no views in v1).

## 11. Probe rounds of 7 Dec 2026 (log only)
Findings live in `reference/JOIN_GUIDE.md` and `reference/CONTEXT.md`; this is the index of what each round settled.
| Round | Probes | Settled (where to read it) |
|---|---|---|
| 2 | 2a, 4c, 5, 11-17 | v2 FK columns complete; status, domain, sector, category and grant-type names; AGA/PAYG groups; v1/v2 overlap; `CSO_MEMBER` nodeId (`JOIN_GUIDE.md` §1, §9-10) |
| 3 | 5b, 14b, 16b, 18, 19, 20 | v1 FK columns; twins have v1 rows; YRI flag follows `<= 40`; group names (§10b); `grantSystem` split (§9) |
| 4 | 14c, 18c, 20b | `event_participant.response` codes; `FA_R`/`PR2_R` nodeId = report id (§10) |
| 5-7 | 14d, 14e, 19c, 19d, 19e | twins' v1 rows are type-1 budget lines; v1 'STSM' instruments from 2022 are budget lines, not spend; STSM money after 2021 is v2 only (CONTEXT rules 31, 33) |
| after | user | Official YRI definition: `year − birth_year <= 40` (CONTEXT rule 32) |
Still open: see the status header of `reference/queries/07_schema_probes.sql` and `CLAUDE.md`.
