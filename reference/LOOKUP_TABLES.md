# Lookup tables: the names behind the codes

Source: CSV exports in `data/` (user, 15 Dec 2026, from the nightly clone; file `data/<db>.<table>.csv`). These tables hold no personal data. Values below were read from the files; the CSVs are the source of truth, so re-export and re-read them when the platform changes. Which codes occur how often is **not** in these files (no frequency tables yet; see `OPEN_QUESTIONS.md` section 2).

## Countries and affiliation categories
- `country_affiliation` (192 rows; `data/ecost2db.country_affiliation.csv`): the COST-membership "country" used by KPIs.
  - Columns: `id, name, code (ISO alpha-2), iso_code (numeric ISO 3166 code stored as text, e.g. "40" Austria), national_website, gdpr_compliance, is_itc, deprecated, under_sanction, affiliation_category_code`.
  - Categories (`affiliation_category`): CFM COST Full Member (order 1, 42 rows), CCM COST Cooperating Member (2: Israel), CPM COST Partner Member (3: South Africa), NNC Near Neighbour Country (4, 19 rows), IPC International Partner (5, 124 rows), ERC European RTD Organisation (6), EUC EU Institutions, Bodies, Offices and Agencies (7, 3 rows), IOC International Organisation (8). `is_cost_country = 1` only for CFM and CCM.
  - **`is_itc = 1` for exactly 25 rows**, all CFM: Albania, Armenia, Bosnia and Herzegovina, Bulgaria, Croatia, Cyprus, Czechia, Estonia, Georgia, Greece, Hungary, Latvia, Lithuania, Malta, Moldova, Montenegro, North Macedonia, Poland, Portugal, Romania, Serbia, Slovakia, Slovenia, Türkiye, Ukraine. This matches the 25 countries of the developer ITC benchmark.
  - **Five countries have two rows**: an old deprecated one and a current one (old id / current id): Armenia 2 / 191, Ukraine 50 / 189, Albania 64 / 179, Georgia 74 / 190 (the old rows are NNC, not ITC; the current ones are CFM and ITC), and India 27 / 106 (both IPC). `country.affiliation_id` points to the current id. Group by the current id or by `code`, never by name alone, and see JOIN_GUIDE section 2 for the check: no member-country row or current MC delegate nomination uses an old id (only Yugoslavia, id 181, has 56 historic member-country rows).
  - `deprecated = 1` for 22 rows: the five old rows above plus Serbia and Montenegro, China - Taiwan, Republic of Moldova (the current row is "Moldova", id 182), Islamic Republic of Iran, Guernsey, Jersey, French Polynesia, Faeroe Islands, Gibraltar, New Caledonia, Aruba, Yugoslavia and the old European institution rows (127, 128, 129, 139, 140).
  - `under_sanction = 1`: Russian Federation, Belarus (see `COST_RULES.md` sanctions).
- `country` (252 rows): `code` (ISO alpha-2), `name`, `iban_type`, `affiliation_id` (bridge to `country_affiliation.id`). 55 countries and territories have no `affiliation_id` (for example Belize, Fiji, Haiti, North Korea, Western Sahara): they cannot be placed in a COST category.
- `region` (456 rows): NUTS regions, `code, name, level (1 = 119 rows, 2 = 337 rows), country_affiliation_id` (35 countries).
- `organisation_sector` (organisation type of an institution; `is_specific_organisation = 1` for the single-institution sectors): ERC European RTD organisation, EUC EU institutions, bodies, offices and agencies, HES Higher education, research-performing and associated organisations, IOC International organisation, OTH Non-for profit organisation or association, PRC Business enterprise (SME), PUB Business enterprise (large), REC Governmental organisation or agency.

