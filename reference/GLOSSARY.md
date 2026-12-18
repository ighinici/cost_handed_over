# Glossary

Sources: `elwin/Handover.docx` (Sept 2026), `misc_info/*`, and codes seen in the queries.
Items marked *(query)* were inferred from query code, not documented. Rules, amounts and eligibility: `COST_RULES.md`.

## Organisation and programme

| Term | Meaning |
|---|---|
| **COST** | European Cooperation in Science and Technology. It funds research networking through Actions. |
| **e-COST** | COST's digital environment. Its database is `ecostdb` (v1) plus `ecost2db` (v2). |
| **v1 / v2** | `ecostdb` (older, partly historic) / `ecost2db` (current). |
| **Action** | A four-year research network, the central object. Table `cost_action`. |
| **Action code** | `CAnnxxx` is the SESA era: nn is the call year, the third digit is the call number in that year, then 01..N. Example: CA25101–CA25180. `XXnnnn` (e.g. MP1201) is the pre-SESA Domain Committee era. A bare letter + number (A10) is the Technical Committee era. `IG` = Innovator Grant (discontinued 2026). `TA`/`TN` = Targeted Network. |
| **SESA** | Submission, Evaluation, Selection and Approval: the Open Call system since 2015. Reformed several times; the latest reform is for oc-2026-1. |
| **Open Call (OC)** | The yearly call for Action proposals. Calls are named `oc-YYYY-n`. Table `sesa_calendar`. |
| **SGA / AGA** | Specific Grant Agreement (COST ↔ EC) / Action Grant Agreement (COST ↔ Action Grant Holder). In the activity data, `activity_group.name` looks like `AGA-CAxxxxx…` *(query)*. |
| **Grant Holder (GH)** | The institution administering an Action's money. v2 `grant_holder`; only `state = 'ASSIGNED'` counts (other states inferred as not a GH; JOIN_GUIDE section 3). |
| **W&BP** | Work and Budget Plan: the Action's yearly plan, run through the AGA. v1 `instrument_ActionWorkplan`. |
| **Grant types** | `grant_sub_type` 1 VNS; 2 VM; 3-4 DCG; 5-6 ITC Conference (old, until 2024-11-01); 7 STSM; 8-9 ITC Conference (new); 10-11 YRI Conference. `grid_statistics_*` miss grant types 6 and 7 (see `VIEWS.md`). |
| **cost_action_status** | 1 Running, 2 New (CSO approved), 3 Complete, 4 Proposed. |
| **Financial year / period** | 1 Nov – 31 Oct; the default "year" for COST and for Action Open Calls (OC). SGA periods follow the same logic (table below). v1 `instrument_FinancialPeriod`; one period = one AGA. A cancelled period is marked `deleted`, never removed: always filter `fp.deleted = 0` (JOIN_GUIDE section 4). |
| **SGA period** | A one-year Specific Grant Agreement period, 1 Nov – 31 Oct (user, 10 Dec): SGA 1.1 = 2021-11-01 to 2022-10-31; 1.2 = 2022-11-01 to 2023-10-31; 1.3 = 2023-11-01 to 2024-10-31; 2.1 = 2024-11-01 to 2025-10-31; 2.2 = 2025-11-01 to 2026-10-31; 3.1 = 2026-11-01 to 2027-10-31; 3.2 = 2027-11-01 to 2028-10-31. SGA 1, 2 and 3 group the periods (1.x, 2.x, 3.x). |
| **FSAC** | Administrative-cost allowance for the Grant Holder, calculated as 15% of incurred spend. It is not stored as an activity. |
| **PAYG / AGA** | Two kinds of financial-period activity groups. **AGA** groups `AGA-<code>-<n>` belong to a financial period (decentralised, `centralized_management = 0`). **PAYG** groups `PAYG-<code>` are for centrally organised events, have no period and `centralized_management = 1`. v1 periods titled `PAYG%` are excluded by existing queries with `title NOT LIKE 'PAYG%'`. |
| **CNC** | COST National Coordinator. Nominates MC members. |
| **CSO / EB** | Committee of Senior Officials / Executive Board (governance). |
| **SC** | Scientific Committee. It used to select proposals; its role is being redefined after the 2026 reform. |

## Positions and membership

