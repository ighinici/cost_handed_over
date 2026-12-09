# Declared foreign keys: what the ERDs confirm

Source: `schema/ecost2db.erd` and `schema/ecostdb.erd` (DBeaver). The ERDs record **table → table** FKs only. Column names are not included, so every "via column X" below is from existing queries, not from the ERD.

Two facts frame everything:

1. **v2 is relational; v1 mostly is not.** v2 declares 239 FKs. v1 declares only 84, and 146 of its 230 tables have none. All v1 `sesa_*` tables, `nomination_*`, `action_workgroup`, `user_ResearchArea` and `zzz_*` have no declared FKs, so those joins are by convention (as the handover says).
2. **There are no FKs between the two databases.** Every v1 ↔ v2 link in `DB_MAP.md` §3 is an undeclared convention.

> Column-level detail now exists: see `JOIN_GUIDE.md` (verified join columns), `FK_COLUMN_MAP.md` (inferred column for every declared FK) and `COLUMNS_*.md`. This file stays table-level.

## v2: hub tables (by number of FKs pointing at them)

| Table | Referenced by | Reading |
|---|---|---|
| `user` | 62 | Everything personal hangs off it. |
| `country` | 13 | |
| `cost_action` | 11 | |
| `participant` | 11 | Every activity subtype with people points here. |
| `activity` | 10 | Supertype for meeting, training_school, grant, dissemination, oersa, honorarium. |
| `expenses_claim_item` | 8 | Claim line subtypes. |
| `country_affiliation` | 6 | |
| `event` | 5 | |
| `activity_group`, `expenses_claim`, `organisation_address`, `specific_grant_agreement`, `vote`, `position` | 4 each | |

## v2: the core chains

### Activity supertype/subtype
```
activity ──< activity_revision, activity_supporting_document
   ▲   (subtype tables share the activity primary key; the FK is subtype.id → activity.id)
   ├── meeting         → activity, event, user ×3
   ├── training_school → activity, event
   ├── grant           → activity, grant_sub_type
   ├── dissemination   → activity, dissemination_category, dissemination_type
   ├── oersa           → activity ×2, oersa_type
   └── honorarium      → activity
activity → activity_group           (activity_group → activity_group (parent), budget_owner, contact_owner)
```
**New vs. my earlier notes:** `honorarium` is an activity type of its own. `cost_action.activity_group_id` is an FK to the Action's own group, and `activity_group.parent_id` is a self-FK: the period groups are children of the Action's group (confirmed, `ag.parent_id = ca.activity_group_id`). **`activity_group.financial_period_id` has no declared FK**, but its values match the financial-period ids (1,915 of 1,915).

### Participants
```
participant → activity, user
participant ──< participant_details (→ bank_account, bank_account_type, country ×3, gender, title)
            ──< participant_attendance, participant_eligibility (→ country_affiliation, participant_eligibility_type),
                participant_reimbursement_change
Per-type participant subtype tables (FK → participant):
   event_participant, grant_participant, dissemination_participant, oersa_participant,
   honorarium_participant, local_organizer_participant
event_participant ──< event_session_participant (→ event_session)   [invitation and per-session attendance]
```
`participant_details` has **three** country FKs: `institution_country_code` (used by KPIs), `account_holder_address_country_code` and `bank_address_country_code` (bank data). Confirmed from the column list.

### Claims
```
expenses_claim → participant, invoice, signature_request
expenses_claim ──< expenses_claim_item (→ currency)
                      ├── flat_rate_…, local_travel_…, long_distance_travel_… (→ country ×2), other_travel_…
                      ├── dissemination_…, oersa_…
                      └── local_organizer_support_… (→ local_organizer_support_category)
expenses_claim ──< expenses_claim_metadatum
                      ├── associated_event_claim_metadatum, local_organizer_support_…_metadatum, review_claim_metadatum
                      └── meeting_session_attendance_metadatum (→ event_session), meeting_travel_date_metadatum
expenses_claim, expenses_claim_item ──< supporting_document (→ file)
```
Query consequence: `expenses_claim.total_amount` is enough for totals per participant. Use `expenses_claim_item` to break down by cost type or currency. `expenses_claim.participant_id` is a one-to-many link in principle (a participant could have several claims), so `COUNT(DISTINCT participant_id)` is safer than `COUNT(*)` for headcounts.

