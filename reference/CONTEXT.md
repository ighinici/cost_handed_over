# Context: working with ecostdb and ecost2db

For full detail see `../DB_MAP.md`, `JOIN_GUIDE.md` (verified join columns), `COLUMNS_ecost2db.md` / `COLUMNS_ecostdb.md` (every column), `FK_RELATIONSHIPS.md` + `FK_COLUMN_MAP.md` (declared FKs) and `SCHEMA_INVENTORY.md` (all 402 tables). This is the short orientation.

## Access
- Nightly clone of the production e-COST database, opened in HeidiSQL.
- Office network or VPN only, roughly 8:00–19:00 on weekdays.
- Queries use fully qualified names (`ecostdb.x`, `ecost2db.x`). Both databases sit on the same server, so cross-database joins work.

## Mental model
```
                         ┌───────────────┐
 v1 ecostdb              │  v2 ecost2db  │
                         │               │
 nomination_nomination ──┼─► user ◄──────┼── sesa_Participant / sesa_Evaluation
   (nodeId → action,     │    │          │
    workgroup, country)  │    ▼          │
 action_workgroup ───────┼─► cost_action ◄── sesa_proposedAction (by CODE)
 instrument_FinancialPeriod ► (hub)  ◄──┼── action_reportPR1 / FA
        ▲                │    ▲          │
        └────────────────┼── activity_group ── activity ── participant ── expenses_claim
                         │                      meeting | training_school | grant | dissemination | oersa
                         └───────────────┘
```
- **Who**: `user` and the affiliation chain (v2). No `zzz_*` fallback except the labelled one for lists of people (rule 34).
- **Which Action**: `cost_action` (v2).
- **Role in an Action**: `nomination_nomination` (v1) and the leadership tables (v2).
- **What happened**: activities (v2 now, v1 for history).
- **Money**: `expenses_claim` (v2) and `expenditure_expenditures` (v1 history).
- **Where in time**: `event_session` dates, `instrument_FinancialPeriod` years.
- **Open Call**: `sesa_*` (v1).

## Rules that prevent most errors

1. **`nodeId` depends on `position`** (full table with counts in `VIEWS.md`).
   - `MC_DELEGATE`: `'<action_id>.<country_affiliation_id>'`, so use `SUBSTRING_INDEX(nodeId,'.',1)` for the Action. The second part is the country.
   - `MC_CHAIR`, `MC_VICECHAIR`, `GRANT_AWARDING_COORDINATOR`, `ACTION_SCIENCE_COMMUNICATION_MANAGER`, `STSM_CO`: the Action id.
   - `WG_MEMBER`, `WG_LEADER`: `action_workgroup.id`; join it to get `action_cgs_action_id`.
   - `REVIEW_PANEL_MEMBER`: first part is a country id.
   - Better: use the v2 views. `cost_action_member_country_nomination` gives MC delegates with Action and country split; `cost_action_positions` gives chair, vice-chair, coordinators and staff roles (`ROLE_ACTION_CHAIR`, …). **WG members and leaders have no view**: use `nomination_nomination` + `action_workgroup`.
2. **Filters on nominations**: `expired = 0 AND deleted = 0`. Ignore `activated`: the handover calls it obsolete and the platform's own views do not use it. Some archived queries (`Query_MCmembers`, mandatory leadership) still filter `activated = 1`, so their counts can differ.
3. **Country keys**:
   - Physical country: `country.code`.
   - COST-membership country: `country_affiliation.id`.
   - Bridge: `country.affiliation_id`.
   - v1 `countryId` values are affiliation ids.
4. **User country** comes from `user.primary_professional_affiliation_id` → `professional_affiliation` → `organisation_address` → `country`. About half of all users and 17.8% of nominated people have no primary affiliation (counts: FINDINGS.md section 1), so an inner JOIN on this chain drops them. Use a LEFT JOIN and state how they are treated (excluded or reported as "no affiliation");
   - A lookup via `professional_affiliation.user_id` recovers only 7 of them (JOIN_GUIDE section 2).
   - Do not fall back to `zzz_*` tables in KPIs; for lists of people the labelled priority fallback in JOIN_GUIDE section 2 ("Fallback priority") is allowed.
   - For a nomination, the country of the nomination's own affiliation wins over the primary affiliation's country when they differ (JOIN_GUIDE section 3).
   - Two country chains exist: via the organisation's primary address (developer ITC queries, this rule) and via the affiliation's work address (`dev/q_*_iso_countries.sql`). They differ for only 9 of 289,086 users (FINDINGS.md section 3), so either is fine; say which one a query uses.
5. **Activity data lives in two places.** For multi-year reporting, UNION v1 (`instrument_*`, `expenditure_expenditures`) with v2 (`activity`, `participant`, `expenses_claim`). v2 activities reach their Action through `activity_group.financial_period_id` → `cost_action_financial_period.action_id` (a view on the v1 table), or through the group tree (`ag.parent_id = cost_action.activity_group_id`).
   - **Overlap**: 24,277 of 153,426 v1 instruments point (`relatedV2ActivityId`) to a v2 activity, but only 18,009 pointers resolve.
   - Exclude a v1 instrument from a union only when its v2 twin exists (`NOT EXISTS ... activity a WHERE a.id = ic.relatedV2ActivityId`).
   - Money of a twin pair is not duplicated: the twin's v1 rows are budget lines, rule 31.