## Actions
- `cost_action_status`: 4 Proposed (list order 1), 2 New (= CSO approved, 2), 1 Running (4), 3 Complete (5).
- `cost_domain`: 1 BMBS, 2 FA, 3 FPS, 4 MPNS, 5 CMST, 6 ESSEM, 7 ICT, 8 TUD, 9 ISCH, 10 TDP (Trans-Domain Proposal), 11 TN (Targeted Networks), 12 CA (COST Action), **13 CIG (COST Innovators Grant)**. Full names in `data/ecost2db.cost_domain.csv`.
- `cost_action_extension_type`: 1 COST Action extensions (up to six months beyond the end date, by the Executive Board or the Director; request at the latest six months before the end date), 2 COST Innovation Grant.
- `specific_grant_agreement` (22 rows, one per grant agreement or period). Dates are exact; the FP9 rows match the SGA periods in `GLOSSARY.md`:
  - FP9-SGA1.1 id 17 (2021-11-01 to 2022-10-31), 1.2 id 18, 1.3 id 19, 2.1 id 20 (2024-11-01 to 2025-10-31), 2.2 id 21 (2025-11-01 to 2026-10-31), 3.1 id 22 (2026-11-01 to 2027-10-31). There is no FP9-SGA3.2 row (2027-11-01 to 2028-10-31) yet; the old `SGA3.2` row (id 16) is the 2020-2021 period.
  - `financial_reporting_period_max_days` is 60 for ids 1-12, 45 from SGA2.3 (id 13) on.
  - `budget_per_near_neighbour_country`: 860 (ids 8-16), 1,500 (ids 17-19), 2,000 (ids 20-22). `default_budget_for_first_period`: 125,000 (ids 17-19), 130,000 (ids 20-21), 140,000 (id 22). `default_budget_for_cost_innovators_grant`: 125,000 from id 16, 0 for id 22. `default_daily_allowance`: 210 (ids 15-16), 222 (ids 17-19), 236 (ids 20-21), 248 (id 22). Units are presumably EUR (not stated).
  - Older rows (ids 1-14) cover 1955-2019 (EC, ESF, FP1-FP7, SGA1-SGA2.4 with 1 May starts).

## People and positions
- `position` (68 roles, `description` empty) and `position_group` (19 groups, with a parent tree). Role ids are `ROLE_*` strings.
  - Groups: COST Action (`ROLE_GROUP_COST_ACTION`: chair candidate and proposer; its child `ROLE_GROUP_GRANT_HOLDER` holds `ROLE_GH_FR`, `ROLE_GH_LR`, `ROLE_GH_MA`, `ROLE_GH_SR`), Committee of Senior Officials, Science Committee, COST staff (science administration, science operations, policy and communications, human resources, information systems, finance, legal, director) and externals (open call, SOP). The mapping of v1 nomination positions to these roles is in the view `cost_action_positions` (`VIEWS.md`).
- `participant_eligibility_type` (the categories behind reimbursement eligibility; `deprecated = 1` for COST_ACTION_CHAIR, INVITED_SPEAKER, MC_SUPPLEANT): ACTION_PARTICIPANT, COST_ACTION_CHAIR, COST_ADMINISTRATIVE_OFFICER, COST_OVERRIDE, COST_SCIENCE_OFFICER, DEFAULT (n/a), FULL_OR_COOPERATING_MEMBER, INVITED_SPEAKER, MC_DELEGATE, MC_EC_AGENCY, MC_EURTD_ORGANIZATION, MC_INTERNATIONAL_ORGANIZATION, MC_IP_COUNTRY, MC_NN_COUNTRY, MC_SUPPLEANT, PARTNER_MEMBER, PENDING_REGISTRATION, WG_LEADER. These follow the affiliation categories above and the access matrix in `COST_RULES.md` section 3.

## Grants (v2)
- `grant_type_category`: 1 Mobility of researchers and innovators, 2 Presentations at conferences organised by third parties, 3 Virtual Networking Support.
- `grant_type` (short name, category, `is_conference`, `enforced_at`, `discontinued_at`):

| id | Name | Short | Category | Conference | Enforced | Discontinued |
|---|---|---|---|---|---|---|
| 1 | Virtual Networking Support | VNS | 3 | 0 | 2020-05-01 | |
| 2 | Virtual Mobility | VM | 1 | 0 | 2020-05-01 | |
| 3 | Dissemination Conference | DCG | 2 | 1 | 2021-11-01 | |
| 4 | ITC Conference | ITCYRIG | 2 | 1 | 2021-11-01 | 2024-11-01 |
| 5 | Short-Term Scientific Mission | STSM | 1 | 0 | 2021-11-01 | |
| 6 | Inclusiveness Target Countries Conference | ITCG | 2 | 1 | 2024-11-01 | |
| 7 | Young Researcher and Innovator Conference | YRIG | 2 | 1 | 2024-11-01 | |

  - `max_count` is 1 for VNS and empty for the others; `dates_customisable = 1` for all but VNS.
  - ITC Conference (4) was replaced by ITCG (6) and YRIG (7) on 2024-11-01. This matches `COST_RULES.md` (YRI conference grants introduced 1 Nov 2024).
