"""Which clause citations reach a sheet, and which only reach a test.

A sheet passes the engine's *data* to its rows, not the engine's strings, so
grepping the report for a citation's text answers the wrong question: it finds
nothing even when the number is printed, and it finds a copy in the dictionary
when nothing is. The question that has an answer is the import: which file under
`lib/report` or `lib/dxf` imports the engine that carries the citations.

Three verdicts, and they are not the same defect:

  WIRED      a sheet imports the engine, so its rows - sources and all - reach
             the paper.
  NO SHEET   something imports it (a screen, another engine), and no sheet does:
             the engineer can see it in the app and cannot hand it to anyone.
  ORPHANED   nothing under `lib` imports it at all. The engine is tested and
             unreachable: a green suite over a module the app cannot run.

The `cites` column is clause-bearing text: a string literal or a doc line that
carries a clause number (6-8-3-7, 6-7-1 item 3, p.6-94). It is not the same
count as a row that has a source field - a quantity source reads "the tie beams
between neighbouring footings" and carries no clause at all - so the number is
here to show the size of what is behind the verdict, not to restate a total.

Usage, from `deck/`:

    python3 tool/citation_wiring.py            # the table
    python3 tool/citation_wiring.py --strict   # exit 1 if anything is not WIRED
"""
import os
import re
import sys

ROOT = 'lib'

# The groups the source-column todo counts, with the engine files that carry
# their citations. Stair is listed so the tool is complete, not because its
# sheet lives in this tree.
GROUPS = {
    'wind': ['engine/design/wind/wind_engine.dart',
             'engine/design/wind/wind_special.dart'],
    'joint shear': ['engine/design/frame/joint_shear.dart',
                    'engine/design/frame/joint_design.dart'],
    'quantities': ['engine/design/quantities/concrete_quantities.dart',
                   'engine/design/quantities/quantity_board.dart',
                   'engine/design/quantities/project_materials.dart'],
    'seismic details': ['engine/design/column/column_seismic_detail.dart',
                        'engine/design/seismic/seismic_detailing.dart'],
    'geotech': ['engine/design/geotech/geotech_engine.dart'],
    'footing DXF': ['dxf/footing_dxf.dart'],
    'aggregate': ['engine/design/aggregate/aggregate_engine.dart'],
    'stair': ['engine/design/stair/stair_detailing.dart'],
}

# A clause reference: 6-8-3-7, 6-7-1 item 3, printed p.6-94, Eq [6-59].
CLAUSE = re.compile(r'\b\d+-\d+(?:-\d+)*(?:-\d+)?\b')
STRING = re.compile(r"'((?:[^'\\]|\\.)*)'")


def dart_files():
    for d, _, fs in os.walk(ROOT):
        for f in fs:
            if f.endswith('.dart'):
                yield os.path.join(d, f)


IMPORT = re.compile(r"""^\s*(?:import|export)\s+['"]([^'"]+)['"]""", re.M)


def imports_of(path):
    """Every file under lib/ that imports `path`, resolved from the directive.

    A comment that mentions a file name is not an import, and a scan that
    matched one would report a module as reachable on the strength of a sentence
    about it. The URI is resolved against the importing file and compared to the
    real path.
    """
    target = os.path.normpath(path)
    out = []
    for f in dart_files():
        if f == target:
            continue
        s = open(f, encoding='utf-8').read()
        for m in IMPORT.finditer(s):
            uri = m.group(1)
            if uri.startswith('package:astruct/'):
                resolved = os.path.join(ROOT, uri[len('package:astruct/'):])
            elif uri.startswith('dart:') or uri.startswith('package:'):
                continue
            else:
                resolved = os.path.join(os.path.dirname(f), uri)
            if os.path.normpath(resolved) == target:
                out.append(f)
                break
    return out


def citations(path):
    """The clause-bearing strings and doc lines in a file, deduplicated."""
    if not os.path.exists(path):
        return set()
    s = open(path, encoding='utf-8').read()
    found = set()
    for m in STRING.finditer(s):
        v = m.group(1)
        if len(v) >= 12 and CLAUSE.search(v):
            found.add(v)
    for line in s.split('\n'):
        t = line.strip()
        if t.startswith('///') and CLAUSE.search(t):
            found.add(t)
    return found


def main():
    strict = '--strict' in sys.argv
    rows = []
    for group, files in GROUPS.items():
        total = 0
        report = set()
        dxf = set()
        anywhere = set()
        # A file inside the group is not a way out of it: wind_engine imported by
        # wind_special is one orphan importing another, and counting it would
        # report the module as reachable on the strength of itself.
        inside = {os.path.normpath(os.path.join(ROOT, f)) for f in files}
        for f in files:
            p = os.path.join(ROOT, f)
            total += len(citations(p))
            for imp in imports_of(p):
                if imp in inside:
                    continue
                if imp.startswith(os.path.join(ROOT, 'report')):
                    report.add(imp)
                elif imp.startswith(os.path.join(ROOT, 'dxf')):
                    dxf.add(imp)
                anywhere.add(imp)
        if report or dxf:
            verdict = 'WIRED'
        elif anywhere:
            verdict = 'NO SHEET'
        else:
            verdict = 'ORPHANED'
        rows.append((group, total, verdict, sorted(report | dxf)[:2]))

    width = max(len(r[0]) for r in rows)
    print('%-*s  %5s  %-9s  %s' % (width, 'group', 'cites', 'verdict', 'reached by'))
    print('-' * (width + 40))
    for group, total, verdict, who in rows:
        print('%-*s  %5d  %-9s  %s' % (
            width, group, total, verdict,
            ', '.join(w[len(ROOT) + 1:] for w in who) if who else '-'))
    bad = [r for r in rows if r[2] != 'WIRED']
    print()
    print('%d of %d groups wired; %d with no sheet; %d unreachable from lib.' % (
        len(rows) - len(bad),
        len(rows),
        sum(1 for r in rows if r[2] == 'NO SHEET'),
        sum(1 for r in rows if r[2] == 'ORPHANED'),
    ))
    if strict and bad:
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
