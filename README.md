# COST e-COST databases: documentation and query archive

This folder documents two MySQL databases of the COST Association's e-COST platform and holds an archive of existing queries. It is the working base for writing new SQL (run in HeidiSQL/DBeaver against a nightly clone).

- `ecostdb` = **v1** (older: Open Call/SESA, MFA reports, financial periods, grant agreements, all MC/WG nominations, historic instruments and money).
- `ecost2db` = **v2** (current: Actions, users, affiliations, activities, participants, claims, grants, plus 22 views that bridge v1 and v2).

> **No query in this folder has been run against the database by Claude.** Everything is checked only statically (table and column names, against the schema exports). Run each statement separately and sanity-check totals.

**Where to start:** `CLAUDE.md` (the working procedure for query sessions), then `reference/CONTEXT.md` and `reference/JOIN_GUIDE.md`.

---

## 1. Files created in this project

### Root
| File | What it does |
|---|---|
| `README.md` | This file. |
| `CLAUDE.md` | Instructions that Claude Code reads automatically at the start of each session: the ordered steps for writing a query, conventions (MySQL 8, one statement per block, claim states, affiliation country, Innovator Grant exclusion), privacy rules, the list of known-broken archive queries, the open questions and how to keep the docs current. |
| `DB_MAP.md` | Overview of both databases: domains, the most used tables, links between v1 and v2, ERD summaries (§8), column update (§9) and a one-table log of what each probe round of 7 Dec 2026 settled (§10-11). |

### `reference/` (documentation)
| File | What it does |
|---|---|
| `CONTEXT.md` | The rules and gotchas (36 short rules): `nodeId` parsing, snapshot flags, v1/v2 overlap, YRI definition, platform filters. **Read first.** |
| `JOIN_GUIDE.md` | Verified join columns for each chain (Actions, membership, users/affiliation, activities/claims/grants, v1 money, Open Call, reporting), code and value lists, v1/v2 overlap findings, group kinds, sensitive columns. |
| `FINDINGS.md` | The evidence behind the rules: dated results and probe conclusions (user and affiliation coverage, ITC participation benchmarks, developer MC/WG-by-country queries). Rules stay in `JOIN_GUIDE.md` and `CONTEXT.md`. |
| `DELIVERY.md` | How to hand over a query or probe: files in `queries/`, STATUS line, result CSV names and folders, reading result files. |
| `KNOWN_BROKEN.md` | Archive queries (`elwin/`, `elma/`, `dev/`) that fail against the current schema or read legacy tables. |
| `LOOKUP_TABLES.md` | The names behind the codes (countries and affiliation categories, Action status and domains, SGA periods, positions, grant types and caps, v1 instrument, meeting and status lists), read from the CSVs in `data/`. |
| `OPEN_QUESTIONS.md` | What is still unknown: questions to ask platform developers, data colleagues and rules owners, and the next probes and installations. |
| `COST_RULES.md` | What the COST rules (levels A, B, C and the glossary, in `resources/`) say about activity types, positions, eligibility, reimbursement amounts, grants and sanctions. Read it for any question about what is allowed or how much. |
| `GLOSSARY.md` | Terms, acronyms, lookup values (grant types, statuses, affiliation categories, positions), claim workflows, the official YRI definition. |
| `VIEWS.md` | The 22 v2 views, what each is for, reusable logic from them (positions, `nodeId`, statistics), and the platform's own rules. |
| `VIEW_DEFINITIONS.md` | *(generated)* The cleaned SQL of every view. |
| `FK_RELATIONSHIPS.md` | Declared foreign keys at table level, grouped by domain, from the ERDs. |
| `FK_COLUMN_MAP.md` | *(generated)* For every declared FK, the implementing column (read from the database for both v1 and v2). |
| `COLUMNS_ecost2db.md`, `COLUMNS_ecostdb.md` | *(generated)* Every table and column with its type; ★ = used by an existing query, ⚠ = sensitive. Search with grep; do not read whole. |
| `SCHEMA_INVENTORY.md` | *(generated)* All 402 tables grouped by prefix. |