- `grant_sub_type(id, type_id, name, max_amount)`: the caps per grant type and format, all as in `COST_RULES.md` section 6: VNS online 4,000; VM online 1,500; Dissemination Conference face to face 2,500 and online 500; ITC Conference face to face 2,000 and online 500; STSM face to face 4,000; ITCG and YRIG face to face 2,500 and online 500. (The file name is `ecost2db.grant_sub_type..csv`, with a double dot.) Description and document lists of each type are in `data/ecost2db.grant_type.csv`; the older notes are in `misc_info/grant_types.txt`.

## v1 value lists (`ecostdb`)
- `instrument_CostInstrumentType` (ids 4, 5 and 7 do not exist): 1 MEETING, 2 STSM, 3 TRAINING SCHOOL, 6 DISSEMINATION, 8 OERSA, 9 SECRETARIAT, 10 CONFERENCE_GRANT, 11 VIRTUAL_NETWORKING_TOOL.
- `instrument_MeetingType` (acronym): 1 Management Committee Meeting (MC), 2 Core Group Meeting (CG), 3 Working Group Meeting (WG), 4 Workshops/Conferences (WC), 5 Other COST relevant meeting (OC), 6 Final meeting (FM), 7 Dissemination Meeting (DM, sends one MC member to an external conference).
- `instrument_STSMCategory`: 1 leadership skills (1-3 days, mentoring required), 2 ECI (91-180 days, applicant must be an early career investigator), 3 the same as 1 but `deleted = 1`.
- `instrument_STSMRequestStatus` and `instrument_ConferenceGrantRequestStatus` share one flow: 1 Draft, 2 (STSM) or 3 (conference) Empty, not used (`deleted = 1`), Submitted, Pre-approved (by the Coordinator or MC Chair), Imported (activated by the Grant Holder), Pending upload of the scientific report (conference: or certificate of attendance), Report pending approval, Report approved. STSM ids: 1, 3, 4, 5, 6, 7, 8 are in use; conference ids: 1, 2, 4, 5, 6, 7, 8.
- `instrument_FinancialPeriodStatus` (15 values, `listOrder` differs from the id): 1 AGA Budget Allocation, 2 Budget not validated, 3 pending HoSO validation, 4 pending Finance validation, 5 pending HoFCA validation, 6 **Budget approved by COST**, 7 Budget rejected, 8 WBP under processing, 9 Request amendment, 10 Amendment Request agreed by SO, 11 refused by SO, 12 Amendment under processing, 13 **Active** (the Grant Period is activated and the Grant Holder can start activity), 14 Amendment Request sent for revision by SO, 15 AGA Terminated.
- `instrument_ActionWorkplanStatus` (30 values, work and budget plan workflow): 29 Budget Allocation (first), 1 WBP Draft, 2 Submitted, 3-14 the SO, HoSO, Finance and HoFCA validation steps (pending, validated, rejected), 15 Returned to Chair for redrafting, 16 WBP COST Approved, 17-19 MC vote (pending, approved, rejected), 20 Generated, 21 Checked and released by AO, 22 Returned to AO, 23 Under revision, 24 Validated Finance, 25 Approved COST, 30 Pending Manual Signature, 26 Signed GH, 27 Signed COST, 28 AGA Terminated. Order of the workflow is `listOrder`, not the id.
- `nomination_nrequestType`: 1 NOMINATION, 2 INVITATION, 3 OTHER PARTICIPANTS, 4 GH, 5 AGH.
- `sesa_calendar` (16 Open Call rounds, `reference_prefix` `OC-<year>-<batch>`, 2015 to 2027; the file also holds the full evaluation timetable). `oc_threshold` is 45 for 2015-2018 round 1, 34 for 2018 round 2 to 2024, 3 from 2025 (meaning not documented). Collection windows: one batch per year from 2019 (2018 had two); since 2025 the collection opens in summer or autumn and closes in late October (2025: 12 Nov 2024 - 21 Oct 2025; 2026: 31 Jul - 28 Oct 2026), CSO approval the following May.
