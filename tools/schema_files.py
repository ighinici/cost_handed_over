"""Pick the newest schema file of each kind from schema/ (shared by check_query.py and build_reference.py).

Naming used in schema/:  <db>_schema_<date>[time].csv   column lists (information_schema.columns)
                         <db>.erd or <db>_<yyyymmdd>.erd  DBeaver ER diagrams
                         <db>_views_<date>.csv            view definitions (information_schema.views)
                         <db>_fk_columns_<date>*.csv      FK columns (information_schema.key_column_usage)
The newest file per db and kind wins (by the first 8-digit date in the name; undated = oldest).
"""
import glob, os, re

SCHEMA = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'schema')


def _date(path):
    m = re.search(r'(20\d{6})(\d{0,4})', os.path.basename(path))
    return (m.group(1), m.group(2)) if m else ('0', '')


def newest(db, kind):
    """kind: 'schema' | 'views' | 'fk_columns' (csv) or 'erd'."""
    if kind == 'erd':
        files = glob.glob(os.path.join(SCHEMA, f'{db}.erd')) + glob.glob(os.path.join(SCHEMA, f'{db}_2*.erd'))
    else:
        files = glob.glob(os.path.join(SCHEMA, f'{db}_{kind}_*.csv'))
    return max(files, key=_date) if files else None


def column_csvs():
    out = []
    for db in ('ecost2db', 'ecostdb'):
        f = newest(db, 'schema')
        if f:
            out.append(f)
    return out
