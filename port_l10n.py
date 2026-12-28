import re

theirs = open('/tmp/theirs_l10n.dart').read()


def unesc(s):
    out = []
    i = 0
    while i < len(s):
        c = s[i]
        if c == '\\' and i + 1 < len(s):
            n = s[i + 1]
            if n == 'n':
                out.append('\n')
                i += 2
                continue
            if n == 't':
                out.append('\t')
                i += 2
                continue
            if n == 'u':
                out.append(chr(int(s[i + 2:i + 6], 16)))
                i += 6
                continue
            out.append(n)
            i += 2
            continue
        out.append(c)
        i += 1
    return ''.join(out)


pat = re.compile(r"\n(  '(?:[^'\\]|\\.)*':\s*(?:\n\s*)?'(?:[^'\\]|\\.)*',)")
keypat = re.compile(r"^  '((?:[^'\\]|\\.)*)':")
raw = {}
for m in pat.finditer(theirs):
    block = m.group(1)
    km = keypat.match(block)
    if not km:
        continue
    raw.setdefault(unesc(km.group(1)), block)

missing = """Neck columns
Concrete, member by member
Volume m³
Checks
Results board
no project is open
the bill has no member: nothing in the model is designed yet
{0} floors
the project has no grid yet: no spans are entered
Preliminary-design tool. Not an execution approval.
+ members not measured
not verified
the grades are not entered: {0}
saved {0}
the concrete grade
the steel grade
no member has been designed yet
the project has not entered {0}
the takeoff has not run
m³
{0} m³ per built m²
{0} kg per m³
concrete {0} · mortars {1} · fill {2}
the concrete mix's coarse aggregate
pcs
external {0} · partitions {1}
no column has been designed
sections {0}
the aggregate calculation is in the engine and its inputs are in the project; its result does not reach the bill yet
the seismic page: no zone, soil or ductility level is entered
Frame joints
the ductility level and the joint capacities the column design does not hand out
no stair is on the plan
the pile cap inputs: no cap is entered
Clear spacing
the bars per row in each section: the schedule prints the bars as text, not a row-by-row arrangement
Column dimensions
Deflections
the after-finishes deflection row is stated (Eqs 4-78, 4-79) and left open in the sheet, so no number is claimed
Ribbed spans
the ribbed-span check is in the engine; its result does not reach the bill yet
the seismic page: the overturning and sliding factors are not entered
not represented in the model
Item
Length / area
Volume m3
Weight kg""".split("\n")

cur = open('/workspace/ast/deck/lib/l10n/l10n.dart').read()


def present(k):
    esc = k.replace("\\", "\\\\").replace("'", "\\'")
    return ("  '" + esc + "':") in cur


add = []
miss = []
for k in missing:
    if present(k):
        continue
    if k in raw:
        add.append(raw[k])
    else:
        miss.append(k)
print("add:", len(add), "miss:", miss)
if add:
    marker = "\n};\n"
    idx = cur.rindex(marker)
    block = (
        "\n  // The results board (the 'boq' page): the six cards, the ten families,\n"
        "  // the bill's own table and its steel lines, ported onto this engine.\n"
    ) + "\n".join(add)
    cur = cur[:idx] + block + cur[idx:]
    open('/workspace/ast/deck/lib/l10n/l10n.dart', 'w').write(cur)
    print("written")
