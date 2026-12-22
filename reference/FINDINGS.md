# Findings log: dated results and probe conclusions

The numbers and probe results behind the rules. **Rules and join chains are in `JOIN_GUIDE.md` and `CONTEXT.md`; this file holds the evidence**, so it can grow without making the guide longer. Each entry names its population, date and source file (raw result files are in `misc_info/probe_query_results/` and `queries/results/`; do not copy personal data here). When a result changes a rule, update the rule in `JOIN_GUIDE.md`/`CONTEXT.md` and keep the evidence here.

## 1. Users and affiliation coverage (probes 2d, 9, 21, 23, 24; fallback priority results)

Rules that follow from these results: `JOIN_GUIDE.md` section 2 (primary affiliation chain, no fallback inside v2, fallback priority for lists of people).

- **Users and affiliation coverage.** Counts differ by a few hundred between the 9 and 11 Dec clones (the clone is nightly), so always quote the date. Source files are in `misc_info/probe_query_results/`.

| Population | Count | Date, source |
|---|---|---|
| All users (`ecost2db.user`, unfiltered) | 546,375 | 11 Dec, user's count |
| Counted once (`duplicate_of_id IS NULL AND is_deleted IS NULL`) | 542,686 (542,381 on 9 Dec) | 11 Dec, q24 |
| - active / inactive (`is_active`) | 495,944 / 46,742 | q24 |
| Counted once, **no primary affiliation** | 253,992 = 46.8% (253,970 = 47% on 9 Dec) | q24 |
| - active / inactive | 209,192 (42.2%) / 44,800 (95.8%) | q24 |
| Counted once, with a primary affiliation | 288,694 (288,411 on 9 Dec) | q24, q23 |
| Users with at least one `professional_affiliation` row | 288,701 filtered; 288,790 unfiltered (314,178 rows) | q23; user's count 11 Dec |
| - with 2 or more rows | 22,629 (7.8%), at most 19 rows; 6,463 of them span different countries | q23 |
| People with an active (`expired = 0`, `deleted = 0`) `MC_DELEGATE` or `WG_MEMBER` nomination, counted once | 129,205: 106,145 (82.2%) with a primary affiliation, **23,060 (17.8%) without** | 10 Dec, q21 (does not filter `is_active`) |
| Active, non-deleted users that are duplicates | 1 of 495,945 | 11 Dec, user's count |
| Users without a primary affiliation that have any `professional_affiliation` row | 7 (9 Dec, counted once; again 7 on 11 Dec for active, non-deleted users) | probe 2d; user's count |

  - **All-or-nothing chain** (probe 9 Dec): no user falls in between. No dangling affiliation ids, no affiliation without work address, no address without country. An inner JOIN on the chain therefore silently drops almost half of all users.
  - **Inactive accounts inflate the gap**: they are 18% of the users without a primary affiliation, but 209,192 active users (42%) still have none, and only 7 of them have any affiliation row.

  - **Several rows per user** (probe 23): the table has no flag or date column to rank them (`id, user_id, work_address_id, department, job_position, website`). Every query in the archive and in `reference/queries/` avoids the choice by joining through `user.primary_professional_affiliation_id`, never through `pa.user_id`. This is safe: for all 22,629 multi-row users the primary is one of their own rows, none lacks a primary, and no user's primary points to another user's row. For the 6,463 users spanning countries the KPI country depends on which row is primary (OPEN_QUESTIONS 12a).
  - **Participants**: the gap is much smaller among people with an active nomination (17.8%) than among all users, but not zero. Country KPIs built on the affiliation chain (inner joins, as in the developer ITC queries) drop about one in six WG members and delegates. State the excluded count in each delivery. Probe 21 counts people, not (Action, country) pairs, and does not filter `user.is_active`.
  - **Populations**: always name the population with a user count. The duplicate filter removes almost nothing among active users (1 duplicate); the 3,994 users it and `is_deleted` remove from the 546,375 are mostly deleted accounts.

### Fallback priority for lists of people: results (15 Dec)

