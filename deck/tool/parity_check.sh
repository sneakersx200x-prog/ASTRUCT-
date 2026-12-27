#!/bin/sh
# The guard and the file it compares against must be written by the same rule.
# See tool/parity_check.py for what went wrong when they were not.
set -e
cd "$(dirname "$0")/.."
exec python3 tool/parity_check.py
