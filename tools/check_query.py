#!/usr/bin/env python3
"""Check a SQL file against the newest column lists in ../schema/ (see schema_files.py).

Usage:  python3 -I tools/check_query.py path/to/query.sql [more.sql ...]
        python3 -I tools/check_query.py --table user          # list a table's columns (one per line, under a heading)
        python3 -I tools/check_query.py --has sesa_proposedAction calendar_id   # does the table have the column? (yes/no, exit code)
        python3 -I tools/check_query.py --find birth          # find columns by name fragment

What it checks (static, no database needed):
  1. Every table named after FROM/JOIN exists in the schema snapshot (db prefix respected).
  2. Every `alias.column` where the alias resolves to a real table: the column exists.
  3. Simple `SELECT cols FROM table` subselects: the listed columns exist.
  4. Warns when a query selects columns known to hold secrets or bank data.
  5. Warns on every ecostdb (v1) table used (CONTEXT rule 35) and on every zzz_ table (legacy, rule 34).
  5b. Warns when a join equates a flag column (tinyint/bit, e.g. is_itc) with an id column (e.g. affiliation_id).
  6. With sqlglot installed (the project venv has it): every statement must parse as MySQL (syntax errors are ✗, e.g. error 1064 causes).
     Without sqlglot this check is skipped silently, so the tool still runs with the standard library only.
It does NOT resolve aliases of derived tables/CTEs and does not check types or join logic.
"""
import csv, os, re, sys, collections

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import schema_files  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
SCHEMA = os.path.join(HERE, '..', 'schema')

SENSITIVE = re.compile(
    r'(password|totp|backup_codes|activation_token|password_reset_token|secret|iban|bic_swift|swift|bank_|'
    r'account_holder|non_iban|routing_code|^login$|^ah_add|other_bank|other_account|vat_number|phone|mobile)', re.I)

KW = {'json_table','regexp_replace','on','where','left','right','inner','join','group','order','using','cross','outer','union','and','or',
      'select','limit','having','as','from','set','natural','straight_join','values','when','then','else','end',
      'case','not','in','is','null','like','between','by','distinct','dual'}


def load():
    cols = {}
    for f in schema_files.column_csvs():          # newest column CSV per database
        for r in csv.DictReader(open(f, encoding='utf8')):
            db, t, c = r['TABLE_SCHEMA'].lower(), r['TABLE_NAME'].lower(), r['COLUMN_NAME']
            cols.setdefault(db, {}).setdefault(t, {})[c.lower()] = (c, r['DATA_TYPE'])
    return cols


def resolve(C, db, t):
    t = t.lower()
    if db:
        return db.lower(), t
    for d in C:
        if t in C[d]:
            return d, t
    return None, t


TP = re.compile(r'\b(?:FROM|JOIN)\s+`?(?:(\w+)`?\.`?)?(\w+)`?(?:\s+(?:AS\s+)?`?(\w+)`?)?', re.I)
COLREF = re.compile(r'`?\b([A-Za-z_]\w*)`?\.`?([A-Za-z_]\w*)`?(?!\s*\()')
EQ = re.compile(r'`?\b([A-Za-z_]\w*)`?\.`?([A-Za-z_]\w*)`?\s*=\s*`?\b([A-Za-z_]\w*)`?\.`?([A-Za-z_]\w*)`?(?!\s*[.(])')
IDLIKE = re.compile(r'(^id$|_id$)', re.I)
SIMPLE = re.compile(r'\bselect\s+(?:distinct\s+)?([^()]*?)\s+from\s+`?(?:(\w+)`?\.`?)?(\w+)`?(?:\s+(?:as\s+)?(\w+))?',
                    re.I | re.S)


def clean(sql):
    sql = re.sub(r'/\*.*?\*/', '', sql, flags=re.S)
    sql = re.sub(r'--.*|#.*', '', sql)
    return re.sub(r"'[^']*'|\"[^\"]*\"", "''", sql)


