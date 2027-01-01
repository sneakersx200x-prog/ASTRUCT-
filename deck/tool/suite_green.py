#!/usr/bin/env python3
"""A release needs a green suite on the same commit, and this is that check.

A build is not a measurement. The APK job runs the suite itself before it
builds, so a run that reaches the publish step has already been measured - but
the file it publishes outlives the run, and the question a week later is "which
suite measured this build". The answer has to be a run, on a sha, with a
verdict - not a memory of one.

So: given a sha, look for a completed Analyze run on it whose conclusion is
success. No run, a cancelled run, a red run, or a run still going all answer
the same way - the build does not ship.

    python3 tool/suite_green.py --sha <sha>          # the release check
    python3 tool/suite_green.py --sha <sha> --print  # the same, exit 0 either way
"""
import argparse
import json
import os
import sys
import urllib.request

API = 'https://api.github.com'


def token():
    for name in ('GH_TOKEN', 'GITHUB_TOKEN'):
        if os.environ.get(name):
            return os.environ[name]
    return None


def get(url, tok):
    req = urllib.request.Request(url, headers={
        'Accept': 'application/vnd.github+json',
        'Authorization': 'Bearer %s' % tok,
        'User-Agent': 'astruct-suite-green',
    })
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--sha', default=os.environ.get('GITHUB_SHA', ''))
    ap.add_argument('--repo', default=os.environ.get('GITHUB_REPOSITORY', ''))
    ap.add_argument('--workflow', default='analyze.yml')
    ap.add_argument('--print', dest='just_print', action='store_true')
    a = ap.parse_args()

    if not a.sha or not a.repo:
        print('suite_green: no sha or no repo given')
        return 2
    tok = token()
    if not tok:
        print('suite_green: no token in the environment')
        return 2

    # `head_sha` takes the whole sha; a short one comes back empty and would
    # read as "no run" for a head that has one. A prefix is matched against the
    # recent runs instead, so a person pasting nine characters gets the truth.
    if len(a.sha) < 40:
        allruns = get('%s/repos/%s/actions/workflows/%s/runs?per_page=100'
                      % (API, a.repo, a.workflow), tok).get('workflow_runs', [])
        runs = [r for r in allruns if (r.get('head_sha') or '').startswith(a.sha)]
    else:
        runs = get('%s/repos/%s/actions/workflows/%s/runs?head_sha=%s&per_page=20'
                   % (API, a.repo, a.workflow, a.sha), tok).get('workflow_runs', [])
    if not runs:
        verdict = 'no suite run on %s' % a.sha[:9]
        ok = False
    else:
        best = None
        for r in runs:
            if r.get('status') != 'completed':
                continue
            if r.get('conclusion') == 'success':
                best = r
                break
        if best is None:
            last = runs[0]
            verdict = 'the suite on %s is %s, not success' % (
                a.sha[:9], last.get('conclusion') or last.get('status'))
            ok = False
        else:
            verdict = 'suite green on %s: %s' % (a.sha[:9], best.get('html_url'))
            ok = True

    print(verdict)
    if a.just_print:
        return 0
    if not ok:
        print('::error::this build has no green suite on its own commit: %s' % verdict)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
