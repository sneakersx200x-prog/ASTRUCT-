#!/usr/bin/env python3
"""Every plate, sheet and PDF producer is either reached from the app or listed.

    python3 tool/caller_guard.py            # the table
    python3 tool/caller_guard.py --check    # exit 1 on a violation or a stale line

Why this exists: on 2 January 2027 the app carried 29 producers of plates,
sheets and PDFs, and 18 of them could not be reached from any screen. Every one
of those was green in the test suite, because a test calls the function it is
about, and a test that calls a function proves the function works - never that
the app calls it. Ten of the eighteen had no caller anywhere in the repository.

What "reached" means here: a call site in a file the app itself reaches, by
following imports from `main.dart`, `app.dart` and everything under `screens/`
and `shell/`. One hop is not enough - `plate_build.dart` was imported by two
tests and by no file in `lib`, and a one-hop check would have called it
reachable the moment anything imported it.

The exception list only shrinks. A line on it is a thing the app does not show
yet, it carries the todo that will remove it, and the guard fails when a listed
producer starts being reached - because a list nobody prunes is a list that
hides the next defect.
"""
import os
import re
import sys

# The app's own doors. Everything reachable is reachable from here.
ENTRY = ('lib/main.dart', 'lib/app.dart')
ENTRY_DIRS = ('lib/screens/', 'lib/shell/', 'lib/splash/')