6. **Subtype tables share the activity id.** `meeting.id`, `training_school.id`, `grant.id`, `dissemination.id` and `oersa.id` equal `activity.id`. Use LEFT JOINs to them, since each activity is exactly one subtype.
7. **Event dates** need an aggregation: `MIN(start)` and `MAX(end)` over `event_session` grouped by `event_session.event_id` (the `event` table's own key is `id`).
8. **Action selection** (SGA period dates: `GLOSSARY.md` "SGA period", exact rows in `specific_grant_agreement`, `LOOKUP_TABLES.md`): `cost_action.status_id = 1` (Running) is used in the member queries for current Actions. For a past period use `status_id IN (1, 3)` (Running, Complete): `= 1` drops Actions that have since finished. Nomination filters (`expired = 0`) describe the clone date, not the period. Exclude Innovator Grants with `domain_id != 13` in KPI queries.
9. **`participant_details`** is the institution at the time of participation. It is not the current affiliation.
10. **Staff rows**: participants with `institution_name LIKE 'Cost Association'` are COST staff. Exclude them for attendance counts.
11. **Hard-coded lookups**: grant sub-type ids, `beneficiaryCategory` and proposal statuses are written as `CASE` blocks in each query. Check `GLOSSARY.md` and, when in doubt, the lookup tables themselves.
12. **v2 declares FKs, v1 mostly does not, and nothing crosses the two.** In v2 you can trust the FK graph (`FK_RELATIONSHIPS.md`). In v1 and between v1 and v2, joins are convention only (nodeId, `action_number` = code, `actionId`, `userId`).
13. **`ecostdb.user_institution` does not exist in the snapshot.** Older queries in `elwin/queries_elwin/Unsorted/` use it; they are legacy (rule 34). Its migrated successor is `ecost2db.professional_affiliation`.
14. **22 v2 objects are confirmed views** (none in v1): `cost_action_financial_period`, `cost_action_work_plan`, `cost_action_member_country_nomination`, `cost_action_positions`, `cost_action_position_invitations`, `country_affiliation_position`, `grant_holder_authority(_invitation)`, `sesa_proposal_expertise_combined`, `contact_owner_user_tags` and 10 `grid_*`.
    - `VIEWS.md` explains each;
    - `VIEW_DEFINITIONS.md` has the SQL.
    - They read v1 tables directly, so they carry the platform's own logic (positions, financial periods, statistics).
    - Prefer them to re-deriving.
14a. **`cost_action_financial_period` = v1 `instrument_FinancialPeriod`** (same rows and ids), so "v2-only" queries reach the same data; the cross-database join is just hidden in the view. Always exclude cancelled periods with `fp.deleted = 0` (JOIN_GUIDE section 4).
15. **Activity types now include honoraria**, and participant subtypes exist per activity type. A total that ignores `honorarium` will miss it.
16. **Three different "countries" per person/participation**: affiliation country (KPIs), the user's own `country_id`, and the extra country FKs on `participant_details`. State which one you use.
17. **Look every column up; v1 spelling is irregular** (`selectedExpert_id`, `user_user_user_id`, `action_cgs_action_id`). Run `python3 -I tools/check_query.py query.sql` after writing a query.
18. **v2 ids are char (UUID-like) for activities, groups, participants, claims, events; int for users, Actions, organisations.** v1 ids are int.
19. **Participant flags are snapshots** (and YRI is `year − birth_year ≤ 40`, the official definition, rule 32; the platform MC view uses `< 40`). (`participant_details.is_itc/is_eci/is_young_researcher`, `sesa_Participant.isITC/is_young_researcher`). Use them for "at the time" statistics; use `user`/affiliation for "current" statistics. State which one you used.
20. **Count people once**: filter `user.duplicate_of_id IS NULL AND user.is_deleted IS NULL`.
21. **Attendance is per day**: `participant_attendance` has several rows per participant.
22. **Sensitive columns** (bank, passwords, 2FA, phone, VAT) are marked in `COLUMNS_*.md`; do not select them unless the task requires it.
23. **Twelve archived Elwin queries and four more are broken** against the current schema (`user_institution`, `is_attending`). List in `DB_MAP.md` §9. Do not copy from them without running the checker.
24. **Server is MySQL 8.x** (a platform view uses `ROW_NUMBER() OVER`). Window functions, CTEs and `JSON_EXTRACT` are available.
25. **Grant host country is inside `grant.extra_data`** (`$.hostInstitutionCountry` for STSM, `$.conferenceCountry` for conference grants). Never extract the host contact person's name or e-mail that the same json contains.
26. **Value lists** (activity state, claim state/workflow, `cost_action_status`, domains, grant types, sector and affiliation-category codes, position counts) were measured on 7 Dec 2026 and are in `JOIN_GUIDE.md`. Still undocumented by the platform: the exact meaning of `event_participant.response` 1 vs 2 and the `meeting.mc_decision` codes.
27. **Platform filters worth copying**: exclude `activity.state IN ('cancelled','rejected')` when listing events and grants; v2 reimbursements are claims with `state = 'paid'`; use the first session start (`MIN(event_session.start)`) as the year of a meeting or training school.
28. **Cross-check totals against `grid_statistics_*`** (`queries/08_platform_crosschecks.sql`): they are the platform's own numbers.
29. **Group kinds** (probe 18a): `AGA-<code>-<n>` groups carry a financial period (1,915); of the 1,479 period-less groups with `centralized_management = 1`, 444 are `PAYG-<code>` and the rest are named by purpose or year (committees, programmes, honoraria, `Task x.y`) and belong to no Action.
    - A query that reaches the Action only via `financial_period_id` silently drops PAYG activities; use `ag.parent_id = cost_action.activity_group_id` as the second route.
30. **Platform statistics miss grant types 6 and 7** (ITC and YRI conference grants since 2024-11-01): `grid_statistics_events` and `grid_statistics_reimbursements` handle `type_id` 1-5 only. Differences from your own totals from that date are expected.
31. **Money overlap v1/v2**: twin instruments (from 2020; 18,009) have only `typeOfExpenditure = 1, submitted = 0` v1 rows, which are budget lines, not money (probes 14b-14e). Real v1 money is `typeOfExpenditure = 4 AND submitted = 1` (amount `unit_amount * weight`); v1 type 4 + v2 paid claims does not double count. Never sum all v1 expenditure rows. Still exclude twins from v1 *event counts* (`NOT EXISTS` on `relatedV2ActivityId`).
32. **YRI (official definition, confirmed by the user)**: under 40 or turning 40 in the calendar year of reference, whatever the date of the query, i.e. `reference_year − birth_year <= 40` on the birth year (`user.birth_year`, `participant_details.user_birth_year`).
    - The stored flag `participant_details.is_young_researcher` follows it for about 95% of boundary rows (probe 16b).
    - The platform MC view `grid_statistics_management_committee` uses `< 40`, which is not the official rule: when cross-checking against it, expect differences for people born exactly 40 years before the reference year.
    - Choose the reference year explicitly (activity year for participation KPIs, report year for rosters).
33. **STSM**: `instrument_STSM` detail rows end in 2021 and v2 grants (sub_type 7) start in 2021 (probe 19a).
    - From 2022 v1 still holds 279-497 'STSM' instruments a year without STSM detail, without twins, one expenditure type, 5-13 million a year in total (probes 15, 19c, 19d).
    - Probe 19e: they are `typeOfExpenditure = 1, submitted = 0` budget lines with zero payments, not spend.
    - Ignore them for STSM counts and money; after 2021 STSM is v2 (`grant`, sub_type 7) only.
34. **`zzz_*` tables are legacy; never use them in new queries.** Their data was migrated to or converted into v2 tables (mapping in JOIN_GUIDE "zzz_ tables"). Queries that read them are legacy and not to be copied. One exception (user, 15 Dec): lists of people may use `zzz_user_institution` as a labelled priority-2 fallback for the institution (JOIN_GUIDE section 2, "Fallback priority"; one record per person with `ROW_NUMBER`, a `source` column and a `-- zzz-allowed:` comment).
35. **`ecost2db` first, `ecostdb` second.** Use only `ecost2db` whenever that gives the same result quality (user decision, 9 Dec). Use `ecostdb` only where v2 has no equivalent, e.g. `nomination_nomination` for WG members, v1 money and history; say in the delivery why each v1 table is needed. Prefer v2 views that already bridge v1 (`VIEWS.md`) over reading v1 tables directly.
36. **COST rules change on 1 November of most years** (levels A/B/C, summary in `COST_RULES.md`). Caps, daily allowance formula and eligibility differ by rule version, so a past-window result names the version it assumes. Check `COST_RULES.md` before encoding a business rule (e.g. the limit of 8 concurrent WG memberships, new in 2026).

## Where the existing queries live
| Need | File |
|---|---|
| MC, WG, leadership rosters | `elwin/queries_elwin/Query_*.txt` |
| ITC participation KPI | `dev/queries_kpi_dev/q_country_itc_pct_participation_v2.sql` (preferred; `_v1` is a cross-check; benchmarks in FINDINGS.md section 2) |
| All payments, claims, budgets | `Q_all_payments.txt`, `Admin queries/` |
| Participants, v1+v2 | `Unsorted/Query_participation_v1_v2.txt` |
| Attendance | `Q_attendance.txt`, `Q_attendance_centralised.txt` |
| PR1 | `Q_PR1.txt` |
| Open Call | `Unsorted/Q_count_propos_time.txt`, `Q_RPM*.txt`, `Q_deepcheck_*.txt` |
| STSM / grants / non-COST events | `elma/queries_elma/` |

## Not verified
Nothing here was checked against the live database: probes were run by the user on 7 Dec 2026 and their answers are folded into these docs. What is still open: `OPEN_QUESTIONS.md`. Table names, FKs and columns come from the 7 Dec 2026 exports in `schema/`.
