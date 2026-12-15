#!/usr/bin/env python3
"""Summary of a query-result CSV without printing any row values (results hold personal data).

Usage:  python3 -I tools/csv_summary.py FILE.csv [COLUMN ...]
Prints the row count, the columns, per column the number of empty/NULL cells, and for each COLUMN named
the count of every distinct value (use it on low-cardinality columns such as `source`, not on names or e-mails).
Reads with csv.DictReader on the open file, so quoted line breaks inside a cell do not split a row.
Standard library only.
"""
import collections
import csv
import sys


def main(argv):
    if not argv:
        print(__doc__); return 2
    path, wanted = argv[0], argv[1:]
    with open(path, encoding='utf-8-sig', newline='') as fh:
        rows = list(csv.DictReader(fh))
    if not rows:
        print('no data rows'); return 1
    cols = list(rows[0].keys())
    print(f'{path}: {len(rows)} rows, {len(cols)} columns')
    for c in cols:
        blank = sum(1 for r in rows if (r[c] or '').strip() in ('', 'NULL'))
        print(f'  {c}: {blank} empty/NULL')
    for c in wanted:
        if c not in cols:
            print(f'column not found: {c}'); return 1
        print(f'values of {c}:')
        for v, n in collections.Counter(r[c] for r in rows).most_common(50):
            print(f'  {v!r}: {n}')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
