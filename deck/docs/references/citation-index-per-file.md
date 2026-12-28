# Citation index per file

Generated from `tool/citecheck.py --root .` on branch `fix/readings-eq-4-82`, working tree of commit fa90d96.

```
citecheck: 1217 files, 322 distinct clause numbers (164 read in the code, 98 from a workbook cell, 28 pending a reading, 5 a printed-order note, 21 absent from the print or from an earlier one)
```

| group | rows | files |
|---|---|---|
| WRONG | 9 | 2 |
| REF | 17 | 6 |
| NO CODE | 41 | 1 |

## WRONG - a citation naming a clause that does not exist

### test/dead_citation_test.dart (8)

- `test/dead_citation_test.dart:18` **7-3-7-1** - a transposition of 7-3-3-1, the minimum clear spacing between bars, printed p.7-6. **الملف مش موجود** — `test/dead_citation_test.dart` مش في الشجرة ولا في `deck-main`؛ الملف كان `apps/mobile_app/test/dead_citation_test.dart` (اتضاف في `9f4e4bff`، ١٢٣ سطر)، والشجرة كلها اتحوّلت لـ`deck/` (مفيش `apps/` في `deck-main`). الحارس الحالي: `deck/test/engine/clause_register_guard_test.dart`
- `test/dead_citation_test.dart:19` **7-3-7-1** - a transposition of 7-3-3-1, the minimum clear spacing between bars, printed p.7-6. **الملف مش موجود** — `test/dead_citation_test.dart` مش في الشجرة ولا في `deck-main`؛ الملف كان `apps/mobile_app/test/dead_citation_test.dart` (اتضاف في `9f4e4bff`، ١٢٣ سطر)، والشجرة كلها اتحوّلت لـ`deck/` (مفيش `apps/` في `deck-main`). الحارس الحالي: `deck/test/engine/clause_register_guard_test.dart`
- `test/dead_citation_test.dart:20` **7-3-7-1** - a transposition of 7-3-3-1, the minimum clear spacing between bars, printed p.7-6. **الملف مش موجود** — `test/dead_citation_test.dart` مش في الشجرة ولا في `deck-main`؛ الملف كان `apps/mobile_app/test/dead_citation_test.dart` (اتضاف في `9f4e4bff`، ١٢٣ سطر)، والشجرة كلها اتحوّلت لـ`deck/` (مفيش `apps/` في `deck-main`). الحارس الحالي: `deck/test/engine/clause_register_guard_test.dart`
- `test/dead_citation_test.dart:21` **7-3-7-1** - a transposition of 7-3-3-1, the minimum clear spacing between bars, printed p.7-6. **الملف مش موجود** — `test/dead_citation_test.dart` مش في الشجرة ولا في `deck-main`؛ الملف كان `apps/mobile_app/test/dead_citation_test.dart` (اتضاف في `9f4e4bff`، ١٢٣ سطر)، والشجرة كلها اتحوّلت لـ`deck/` (مفيش `apps/` في `deck-main`). الحارس الحالي: `deck/test/engine/clause_register_guard_test.dart`
- `test/dead_citation_test.dart:22` **6-7-1-3** - not printed: 6-7-1 «اعتبارات عامة» (p.6-69) has no numbered sub-clauses and the contents go straight to 6-7-2. State the rule, no number
- `test/dead_citation_test.dart:90` **7-3-7-1** - a transposition of 7-3-3-1, the minimum clear spacing between bars, printed p.7-6. **الملف مش موجود** — `test/dead_citation_test.dart` مش في الشجرة ولا في `deck-main`؛ الملف كان `apps/mobile_app/test/dead_citation_test.dart` (اتضاف في `9f4e4bff`، ١٢٣ سطر)، والشجرة كلها اتحوّلت لـ`deck/` (مفيش `apps/` في `deck-main`). الحارس الحالي: `deck/test/engine/clause_register_guard_test.dart`
- `test/dead_citation_test.dart:103` **7-3-7-1** - a transposition of 7-3-3-1, the minimum clear spacing between bars, printed p.7-6. **الملف مش موجود** — `test/dead_citation_test.dart` مش في الشجرة ولا في `deck-main`؛ الملف كان `apps/mobile_app/test/dead_citation_test.dart` (اتضاف في `9f4e4bff`، ١٢٣ سطر)، والشجرة كلها اتحوّلت لـ`deck/` (مفيش `apps/` في `deck-main`). الحارس الحالي: `deck/test/engine/clause_register_guard_test.dart`
- `test/dead_citation_test.dart:109` **6-7-1-3** - not printed: 6-7-1 «اعتبارات عامة» (p.6-69) has no numbered sub-clauses and the contents go straight to 6-7-2. State the rule, no number

### test/pile_cap_engine_test.dart (1)

- `test/pile_cap_engine_test.dart:101` **6-7-1-3** - not printed: 6-7-1 «اعتبارات عامة» (p.6-69) has no numbered sub-clauses and the contents go straight to 6-7-2. State the rule, no number

## REF - a number that is a page, an equation, a table or a figure

### lib/beam_guide.dart (6)

- `lib/beam_guide.dart:528` **4-22** - a page, not a clause: p.4-22, in the run p.4-21 -> 4-22 -> 4-23 that beam_guide prints
- `lib/beam_guide.dart:528` **4-23** - a page, not a clause: p.4-23, the same run; the clause on it is 4-2-2-1-6
- `lib/beam_guide.dart:528` **4-33** - Eq [4-33], the last equation under 4-2-2-1-4, printed p.4-21
- `lib/beam_guide.dart:230` **4-40** - Eq [4-40], the minimum shear-reinforcement ratio, printed p.4-23
- `lib/beam_guide.dart:283` **4-60** - Eq [4-60], printed p.4-45 under 4-2-3-3, with Eq [4-61]
- `lib/beam_guide.dart:283` **(+1 more)  4-65** - Eq [4-65], printed p.4-48 with Eq [4-65-a] and Eq [4-65-b]

