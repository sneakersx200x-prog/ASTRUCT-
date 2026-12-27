#!/usr/bin/env python3
"""Find and remove duplicate keys in a Dart string map (l10n style).

Handles: adjacent string literal concatenation (multi-line values),
triple-quoted strings, raw strings, and skips comments.

Usage:
  python3 l10n_dedupe.py FILE            # report only, read-only
  python3 l10n_dedupe.py FILE --write    # write FILE.deduped (never in place)
  python3 l10n_dedupe.py FILE --write --prefer last
Exit code 1 if duplicates found (report mode), 0 if clean.
"""
import sys


def scan_strings(src):
    i, n, out = 0, len(src), []
    while i < n:
        c = src[i]
        if c == '/' and i + 1 < n and src[i + 1] == '/':
            j = src.find('\n', i)
            i = n if j < 0 else j + 1
            continue
        if c == '/' and i + 1 < n and src[i + 1] == '*':
            j = src.find('*/', i + 2)
            i = n if j < 0 else j + 2
            continue
        raw = False
        start = i
        if c == 'r' and i + 1 < n and src[i + 1] in ('"', "'"):
            raw = True
            i += 1
            c = src[i]
        if c in ('"', "'"):
            q = c
            if src[i:i + 3] == q * 3:
                j = i + 3
                while j < n:
                    if not raw and src[j] == '\\':
                        j += 2
                        continue
                    if src[j:j + 3] == q * 3:
                        j += 3
                        break
                    j += 1
                out.append((start, j))
                i = j
                continue
            j = i + 1
            while j < n:
                if not raw and src[j] == '\\':
                    j += 2
                    continue
                if src[j] == q:
                    j += 1
                    break
                if src[j] == '\n':
                    break
                j += 1
            out.append((start, j))
            i = j
            continue
        i += 1
    return out


def key_of(lit):
    s = lit
    if s.startswith('r') and len(s) > 1 and s[1] in ('"', "'"):
        s = s[1:]
    for q in ('"""', "'''", '"', "'"):
        if s.startswith(q) and s.endswith(q) and len(s) >= 2 * len(q):
            return s[len(q):-len(q)]
    return s


def entries(src):
    toks = scan_strings(src)
    out = []
    k = 0
    while k < len(toks):
        s, e = toks[k]
        j = e
        while j < len(src) and src[j] in ' \t\r\n':
            j += 1
        if j < len(src) and src[j] == ':' and (j + 1 >= len(src) or src[j + 1] != ':'):
            m = j + 1
            while m < len(src) and src[m] in ' \t\r\n':
                m += 1
            # one or more value literals
            vals = []
            idx = k + 1
            while idx < len(toks) and toks[idx][0] == m:
                vals.append(toks[idx])
                m = toks[idx][1]
                idx += 1
                while m < len(src) and src[m] in ' \t\r\n':
                    m += 1
            if vals:
                # trailing separator
                end = m
                while end < len(src) and src[end] in ' \t\r\n':
                    end += 1
                if end < len(src) and src[end] == ',':
                    end += 1
                out.append({'key': key_of(src[s:e]), 'start': s, 'end': end,
                            'value': ' '.join(src[a:b] for a, b in vals)})
                k = idx
                continue
        k += 1
    return out


def main():
    path = sys.argv[1]
    write = '--write' in sys.argv
    prefer = 'last' if '--prefer' in sys.argv and sys.argv[sys.argv.index('--prefer') + 1] == 'last' else 'first'
    src = open(path, encoding='utf-8').read()
    ents = entries(src)
    seen = {}
    for e in ents:
        seen.setdefault(e['key'], []).append(e)
    dups = {k: v for k, v in seen.items() if len(v) > 1}
    total_dup_lines = sum(len(v) - 1 for v in dups.values())
    print(f"file={path}")
    print(f"entries={len(ents)} distinct={len(seen)} duplicate_keys={len(dups)} redundant_lines={total_dup_lines}")
    for k, v in sorted(dups.items()):
        lines = [src.count('\n', 0, e['start']) + 1 for e in v]
        same = len({e['value'] for e in v}) == 1
        print(f"  {k!r} at lines {lines} values_identical={same}")
        if not same:
            for e, ln in zip(v, lines):
                print(f"     L{ln}: {e['value'][:90]}")
    if not write:
        return 1 if dups else 0
    drop = set()
    for k, v in dups.items():
        keep = v[0] if prefer == 'first' else v[-1]
        for e in v:
            if e is not keep:
                drop.add((e['start'], e['end']))
    out, pos = [], 0
    for s, e in sorted(drop):
        out.append(src[pos:s])
        pos = e
    out.append(src[pos:])
    dest = path + '.deduped'
    open(dest, 'w', encoding='utf-8').write(''.join(out))
    print(f"wrote {dest} (removed {len(drop)} entries, prefer={prefer})")
    return 0


if __name__ == '__main__':
    sys.exit(main())
