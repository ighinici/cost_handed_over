#!/usr/bin/env python3
"""Consistency checks for the docs and queries. Run after any edit:  python3 -I tools/check_all.py

Checks (✗ = must fix, ! = warning):
  1. Every reference/queries/*.sql and queries/*.sql (drafts) passes tools/check_query.py in-process (tables and columns exist in the newest schema; MySQL syntax
     too when sqlglot is installed, otherwise a warning says the syntax check was skipped).
  2. Numbered `## N.` headings in DB_MAP.md and the hand-written reference/*.md are unique and ascending (10b follows 10).
  3. reference/CONTEXT.md rules are numbered 1..N without gaps, duplicates or disorder, and every "N rules" / "N short rules"
     quoted in README.md, CLAUDE.md or DB_MAP.md equals N.
  4. Paths in backticks in README.md and CLAUDE.md (reference/, tools/, schema/, misc_info/, elwin/, elma/, dev/) exist.
  5. Hand-written reference lines over 600 characters outside tables (one fact per line keeps edits and grep targeted).
  6. Numbered rules (also `14a.` style) in CONTEXT.md all sit under its "Rules that prevent most errors" heading.
  7. Warns when `zzz_` (legacy tables, CONTEXT rule 34) is named in a hand-written doc outside ZZZ_ALLOWED.
  8. Every hand-written reference/*.md, every tools/*.py, every top-level file in misc_info/ and every top-level folder is named in README.md.
  9. Probe status: a probe heading in reference/queries/07_schema_probes.sql marked OPEN must be listed in reference/OPEN_QUESTIONS.md;
     one marked answered must not be listed there as still open (a struck-through ~~Probe N~~ line is fine).
  10. Every queries/*.sql draft has a line `-- STATUS: untested` or `-- STATUS: run <date> (<where the result is>)`; the number of untested drafts is printed as a note.
  11. Item numbers (`12.`, `12a.`) in each `##`/`###` section of reference/OPEN_QUESTIONS.md are unique and ascending.
Exit code 1 when any ✗ is printed.
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GENERATED = {'COLUMNS_ecost2db.md', 'COLUMNS_ecostdb.md', 'FK_COLUMN_MAP.md', 'SCHEMA_INVENTORY.md', 'VIEW_DEFINITIONS.md'}
# Files that may name zzz_ tables, with the reason; elsewhere point to the rule and mapping in JOIN_GUIDE/CONTEXT.
ZZZ_ALLOWED = {
    'README.md': 'file map',
    'CLAUDE.md': 'project rules',
    os.path.join('reference', 'CONTEXT.md'): 'the rule',
    os.path.join('reference', 'JOIN_GUIDE.md'): 'the old-to-new mapping',
    'DB_MAP.md': 'schema inventory: documents the legacy tables as legacy',
    os.path.join('reference', 'FK_RELATIONSHIPS.md'): 'FK inventory: documents the legacy tables as legacy',
    os.path.join('reference', 'GLOSSARY.md'): 'glossary entry that marks the prefix as legacy',
    os.path.join('reference', 'FINDINGS.md'): 'results of the labelled legacy fallback for lists of people',
}
errors, warns, notes = [], [], []


def read(rel):
    return open(os.path.join(ROOT, rel), encoding='utf8').read()


def handwritten_docs():
    docs = ['DB_MAP.md'] + sorted(
        os.path.join('reference', f) for f in os.listdir(os.path.join(ROOT, 'reference'))
        if f.endswith('.md') and f not in GENERATED)
    return docs


def check_queries():
    """Runs check_query in-process (one interpreter start, fast in any shell)."""
    sys.path.insert(0, os.path.join(ROOT, 'tools'))
    import check_query
    schema = check_query.load()
    if not schema:
        errors.append('no schema CSVs found in schema/'); return
    if check_query.sqlglot is None:
        notes.append('sqlglot not installed: MySQL syntax check skipped (run with the project venv for the full check)')
    for f in sorted(glob.glob(os.path.join(ROOT, 'reference', 'queries', '*.sql')) +
                    glob.glob(os.path.join(ROOT, 'queries', '*.sql'))):
        rel = os.path.relpath(f, ROOT)
        problems, w = check_query.check(f, schema)
        for x in problems + check_query.syntax_problems(f):
            errors.append(f'{rel}: ✗ {x}')
        for x in w:
            if not x.startswith(('v1 table (', 'allowed legacy table (')):  # v1-table prompts are for new deliveries, not for the validated building blocks
                warns.append(f'{rel}: ! {x}')


def check_headings():
    for rel in handwritten_docs():
        last = None
        for n, line in enumerate(read(rel).split('\n'), 1):
            m = re.match(r'^## (\d+)([a-z]?)\.', line)
            if not m:
                continue
            key = (int(m.group(1)), m.group(2))
            if last is not None and key <= last:
                errors.append(f'{rel}:{n}: heading "{line[:50]}" is not after the previous numbered heading '
                              f'({last[0]}{last[1]})')
            last = key


def check_rules():
    text = read('reference/CONTEXT.md')
    nums = [int(m.group(1)) for m in re.finditer(r'^(\d+)\. \*\*', text, re.M)]
    if nums != list(range(1, len(nums) + 1)):
        errors.append(f'reference/CONTEXT.md: rules are not 1..{len(nums)} in order: {nums}')
    for rel in ('README.md', 'CLAUDE.md', 'DB_MAP.md'):
        for m in re.finditer(r'(\d+)\s+(?:short\s+)?rules', read(rel)):
            if int(m.group(1)) != len(nums):
                errors.append(f'{rel}: quotes "{m.group(0)}" but CONTEXT.md has {len(nums)} rules')


def check_paths():
    pat = re.compile(r'`((?:reference|tools|schema|misc_info|elwin|elma|dev)/[^`\s]*)`')
    for rel in ('README.md', 'CLAUDE.md'):
        for m in pat.finditer(read(rel)):
            p = m.group(1)
            if any(c in p for c in '<*…{'):
                continue
            if not os.path.exists(os.path.join(ROOT, p.rstrip('/'))):
                errors.append(f'{rel}: path `{p}` does not exist')


def check_long_lines():
    for rel in handwritten_docs():
        for n, line in enumerate(read(rel).split('\n'), 1):
            if len(line) > 600 and not line.lstrip().startswith('|'):
                warns.append(f'{rel}:{n}: line of {len(line)} characters; split into one fact per line')


def check_rule_placement():
    lines = read('reference/CONTEXT.md').split('\n')
    start = next((i for i, l in enumerate(lines) if l.startswith('## Rules that prevent')), None)
    if start is None:
        errors.append('reference/CONTEXT.md: heading "## Rules that prevent most errors" not found'); return
    end = next((i for i in range(start + 1, len(lines)) if lines[i].startswith('## ')), len(lines))
    for i, l in enumerate(lines):
        if re.match(r'^\d+[a-z]?\. \*\*', l) and not start < i < end:
            errors.append(f'reference/CONTEXT.md:{i + 1}: rule "{l[:40]}" is outside the rules section')


def check_zzz_mentions():
    for rel in handwritten_docs():
        if rel in ZZZ_ALLOWED:  # reasons are recorded in the ZZZ_ALLOWED dict
            continue
        hits = [str(n) for n, l in enumerate(read(rel).split('\n'), 1) if 'zzz_' in l]
        if hits:
            warns.append(f'{rel}: names zzz_ tables on lines {", ".join(hits)}; keep the rule and mapping in JOIN_GUIDE/CONTEXT only')


def check_probe_status():
    probes = read(os.path.join('reference', 'queries', '07_schema_probes.sql'))
    oq = read(os.path.join('reference', 'OPEN_QUESTIONS.md')).split('\n')
    for m in re.finditer(r'^-- Probe (\d+[a-z]?) \((OPEN|answered)', probes, re.I | re.M):
        n, status = m.group(1), m.group(2).lower()
        mine = [l for l in oq if re.search(r'\*\*Probe %s\*\*|~~Probe %s~~' % (n, n), l)]
        listed_open = [l for l in mine if '~~' not in l]
        if status == 'open' and not listed_open:
            errors.append(f'07_schema_probes.sql: probe {n} is OPEN but OPEN_QUESTIONS.md does not list it')
        if status == 'answered' and listed_open:
            errors.append(f'OPEN_QUESTIONS.md: probe {n} is marked answered in 07_schema_probes.sql but still listed as open')


def check_draft_status():
    untested = []
    for f in sorted(glob.glob(os.path.join(ROOT, 'queries', '*.sql'))):
        rel = os.path.relpath(f, ROOT)
        head = '\n'.join(open(f, encoding='utf8', errors='ignore').read().split('\n')[:12])
        m = re.search(r'^--\s*STATUS:\s*(untested|run)\b', head, re.M)
        if not m:
            errors.append(f'{rel}: no "-- STATUS: untested" or "-- STATUS: run <date> (<result>)" line in the first 12 lines')
        elif m.group(1) == 'untested':
            untested.append(os.path.basename(rel))
        else:
            line = re.search(r'^--\s*STATUS:\s*run\b(.*)$', head, re.M).group(1)
            d = re.search(r'\b(\d{4})-(\d{2})-(\d{2})\b', line)
            # older lines use free text; only full paths ending in .csv (no wildcard) and full ISO dates are checked
            for path in re.findall(r'((?:queries|misc_info)/[\w./-]+\.csv)\b', line):
                if not os.path.exists(os.path.join(ROOT, path)):
                    errors.append(f'{rel}: STATUS names a result file that does not exist: {path}')
                stamp = re.search(r'_(\d{8})\.csv$', path)
                if d and stamp and stamp.group(1) != ''.join(d.groups()):
                    errors.append(f'{rel}: STATUS date {"-".join(d.groups())} differs from the date in the result file name {path}')
    if untested:
        notes.append(f'{len(untested)} untested draft(s) in queries/: ' + ', '.join(untested))


def check_open_question_numbers():
    last, section = None, None
    for n, l in enumerate(read(os.path.join('reference', 'OPEN_QUESTIONS.md')).split('\n'), 1):
        if l.startswith('#'):
            last, section = None, l.strip('# ').strip()
            continue
        m = re.match(r'^(\d+)([a-z]?)\. ', l)
        if not m:
            continue
        key = (int(m.group(1)), m.group(2))
        if last is not None and key <= last:
            errors.append(f'reference/OPEN_QUESTIONS.md:{n}: item {m.group(1)}{m.group(2)} is not after the previous item in section "{section}"')
        last = key


def check_readme_coverage():
    readme = read('README.md')
    items = [os.path.join('reference', f) for f in os.listdir(os.path.join(ROOT, 'reference'))
             if f.endswith('.md')]
    items += [os.path.join('tools', f) for f in os.listdir(os.path.join(ROOT, 'tools')) if f.endswith('.py')]
    items += [os.path.join('misc_info', f) for f in os.listdir(os.path.join(ROOT, 'misc_info'))
              if os.path.isfile(os.path.join(ROOT, 'misc_info', f))]
    items += [d + '/' for d in os.listdir(ROOT)
              if os.path.isdir(os.path.join(ROOT, d)) and not d.startswith(('.', '__'))]
    for rel in sorted(items):
        name = rel.rstrip('/') if rel.endswith('/') else os.path.basename(rel)
        if name not in readme:
            errors.append(f'README.md: no entry for {rel}')


def main():
    check_queries()
    check_headings()
    check_rules()
    check_rule_placement()
    check_zzz_mentions()
    check_readme_coverage()
    check_probe_status()
    check_draft_status()
    check_open_question_numbers()
    check_paths()
    check_long_lines()
    for e in errors:
        print('✗', e)
    for w in warns:
        print('!', w)
    for n in notes:
        print('note:', n)
    print(f'{len(errors)} problem(s), {len(warns)} warning(s)')
    sys.exit(1 if errors else 0)


if __name__ == '__main__':
    main()