| Term | Meaning |
|---|---|
| **MC** | Management Committee: the Action's general assembly. Up to 2 delegates per Full or Cooperating member country. Position `MC_DELEGATE`. |
| **MC Chair / Vice-Chair** | Positions `MC_CHAIR`, `MC_VICECHAIR`. |
| **WG / WGM / WGL** | Working Group / Working Group Member (`WG_MEMBER`, applies directly) / Working Group Leader (`WG_LEADER`). |
| **Core group / mandatory leadership** | MC Chair, MC Vice-Chair, WG Leaders, Grant Awarding Coordinator (`GRANT_AWARDING_COORDINATOR`), Science Communication Coordinator (`ACTION_SCIENCE_COMMUNICATION_MANAGER`). The query archive also includes `STSM_CO`. |
| **Non-mandatory leadership** | Extra positions defined per Action in `cost_action_leadership_position`, with nominations in `cost_action_leadership_nomination`. |
| **nodeId** | The key in `nomination_nomination` whose target depends on the position. See `CONTEXT.md`. |
| **RPM** | Review Panel Member. Position `REVIEW_PANEL_MEMBER`, tables `sesa_ReviewPanel*`. |

## Countries and affiliations

| Term | Meaning |
|---|---|
| **ITC** | Inclusiveness Target Country. `country_affiliation.is_itc = 1`. |
| **Outermost Region** | EU outermost territory of a Member State: Guadeloupe, Martinique, French Guiana (Guyane) and Réunion (France), Canary Islands (Spain), Azores and Madeira (Portugal). Stored as `region` codes `FR91`-`FR94`, `ES70`, `PT20`, `PT30`; people reach them through the work address of their affiliation. Join rule and fill rates: `JOIN_GUIDE.md` section 2 (region of a person), `FINDINGS.md` section 5. |
| **NNC** | Near Neighbour Country. |
| **CCM / CFM / CPM / IPC / NNC** | `affiliation_category_code` values (full list in `JOIN_GUIDE.md` §1, probe 11). CCM and CFM are used as "COST member" filters; CPM, NNC and IPC for the non-COST/partner filter. CFM COST Full Member, CCM COST Cooperating Member, CPM COST Partner Member, NNC Near Neighbour Country, IPC International Partner, ERC European RTD Organisation, EUC EU institutions, IOC International Organisation. `is_cost_country = 1` only for CFM and CCM. |
| **country vs country_affiliation** | `country` is the physical country, keyed by `code`. `country_affiliation` is the COST-membership view of a country, keyed by `id`, and carries the ITC flag. KPIs use `country_affiliation`. |
| **Primary affiliation** | `user.primary_professional_affiliation_id`. It determines a user's country for statistics. |
| **PIC** | Participant Identification Code (Cordis). Links `organisation` to Cordis. |
| **Institutional refactoring** | The 2023 project that moved affiliations from v1 `zzz_user_institution` into v2 `professional_affiliation` / `organisation`. |
| **LEGACY** | `organisation.state = 'LEGACY'`: organisations migrated from the old v1 structure. |
| **Organisation sector codes** | HES higher education; PRC business (the sector query maps it to SME); PUB business (large); REC government; OTH non-profit; ERC/EUC/IOC international organisation *(query: `Query_affiliation_v1_v2.txt`)*. These mappings look odd (PRC/PUB). Verify against `organisation_sector`. |

## Activities and money

| Term | Meaning |
|---|---|
| **Event** | In COST generally, a **meeting or a training school** (the activities organised through Action events, with attendance lists, invitations and travel reimbursement). STSMs, conference grants and virtual grants are **not events**, although they can also be reimbursed or paid (see `COST_RULES.md` sections 5-6). |
| **Instrument** | A type of Action activity or spend: Meeting, Training School, STSM, Conference grant, Virtual grants, OERSA, Dissemination. |
| **STSM** | Short-Term Scientific Mission. In v2 it is a *grant* (`grant.sub_type_id = 7`), not its own table. |
| **VNG / VNS, VMG / VM** | Virtual Networking Grant / Virtual Mobility Grant (`grant.sub_type_id` 1 and 2). |
| **ITC conference grant / YRI conference grant** | `grant.sub_type_id` 8–9 / 10–11 *(query)*. |
| **OERSA** | Other expenses related to scientific activities. v2 `oersa`. |
| **Dissemination** | Dissemination items. v2 `dissemination`. |
| **Centralised / decentralised meeting** | Centralised = organised by COST; decentralised = organised by the Action. `Q_attendance_centralised.txt` and `Q_attendance.txt` *(query)*. |
| **Reimbursed participant** | A participant with an expense claim. Most reporting counts only these. |
| **participation_type** | v2 `participant`: `meeting`, `local_organizer`, `trainer`, `trainee`. |
| **Claim states** | `expenses_claim.state`: `submitted`, `approved`, `paid`. Spend queries typically take all three; the older KPI query takes `paid` only. |
| **typeOfExpenditure = 4** | v1 `expenditure_expenditures` rows that are beneficiary reimbursements *(query)*. |
| **beneficiaryCategory** | v1 codes: 1 meeting participant, 2 STSM, 3 meeting organiser, 4 dissemination, 5 school organiser, 6 trainee, 7 trainer, 10 oersa, 14 conference grantee. |