def check(path, C):
    """Check every ;-separated statement on its own, because aliases are reused between statements."""
    raw = open(path, encoding='utf8', errors='ignore').read()
    whole = clean(raw)
    problems, warns = set(), set()
    kept = re.sub(r'--.*|#.*', '', re.sub(r'/\*.*?\*/', '', raw, flags=re.S))  # comments out, string literals kept
    for stmt in kept.split(';'):
        if re.search(r'\bnodeid\b', stmt, re.I) and re.search(r"position\s+like\s+'[A-Za-z]+%'", stmt, re.I):
            warns.add("position LIKE 'MC%' / 'WG%' with a nodeId: the prefix also matches positions with other nodeId formats (UUIDs); "
                      "use LIKE 'MC\\_%' or an explicit list, and read nodeId only through the guarded CASE (JOIN_GUIDE section 3)")
    for stmt in whole.split(';'):
        if stmt.strip():
            p, w = check_statement(stmt, C)
            problems.update(p); warns.update(w)
    m = re.search(r'^\s*--\s*zzz-allowed:\s*(\S.*)$', raw, re.M)  # intentional legacy use, with its reason
    if m:
        warns = {f'allowed legacy table ({m.group(1).strip()}):{x.split("):", 1)[1]}' if x.startswith('legacy table (') else x
                 for x in warns}
    return sorted(problems), sorted(warns)


def check_statement(t, C):
    t = re.sub(r'\binformation_schema\.\w+', 'information_schema_x', t, flags=re.I)
    alias, problems, warns = {}, [], []
    if re.search(r'\b(?:instrument_FinancialPeriod|cost_action_financial_period)\b', t, re.I) and not re.search(r'\bfp\.deleted\b|financial_?period\w*\.deleted\b|\bdeleted\b', t, re.I):
        warns.append("financial period without a deleted filter: cancelled periods are marked deleted, not removed; add fp.deleted = 0 (JOIN_GUIDE section 4)")
    if re.search(r'utf8mb3', t, re.I):
        warns.append("utf8mb3 is deprecated in MySQL 8 (warning 3719): compare the numeric parts of the value, or use utf8mb4")
    # a cast guarded by `CASE WHEN nodeId REGEXP '...' THEN CAST(nodeId ...)` is the safe pattern (JOIN_GUIDE section 3)
    unguarded = re.sub(r"case\s+when\s+(?:\w+\.)?nodeid\s+regexp\s+'[^']*'\s+then\s+(?:cast|convert)\s*\(\s*(?:\w+\.)?nodeid\b",
                       'GUARDED_NODEID', t, flags=re.I)
    if re.search(r'(?:convert|cast)\s*\(\s*(?:\w+\.)?nodeid\s*(?:,\s*unsigned|as\s+unsigned)', unguarded, re.I):
        warns.append("nodeId cast to a number without a guard: MC_DELEGATE nodeIds look like '535.23' and MC_OBSERVER_SPECIFIC_ORGANISATION nodeIds are UUIDs; both raise 'Truncated incorrect INTEGER value'; "
                     "use CASE WHEN nodeId REGEXP '^[0-9]+(\\.|$)' THEN CAST(SUBSTRING_INDEX(nodeId, '.', 1) AS UNSIGNED) END (JOIN_GUIDE section 3)")
    ctes = {x.lower() for x in re.findall(r'(?:\bwith\b(?:\s+recursive\b)?|,)\s*(\w+)\s+as\s*\(', t, re.I)}  # WITH name AS (...) are not tables
    for m in TP.finditer(t):
        db, tab, a = m.groups()
        if tab.lower() in KW or db and db.lower() == 'information_schema' or not db and tab.lower() in ctes:
            continue
        d, tb = resolve(C, db, tab)
        if d is None or d not in C or tb not in C[d]:
            if tab.lower() not in ('information_schema_x',) and not tab.lower().startswith(('tmp_', 'x_')):
                problems.append(f'unknown table: {(db + ".") if db else ""}{tab}')
            continue
        if tb.lower().startswith('zzz_'):
            warns.append(f'legacy table (do not use in new queries, see JOIN_GUIDE "zzz_ tables"): {d}.{tb}')
        if d == 'ecostdb' and not tb.lower().startswith('zzz_'):
            warns.append(f'v1 table (ecost2db first; justify in the delivery, CONTEXT rule 35): {d}.{tb}')
        alias[tb] = (d, tb)
        if a and a.lower() not in KW:
            alias[a.lower()] = (d, tb)
    for m in COLREF.finditer(t):
        a, c = m.groups()
        if a.lower() in alias:
            d, tb = alias[a.lower()]
            if c.lower() not in C[d][tb]:
                problems.append(f'unknown column: {d}.{tb}.{c}  (via alias {a})')
            elif SENSITIVE.search(c):
                warns.append(f'sensitive column: {d}.{tb}.{c}')
    for m in EQ.finditer(t):  # a flag column (tinyint/bit) equated with an id column is almost always a wrong join key
        (a1, c1), (a2, c2) = (m.group(1), m.group(2)), (m.group(3), m.group(4))
        if a1.lower() in alias and a2.lower() in alias:
            (d1, t1), (d2, t2) = alias[a1.lower()], alias[a2.lower()]
            if c1.lower() in C[d1][t1] and c2.lower() in C[d2][t2]:
                for fa, fc, fd, ft, ia, ic in ((a1, c1, d1, t1, a2, c2), (a2, c2, d2, t2, a1, c1)):
                    if C[fd][ft][fc.lower()][1] in ('tinyint', 'bit') and not IDLIKE.search(fc) and IDLIKE.search(ic):
                        warns.append(f'join compares flag {fa}.{fc} with id column {ia}.{ic}: wrong join key? (e.g. is_itc = affiliation_id)')
    for m in SIMPLE.finditer(t):
        lst, db, tab, _ = m.groups()
        if re.match(r'\s*(?:left|right|inner|cross|natural|straight_join|join|,)', t[m.end():m.end() + 30], re.I):
            continue  # select list may draw columns from the joined tables
        d, tb = resolve(C, db, tab)
        if not d or tb not in C.get(d, {}):
            continue
        for item in lst.split(','):
            item = re.sub(r'\s+as\s+\w+$', '', item.strip(), flags=re.I)
            parts = item.split()
            item = parts[0].replace('`', '') if parts else ''
            if not re.fullmatch(r'\w+', item) or item.isdigit() or item.lower() in KW | {'null'}:
                continue
            if item.lower() not in C[d][tb]:
                problems.append(f'unknown column: {d}.{tb}.{item}  (plain select)')
            elif SENSITIVE.search(item):
                warns.append(f'sensitive column: {d}.{tb}.{item}')
    return sorted(set(problems)), sorted(set(warns))