- **Finding** (full population: WG members, `WG_MEMBER`, `expired = 0 AND deleted = 0`, Actions with `status_id = 1`, duplicate and deleted users excluded; clone of 15 Dec 2026; files `queries/results/wg_members_current_affiliation_20261215.csv` and `queries/results/wg_members_priority_affiliation_20261215.csv`): 88,025 (Action, person) rows; 27 (0.03%) have no v2 primary affiliation.
  - The fallback fills all 27 (17 countries, none with an empty institution, city or country). The 87,998 other rows are identical in both versions.
  - The earlier comparison (`queries/q_wg_members_affiliation_compare.sql`, run 14 Dec on the clone of that day) found 27 differences against the old `MIN(prio)` logic, all "new blank, old from legacy", and none where the old logic mixed records.
  - The earlier total of 87,671 rows for both old and new queries came from an earlier clone (assumed; not verified).
  - This share is far below the 17.8% in the table above, which covers all active nominations (also `MC_DELEGATE`) and every Action status.
- **v2-only variant does not recover them** (same population, same clone; file `queries/results/wg_members_priority_affiliation_v2_20261215.csv`, query `queries/q_wg_members_priority_affiliation_v2.sql`):
  - Priority 2 was the user's other `professional_affiliation` rows (`pa.user_id`) instead of the legacy table. Result: 88,025 rows, 87,998 `primary` (identical to the other versions), **0 `other_affiliation`**, and the same 27 rows with empty institution, country and `source`.
  - So none of the 27 has any `professional_affiliation` row. Their institution data exists only in `zzz_user_institution`: the migration to `professional_affiliation` did not carry them over (reason unknown, OPEN_QUESTIONS 7). For them the legacy fallback is the only source.
  - Not tried: `participant_details.institution_name` (institution at the time of a participation, CONTEXT rule 9) as a third priority.
  - City is empty in 155 rows of the legacy-fallback file and 182 of the v2-only file (the extra 27 are the blank rows); the 155 are not investigated.

## 2. ITC participation: benchmarks and the v1 / v2 comparison

Method definitions and the decision (`_v2` preferred) are in `JOIN_GUIDE.md` section 2. Benchmark results of the developer queries `dev/queries_kpi_dev/q_country_itc_pct_participation_v1.sql` and `_v2.sql`, and probe 22 (why they differ):

- **Benchmark: % of Actions per ITC country, 1 Nov 2025 - 31 Oct 2026 (SGA 2.2)** (supplied by the user, 9 Dec; known-correct, from `dev/queries_kpi_dev/q_country_itc_pct_participation_v1.sql` and `_v2.sql`). Use it to validate any rewrite or building-block version (`queries/05`, 5b).
  - 25 ITCs returned, values in %: Albania 96.0340, Armenia 49.2918, Bosnia and Herzegovina 86.9688, Bulgaria 79.3201, Croatia 94.6176, Cyprus 77.0538, Czechia 92.0680, Estonia 76.2040, Georgia 51.5581, Greece 97.4504, Hungary 84.9858, Latvia 71.9547, Lithuania 84.7025, Malta 57.2238, Moldova 48.4419, Montenegro 51.5581, North Macedonia 95.1841, Poland 98.0170, Portugal 98.0170, Romania 92.3513, Serbia 100.0000, Slovakia 82.1530, Slovenia 88.3853, Türkiye 99.4334, Ukraine 69.6884.
  - Expected direction (hypothesis, now confirmed by probe 22 below): `_v1` is lower where delegates are inactive or have no primary affiliation (most countries below), and higher where an expired nomination still counts (Bosnia and Herzegovina, Croatia). The `expired` difference matters mostly for past windows, which is why 2025-26 agrees.
  - **Probe 22 result** (10 Dec, `misc_info/probe_query_results/q22_202311-202410_20261210.csv`, full population: every differing pair for 1 Nov 2023 - 31 Oct 2024; produced by probe 22 in `07_schema_probes.sql`): 31 (Action, ITC country) pairs differ, 8 `only_v1` and 23 `only_v2`.
    - All 8 `only_v1` pairs have MC delegate nominations but none current (`expired`/`deleted`), so v1 counts expired or deleted delegates (Bosnia and Herzegovina, Croatia, Cyprus, Estonia, Hungary, Malta x3). All 23 `only_v2` pairs have a current nomination but no delegate who is an active user with a primary affiliation, so v1's inner joins drop them (Bulgaria, Cyprus, Czechia, Estonia, Hungary, Latvia, Lithuania, Malta, Moldova, North Macedonia, Romania, Slovakia).
    - `has_member_country_row = 1` in all 31 rows: the view's member-country requirement explains none of the differences. Not split: inactive user versus no primary affiliation (the flag combines them).