### lib/column_guide.dart (6)

- `lib/column_guide.dart:156` **(+5 more)  6-10** - table 6-10 (6-10-a and 6-10-b), printed p.6-45; clause 6-10 is a different thing, p.6-100
- `lib/column_guide.dart:85` **6-32** - Eq [6-32-a] and Eq [6-32-b], printed p.6-42
- `lib/column_guide.dart:322` **6-40** - Eq [6-40], M_add = P_u . delta_av, printed p.6-49 beside Eq [6-41]. Figure 6-40 is a different object, cited on p.6-96
- `lib/column_guide.dart:322` **6-41** - Eq [6-41], delta_av = sum(delta)/n, printed p.6-49 with Eq [6-40]
- `lib/column_guide.dart:334` **(+1 more)  6-46** - a page, not a clause: p.6-46, where Eq [6-37-a] is printed
- `lib/column_guide.dart:322` **(+1 more)  6-49** - a page, not a clause: p.6-49, where Eq [6-40] and Eq [6-41] are printed

### lib/walls_engine.dart (1)

- `lib/walls_engine.dart:1070` **6-36** - Eq [6-36], the additional moment M_add, printed p.6-45

### lib/l10n.dart (1)

- `lib/l10n.dart:429` **(+3 more)  6-67** - a page, not a clause: p.6-67, where table (6-15) is printed

### lib/slab_guide.dart (2)

- `lib/slab_guide.dart:308` **(+2 more)  6-68** - a page, not a clause: p.6-68, the last page of clause 6-6's run from p.6-64
- `lib/slab_guide.dart:308` **6-94** - a page, not a clause: p.6-94, the last page of chapter 6

### guide/build/wall_guide.dart (1)

- `guide/build/wall_guide.dart:98` **(+1 more)  8-6-2-2-2** - a cross-reference inside ECP 203's quoted 6-8-3-6; ECP 201 p.128 prints numbered items under 8-6-2 and no 8-6-2-2

## NO CODE - a number no code file declares

### CODE (41)

- `CODE` **test/assistant_search_test.dart:47  4-2-2-7**
- `CODE` **test/citation_standing_test.dart:44  9-9-9-9-9**
- `CODE` **test/citecheck_regex_test.dart:6  2-1-2**
- `CODE` **test/citecheck_regex_test.dart:6  5-3-6**
- `CODE` **test/citecheck_regex_test.dart:51  2-1-2**
- `CODE` **test/citecheck_regex_test.dart:55  5-3-6**
- `CODE` **test/citecheck_regex_test.dart:59  2-5-6**
- `CODE` **test/citecheck_regex_test.dart:61  3-1-2-6**
- `CODE` **test/clear_spacing_all_elements_test.dart:7  7-3-4**
- `CODE` **test/dead_citation_test.dart:13  6-4-2-1**
- `CODE` **test/dead_citation_test.dart:14  6-4-2-1**
- `CODE` **test/dead_citation_test.dart:16  6-6-8-2-3**
- `CODE` **test/dead_citation_test.dart:17  6-8-2-3-6**
- `CODE` **test/dead_citation_test.dart:31  6-4-2-1**
- `CODE` **test/dead_citation_test.dart:31  6-4-2-2**
- `CODE` **test/dead_citation_test.dart:31  6-4-2-3**
- `CODE` **test/dead_citation_test.dart:31  6-4-2-4**
- `CODE` **test/dead_citation_test.dart:51  6-6-8-2-3**
- `CODE` **test/dead_citation_test.dart:63  6-8-2-3-6**
- `CODE` **test/footing_allowable_test.dart:6  3-5-2**
- `CODE` **test/no_dead_clause_test.dart:14  4-7-6**
- `CODE` **test/no_dead_clause_test.dart:14  2-4-7-6**
- `CODE` **test/no_dead_clause_test.dart:15  3-4-7-6**
- `CODE` **test/no_dead_clause_test.dart:52  2-4-4-3**
- `CODE` **test/online_assistant_test.dart:108  6-2-1-1**
- `CODE` **test/online_assistant_test.dart:108  4-9-9-9**
- `CODE` **test/online_assistant_test.dart:109  6-2-1-1**
- `CODE` **test/online_assistant_test.dart:111  4-9-9-9**
- `CODE` **test/online_assistant_test.dart:112  6-2-1-1**
- `CODE` **test/online_assistant_test.dart:113  6-2-1-1**
- `CODE` **test/pending_citation_test.dart:9  4-4-3**
- `CODE` **test/pending_citation_test.dart:19  4-4-3**
- `CODE` **test/pending_citation_test.dart:31  4-3-1-3-4**
- `CODE` **test/pending_clauses_test.dart:59  6-3-1-90**
- `CODE` **test/pending_clauses_test.dart:59  6-3-1-90**
- `CODE` **test/pile_cap_engine_test.dart:77  4-3-2-2**
- `CODE` **test/pile_cap_engine_test.dart:128  4-2-7**
- `CODE` **test/ribbed_screen_test.dart:68  6-2-1-1**
- `CODE` **test/ribbed_slab_test.dart:604  3-2-6**
- `CODE` **test/seismic_engine_test.dart:692  8-4-2-3**
- `CODE` **test/source_badge_guard_test.dart:22  6-1-2-4**

