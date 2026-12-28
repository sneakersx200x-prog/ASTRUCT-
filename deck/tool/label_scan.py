import re, os, json, io

ROOT = 'lib'
files = []
for d, _, fs in os.walk(ROOT):
    for f in fs:
        if f.endswith('.dart'):
            files.append(os.path.join(d, f))

# dictionary keys from both tables
dicts = set()
for p in ['lib/report/doc_l10n.dart', 'lib/l10n/l10n.dart']:
    s = open(p, encoding='utf-8').read()
    for m in re.finditer(r"^\s*'((?:[^'\\]|\\.)*)'\s*:", s, re.M):
        dicts.add(m.group(1).replace("\\'", "'"))
    for m in re.finditer(r'^\s*"((?:[^"\\]|\\.)*)"\s*:', s, re.M):
        dicts.add(m.group(1))

SYMBOLS = re.compile(r'^[^A-Za-z]*$')
def is_wordy(s):
    # a label with an English word of 3+ letters that is not a unit/symbol
    words = re.findall(r'[A-Za-z]{3,}', s)
    units = {'mm','MPa','kN','kNm','m2','m3','c/c','ECP','MPa','mm2'}
    return any(w not in units for w in words)

# a string literal argument, possibly several adjacent literals
LIT = re.compile(r"'((?:[^'\\]|\\.)*)'(?:\s*\n?\s*'((?:[^'\\]|\\.)*)')*")

def literals_after(text, start):
    """Read adjacent single-quoted literals starting at index start."""
    out = []
    i = start
    while True:
        while i < len(text) and text[i] in ' \n\t':
            i += 1
        if i >= len(text) or text[i] != "'":
            break
        j = i + 1
        buf = []
        while j < len(text):
            c = text[j]
            if c == '\\':
                buf.append(text[j:j+2]); j += 2; continue
            if c == "'":
                break
            buf.append(c); j += 1
        out.append(''.join(buf))
        i = j + 1
    return ''.join(out)

rows = []
for p in files:
    if '/l10n/' in p or p.endswith('doc_l10n.dart'):
        continue
    s = open(p, encoding='utf-8').read()
    for m in re.finditer(r'(pw\.Text\(|ReportShell\.row\(|_row\(|label:\s*|source:\s*)', s):
        start = m.end()
        lit = literals_after(s, start)
        if not lit or '$' in lit:
            continue
        if not is_wordy(lit):
            continue
        line = s[:m.start()].count('\n') + 1
        rows.append((p, line, lit, lit in dicts))

seen = {}
for p, line, lit, ok in rows:
    if ok:
        continue
    seen.setdefault(lit, []).append((p, line))

print('TOTAL display literals with English words:', len(rows))
print('already keys:', sum(1 for r in rows if r[3]))
print('NOT keys:', len(seen))
for lit, places in sorted(seen.items(), key=lambda kv: -len(kv[1])):
    where = ', '.join('%s:%d' % (p.replace('lib/',''), l) for p, l in places[:3])
    print('%s\n    %s' % (lit[:150], where))