- **Second benchmark, 1 Nov 2023 - 31 Oct 2024 (SGA 1.3)** (user, 9 Dec; denominator probably 325 Actions, inferred from the values being multiples of 1/325; 25 ITCs, %). Pairs are `_v1 / _v2`; where they differ the value is shown as v1 / v2:
  - Same in both: Albania 92.9231, Armenia 39.6923, Georgia 39.6923, Greece 99.0769, Hungary 87.3846, Montenegro 53.2308, Poland 98.7692, Portugal 100.0000, Serbia 98.7692, Slovenia 92.6154, Türkiye 100.0000, Ukraine 64.0000.
  - Different (v1 / v2): Bosnia and Herzegovina 92.0000 / 91.6923, Bulgaria 84.9231 / 85.2308, Croatia 95.6923 / 95.3846, Cyprus 77.8462 / 78.4615, Czechia 91.0769 / 92.0000, Estonia 83.3846 / 83.6923, Latvia 74.7692 / 75.0769, Lithuania 84.0000 / 84.3077, Malta 63.0769 / 63.3846, Moldova 52.9231 / 53.8462, North Macedonia 88.9231 / 89.5385, Romania 97.8462 / 98.1538, Slovakia 80.6154 / 80.9231.
  - Differences are 1-3 Actions per country (1/325 = 0.31 points).
- **Third benchmark, 1 Nov 2024 - 31 Oct 2025 (SGA 2.1)** (user, 15 Dec; files `dev/queries_kpi_dev/country_itc_pct_participation_v1_202411-202510_20261215.csv` and `country_itc_pct_participation_v2_202411-202510_20261215.csv`, the last number is the run date). The window is in the file names (confirmed by the user): `:begin_year` 2024, `:begin_month` 11, `:end_year` 2025, `:end_month` 10. The denominator is 316 Actions (all values are multiples of 1/316 = 0.3165 points); 25 ITCs, %. Pairs are v1 / v2.
  - Same in both (16): Albania 94.3038, Armenia 47.4684, Croatia 95.8861, Czechia 93.3544, Estonia 79.1139, Georgia 49.3671, Lithuania 87.9747, Montenegro 53.7975, Poland 98.4177, Portugal 99.6835, Romania 96.5190, Serbia 99.3671, Slovakia 83.2278, Slovenia 91.7722, Türkiye 100.0000, Ukraine 70.5696.
  - Different (9): Bosnia and Herzegovina 90.5063 / 90.1899, Bulgaria 82.2785 / 82.5949, Cyprus 79.7468 / 80.0633, Greece 98.7342 / 98.4177, Hungary 87.3418 / 87.6582, Latvia 73.7342 / 74.0506, Malta 60.4430 / 60.1266, Moldova 51.5823 / 51.8987, North Macedonia 92.4051 / 93.0380.
  - The differences are 1 Action per country (North Macedonia 2). v1 is higher for Bosnia and Herzegovina, Greece and Malta, v2 for the other six: the same pattern as probe 22 for 2023-24 (v1 counts expired or deleted delegates, v1 misses delegates without an active user and primary affiliation), and probe 22 for this window confirms it (next bullet).
  - **Probe 22 for this window** (15 Dec, `misc_info/probe_query_results/q22_202411-202510_20261215.csv`, full population: every differing (Action, ITC country) pair for 1 Nov 2024 - 31 Oct 2025; `params` 2024, 11, 2025, 10): 14 pairs, 5 `only_v1` and 9 `only_v2`.
    - `only_v1` (all with delegate nominations but none current, so expired or deleted): Bosnia and Herzegovina CA22116, Estonia CA20131, Greece CA24167, Malta CA20135, Malta CA23138.
    - `only_v2` (all with a current nomination but no delegate who is an active user with a primary affiliation): Bulgaria CA21123, Cyprus CA21126, Estonia CA19126, Hungary CA20140, Latvia CA20117, Malta CA20140, Moldova CA21119, North Macedonia CA21161 and CA24127.
    - `has_member_country_row = 1` in all 14 rows, as in 2023-24. The 14 pairs explain all nine differences in the table above exactly (Estonia: one pair each way, so equal; Malta: two `only_v1` against one `only_v2`, so v1 is one Action higher; North Macedonia two `only_v2`, so v2 is two higher).
    - Most pairs recur from 2023-24 (the same Actions), so the cause is stable data: expired delegate nominations and delegates without an active user or primary affiliation. New in 2024-25: Greece CA24167 (`only_v1`) and North Macedonia CA24127 (`only_v2`).

## 3. Developer queries: MC delegates and WG members by country and SGA

