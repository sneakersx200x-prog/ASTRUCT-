p = 'lib/stair_deflection.dart'
s = open(p).read()
bad = """
/// A number and its unit kept left to right inside an Arabic sentence.
String _iso(String v) => '\u2066$v\u2069';

"""
assert s.count(bad) == 1
s = s.replace(bad, "\n")
anchor = "import 'stair_engine.dart';\n"
assert s.count(anchor) == 1
s = s.replace(
    anchor,
    anchor + "\n/// A number and its unit kept left to right inside an Arabic sentence.\nString _iso(String v) => '\\u2066$v\\u2069';\n",
    1,
)
open(p, 'w').write(s)

p2 = 'lib/stair_detailing.dart'
t = open(p2).read()
dup = "    String iso(String v) => isArabic ? '\\u2066$v\\u2069' : v;\n    final drop = base.dropMm;"
assert t.count(dup) == 1
t = t.replace(dup, "    final drop = base.dropMm;")
open(p2, 'w').write(t)
print('ok')
