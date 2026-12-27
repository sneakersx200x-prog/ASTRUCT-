# seismic: the Arabic inventory, before any conversion

87 distinct Arabic strings in `lib/engine/design/seismic/` (181 lines carry
Arabic in `seismic_engine.dart`, 80 in `seismic_detailing.dart`; the difference
is repeats and multi-line literals).

They are not 87 keys. Sorted by the shape they take:

| family | how many | what it is | target |
|---|---|---|---|
| A. table cell letters | 6 | `أ ب ج د ه و` — the zone column of table 8-2-a | not translated: they are the table's own letters, data not words |
| B. label keys | 17 | `فئة التربة`, `أطول بحر`, `النظام الإنشائي`, `نسبة الكتلة المشاركة`, … | 17 dictionary keys, no slots |
| C. rule statements | 24 | one sentence per rule, some with a number inside: `عزم موجب عند وجه الركيزة لا يقل عن ثلث أكبر عزم سالب`, `T₁ ≤ 4T_C أو T₁ ≤ 2.0 ثانية` | 24 keys; 9 of them share the shape `… ≤ … أو …` and could become 3 templates with slots |
| D. limit rows | 10 | the spacing and bar limits: `المسافة في المنطقة الحرجة ≤ الأصغر من h/4 و8d_b و24d_s و150 مم` | 5 templates: the four limits and the "أول كانة" lead repeat with different numbers |
| E. refusals | 10 | `مُدخل ناقص: {0}`, `مفيش حالة من الستة اتحققت…`, `المنطقة {0} مش في جدول 8-2-b` | 8 templates, 2 of them one-offs (the base-isolation paragraph, the irregular-building paragraph) |
| F. calculation lines | 16 | `F_b = S_d λ W = {0} × {1} × {2} = {3} ك.ن — من غير قسمة…` | 12 templates; 4 are one-offs (the θ story, the S/T_B/T_C/T_D line, the mass-participation line, the period line) |
| G. explanation paragraphs | 6 | why a number is what it is, two or three sentences each | 6 keys, no slots, one-off by nature |

**Totals**: 87 strings → **17 keys + ~49 templates + 15 one-off keys**. That is
more than the 20–30 templates you expected, and the reason is family C: the
engine states each rule as its own sentence, so two rules that differ by one
number are two strings rather than one template with a slot. Folding them means
rewriting the rule text to a shape like `{0} ≤ {1} أو {2}` — possible, but it
costs the sentence its grammar and its clause citation, and those are what the
reader checks the number against.

**My recommendation**: convert B, D, E, F as templates (the shapes are real), and
keep C and G as one key per sentence. That is 17 keys + ~29 templates + 24 + 6
keys, and every one of them reads as a sentence in both languages instead of a
sentence assembled from slots.

**Not counted here**: `seismic_detailing.dart` has its own 80 Arabic lines, and
the same families apply; the numbers above include them.

**Two scanner traps, so the count is not repeated**: a multi-line Dart literal is
one key (a scanner reading the first line invents missing keys), and a `///`
comment that quotes a table lands in the same regex as a literal — two fragments
had to be dropped by hand to reach 87.