The SGA link (`sga_grant_id`) is in `JOIN_GUIDE.md` section 3. Analysis of `dev/q_mc_iso_countries.sql` and `dev/q_wg_iso_countries.sql` (read from the SQL; no results from these queries yet, except the work-address check):

  - **MC**: `cost_action_member_country_nomination` joined to `user` and the primary affiliation chain with inner joins, so users without a primary affiliation are dropped, with no fallback (the fallback priority above is for lists of people, not for counts).
  - **WG**: v1 `action_workgroup` and `nomination_nomination` (`position LIKE 'WG_%'`, `nodeId = action_workgroup.id`, no cast), same affiliation chain.
  - **Country** = `organisation_address.country_code` of the affiliation's **work address** (`pa.work_address_id`), joined to `country` (and to the current `country_affiliation` through `country.affiliation_id`). The developer ITC queries and CONTEXT rule 4 use the country of the **organisation's primary address** instead. The two agree for practically everyone: see the result below.
  - **Result: work-address country versus organisation-primary-address country** (run after the draft was written on 15 Dec; the clone date is not stated; full population: `duplicate_of_id IS NULL AND is_deleted IS NULL` with a complete chain; files `queries/results/work_vs_org_primary_address_country_a.csv` and `_b.csv`, query `queries/q_work_vs_org_primary_address_country.sql`):
    - 289,086 users have a complete chain; the two countries differ for **9** (0.003%), and none has a missing country. So the choice between the two chains does not matter for country KPIs.
    - The nine are overseas territories or cross-border sites: work address FR with organisation address CH (4 users), GI with GB (2), and one each of GF, TF and PF with FR. Country codes are ISO alpha-2.
    - For outermost-region analyses (`queries/q_outermost_regions_mc_wg_by_sga.sql`) the region comes from the work address, which is why it is kept there.
  - **Counting**: `SUM(IF(sga = …, 1, 0))` counts nomination rows: a person in two Actions counts twice, in two SGAs once per SGA, and an Action with several financial periods in one SGA would count each nomination once per period (not checked whether that happens).
  - **Not applied** (differences from our conventions, listed as facts; they may be deliberate): no `fp.deleted = 0` (JOIN_GUIDE section 4), no `user.is_active` or Innovator Grant (`domain_id = 13`) filter, no date test of the nomination against the SGA (current delegates are attributed to every SGA of the Action, so past SGA columns show today's delegates; see OPEN_QUESTIONS 13), and in the WG query no `expired = 0 AND deleted = 0` on the nomination (CONTEXT rule 2) and `WG_%` takes every WG position, not only `WG_MEMBER`.
  - **Result shape**: both joins to the per-country subquery are inner joins, so countries with no participation in any SGA do not appear. The WG query reuses the alias `mc_participation`. The title says "ISO Countries" but there is no `is_itc` filter: all countries with a participation row appear (meaning of "ISO" not documented; OPEN_QUESTIONS 12d).
  - Counts from these queries will not equal ours for WG members (we use `WG_MEMBER`, `expired = 0 AND deleted = 0`, `status_id = 1`).

## 4. `nodeId` formats by position (probes 6 and 7 of the outermost-regions drafts, 18 Dec 2026)

Rules that follow: `JOIN_GUIDE.md` section 3 (guarded cast, position list). Source files: `queries/results/q_outermost_regions_probes_6_20261218.csv` and `_7_20261218.csv` (statements 6 and 7 of `queries/q_outermost_regions_probes.sql`; clone of 18 Dec).

- **Probe 6** (all `nomination_nomination` rows, deleted included; lists positions whose `nodeId` is not `n` or `n.n`, or is UUID-like):
  - `MC_OBSERVER_SPECIFIC_ORGANISATION`: 28 of 28 UUID-like. This explains the "Truncated incorrect INTEGER value: '<uuid>'" warning of the `LIKE 'MC%'` query version.
  - `MC_CHAIR` (1,699) and `MC_VICECHAIR` (1,672): essentially none is `n` or `n.n`, so they carry a non-numeric suffix after the period (consistent with `'<action_id>._'` in `VIEWS.md`).
  - Few odd rows: `MC_DELEGATE` 7 of 72,783, `MC_SUPPLEANT` 4 of 21,661, `MC_NON_COST_PARTICIPANT` 9 of 435; `PRCM` 3 and `PRCA` 1 (neither numeric nor UUID).
- **Probe 7** (non-deleted rows, `MC_` and `WG_` positions; numeric = digits followed by a dot or the end; first run with the stricter `n` / `n.n` pattern showed chairs as 0, the rerun at 11:54 on 18 Dec is the one recorded here):
  - First part is an existing Action id for every numeric row of `MC_DELEGATE` (70,675), `MC_SUPPLEANT` (21,148), `MC_CHAIRCANDIDATE` (755), `MC_IP_COUNTRY` (1,455), `MC_NN_COUNTRY` (1,182), `MC_NON_COST_PARTICIPANT` (409), `MC_EC_AGENCY` (53), `MC_INTERNATIONAL_ORGANIZATION` (56), `MC_EURTD_ORGANIZATION` (22), `MC_EC_PARTICIPANT` (4), `MC_INTERNATIONAL_BODY_PARTICIPANT` (3), `MC_OBSERVER` (1).
  - `MC_OBSERVER_PARTNER_MEMBER` (37): numeric, but none matches an Action.
  - `WG_MEMBER` (368,990) and `WG_LEADER` (5,293): the whole `nodeId` matches an `action_workgroup.id` in every row (deleted workgroups not filtered in the probe).
  - Rerun with the corrected pattern: `MC_CHAIR` 1,675 of 1,675 and `MC_VICECHAIR` 1,642 of 1,642 match an Action id (first part before the dot). All other figures are unchanged.

## 5. Region of a person: outermost regions (statements 1-5 of `queries/q_outermost_regions_probes.sql`, Dec 2026)

Rules that follow: `JOIN_GUIDE.md` section 2 (region of a person). Population of the fill-rate and postal probes: people with a non-deleted `WG_MEMBER` nomination overlapping the SGA 1.2 window (2022-11-01 to 2023-10-31), Action ongoing then, not an Innovator Grant, non-duplicate and non-deleted user with a primary affiliation, work address in ES, PT or FR. Results marked "pasted" were given in the conversation, not as a file.

- **`ecost2db.region`** (`code`, `name`, `level`, `country_affiliation_id`; file `misc_info/probe_query_results/q_outermost_regions.csv`): NUTS 2016-style codes. Outermost regions at level 2: `FR91` Guadeloupe, `FR92` Martinique, `FR93` Guyane, `FR94` Réunion (all `country_affiliation_id` 19), `ES70` Canarias (15), `PT20` Azores (42), `PT30` Madeira (42). Level-1 rows also exist (`ES7`, `PT3`). **No Mayotte** (a search on `FRY%` and on the name returned nothing).
- **Affiliation coverage in the SGA 1.2 window** (pasted; all countries): of 42,433 WG members, 37,571 have a primary affiliation, 4,840 (11.4%) have none, 22 are missing, deleted or duplicates.
- **`region_id` fill rate** (pasted): people / with `organisation_address.region_id` / with `user.region_code`: ES 3,121 / 1,402 / 834; FR 1,674 / 682 / 384; PT 1,936 / 1,158 / 603. So a region count from `region_id` alone is a lower bound (about 45% ES, 41% FR, 60% PT complete).
- **Postal codes of the people without `region_id`** (file `q_outermost_country_postal_code.csv`): matching an outermost region: Canary Islands 26, Azores 8, Madeira 1, Réunion 2, Guadeloupe 2. Not usable: no postal code (ES 264, FR 54, PT 44), unexpected format (ES 114, FR 39, PT 146). The other 1,315 (ES), 895 (FR) and 579 (PT) are mainland.
- **Portuguese postal formats** (pasted): of the 146 unexpected ones, 87 are `9999 999` (no hyphen, mainland), about 35 have a city appended; only 1 starts with 90-99. No format fix is worth it.
- **Query results 18 Dec** (`queries/results/q_outermost_regions_mc_wg_by_sga_0_20261218.csv` and `_1_`, personal data free): the postal fallback adds exactly what the probe predicted (SGA 1.2 WG: Canary Islands 14 to 40, Azores 1 to 10, Madeira 5 to 6, Réunion 2 to 4, Guadeloupe 0 to 2). Counts by `region_id` plus postal code are still below an older table the user supplied (source query lost): Madeira WG in SGA 1.3 is 9 against 25, Canary Islands WG in SGA 1.2 is 40 against 70. The older table cannot be reproduced; it probably took the region from another source (institution at nomination time).
- **Canary Islands MC delegates look unstable** (11, 4, 3, 2, 6 for SGA 1.1 to 2.2 with the fallback; the older table has a flat 5). Which `MC_` position causes the SGA 1.1 value has not been checked.

## 6. Open Call to Action start dates (probe 1 of `queries/q_oc_mc_wg_start_vs_1year_probes.sql`, 22 Dec 2026)

Full population (all non-deleted proposals of OC 2024 and later whose proposed-Action code exists in `cost_action`, Innovator Grants excluded); file `misc_info/probe_query_results/q_oc_mc_wg_start_vs_1year_probe1_20261222.csv`, grouped counts only. Link used: Action to Open Call, `JOIN_GUIDE.md` section 6.
- **OC-2024-1**: 70 Actions, all with `start_date`, started 2025-09-19 to 2025-10-31, all past their first anniversary.
- **OC-2025-1**: 80 Actions, all with `start_date`, started 2026-09-08 to 2026-10-30; the first anniversary is 2027-09-08, so no 1-year figure exists before then.
- So all Actions of an OC start within about six weeks of each other, in September-October of the year after the OC's name (the collection closes in October of the OC year, so about 11 months later). The 1-year figure of an OC therefore exists from about September-October two years after the OC year. Use `cost_action.start_date`, not `sesa_calendar` dates, for any such logic.
- **MC + WG members per Action at start and after 1 year, per OC** (query `queries/q_oc_mc_wg_start_vs_1year.sql`, run 22 Dec 2026, OC 2022-1 to 2025-1; file `misc_info/probe_query_results/q_oc_mc_wg_start_vs_1year_oc2022on_20261222.csv`; all `MC_`/`WG_` nominations with `deleted = 0`, valid on the date by `startDate`/`endDate`, Innovator Grants excluded). Average people / nominations at start, then after 1 year (Actions counted): OC-2022-1 40.4 / 41.8 then 247.0 / 569.0 (70); OC-2023-1 38.6 / 40.1 then 256.4 / 587.9 (60); OC-2024-1 37.8 / 39.2 then 287.6 / 719.1 (70); OC-2025-1 45.1 / 46.1 then none (0 of 80 past 1 year). Nominations are about 2.3 per person after a year because each WG membership is a separate nomination (one per workgroup).

## 7. WG members and activities per SGA (queries `queries/q_sga_wg_members.sql` and `queries/q_sga_activities.sql`, run 22 Dec 2026)

Files `queries/results/q_sga_wg_members.csv` and `q_sga_activities.csv` (grouped counts, no personal data). Full population, FP9-SGA1.1 to 2.2.
- **WG members** (`WG_MEMBER`, `deleted = 0`, nomination and Action overlapping the SGA period, Action status 1 or 3, no Innovator Grants, duplicates and deleted users excluded): people / nominations / Actions with members: SGA 1.1 28,247 / 86,202 / 241; 1.2 42,411 / 114,130 / 299; 1.3 50,764 / 141,656 / 284; 2.1 59,315 / 174,252 / 270; 2.2 72,393 / 226,160 / 313. The SGA 1.2 value equals the 42,433 of section 4 minus its 22 missing, deleted or duplicate users, so both methods agree.
- **Activities** (v2 only, through the AGA group and `fp.sga_grant_id`, `fp.deleted = 0`, not cancelled or rejected, no honoraria, no Innovator Grants; PAYG groups not counted): approved / not cancelled: SGA 1.1 3,896 / 4,525; 1.2 6,125 / 7,078; 1.3 6,914 / 8,138; 2.1 6,835 / 8,970; 2.2 8,591 / 11,961. Approved by type (meetings, training schools, grants, dissemination, OERSA): 1.1 1,253 / 240 / 2,403 / 0 / 0; 1.2 1,573 / 277 / 3,579 / 696 / 0; 1.3 1,723 / 281 / 3,998 / 649 / 263; 2.1 1,583 / 279 / 4,107 / 646 / 220; 2.2 1,907 / 307 / 5,356 / 797 / 224. The types add up to the approved total in every SGA.
- **Open, not verified**: SGA 1.1 and 1.2 meetings, dissemination and OERSA are probably low, because v2 holds only the activities with a v2 twin (about 60% of meetings in 2021-2022, section 9 of `JOIN_GUIDE.md`) and the v1-only ones are not read. A v1 + v2 union (rule 5, `NOT EXISTS` on `relatedV2ActivityId`) would show the gap. The 2.2 gap between approved and not cancelled (3,370) is pending activities (`submitted`, `new`).