## Reporting and KPIs

| Term | Meaning |
|---|---|
| **MFA** | Monitoring and Final Assessment of Actions (v1 `action_report*`). |
| **PR1 / PR2** | Periodic Reports at 12 / 24 months. `action_reportPR1`. |
| **FA report** | Final Achievement / Assessment report, source of the spin-off KPIs. `action_reportFA`. |
| **YRI** | Young Researcher and Innovator. **Official definition (user, 7 Dec 2026):** under 40, or turning 40 during the calendar year of reference, irrespective of the query date (someone who turns 40 on 1 June 2026 is a YRI until 31 Dec 2026 included). In SQL: `reference_year − birth_year <= 40`, using the birth **year** only. The platform MC view (`< 40`) is stricter by one year of birth and does not follow this definition. |
| **ECI** | Early Career Investigator (used as the PR1 equivalent of YRI) *(query: PR1 columns)*. |
| **Widening Action** | An Action with at least 13 ITC member countries having an MC delegate. |
| **KPI list** | See the handover, "EB and CSO reporting". Participation of ITCs, leadership, gender, YRI and budget in ITCs are the main ones. |

## Open Call / SESA

| Term | Meaning |
|---|---|
| **Proposal statuses** | `sesa_proposal.statusId`: 1 deleted, 12 not submitted (both = not submitted), 10 successful, 8 unsuccessful. Other lookup: `misc_info/proposal_statuses.txt`. |
| **Participation type** | `sesa_Participant.participationType_id = 1` is the main proposer; `statusId = 5` is an accepted invitation *(query)*. |
| **IER / CER** | Individual / Consensus Evaluation Report (`sesa_Evaluation.type_id` 1 / 2). Type 3 = review-panel review of approved CER, 4 = of non-approved CER. |
| **Green / grey zone** | Always selected / tied for the last places (SC chose among these before 2026). |
| **IEE** | Independent External Expert (evaluator). |
| **Technical Annex** | The proposal text. Not in e-COST up to oc-2025-1; in v2 from oc-2026-1. |
| **7-proposer rule** | A proposal needs at least 7 proposers. The signalling query counts proposals reaching 7. |

## Added from the ERDs (names only; meanings are inferred, not documented)
| Term | Meaning |
|---|---|
| **Honorarium** | An activity type (`honorarium`, `honorarium_participant`) paid to participants. See `Unsorted/HU_honoraria.txt`. |
| **SGA (v2)** | `specific_grant_agreement`, with `budget_code`, `budget_entitlement`, `budget_owner` and `daily_allowance`. |
| **AESA / `aesa_calendar`** | v2 calendar linked to `cig_application`. Probably the reformed-call successor of `sesa_calendar`. Unconfirmed. |
| **CIG** | COST Innovator Grant. `cig_application`. Discontinued in 2026. |
| **MCOS** | `mcos_application`. Application linked to an organisation and an Action. Expansion unknown. |
| **NCI** | `action_NCI*` in v1: non-COST-country participation requests (`action_NCI.NonCOSTcountryId`, `ActionId`, `statusId`; status 10 is counted as approved by `grid_statistics_actions`), with approvals, votes and written procedures. Expansion unknown. |
| **grid_*** | 10 v2 **views** feeding the web grids and statistics (`VIEWS.md`). `grid_statistics_*` are the platform's own statistics. |
| **Participant subtypes** | `event_`, `grant_`, `dissemination_`, `oersa_`, `honorarium_`, `local_organizer_participant`. |
| **Claim item** | A line in `expenses_claim_item`, typed by flat rate, local/long-distance/other travel, dissemination, oersa or local-organiser support. |
| **MFA / PR2** | `reporting_MFA_PR2*` is the Periodic Report 2 tree in v1. |

