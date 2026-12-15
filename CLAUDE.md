# COST e-COST database: working notes for query sessions

This folder documents two MySQL databases of the COST Association's e-COST platform and holds an archive of existing queries. The user (data and impact analysis) will ask for SQL queries here, run them in HeidiSQL/DBeaver against a nightly clone, and cannot be reached by Claude through a live connection. **Claude has no database access: every query is untested until the user runs it.** Say so when delivering one.

- `ecostdb` = **v1** (older: Open Call/SESA, MFA reports, financial periods, grant agreements, all MC/WG nominations, historic instruments and money).
- `ecost2db` = **v2** (current: Actions, users, affiliations, activities, participants, claims, grants).
- No declared FK crosses v1 and v2, so v1↔v2 joins are conventions; but 22 v2 **views** (`reference/VIEWS.md`) already bridge them (financial periods, MC delegates, Action roles) and should be preferred.

## Before writing any query (do this in order)
1. Read `reference/CONTEXT.md` (short rules). Skim `reference/GLOSSARY.md` for any term in the request, and `reference/COST_RULES.md` for anything about eligibility, reimbursement, grants, positions or sanctions.
2. Find the right chain in `reference/JOIN_GUIDE.md` (verified join columns for Actions, membership, users/affiliation, activities/claims/grants, v1 money, Open Call, reporting).
3. Look up **every table you use**: `python3 -I tools/check_query.py --table <name>`, or `--find <column fragment>`. Never guess a column name; search `reference/VIEW_DEFINITIONS.md` only with `grep -l` or `| cut -c1-200` (its lines run to thousands of characters), and read one view with `sed -n`; v1 spelling is irregular (`selectedExpert_id`, `user_user_user_id`, `action_cgs_action_id`).
4. Use `ecost2db` first, `ecostdb` second (CONTEXT rule 35). Prefer the platform's v2 views where they exist (`reference/VIEWS.md`). Check `reference/queries/` for a similar building block (files 01-08) and `elwin/`, `elma/`, `dev/` for an existing real query. Reuse the pattern; do not copy blindly (see "Known broken").
5. Write the query, then **validate it**: `python3 -I tools/check_query.py path/to/query.sql`. Fix every ✗. Treat ! as a prompt: justify or remove a sensitive column, fix a flag-versus-id join.
6. Deliver with: the SQL, the assumptions made (which country, snapshot vs current flags, which states counted, date definition), what is unverified, and how to sanity-check the result (e.g. a total that should match a known report). Ask the user to paste any server warnings (HeidiSQL/DBeaver messages) with the result, and name the ones you expect.
   - Every statement you deliver (query, probe, check) lives in a file under `queries/`, in run order; tell the user which statement number to run next, since they run from the file.
   - Ask for results as a CSV with the header row, so a wrong result tab shows at once: in `queries/results/` for a draft in `queries/`, in `misc_info/probe_query_results/` for a probe. Both hold personal data and are git-ignored (`*.csv`). Name the file `<query or probe>_<window or :parameters>_<yyyymmdd>.csv` (for example `q22_202411-202510_20261215.csv`) and give that name when you hand over the query.
   - Read a result file of person-level rows with `python3 -I tools/csv_summary.py FILE.csv [COLUMN ...]` (counts only, no row values); a hand-made `splitlines()` splits rows at quoted line breaks. A file of grouped counts (per country, per SGA, per year) holds no personal data: read it directly.
   - Start every draft in `queries/` with `-- STATUS: untested`; after the user runs it, change the line to `-- STATUS: run <date> (<where the result is>)` (`check_all.py` checks it).

## File map
See `README.md` (every file and folder, with the input material). Source of truth: `reference/JOIN_GUIDE.md` (joins, value lists, overlap) and `reference/CONTEXT.md` (rules); the dated evidence behind them (probe results, benchmarks, counts) is in `reference/FINDINGS.md`. Names behind codes (statuses, domains, categories, grant types, positions): `reference/LOOKUP_TABLES.md` (raw CSVs in `data/`). Raw probe results: `misc_info/probe_query_results/<probe>.csv`; never copy them into docs (they contain personal data).

Extract the handover text with Python's `zipfile` (`elwin/Handover.docx`; read only).
PDFs in `resources/` are summarised in `reference/COST_RULES.md`. To re-read one: `pdftotext -layout -f N -l N <pdf> -`; for tables of ticks use the `Read` tool with `pages` (images). No package installs here (standard library only); `tools/pdf_text.py` is the fallback if poppler is missing.