# producer label, the exact token that means "called", the file it is declared
# in, and where its output lands: screen, paper, both.
PRODUCERS = [
    ('PlateBridge.beamSheet', 'beamSheet(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.columnSheet', 'columnSheet(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.slabPlate', 'slabPlate(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.columnPlanSheet', 'columnPlanSheet(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.slabPlanSheet', 'slabPlanSheet(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.footingSheet', 'footingSheet(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.stairSheet', 'stairSheet(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.barScheduleLayout', 'barScheduleLayout(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.generalScheduleSheet', 'generalScheduleSheet(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.wallSheetFromProject', 'wallSheetFromProject(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.wallSheet', 'wallSheet(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.coverSheet', 'coverSheet(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.notesSheet', 'notesSheet(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('PlateBridge.generalPlanSheet', 'generalPlanSheet(', 'lib/plate_kernel/bridge/plate_bridge.dart', 'both'),
    ('ReportBuild.slabSheet', 'ReportBuild.slabSheet(', 'lib/report/report_build.dart', 'paper'),
    ('ReportBuild.seismicSheet', 'ReportBuild.seismicSheet(', 'lib/report/report_build.dart', 'paper'),
    ('BeamReport.pdf', 'BeamReport.pdf(', 'lib/report/beam_report.dart', 'paper'),
    ('ColumnReport.pdf', 'ColumnReport.pdf(', 'lib/report/column_report.dart', 'paper'),
    ('ColumnReport.circularPdf', 'ColumnReport.circularPdf(', 'lib/report/column_report.dart', 'paper'),
    ('FootingReport.pdf', 'FootingReport.pdf(', 'lib/report/footing_report.dart', 'paper'),
    ('PlatePage.pdf', 'PlatePage.pdf(', 'lib/report/plate_page.dart', 'paper'),
    ('ReportSet.build', 'ReportSet.build(', 'lib/report/report_set.dart', 'paper'),
    ('plate_build.foundationPlanPlate', 'foundationPlanPlate(', 'lib/dxf/plate_build.dart', 'paper'),
    ('plate_build.footingDetailPlate', 'footingDetailPlate(', 'lib/dxf/plate_build.dart', 'paper'),
    ('plate_build.stairPlate', 'stairPlate(', 'lib/dxf/plate_build.dart', 'paper'),
    ('plate_build.wallPlate', 'wallPlate(', 'lib/dxf/plate_build.dart', 'paper'),
    ('plate_build.combinedFootingPlate', 'combinedFootingPlate(', 'lib/dxf/plate_build.dart', 'paper'),
    ('plate_build.ribbedSlabPlate', 'ribbedSlabPlate(', 'lib/dxf/plate_build.dart', 'paper'),
    ('plate_build.columnShopPlate', 'columnShopPlate(', 'lib/dxf/plate_build.dart', 'paper'),
]

# Producers the app does not reach, each with the todo that removes the line.
# The list only shrinks: the guard fails when a line here starts being reached.
EXCEPTIONS = {
    # Every line here is a producer the app does not reach, with the todo that
    # removes it. The guard fails the day a line starts being reached, because a
    # list that only grows hides the next defect.
    #
    # Measured on origin/integ/staging c34cf163c, 2 Jan 2027. The todo id is
    # part of the line: a line without one is a line nobody will remove, and the
    # parked lines say so in words instead of pretending to be open items.
    'ReportBuild.seismicSheet':
        'todo-01MBAT500J3S1HBCXJJNTT2MF6 — missing output: the seismic screen '
        'has no export and the report has no seismic section',
    'plate_build.foundationPlanPlate':
        'todo-01MBAT506JN70KZQNYSPA59F1D — missing output: the foundation plan '
        'plate (S-02) has no route from a screen',
    'PlateBridge.slabPlate':
        'todo-01MBAT506JN70KZQNYSPA59F1D — missing output: the slab plate is '
        'not exported, and the plates page says so',
    'PlateBridge.wallSheet':
        'todo-01MBASR0KYW3VGAY876EJBADW4 — superseded on d13a33409: the plates '
        'screen now calls wallSheetFromProject, so this one has no caller left '
        'and is a candidate for deletion with the same todo',
    'ReportBuild.slabSheet':
        'duplicate wrapper: the report already uses slabSheetPage. Declared '
        'here, not deleted: removing it is a change to lib, not to this list',
    # Part of plate_build, which is parked by decision. Not a delete todo: the
    # decision comes when plate_build itself is decided, and deleting is a lib
    # change, not an inventory one.
    'BeamReport.pdf': 'parked by decision, not an open item: part of plate_build; '
        'candidate for deletion if plate_build is dropped',
    'ColumnReport.pdf': 'parked by decision, not an open item: part of plate_build; '
        'candidate for deletion if plate_build is dropped',
    'FootingReport.pdf': 'parked by decision, not an open item: part of plate_build; '
        'candidate for deletion if plate_build is dropped',
    'ColumnReport.circularPdf': 'parked by decision, not an open item: part of plate_build; '
        'candidate for deletion if plate_build is dropped',
    'PlatePage.pdf': 'parked by decision, not an open item: the PDF writer for the plate_build documents',
    'plate_build.footingDetailPlate': 'parked by decision, not an open item: the DXF document path is not wired (2 Jan)',
    'plate_build.stairPlate': 'parked by decision, not an open item: the DXF document path is not wired (2 Jan)',
    'plate_build.wallPlate': 'parked by decision, not an open item: the DXF document path is not wired (2 Jan)',
    'plate_build.combinedFootingPlate': 'parked by decision, not an open item: the DXF document path is not wired (2 Jan)',
    'plate_build.ribbedSlabPlate': 'parked by decision, not an open item: the DXF document path is not wired (2 Jan)',
    'plate_build.columnShopPlate': 'parked by decision, not an open item: the DXF document path is not wired (2 Jan)',
}


def read_tree(root):
    """Every dart file under lib, by path relative to the repository root."""
    out = {}
    for d, _, fs in os.walk(os.path.join(root, 'lib')):
        for f in fs:
            if f.endswith('.dart'):
                p = os.path.join(d, f)
                out[os.path.relpath(p, root)] = open(p, encoding='utf-8').read()
    return out


def imports_of(path, text, tree):
    """The lib files this file imports, resolved."""
    out = set()
    for m in re.finditer(r"""^\s*(?:import|export)\s+['"]([^'"]+)['"]""", text, re.M):
        uri = m.group(1)
        if uri.startswith('package:'):
            rest = uri.split('/', 1)[1] if '/' in uri else ''
            # package:astruct/x.dart -> lib/x.dart
            out.add('lib/' + rest)
        elif uri.startswith('dart:'):
            continue
        else:
            out.add(os.path.normpath(os.path.join(os.path.dirname(path), uri)))
    return {p for p in out if p in tree}


def reachable(tree):
    """Every lib file the app reaches from its doors, following imports."""
    seen = set()
    stack = [p for p in tree if p in ENTRY or p.startswith(ENTRY_DIRS)]
    while stack:
        p = stack.pop()
        if p in seen:
            continue
        seen.add(p)
        stack.extend(imports_of(p, tree[p], tree) - seen)
    return seen


def call_sites(tree, token, home):
    out = []
    for path, text in tree.items():
        # The declaring file is not skipped: a producer called by another
        # function in the same file is reached when that function is, and
        # notesSheet was read as dead for exactly that reason. Only the
        # declaration line itself is skipped, by the pattern below.
        for i, line in enumerate(text.splitlines(), 1):
            if token not in line or line.strip().startswith('//'):
                continue
            if re.match(r'\s*(?:static\s+)?(?:Future<[^>]*>|[A-Za-z_][\w<>?, ]*)\s+'
                        + re.escape(token[:-1]) + r'\s*\(', line):
                continue
            out.append((path, i))
    return out


def measure(root):
    tree = read_tree(root)
    live = reachable(tree)
    rows = []
    for label, token, home, kind in PRODUCERS:
        sites = call_sites(tree, token, home)
        reached = [s for s in sites if s[0] in live]
        rows.append({
            'label': label,
            'home': home,
            'kind': kind,
            'sites': sites,
            'reached': reached,
        })
    return rows


def main(argv):
    root = argv[1] if len(argv) > 1 and not argv[1].startswith('-') else '.'
    check = '--check' in argv
    rows = measure(root)

    missing, stale = [], []
    for r in rows:
        listed = r['label'] in EXCEPTIONS
        if not r['reached'] and not listed:
            missing.append(r)
        if r['reached'] and listed:
            stale.append(r)

    if not check:
        for r in sorted(rows, key=lambda x: (bool(x['reached']), x['label'])):
            state = 'reached' if r['reached'] else (
                'listed' if r['label'] in EXCEPTIONS else 'NOT REACHED')
            print('%-34s %-10s %-8s call sites=%d reached=%d  %s'
                  % (r['label'], r['kind'], state, len(r['sites']), len(r['reached']),
                     r['home']))
        print('\n%d producers, %d reached, %d listed, %d not reached.'
              % (len(rows), sum(1 for r in rows if r['reached']),
                 len(EXCEPTIONS), sum(1 for r in rows if not r['reached'])))

    if missing:
        print('\nThese producers cannot be reached from the app, and are not on '
              'the list of things it does not show yet:\n', file=sys.stderr)
        for r in missing:
            print('  %s' % r['label'], file=sys.stderr)
            print('    declared in: %s' % r['home'], file=sys.stderr)
            print('    produces:    %s' % ('a PDF or a DXF file' if r['kind'] == 'paper'
                                           else 'a plate on screen and on paper'),
                  file=sys.stderr)
            print('    what is missing: no file the app reaches calls it. '
                  'Either call it from a screen, or add it to EXCEPTIONS in '
                  'tool/caller_guard.py with the todo that will remove the line.',
                  file=sys.stderr)
    if stale:
        print('\nThese producers are on the list of things the app does not show '
              'yet, and the app now reaches them:\n', file=sys.stderr)
        for r in stale:
            print('  %s' % r['label'], file=sys.stderr)
            print('    declared in: %s' % r['home'], file=sys.stderr)
            print('    called from: %s' % ', '.join('%s:%d' % s for s in r['reached'][:3]),
                  file=sys.stderr)
            print('    what is missing: take its line out of EXCEPTIONS. The list '
                  'only shrinks, and a line that outlives its reason hides the '
                  'next defect.', file=sys.stderr)

    if check and (missing or stale):
        return 1
    if check:
        print('caller guard: %d producers, %d reached, %d listed, 0 violations.'
              % (len(rows), sum(1 for r in rows if r['reached']), len(EXCEPTIONS)))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
