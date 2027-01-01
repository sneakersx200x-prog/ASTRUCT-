#!/usr/bin/env python3
"""Run the reference audit, and require it to print a number.

`test/reference/audit.py` is the only thing that checks the reference against
the generator it was built from: every quantity reproducible, every twin pair
agreeing in value and sign, every statics sum, every exact-by-construction
identity. Nothing called it, so nothing knew it was dead.

It died at 00:59 today, in `68934f3a` ("refdata becomes a solver, and the side
names match the reference"): the crown moment was renamed `M_at_crown` ->
`M_at_crown_internal` in `refdata.py` and in the JSON, and `audit.py` kept
reading the old name. From then on the file raised `KeyError: 'M_at_crown'` on
line 73, after printing its statics and before any of the identity checks. A
crash before the first line of output looks exactly like a tool with nothing to
say, which is why this wrapper exists: the gate runs the audit, and the run
fails unless the audit printed a count.

    python3 tool/reference_audit.py
"""
import os
import re
import subprocess
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
AUDIT = os.path.join(ROOT, 'test', 'reference', 'audit.py')

# The line the audit prints once it has walked every case. A run that does not
# reach it measured nothing, whatever its exit code says.
COUNT = re.compile(r'^(\d+) quantities audited$', re.M)


def main():
    p = subprocess.run([sys.executable, AUDIT], cwd=ROOT, capture_output=True, text=True)
    out = p.stdout + p.stderr
    sys.stdout.write(out)
    if not out.endswith('\n'):
        sys.stdout.write('\n')

    m = COUNT.search(out)
    if m is None:
        print('::error::the reference audit printed no count - it did not run to '
              'the end, so nothing in the reference was checked')
        return 1
    n = int(m.group(1))
    if n == 0:
        print('::error::the reference audit counted 0 quantities')
        return 1
    print('reference audit: %d quantities, exit %d' % (n, p.returncode))
    return p.returncode


if __name__ == '__main__':
    sys.exit(main())