### Events
```
event → country;  event_session → event;  event_budget_forecast → event
meeting → event;  training_school → event
local_organizer_support_grant → event, local_organizer_participant
```

### Grants
```
grant → activity, grant_sub_type → grant_type → grant_type_category
grant_budget → grant_type
grant_holder → cost_action, organisation_address, organisation_bank_account   (grant_holder_authority, _invitation: no FKs)
```
STSM = sub_type 7 → `grant_type` 5 (from `misc_info`). Read `grant_type_category` for the higher grouping.

### Users and affiliations (confirmed)
```
user → professional_affiliation, email, country, region, gender, title, orcid, user (self: merged/duplicate profile)
professional_affiliation → organisation_address, user
organisation_address → organisation, country, region
organisation → organisation_address (primary), affiliation_category, organisation_sector
country → country_affiliation → affiliation_category;  region → country_affiliation
```
**New:** `user` has its own FK to `country` and `region`. That is a personal country, separate from the affiliation chain. **KPIs use the affiliation country**, not this one. Also `organisation` has its own `affiliation_category` FK, so there are two categories: organisation-level and country-level.

### Actions
```
cost_action → cost_action_status, cost_domain, payment_system, activity_group
cost_action ──< cost_action_member_country (→ country_affiliation) ──< management_committee_substitute
            ──< cost_action_leadership_position ──< cost_action_leadership_nomination (→ user ×3)
            ──< cost_action_working_group_application (→ user), cost_action_extension (→ type, user ×2)
            ──< grant_holder, financial_report (→ country_affiliation, user ×6), vote, mcos_application, cig_application, website_opt_out
```
`cost_action_member_country` is the base table for MC membership. The `…_nomination` view in `misc_info` presumably adds the nomination side. **Resolved (probe 1 and 4):** `cost_action_positions` and `cost_action_position_invitations` are views over v1 nominations / nomination requests. They replace `nodeId` parsing for chairs, vice-chairs, coordinators and staff roles, not for WG members or MC delegates (`cost_action_member_country_nomination` covers delegates).

### Finance (v2)
`specific_grant_agreement` is referenced by `budget_code`, `budget_entitlement`, `budget_owner`, `daily_allowance`. `budget_code → position, specific_grant_agreement`. This is the v2 view of the SGA budget, separate from the v1 AGA (`cgs_ActionGrantAgreement`).

### Open Call in v2
`aesa_calendar` (→ user ×2) is referenced by `cig_application` (COST Innovator Grant applications). It is a calendar for those applications; whether it also replaces `sesa_calendar` for the reformed Open Call is not confirmed. `sesa_technical_annex → form_document_owner, user ×2` is the new Technical Annex. `sesa_expert_bibliographical_relevance_import → orcid, user` is the third-party data project. `sesa_expert_general_availability → user`.

## v1: the declared structure

### Instruments and finance (declared)
```
instrument_FinancialPeriod ⇄ instrument_ActionWorkplan   (Workplan → Period, and Period → Workplan ×3)
instrument_ActionWorkplan → instrument_FinancialPeriod, instrument_paymentModalities
instrument_CostInstrument → instrument_ActionWorkplan                (workplanId)
   ├── 1:1 subtypes: instrument_Meeting, TrainingSchool, STSM, ConferenceGrant, Dissemination,
   │                 CostContribution, indirectScientificCosts, secretariat;  gm_CostEvent
cgs_ActionGrantAgreement → instrument_ActionWorkplan, instrument_FinancialPeriod
expenditure_expenditures → instrument_CostInstrument
expenditure_expenditureDetails → expenditure_expenditures
   └── expense-type tables: accommodation, subsistence, carTransportation, taxiTransportation,
       localTransportation, longDistanceTransportation, localOrganiserSupport, ConferenceGrant, STSM,
       traineeGrant, dissemination, other, secretariat, indirectCostExpense, travelForecasts, …
instrument_STSMRequest → instrument_STSMRequestStatus;  instrument_ConferenceGrantRequest → …Status
```
- `instrument_FinancialPeriod → instrument_ActionWorkplan` appears **three times**. This is consistent with columns like `rollingWorkplanId` (seen in `misc_info/grant_types.txt`). So there are two routes from an instrument to its period:
  1. `CostInstrument.workplanId → ActionWorkplan.id → ActionWorkplan.periodId → FinancialPeriod.id`.
  2. `FinancialPeriod.rollingWorkplanId = CostInstrument.workplanId`.

  Existing queries use route 1, except the STSM query in `misc_info`, which uses route 2 with `p.deleted = 0 AND p.grantSystem = 1`. Those filters are worth keeping in mind. Decide which one you need.
