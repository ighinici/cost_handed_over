# Open questions and next steps (15 Dec 2026)

This is the one place for what is still unknown. When something is answered, record the answer in `JOIN_GUIDE.md` or `CONTEXT.md`, then delete the item here.
Probe SQL is in `reference/queries/07_schema_probes.sql` (header = status of every probe); drafts and newer probes are in `queries/`.

## 1. Questions for people who know

### Platform developers (e-COST team)
1. `meeting.mc_decision`: what do the codes 1-5 mean (probe 12 showed the values only)?
2. `nomination_nomination`: what do the nodes of `MC_IP_COUNTRY`, `MC_NN_COUNTRY` and `MC_NON_COST_PARTICIPANT` point to?
3. The stored flag `participant_details.is_young_researcher` deviates from `year - birth_year <= 40` for about 5% of boundary rows. Which calculation does the platform use, and on which date?
4. Is there a v2 table or view for **WG members** (and WG leaders), so queries can avoid `ecostdb.nomination_nomination` and `ecostdb.action_workgroup` (CONTEXT rule 35)?
5. What does the v2 table `user_sanction` hold: the sanctions of the rules (levels A and C), which code values, and are exclusions given a start and end date?
6. How is the new limit of 8 concurrent WG memberships (rules v4.0, 1 Nov 2026) enforced or flagged in the platform? Does it apply to existing members?
7. About half of all users, and 42% of active users, have no primary affiliation (counts: FINDINGS.md section 1), and only 7 of them have any `professional_affiliation` row. Are these profiles that never joined an Action, accounts never migrated, or something else? Is there another place that stores their institution? The same holds for 17.8% of people with an active MC delegate or WG member nomination: how can an Action participant have no primary affiliation (older nominations before the rule, profile never completed, merged profiles)?
   - Related (15 Dec): 27 current WG members have an institution only in the legacy institution table, none in `professional_affiliation` (FINDINGS.md section 1, "v2-only variant"). Why were they not migrated?
    Context from a colleague (JOIN_GUIDE section 2, history of the institution data): institutions were only introduced around 2012, and before that only an address was kept in the `user` table, so older accounts may never have had one.