### `queries/` (new drafts)
Drafts written in sessions, one `.sql` file each, validated by `check_all.py`. Their result files go in `queries/results/` (CSV, **contain personal data**, git-ignored via `*.csv`; summarise with `tools/csv_summary.py`). Approved reusable ones move to `reference/queries/` with the next number. Currently: `q_outermost_regions_mc_wg_by_sga.sql` (MC and WG members from EU Outermost Regions by SGA period, with an optional postal-code fallback) and its probes `q_outermost_regions_probes.sql`, `q_wg_members_current_affiliation.sql` (rewrite of `elwin/queries_elwin/Query_WG_members.txt` without the legacy fallback), `q_wg_members_affiliation_compare.sql` (lists where the old and new logic differ), `q_wg_members_priority_affiliation.sql` (v2 first, legacy as labelled fallback via `ROW_NUMBER`), `q_wg_members_priority_affiliation_v2.sql` (same without the legacy table: falls back to the person's other `professional_affiliation` rows), `q_wg_members_ref_period.sql` (WG members of Actions running in the SGA period of `:starting_year`), `q_gh_countries_running_nov2024_oct2026.sql` (affiliation countries of the ASSIGNED Grant Holders of Actions running 1 Nov 2024 - 31 Oct 2026, with ITC flag, plus state/duplicate checks).

### `temp/` (scratch)
Throw-away copies of query versions that the user keeps to compare behaviour (for example a version with and without a server warning). Not validated, not documentation; do not edit.

### `reference/queries/` (building-block queries, all validated statically)
| File | What it holds |
|---|---|
| `00_schema_checks.sql` | Sanity checks of the schema and basic counts. |
| `01_actions_and_membership.sql` | Actions, MC delegates, leadership, MC countries. |
| `02_user_affiliation.sql` | User → affiliation → organisation → country. |
| `03_activities_participants_claims.sql` | Activities, participants, claims, snapshot flags, the v1/v2 de-duplication rule. |
| `04_open_call_sesa.sql` | Open Call / SESA proposals and evaluations. |
| `05_kpi_building_blocks.sql` | KPI patterns, including "Action ongoing in a period" (financial year 1 Nov - 31 Oct), an SGA periods CTE (5f) and the guarded MC_/WG_ nominations with their Action (5g). |
| `06_grants_and_claim_detail.sql` | Grants, STSM, honoraria, claim items, host country from `extra_data`. |
| `07_schema_probes.sql` | The diagnostic probes already run (status header lists what each answered), plus those still open. |
| `08_platform_crosschecks.sql` | Queries on the platform's own `grid_statistics_*` views, to check totals against. |

### `tools/` (run with `python3 -I`)
| File | What it does |
|---|---|
| `check_query.py` | Static validator: checks tables and columns of a `.sql` file against the newest schema export, warns on sensitive columns and, when `sqlglot` is installed (project venv), checks MySQL syntax. Also `--table <name>` and `--find <column fragment>` for lookups. |
| `build_reference.py` | Regenerates `COLUMNS_*`, `FK_COLUMN_MAP`, `SCHEMA_INVENTORY` and `VIEW_DEFINITIONS` after `schema/` is refreshed. |
| `check_all.py` | Consistency check after any edit: validates every query in `reference/queries/`, heading numbers, the rule count of `CONTEXT.md` quoted elsewhere, paths named in `README.md`/`CLAUDE.md`, and over-long lines. Prints ✗ for problems, `!` for warnings. |
| `csv_summary.py` | Counts for a result CSV (rows, empty cells per column, value counts for named columns) without printing row values; reads quoted line breaks correctly. |
| `pdf_text.py` | Fallback text extractor for the PDFs in `resources/` (standard library only), for when poppler is missing. Loses table tick marks. |
| `schema_files.py` | Helper that picks the newest schema file of each kind. |

---

## 2. Original / input files and folders

### `sandbox/` and project files
| Item | Content |
|---|---|
| `sandbox/` | Empty folder created by the user; purpose not recorded. |
| `pyproject.toml`, `uv.lock`, `mise.toml`, `.python-version` | The project venv: dependencies (pandas, polars, sqlalchemy, pymupdf, sqlglot), Python 3.15, uv. Scripts only, not a package. |

### `resources/`
| File | Content |
|---|---|
| `COST-088-21-Level-A-...pdf` | Rules and Principles for COST activities (level A), v2.0, 1 Nov 2026. |
| `COST-089-21-Level-B-...pdf` | Rules for COST Actions (level B), v2.0. |
| `COST-094-21-Annotated-Rules-...pdf` | Annotated Rules for COST Actions (level C), v4.0: reimbursement, grant amounts, sanctions. 121 pages. |
| `COST-Annex-II-level-A-Glossary-V2.0.pdf` | Definitions and abbreviations. |

Summary of all four: `reference/COST_RULES.md`.

### `data/` (aggregated tables: lookup and value lists)
One CSV per table, named `<database>.<table>.csv` (the file for `grant_sub_type` has a double dot). No personal data. Decoded in `reference/LOOKUP_TABLES.md`; frequency tables, row counts and yearly aggregates are still to be requested (`OPEN_QUESTIONS.md` section 2).

### `schema/` (exports from the databases; newest file per kind is used)
| Pattern | Content |
|---|---|
| `ecostdb_schema_<date>.csv`, `ecost2db_schema_<date>.csv` | Column lists (table, column, type) from `information_schema`. Dates 17 Nov and 7 Dec 2026; the older ones are kept for comparison. |
| `ecostdb_<date>.erd`, `ecost2db_<date>.erd` (and the undated copies) | DBeaver ER diagrams with the declared table-to-table FKs. |
| `ecost2db_views_20261207.csv` | Definitions of the 22 views. |
| `ecost2db_fk_columns_20261207.csv`, `ecostdb_fk_columns_20261207.csv` | Declared FK columns (`key_column_usage`). |

### `misc_info/`
| Item | Content |
|---|---|
| `grant_types.txt` | Colleague's notes on grant types and the SQL logic for STSM/reimbursements. |
| `migration_of_zzz_tables.txt` | Timeline of the institution data (before 2012, 2012-2024, 2020, 2024 Unique Organisations migration) and which v2 table replaces each `zzz_` table. The `zzz_` tables are legacy: do not use them in new queries. |
| `financial_periods.txt` | Colleague's note: a financial period is one-to-one with an AGA; cancelled periods are marked `deleted` and must be excluded. |
| `nomination_affiliation_users.txt` | Colleague's rule: when the nomination's affiliation country differs from the user's primary affiliation country, use the nomination's ISO country. |
| `proposal_statuses.txt`, `proposal_funder_types.txt` | Value lists for proposal statuses and funder types. |
| `probe_query_results/` | One raw result file per probe run (`q1a`, `q2a`, …) for the probes in `reference/queries/07_schema_probes.sql` and `queries/`; first batch run on 7 Dec 2026. **They contain personal names and e-mails in some files: do not copy them into documents.** DBeaver exports: thousands separators, `dd/mm/yyyy` dates, `[NULL]`. |

### `elwin/`
| Item | Content |
|---|---|
| `Handover.docx` | Handover document (Sept 2026) describing how the databases and the KPIs work. |
| `queries_elwin/` | Archive of queries: 10 loose files (e.g. `Q_PR1`, `Q_attendance`, `Query_MCmembers`, leadership queries), `Admin queries/` (5: background, budgets, claims, multiple, transitions) and `Unsorted/` (44, mostly older). Some are known to be broken (see `reference/KNOWN_BROKEN.md`). |

### `elma/queries_elma/`
Four real queries (events in non-COST countries with grants, participant activity, a South Africa query, WG members who are female and YRI).

### `dev/` (from the platform developers; read only)
`countries_gh_actions.sql`, `countries_gh_actions_v2.sql` (+ its CSV): countries of Grant Holders. `q_mc_iso_countries.sql`, `q_wg_iso_countries.sql`: MC delegates and WG members by country and SGA (analysed in `reference/FINDINGS.md` section 3). The KPI queries are in the subfolder below.

### `dev/queries_kpi_dev/`
Developer versions of the Grafana KPI queries (average % ITC participation by period v1/v2, ITC participation by country) and a `developer_versions/` subfolder.

---

## 3. Keeping it current
1. Put refreshed exports in `schema/` (new date in the file name).
2. `python3 -I tools/build_reference.py`
3. Re-check everything: `python3 -I tools/check_all.py` (queries, headings, rule count, paths)
4. Update `JOIN_GUIDE.md` and `VIEWS.md` for changed tables, and record answered open questions in `CLAUDE.md`.
