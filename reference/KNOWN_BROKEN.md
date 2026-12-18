# Known broken in the query archive

Applies to the archive under `elwin/`, `elma/` and `dev/` (read only; fixing was not requested). Read it before reusing a pattern from there.

- 12 files in `elwin/queries_elwin/Unsorted/` use `ecostdb.user_institution` (not in the snapshot; its migrated replacement is `ecost2db.professional_affiliation`). `NUTS_codes.txt` also uses `ecostdb.organisation_Organisation` (replacement: `ecost2db.organisation`).
- Archive queries that read `zzz_*` tables (9 files in `elwin/`, `elma/`, `dev/`) are legacy: do not copy their pattern (CONTEXT rule 34).
- `Action_invit`, `Q_deepcheck_Act`, `Q_deepcheck_Gen` and `Q_deepcheck_Gen_Jul` select `event_participant.is_attending`; the column is `response`.
- Other archive files pass the column check (names only; logic not verified).