8. Is the MySQL minor version known (only "8.x" is recorded)?
9. In `cost_action_member_country_nomination`: how is the Chair counted? The rules say the elected Chair represents the Action, no longer their country.
10. Why do `user.is_active = 0` users exist among MC delegates and WG members, and should KPIs exclude them? (The developer KPI queries exclude them.)
11. Do `sesa_proposal.statusId` and the status of `action_reportProposals` share the lookup in `misc_info/proposal_statuses.txt`?
12. Which v1 tables are really dead (no writes since the migration)? `SHOW TABLE STATUS` (`Update_time`, row counts) would show it; it needs a database account.
12a. 22,629 users have several affiliation rows and 6,463 of them have rows in different countries (probe 23). How is `primary_professional_affiliation_id` chosen and updated (user's choice, latest row, first row)? Does it follow a job change, so that the KPI country is the current one?
12b. A rule from a colleague says to use the nomination's ISO country when it differs from the user's primary affiliation country (`misc_info/nomination_affiliation_users.txt`). Where is a nomination's own affiliation stored? For MC delegates it is the country in `nodeId`; for WG members, leaders and other positions `nomination_nomination` has no country column. Is there a table that stores the affiliation used at nomination time?
12c. `grant_holder.state` (ASSIGNED, CANDIDATE, NEW, REJECTED): are the last three really not Grant Holders? 25 running Actions (window 1 Nov 2024 - 31 Oct 2026) have two ASSIGNED Grant Holders, 15 of them in different countries: is one a former GH, and which column tells which is current (the table has no dates)?
12d. The developer queries `dev/q_mc_iso_countries.sql` and `dev/q_wg_iso_countries.sql` take the person's country from the affiliation's work address; this agrees with the organisation's primary address for all but 9 users, so it no longer matters. Still open: why does the title say "ISO Countries" (there is no ITC filter)? Is it intended that past SGA columns show today's delegates, that `fp.deleted` and expired WG nominations are not filtered, and that nominations are counted per Action and SGA rather than per person?

### Data and impact colleagues
13. For KPIs over past windows, should MC delegates count only if their nomination was valid during the window (start and end dates) or as currently non-expired? The two developer methods differ on this (FINDINGS.md section 2, 2023-24 benchmark).
14. Is there a history of ITC and NNC status? `country_affiliation.is_itc` is the current list; for past windows, which list applies?
15. Which of the two developer ITC-participation methods is the official reference for published figures (the user's current choice is `_v2`)?

### COST rules owners (Science Officers, governance)
16. Where are the earlier versions of the rules (levels B and C before v4.0, and the daily allowance formula before 1 Nov 2024 and 1 Nov 2025)? Historic reimbursement analysis needs them.
17. What is the full text of the first sanction measure in rules level A article 6 (the PDF extraction truncates it)?
18. Does the level C eligibility table (6.4) equal the level B table? I read only level B.

## 2. Steps to understand the data better

### Queries and drafts waiting to be run (each separately; Claude has no database access)
All probes are answered (07: the last is probe 24, 11 Dec; `queries/`: the deprecated-country probe, 15 Dec). What is waiting:
1. No probe is waiting: the deprecated-country probe was answered on 15 Dec (JOIN_GUIDE section 2). Optional follow-up: the same check for expired nominations, `CNC` nominations and other tables with a country id.
2. **Benchmark windows**: recorded so far: 2023-24 (SGA 1.3), 2024-25 (SGA 2.1) and 2025-26 (SGA 2.2) in FINDINGS.md section 2. Still missing: SGA 1.1 and 1.2. Probe 22 has been run for 2023-24 and 2024-25 (both confirm the v1 / v2 pattern).
3. **Inactive users among delegates and WG members**: how many have `user.is_active = 0`? Supports question 10. (Probe 24 counted all users, not nominated people.) Not written yet.
4. **Concurrent WG memberships**: count people in more than 8 Actions with an active grant period. Needs question 6 answered first, and a decision on the definition. Not written yet.
5. (Done) Work-address versus organisation-address country: they differ for 9 of 289,086 users (FINDINGS.md section 3); no follow-up needed.
6. **Report drafts in `queries/`, all untested** (no result file in `probe_query_results/`, as far as the repo shows):
   - `q_wg_members_current_affiliation.sql` and `q_wg_members_ref_period.sql` (WG members with institution, city, country);
   - `q_wg_members_affiliation_compare.sql` (old versus corrected affiliation logic; it reads the legacy table on purpose);
   - `q_outermost_regions_mc_wg_by_sga.sql` (the region codes were checked against `q_outermost_regions.csv`, the main query itself was not run);
   - `q_gh_countries_running_nov2024_oct2026.sql` (the state probe `gh_state_counts_nov2024_oct2026.csv` exists, the main query has no result file).
7. After the user answers any probe: update `JOIN_GUIDE.md`, remove the item here, and run `python3 -I tools/check_all.py`.

### Data to request into `data/`
The user supplied the lookup and value lists on 15 Dec (`LOOKUP_TABLES.md`). Not there yet:
- frequency tables (value and count) for code columns without a lookup table: `activity` type and state, `expenses_claim` state, participant types and subtypes, grant state, `event_participant.response`;
- row counts and date ranges per table (also answers question 12);
- yearly aggregates by financial year (Actions by status, MC and WG nominations by position, events and participants, claims by state and amount);
- developer ITC benchmark outputs for SGA 1.1 and 1.2 (see item 2 above; state the four window parameters with each result).

### Housekeeping already agreed (single list; the memory note only points here)
1. Wire `check_all.py` to run automatically: a Claude Code `PostToolUse` hook on edits to `reference/`, `tools/`, `README.md` and `queries/`, and a git pre-commit hook.
2. Stale check for the rule PDFs: record each `resources/*.pdf` checksum and make `check_all.py` warn when one changes (rules change every 1 Nov).
3. Source tags in `COST_RULES.md`: section 8 and a few bullets have no article reference.
4. An index for `misc_info/probe_query_results/` (probe, question, population). Partly covered: `check_all.py` checks that probe status in `07_schema_probes.sql` (OPEN/answered in the heading) agrees with the open items here.
5. Run the syntax check over the whole query archive (`elwin/`, `elma/`, `dev/`) once, and list the failures under "Known broken" in `CLAUDE.md`.
6. Pointer in `CONTEXT.md` to the SGA periods in `GLOSSARY.md` (the dates live in the glossary only; an agent writing a window query may not open it).
7. Probes and drafts that the user runs from `queries/` have no status marker like the ones in 07; decide whether `check_all.py` should require a header line `-- STATUS: untested | run <date>`.
