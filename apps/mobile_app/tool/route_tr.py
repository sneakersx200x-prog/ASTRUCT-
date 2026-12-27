"""Wrap a display literal in tr() when the dictionary already holds its Arabic.

The screens build SheetValue(label: '...', source: '...') and SheetValue prints
the label raw, so an English literal there is English on an Arabic screen even
when the dictionary already carries the translation. This finds those literals
and routes them, and leaves every other literal alone: a key, a comparison or a
value that is not display text is not touched.

Usage: python3 tool/route_tr.py [--write] file...
"""
import re, sys

DICT = 'lib/l10n.dart'

def decode(s):
    s = re.sub(r'\\u([0-9a-fA-F]{4})', lambda m: chr(int(m.group(1), 16)), s)
    s = re.sub(r"\\'", "'", s)
    s = re.sub(r'\\"', '"', s)
    return re.sub('[\u200e\u200f\u202a-\u202e\u2066-\u2069]', '', s)

def keys():
    src = open(DICT, encoding='utf-8').read()
    out = set()
    for m in re.finditer(r"^  '((?:[^'\\]|\\.)*)':", src, re.M):
        out.add(decode(m.group(1)))
    for m in re.finditer(r'^  "((?:[^"\\]|\\.)*)":', src, re.M):
        out.add(decode(m.group(1)))
    return out

FIELDS = ('label', 'source', 'subtitle', 'title', 'note', 'caption', 'hint')
FIELD_RE = re.compile(r"\b(" + '|'.join(FIELDS) + r")\s*:\s*$")

def route(path, known, write=False):
    s = open(path, encoding='utf-8').read()
    hits, misses = [], []
    # a display field whose value is one plain literal on the same or next line
    for m in re.finditer(r"\b(" + '|'.join(FIELDS) + r")(\s*:\s*)'((?:[^'\\\n]|\\.)*)'", s):
        text = decode(m.group(3))
        if text in known:
            hits.append((m.start(), m.group(0), m.group(1), m.group(2), m.group(3)))
        else:
            misses.append(text)
    return s, hits, misses

if __name__ == '__main__':
    write = '--write' in sys.argv
    files = [a for a in sys.argv[1:] if not a.startswith('--')]
    known = keys()
    for f in files:
        s, hits, misses = route(f, known, write)
        print(f'{f}: route {len(hits)}, no entry {len(misses)}')
        if write and hits:
            for start, whole, field, sep, lit in reversed(hits):
                s = s[:start] + f"{field}{sep}tr('{lit}')" + s[start+len(whole):]
            open(f, 'w', encoding='utf-8').write(s)