- `instrument_Beneficiary` has **no declared FK**, although `expenditure_expenditures.beneficiary_id` joins to it. This is a convention.
- `instrument_FinancialPeriod` has no FK to `cost_action`. `actionId` joins across databases to v2.

### Action reporting (declared)
```
FA:  action_reportFAsections  (hub, 13 children)
       ├── action_reportAdditionalOutputs ──< action_reportOutputs, action_reportProposals, action_reportPublications
       ├── action_reportDeliverablesOutcome, action_reportDissemination(+Exploitation/Meetings/Other/Overall/Website),
       │   action_reportGeneralAssessment, action_reportImpacts ──< action_reportImpactType, action_reportOtherMatters,
       │   action_reportSuccess ──< action_reportSuccessDimensions (→ category_reportSuccessDimensionTypes), action_reportSummary
     action_reportFA ──< action_reportFADocument;  reporting_MFA_FAObjectiveAssessment → action_reportFA, cgs_ActionObjectives
     action_reportDisseminationMeetings → instrument_CostInstrument
PR2: reporting_MFA_PR2 (→ …PR2Status) ──< reporting_MFA_PR2Sections (hub, 12 children) … same shape as FA
PR1: action_reportPR1 — flat, no FKs
```
Spin-off KPIs (publications, proposals, projects) therefore come from **`action_reportFAsections → action_reportAdditionalOutputs → action_reportPublications / action_reportProposals`**. Whether `action_reportFAsections` points at `action_reportFA` is not declared. The query shows `action_reportFAsections.actionId`.

### Everything else in v1 is implicit
- `sesa_*`: proposals, participants, evaluations and review panels join by `proposal_id`, `calendar_id`, `userId` and the like. See `DB_MAP.md` §2E.
- `nomination_nomination`: `nodeId` convention (`CONTEXT.md` rule 1).
- `user_ResearchArea`: joins through user ids. `zzz_*` tables are legacy; do not use them.

## Tables used by queries but missing from the ERDs
- **`ecostdb.user_institution`** is used in 12 query files (mostly `Unsorted/`, pre-2024) but is not in the v1 ERD, which has `zzz_user_institution` instead. It is probably the old name of the table or a compatibility view. Queries from 2023 and earlier that use it may fail or may point at stale data. Do not switch to `zzz_user_institution` (legacy); use `ecost2db.professional_affiliation`.
- **`ecostdb.organisation_organisation`** (1 file) is not in the ERD. The ERD has the legacy `zzz_organisation_Organisation`; use `ecost2db.organisation`.

## Views (confirmed 7 Dec 2026)
22 v2 objects are views (none in v1):
- `contact_owner_user_tags`
- `cost_action_financial_period`
- `cost_action_member_country_nomination`
- `cost_action_position_invitations`
- `cost_action_positions`
- `cost_action_work_plan`
- `country_affiliation_position`
- `grant_holder_authority`
- `grant_holder_authority_invitation`
- `grid_claim`
- `grid_cost_actions`
- `grid_cost_actions_extra_info`
- `grid_cost_actions_selection`
- `grid_e_signature`
- `grid_finance_invoice`
- `grid_statistics_actions`
- `grid_statistics_events`
- `grid_statistics_management_committee`
- `grid_statistics_reimbursements`
- `grid_user_bank_account`
- `grid_user_email`
- `sesa_proposal_expertise_combined`
See `VIEWS.md`.
The no-FK entities that are **not** views are plain tables: `config_data`, `last_seen_statistics`, `login_statistics`, `messenger_messages`, `migration_versions`, `sesa_proposal_expertise_customized`, `cost_action_*` satellites etc.