## Conventions
- Python tools: the user runs them from a Windows VSCode terminal with the project venv (`uv run python -I tools/check_all.py`, or `.venv\Scripts\python.exe -I ...`). Commands in these docs say `python3 -I`, which is Claude's WSL shell: standard library only, no venv packages. `tools/*.py` must keep working without them; `sqlglot` adds a MySQL syntax check when present. Windows paths do not see WSL `/tmp`.
- Qualify tables with the database (`ecost2db.user`, `ecostdb.nomination_nomination`).
- The server is **MySQL 8.x** (a platform view uses `ROW_NUMBER() OVER`), so window functions, CTEs and `JSON_EXTRACT` are fine. The exact minor version has not been recorded.
- Input values are written as `:name` (e.g. `:starting_year`); HeidiSQL and DBeaver ask for them when the statement runs. Name them in the file header.
- The user's client treats a blank-line/`;`-separated file as a script: put one statement per block, end with `;`, and tell them to run statements separately (a pasted multi-statement block caused error 1064 once).
- `grant` is a reserved word: `ecost2db.grant` works as qualified (existing queries do this); use `` `grant` `` when unqualified. Same for the `event_session` column `` `end` ``.
- Group and count people once: `user.duplicate_of_id IS NULL AND user.is_deleted IS NULL`.
- State claim states explicitly (`submitted`, `approved`, `paid`); different existing queries take different sets.
- Country: KPIs use the **affiliation** country (`country_affiliation`, via the organisation address), not the user's personal country. Say which one a query uses. The same affiliation country decides leadership access and reimbursement eligibility (`COST_RULES.md` section 4).
- Date window for Actions: "ongoing in a period" logic is in `reference/queries/05_kpi_building_blocks.sql` (financial year runs 1 Nov - 31 Oct).
- Exclude Innovator Grant Actions (`cost_action.domain_id = 13`) from KPI-style queries unless asked otherwise.

## Privacy
Output lists of people (names, e-mails, birth years) only when the request needs them. Never select bank, password, 2FA, token, phone or VAT columns (marked ⚠ in `COLUMNS_*.md`) unless the task requires it, and never include them in outputs, notes or commits. Do not put real personal data from query results into these docs.

## Known broken in the query archive (not fixed; fixing was not requested)
- 12 files in `elwin/queries_elwin/Unsorted/` use `ecostdb.user_institution` (not in the snapshot; its migrated replacement is `ecost2db.professional_affiliation`); `NUTS_codes.txt` also uses `ecostdb.organisation_Organisation` (replacement: `ecost2db.organisation`).
- Archive queries that read `zzz_*` tables (9 files in `elwin/`, `elma/`, `dev/`) are legacy: do not copy their pattern (CONTEXT rule 34).
- `Action_invit`, `Q_deepcheck_Act`, `Q_deepcheck_Gen`, `Q_deepcheck_Gen_Jul` select `event_participant.is_attending`; the column is `response`.
- Other archive files pass the column check (names only; logic not verified).

## Open questions
All open questions (for people) and the next probes and installations are in `reference/OPEN_QUESTIONS.md`; probe status is in the header of `reference/queries/07_schema_probes.sql`. Official YRI definition: `year − birth_year <= 40` (CONTEXT rule 32).

## Keeping the docs current
- Record each finding in one place only: the rule or join in `JOIN_GUIDE.md` or `CONTEXT.md`, the numbers and probe results behind it in `FINDINGS.md`; other files point to them. A probe conclusion names its population (full or sample), and a result the user pasted names the file and version that produced it, before either is recorded.
- Run `python3 -I tools/check_all.py` after any doc or query edit; it must print no ✗.
- If the user supplies refreshed files in `schema/`: run `python3 -I tools/build_reference.py` (regenerates `COLUMNS_*`, `FK_COLUMN_MAP`, `SCHEMA_INVENTORY`, `VIEW_DEFINITIONS`), then re-validate `reference/queries/*.sql` with `tools/check_query.py` and re-read `JOIN_GUIDE.md` and `VIEWS.md` for changed tables.
- When the user answers a probe, record the result in `FINDINGS.md` and the rule it changes in `JOIN_GUIDE.md`/`CONTEXT.md`, close the item above, and remove the corresponding caveat from the queries.
- New drafts go in `queries/` (checked by `check_all.py`). Once the user approves one as reusable, move it to `reference/queries/` with the next number.
- A draft that must read a `zzz_` table on purpose (e.g. to compare against old logic) declares it with a first-lines comment `-- zzz-allowed: <reason>`; `check_query.py` then prints "allowed legacy table" instead of the warning.