## Snapshot flags and technical columns (verified column names)
| Term | Meaning |
|---|---|
| **is_itc / isITC** | ITC flag stored on the participation (`participant_details.is_itc`, `instrument_Beneficiary.isITC`, `sesa_Participant.isITC`). A snapshot at the time. |
| **is_eci / isECI** | Early Career Investigator flag (`participant_details.is_eci`, `instrument_Beneficiary.isECI`). |
| **is_young_researcher** | Platform's YRI flag on `participant_details` and `sesa_Participant`, computed at the activity date; it follows the official rule (≤ 40) for about 95% of rows at the boundary (probe 16b), so use the rule on birth year for anything that must be exact. |
| **is_phdstudent / isPhDStudent** | PhD-student flag on the participation. |
| **duplicate_of_id** | `user.duplicate_of_id`: profile merged into another. Exclude from people counts. |
| **centralized_management** | `activity_group.centralized_management`: group of centrally organised activities. |
| **relatedV2ActivityId** | `instrument_CostInstrument.relatedV2ActivityId`: the v2 activity that corresponds to a v1 instrument. |
| **response** | `event_participant.response`: invitation reply (int). Value meanings: read via `00_schema_checks.sql`. |

## Database shorthand
| Term | Meaning |
|---|---|
| **Lookup values** | Names behind status, type, category and domain codes: `LOOKUP_TABLES.md`. |
| **zzz_** | v1 legacy tables, migrated into v2 (`misc_info/migration_of_zzz_tables.txt`). **Not to be used in new queries**; mapping in JOIN_GUIDE "zzz_ tables". |
| **HeidiSQL** | The client used to query the nightly clone. Needs the office network or VPN, about 8:00–19:00 on weekdays. |
| **Grafana** | Dashboards on top of v2 views, with the KPI queries in `dev/queries_kpi_dev`. |

## Position and role codes (from `VIEWS.md`; counts of active nominations on 7 Dec 2026)
| v1 `position` | v2 `position_id` (in `cost_action_positions`) | Meaning |
|---|---|---|
| `MC_DELEGATE` (67,616) | `ROLE_MC_DELEGATE` (in `cost_action_member_country_nomination`) | MC member for a country |
| `MC_SUPPLEANT` (13,601) | none | MC substitute |
| `MC_CHAIR` (1,548) / `MC_VICECHAIR` (1,445) | `ROLE_ACTION_CHAIR` / `ROLE_ACTION_VICECHAIR` | MC chair / vice-chair |
| `MC_CHAIRCANDIDATE` (4) | `ROLE_ACTION_CHAIR_CANDIDATE` | chair candidate |
| `WG_MEMBER` (319,591) / `WG_LEADER` (4,464) | none | working group member / leader (`nodeId` = workgroup) |
| `ACTION_SCIENCE_COMMUNICATION_MANAGER` (668) | same with `ROLE_` | Science Communication Coordinator |
| `GRANT_AWARDING_COORDINATOR` (536) | same with `ROLE_` | Grant Awarding Coordinator |
| `STSM_CO` (250) | `ROLE_STSM_CO` | STSM coordinator |
| `CONFERENCE_GRANT_COORDINATOR` (43), `VIRTUAL_NETWORKING_SUPPORT` (6), `ACTION_PROPOSER` (9) | same with `ROLE_` | other Action-level roles |
| `SO_ACTION` (1,225), `AO_ACTION` (1,373), `FO_ACTION` (493), `SAO_ACTION` (143) | same with `ROLE_` | COST staff on the Action: science officer, administrative officer (shown as administrative officer in `grid_claim`), finance officer, senior administrative officer (the last two inferred from names) |
| `GH_SR` / `GH_MA` / `GH_FR` / `GH_LR` (≈1,100 each) | `grant_holder_authority`, `ROLE_` prefix | Grant Holder representatives: scientific, manager (inferred), finance, legal (by analogy with `financial_report` and the grant agreement columns) |
| `CNC` (42) / `CNC_ASSISTANT` (13) | `country_affiliation_position` | National Coordinator / assistant |
| `MC_IP_COUNTRY` (1,097), `MC_NN_COUNTRY` (753), `MC_NON_COST_PARTICIPANT` (400), `MC_OBSERVER*`, `MC_EC_*`, `MC_INTERNATIONAL_*`, `MC_EURTD_ORGANIZATION` | none | other MC participants, not used by the KPI queries; meaning inferred from names |
| `FA_R` (609) / `PR2_R` (493) | `action_reportFA.id` (FA_R) / `reporting_MFA_PR2.id` (PR2_R), confirmed by probe 20b | rapporteur of an FA / PR2 report |
| `CSO_MEMBER` (24) | `country_affiliation.id` | member of the Committee of Senior Officials for that country |
| `CSO_MEMBER` (24) | none | CSO member |

## Claim workflows (`expenses_claim.workflow`) and states
`claim_simple` (157,734), `claim_3_step` (15,165), `los` (5,931, local organiser support, inferred from the `LOS` query names), `dissemination` (2,878), `oersa` (729). States: `paid`, `new`, `approved`, `submitted`, `los_new`. Activity states: `approved`, `new`, `submitted`, `rejected`, `cancelled`.