try:
    import sqlglot  # optional
except ImportError:  # standard-library fallback
    sqlglot = None


def syntax_problems(path):
    """MySQL syntax check per ;-separated statement (only when sqlglot is installed)."""
    if sqlglot is None:
        return []
    text = open(path, encoding='utf8', errors='ignore').read()
    text = re.sub(r'(?<![:\w]):[A-Za-z_]\w*', '1', text)  # :named parameters (e.g. :begin_year) become literals
    text = re.sub(r'(?<=\.)(grant|end)\b', r'`\1`', text)  # reserved words after a dot are valid in MySQL, sqlglot rejects them
    out = []
    for n, stmt in enumerate(re.split(r';\s*(?:\n|$)', text), 1):
        if not re.sub(r'(--|#)[^\n]*', '', stmt).strip():
            continue
        try:
            sqlglot.parse(stmt, read='mysql')
        except Exception as e:  # sqlglot.errors.ParseError / TokenError
            out.append(f'syntax (statement {n}): ' + str(e).splitlines()[0][:160])
    return out


def main(argv):
    C = load()
    if not C:
        print('no schema CSVs found in', SCHEMA); return 2
    if len(argv) >= 2 and argv[0] == '--table':
        name = argv[1].lower()
        hit = False
        for d in C:
            for t, cs in C[d].items():
                if t == name or name in t and len(argv) > 2:
                    hit = True
                    print(f'{d}.{t} ({len(cs)} columns)')
                    for c, ty in cs.values():
                        print(f'  {c}:{ty}')
        return 0 if hit else 1
    if len(argv) == 3 and argv[0] == '--has':
        t, col = argv[1].lower(), argv[2].lower()
        found = [d for d in C if t in C[d] and col in C[d][t]]
        tables = [d for d in C if t in C[d]]
        if not tables:
            print(f'no table {t}'); return 2
        print(('yes: ' + ', '.join(f'{d}.{t}.{col}' for d in found)) if found else f'no: {t} has no column {col} (in {", ".join(tables)})')
        return 0 if found else 1
    if argv and argv[0] in ('-h', '--help'):
        print(__doc__); return 0
    if len(argv) >= 2 and argv[0] == '--find':
        frag = argv[1].lower()
        for d in C:
            for t, cs in C[d].items():
                for k, (c, ty) in cs.items():
                    if frag in k:
                        print(f'{d}.{t}.{c}:{ty}')
        return 0
    bad = 0
    for p in argv:
        problems, warns = check(p, C)
        problems = problems + syntax_problems(p)
        print(f'== {p}: {len(problems)} problem(s), {len(warns)} warning(s)')
        for x in problems: print('  ✗', x)
        for x in warns: print('  ! ', x)
        bad += len(problems)
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
