# Delivering a query or probe

Applies to every statement handed to the user (query, probe, check). The user runs them from a file in HeidiSQL/DBeaver, so the files and result names below keep runs and results traceable. `check_all.py` enforces the STATUS line. Statement layout (one per block, `;`), `:name` input values and the content of the hand-over message: `CLAUDE.md` (Conventions, step 6).

## Where statements live
- Every statement lives in a file under `queries/`, in run order. Tell the user which statement number to run next.
- Probes behind a query go in a sibling file, `<query>_probes.sql`, with each result written as a comment under its statement.

## STATUS line
- Start every draft in `queries/` with `-- STATUS: untested`.
- After the user runs it, change the line to `-- STATUS: run <yyyy-mm-dd> (<where the result is>)`. `check_all.py` fails when a cited `queries/...csv` or `misc_info/...csv` file does not exist, or when the date differs from the `_yyyymmdd` in that file name.

## Results
- Ask for a CSV with the header row, so a wrong result tab shows at once.
  - Draft in `queries/`: result in `queries/results/`.
  - Probe: result in `misc_info/probe_query_results/`.
  - Both hold personal data and are git-ignored (`*.csv`).
- File name: `<query or probe>_<window or :parameters>_<yyyymmdd>.csv`, for example `q22_202411-202510_20261215.csv`. Give the name when you hand over the query.
- Person-level rows: read with `python3 -I tools/csv_summary.py FILE.csv [COLUMN ...]` (counts only, no row values). A hand-made `splitlines()` splits rows at quoted line breaks.
- Grouped counts (per country, per SGA, per year) hold no personal data: read the file directly.
- Check that the result file is newer than the query edit you expect it to come from, and ask if unsure.
