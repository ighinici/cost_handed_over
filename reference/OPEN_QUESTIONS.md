# Open questions and next steps (10 Dec 2026)

This is the one place for what is still unknown. When something is answered, record the answer in `JOIN_GUIDE.md` or `CONTEXT.md`, then delete the item here.
Probe SQL is in `queries/07_schema_probes.sql` (header = status of every probe).

## 1. Questions for people who know

### Platform developers (e-COST team)
1. `meeting.mc_decision`: what do the codes 1-5 mean (probe 12 showed the values only)?
2. `nomination_nomination`: what do the nodes of `MC_IP_COUNTRY`, `MC_NN_COUNTRY` and `MC_NON_COST_PARTICIPANT` point to?
3. The stored flag `participant_details.is_young_researcher` deviates from `year - birth_year <= 40` for about 5% of boundary rows. Which calculation does the platform use, and on which date?
4. Is there a v2 table or view for **WG members** (and WG leaders), so queries can avoid `ecostdb.nomination_nomination` and `ecostdb.action_workgroup` (CONTEXT rule 35)?
5. What does the v2 table `user_sanction` hold: the sanctions of the rules (levels A and C), which code values, and are exclusions given a start and end date?
6. How is the new limit of 8 concurrent WG memberships (rules v4.0, 1 Nov 2026) enforced or flagged in the platform? Does it apply to existing members?
7. 47% of users (253,970 of 542,381) have no primary affiliation, and only 7 of them have any `professional_affiliation` row. Are these profiles that never joined an Action, accounts never migrated, or something else? Is there another place that stores their institution?
8. Is the MySQL minor version known (only "8.x" is recorded)?
9. In `cost_action_member_country_nomination`: how is the Chair counted? The rules say the elected Chair represents the Action, no longer their country.
10. Why do `user.is_active = 0` users exist among MC delegates and WG members, and should KPIs exclude them? (The developer KPI queries exclude them.)
11. Do `sesa_proposal.statusId` and the status of `action_reportProposals` share the lookup in `misc_info/proposal_statuses.txt`?
12. Which v1 tables are really dead (no writes since the migration)? `SHOW TABLE STATUS` (`Update_time`, row counts) would show it; it needs a database account.

### Data and impact colleagues
13. For KPIs over past windows, should MC delegates count only if their nomination was valid during the window (start and end dates) or as currently non-expired? The two developer methods differ on this (JOIN_GUIDE section 2, 2023-24 benchmark).
14. Is there a history of ITC and NNC status? `country_affiliation.is_itc` is the current list; for past windows, which list applies?
15. Which of the two developer ITC-participation methods is the official reference for published figures (the user's current choice is `_v2`)?

### COST rules owners (Science Officers, governance)
16. Where are the earlier versions of the rules (levels B and C before v4.0, and the daily allowance formula before 1 Nov 2024 and 1 Nov 2025)? Historic reimbursement analysis needs them.
17. What is the full text of the first sanction measure in rules level A article 6 (the PDF extraction truncates it)?
18. Does the level C eligibility table (6.4) equal the level B table? I read only level B.

## 2. Steps to understand the data better

### Installations (see the venv plan)
1. A project `.venv` (uv + mise) with `sqlglot` (SQL parsing for `tools/check_query.py`), `pymupdf` or `pdfplumber` (PDF tables) and optionally `pandas` (compare query results with benchmarks).
2. Poppler is installed (9 Dec). After the venv exists, tell Claude the interpreter path so `CLAUDE.md` and the tools can be updated.

### Queries to run (each separately; Claude has no database access)
1. **Probe 21** (end of `queries/07_schema_probes.sql`): do people with an MC delegate or WG member nomination have a primary affiliation? This tests whether the 47% gap is mostly profiles that never joined an Action.
2. **Method difference 2023-24**: list the (Action, ITC country) pairs counted by `_v1` but not `_v2`, and the reverse, with the reason (user inactive, no primary affiliation, expired nomination, no member-country row). Claude can write it on request; it explains the 13 differing countries.
3. **Another benchmark window** (for example 1 Nov 2024 - 31 Oct 2025): run both developer queries and add the result to `JOIN_GUIDE.md` section 2.
4. **Concurrent WG memberships**: count people in more than 8 Actions with an active grant period. Needs question 6 answered first, and a decision on the definition.
5. **Inactive users among delegates**: how many MC delegates and WG members have `user.is_active = 0`? Supports question 10.
6. **After the user answers any probe**: update `JOIN_GUIDE.md`, remove the item here, and run `python3 -I tools/check_all.py`.

### Housekeeping already agreed (single list; the memory note only points here)
1. Wire `check_all.py` to run automatically: a Claude Code `PostToolUse` hook on edits to `reference/`, `tools/` and `README.md`, and a git pre-commit hook.
2. Stale check for the rule PDFs: record each `resources/*.pdf` checksum and make `check_all.py` warn when one changes (rules change every 1 Nov).
3. The standing legacy-table warnings of `check_all.py`: clean up the duplicated mentions in `DB_MAP.md`, `FK_RELATIONSHIPS.md` and `GLOSSARY.md`, or allow-list them with a reason.
4. Source tags in `COST_RULES.md`: section 8 and a few bullets have no article reference.
5. An index for `misc_info/probe_query_results/` (probe, question, population).
6. Run the syntax check over the whole query archive (`elwin/`, `elma/`, `dev/`) once, and list the failures under "Known broken" in `CLAUDE.md`.
